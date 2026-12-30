mod audio;
mod capture;
mod receiver;
mod video;

use anyhow::{bail, ensure, Context, Result};
use capture::Screen;
use receiver::ReceiverLink;
use serde_json::json;
use std::{
    io::{self, BufRead},
    net::SocketAddrV4,
    sync::{
        atomic::{AtomicBool, Ordering},
        mpsc,
    },
    thread,
    time::{Duration, Instant},
};
use video::{Encoder, Rate, LEVELS};

static STOP: AtomicBool = AtomicBool::new(false);
fn stopped() -> bool {
    STOP.load(Ordering::Acquire)
}

fn video_endpoint(device: &tvpipe::Device) -> Option<(&'static str, SocketAddrV4)> {
    let (protocol, endpoint) =
        if let Some(cast) = device.cast.as_ref().filter(|c| c.video && !c.group) {
            ("cast", &cast.endpoint)
        } else {
            let air = device
                .airplay
                .as_ref()
                .filter(|a| a.mirroring && !a.home_only)?;
            ("airplay", &air.endpoint)
        };
    // DNS-SD supplies the host address and SRV port separately. In particular,
    // Samsung TVs can publish a different AirPlay port after waking up.
    let addr = SocketAddrV4::new(endpoint.address.parse().ok()?, endpoint.port);
    usable(addr).then_some((protocol, addr))
}

fn discover() -> Result<()> {
    // A short first pass makes responsive receivers clickable immediately.
    // The second catches TVs waking up and slow multicast networks.
    let mut found = std::collections::HashSet::new();
    for ms in [650, 3100] {
        for device in tvpipe::discover(Duration::from_millis(ms))? {
            let Some((protocol, addr)) = video_endpoint(&device) else {
                continue;
            };
            if !found.insert(*addr.ip()) {
                continue;
            }
            let name: String = device
                .name
                .chars()
                .filter(|c| {
                    !c.is_control()
                        && !matches!(*c, '\u{202a}'..='\u{202e}' | '\u{2066}'..='\u{2069}')
                })
                .take(96)
                .collect();
            println!(
                "{}",
                json!({"name": name.trim(), "protocol": protocol, "address": addr.to_string(), "host": addr.ip().to_string()})
            );
        }
    }
    Ok(())
}

fn usable(addr: SocketAddrV4) -> bool {
    let ip = addr.ip();
    addr.port() != 0
        && !ip.is_unspecified()
        && !ip.is_loopback()
        && !ip.is_multicast()
        && !ip.is_broadcast()
}

fn run() -> Result<()> {
    let args: Vec<_> = std::env::args().skip(1).collect();
    if args == ["discover"] {
        return discover();
    }
    let [protocol, address, name, ..] = args.as_slice() else {
        bail!("Expected discover or PROTOCOL ADDRESS OUTPUT [TV]")
    };
    let tv = args.get(3).map_or("Screen Mirroring", String::as_str);
    let address: SocketAddrV4 = address.parse()?;
    ensure!(usable(address));
    let (tx, rx) = mpsc::sync_channel(1);
    // Quickshell owns stdin. A shell crash or reload must also stop capture.
    thread::spawn(move || {
        for line in io::stdin().lock().lines().map_while(Result::ok) {
            let Some(pin) = line.strip_prefix("pin ") else {
                break;
            };
            if tx.try_send(pin.to_owned()).is_err() {
                break;
            }
        }
        STOP.store(true, Ordering::Release);
        thread::sleep(Duration::from_millis(1500));
        std::process::exit(0);
    });

    let mut screen = Screen::open(name).context("display")?;
    gst::init().context("encoder")?;
    tokio::runtime::Builder::new_multi_thread()
        .worker_threads(1)
        .enable_all()
        .build()?
        .block_on(async {
            let (mut link, ceiling) = ReceiverLink::connect(protocol, address.into(), rx)
                .await
                .context("connection")?;
            let result = mirror(&mut screen, &mut link, ceiling, tv).await;
            let _ = tokio::time::timeout(Duration::from_secs(2), link.close()).await;
            result
        })
}

async fn mirror(
    screen: &mut Screen,
    link: &mut ReceiverLink,
    ceiling: usize,
    tv: &str,
) -> Result<()> {
    let fixed_canvas = matches!(link, ReceiverLink::AirPlay(..));
    let mut rate = Rate::new(ceiling);
    let mut audio: Option<audio::Output> = None;
    let mut encoder: Option<Encoder> = None;
    let mut backends = ["vah264enc", "nvh264enc", "x264enc"].into_iter();
    let mut backend = backends.next().unwrap();
    let mut key = true;
    let mut sent = false;
    let mut congested = false;
    let mut frames = 0;
    let mut paused = 0;
    let start = Instant::now();
    let mut sampled = start;
    let mut last = start;
    let mut deadline = start;
    let mut pending = false;
    while !stopped() {
        let sample = sampled.elapsed() >= Duration::from_secs(1);
        let feedback = link.feedback(sample).await?;
        key |= feedback.key;
        congested |= feedback.congested;
        if sample {
            if let Some(output) = &audio {
                if let Err(e) = output.check() {
                    eprintln!("{e}");
                    audio = None;
                    println!("{}", json!({"audioSink": ""}));
                }
            }
            rate.sample(congested || paused > 5, frames >= 3);
            sampled = Instant::now();
            (congested, frames, paused) = (false, 0, 0);
        }
        if feedback.pause {
            paused += 1;
            thread::sleep(Duration::from_millis(16));
            continue;
        }
        let mut quality = LEVELS[rate.level];
        if fixed_canvas {
            quality.width = LEVELS[ceiling].width;
            quality.height = LEVELS[ceiling].height;
        }
        let interval = Duration::from_secs(1) / quality.fps;
        if !pending {
            // Account for capture and encoding time rather than sleeping a
            // full frame after every vsync. Never accumulate a frame queue.
            thread::sleep(deadline.saturating_duration_since(Instant::now()));
            screen.request();
            pending = true;
        }
        if screen.wait(Duration::from_millis(120)).context("display")? {
            pending = false;
        } else if !sent || (!key && last.elapsed() < Duration::from_secs(1)) {
            continue;
        }
        if stopped() {
            break;
        }
        last = Instant::now();
        deadline = (deadline + interval).max(last + interval / 2);
        let changed = encoder.as_ref().is_none_or(|e| e.quality != quality);
        if changed {
            if fixed_canvas {
                if let Some(active) = &mut encoder {
                    active.retune(quality);
                }
            } else {
                encoder = None;
            }
        }
        let (data, idr) = loop {
            let attempt = (|| {
                if encoder.is_none() {
                    encoder = Some(Encoder::open(screen.format(), quality, backend)?);
                }
                encoder.as_ref().unwrap().encode(
                    gst::Buffer::from_slice(screen.pixels()),
                    last - start,
                    key,
                )
            })();
            match attempt {
                Ok(frame) => break frame,
                Err(error) => {
                    eprintln!("{backend}: {error}");
                    encoder = None;
                    backend = backends.next().context("encoder")?;
                }
            }
        };
        if key && !idr {
            encoder = None;
            continue;
        }
        key = !link.send(data, idr, last, quality.fps).await?;
        // Fall back a step if the local encoder cannot keep up either.
        congested |= key || (!changed && last.elapsed() > interval * 3);
        if !key {
            if !sent && !stopped() {
                if let Some(target) = link.audio_target() {
                    match audio::Output::open(target, tv) {
                        Ok(output) => audio = Some(output),
                        Err(e) => eprintln!("TV audio unavailable: {e}"),
                    }
                }
            }
            if changed || !sent {
                println!(
                    "{}",
                    json!({"state":"sharing", "height":quality.height, "audioSink":audio.as_ref().map(|o| &o.name), "hardware":encoder.as_ref().unwrap().backend != "x264enc"})
                );
            }
            sent = true;
            frames += 1;
        }
    }
    Ok(())
}

fn main() {
    if let Err(error) = run() {
        eprintln!("{error:#}");
        let reason = match error.to_string().as_str() {
            "display" => "Screen unavailable. Check your monitor and Hyprland capture permissions.",
            "encoder" => "No working H.264 encoder. Check the GStreamer capture packages.",
            "connection" => "Couldn’t connect. Check the TV, pairing code and network.",
            _ => "Connection ended. Check that the TV is still on the same network.",
        };
        println!("{}", json!({"error":reason}));
        std::process::exit(1);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use chromiacast::*;

    #[test]
    fn discovery_uses_the_advertised_port() {
        for (protocol, port) in [("airplay", 58300), ("cast", 8009)] {
            let record = json!({
                "name": "Living room",
                "addresses": ["192.0.2.4"],
                (protocol): {
                    "instance": "Living room", "host": "tv.local",
                    "address": "192.0.2.4", "port": port,
                    "mirroring": true, "video": true
                }
            });
            let mut device = tvpipe::Device::from_json(&record.to_string()).unwrap();
            let addr = SocketAddrV4::new([192, 0, 2, 4].into(), port);
            assert_eq!(video_endpoint(&device), Some((protocol, addr)));
            if let Some(air) = device.airplay.as_mut() {
                air.mirroring = false;
            }
            if let Some(cast) = device.cast.as_mut() {
                cast.group = true;
            }
            assert!(video_endpoint(&device).is_none());
        }
    }

    #[test]
    fn rejects_invalid_endpoints() {
        for addr in [
            "127.0.0.1:8009",
            "0.0.0.0:7000",
            "224.0.0.251:5353",
            "192.168.1.1:0",
        ] {
            assert!(!usable(addr.parse().unwrap()));
        }
        assert!(usable("192.168.1.4:8009".parse().unwrap()));
    }

    // Run only under an isolated headless compositor. No physical output
    // or external network destination is used, even if invoked by mistake.
    #[test]
    #[ignore = "requires two virtual Sway outputs and local UDP"]
    fn headless_capture_to_loopback() -> Result<()> {
        gst::init()?;
        ensure!(Screen::open("MISSING").is_err());
        let mut screen = Screen::open("HEADLESS-1")?;
        screen.request();
        ensure!(screen.wait(Duration::from_secs(2))?);
        let mode = LEVELS[1];
        let encoder = Encoder::open(screen.format(), mode, "x264enc")?;
        let (bytes, idr) = encoder.encode(
            gst::Buffer::from_slice(screen.pixels()),
            Duration::ZERO,
            false,
        )?;
        assert!(idr);
        let rt = tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()?;
        rt.block_on(async {
            let socket = tokio::net::UdpSocket::bind("127.0.0.1:0").await?;
            let addr = socket.local_addr()?;
            let offer = Offer::builder()
                .video(VideoStreamConfig {
                    codec: VideoCodec::H264,
                    max_bit_rate: mode.kbps * 1000,
                    max_frame_rate: Framerate::new(30, 1)?,
                    resolutions: vec![Resolution::new(mode.width, mode.height)?],
                    target_delay: Duration::from_millis(220),
                })
                .build()?;
            let answer: Answer = serde_json::from_value(json!({
                "udpPort": addr.port(), "sendIndexes": [0], "ssrcs": [123456]
            }))?;
            let udp = UdpTransport::bind("127.0.0.1:0".parse()?).await?;
            let (sender, _events) =
                SenderSession::start_address(&offer, &answer, addr, udp).await?;
            let video = sender.video().unwrap();
            video
                .send(EncodedFrame::new(
                    FrameDependency::KeyFrame,
                    bytes.into(),
                    Duration::ZERO,
                    Instant::now(),
                ))
                .await?;
            tokio::time::timeout(Duration::from_secs(2), async {
                let mut packet = [0; 1600];
                while socket.recv(&mut packet).await.unwrap() < 500 {}
            })
            .await?;
            sender.shutdown().await?;
            Ok::<_, anyhow::Error>(())
        })
    }
}
