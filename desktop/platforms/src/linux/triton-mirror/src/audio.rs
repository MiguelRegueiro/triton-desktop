//! A playback device owned by the mirroring process. This PipeWire input
//! stream advertises itself as a sink, with capture autoconnection disabled.
//! Only audio routed to this output can reach the receiver.
use anyhow::{ensure, Result};
use chromiacast::{EncodedFrame, EnqueueError, FrameDependency, StreamHandle};
use gst::prelude::*;
use std::{
    sync::{mpsc, Arc, Mutex, Weak},
    time::{Duration, Instant},
};

pub type SharedStream = Arc<Mutex<tvpipe::Stream>>;
pub const AIRPLAY_RATE: u32 = 44_100;

pub enum Target {
    AirPlay(Weak<Mutex<tvpipe::Stream>>, Instant),
    Cast(StreamHandle, Instant),
}

pub struct Output {
    stop: mpsc::Sender<()>,
    bus: gst::Bus,
    worker: std::thread::JoinHandle<()>,
    pub name: String,
}

impl Drop for Output {
    fn drop(&mut self) {
        let _ = self.stop.send(());
    }
}

impl Output {
    pub fn open(target: Target, description: &str) -> Result<Self> {
        let name = format!("triton-mirror-{}", std::process::id());
        let encode = match target {
            Target::AirPlay(..) => format!("audioresample ! audio/x-raw,rate={AIRPLAY_RATE}"),
            Target::Cast(..) => "opusenc bitrate=128000 frame-size=20".to_owned(),
        };
        let pipeline = gst::parse::launch(&format!(
            "pipewiresrc name=tv autoconnect=false provide-clock=false ! \
             audio/x-raw,format=S16LE,channels=2,rate=48000,layout=interleaved ! \
             queue max-size-buffers=4 leaky=downstream ! {encode} ! \
             appsink name=audio sync=false async=false enable-last-sample=false"
        ))?
        .downcast::<gst::Pipeline>()
        .unwrap();
        let properties = gst::Structure::builder("props")
            .field("media.class", "Audio/Sink")
            .field("node.virtual", "true")
            .field("node.name", &name)
            .field("node.description", description)
            .field("node.latency", "480/48000")
            .field("priority.session", "1")
            .build();
        pipeline
            .by_name("tv")
            .unwrap()
            .set_property("stream-properties", properties);
        let sink = pipeline
            .by_name("audio")
            .unwrap()
            .downcast::<gst_app::AppSink>()
            .unwrap();
        // This runs on the queue's streaming thread, independently of screen
        // damage. A static desktop must not interrupt music or speech.
        let runtime = tokio::runtime::Handle::current();
        let mut pcm = Vec::new();
        let mut next = None;
        sink.set_callbacks(
            gst_app::AppSinkCallbacks::builder()
                .new_sample(move |sink| {
                    let sample = sink.pull_sample().map_err(|_| gst::FlowError::Eos)?;
                    let buffer = sample.buffer().ok_or(gst::FlowError::Error)?;
                    let data = buffer.map_readable().map_err(|_| gst::FlowError::Error)?;
                    if crate::stopped() {
                        return Err(gst::FlowError::Flushing);
                    }
                    match &target {
                        Target::AirPlay(stream, origin) => {
                            pcm.clear();
                            pcm.extend(
                                data.chunks_exact(2)
                                    .map(|p| i16::from_le_bytes([p[0], p[1]])),
                            );
                            let duration = Duration::from_secs_f64(
                                (pcm.len() / 2) as f64 / AIRPLAY_RATE as f64,
                            );
                            let pts = origin.elapsed().saturating_sub(duration);
                            stream
                                .upgrade()
                                .ok_or(gst::FlowError::Flushing)?
                                .lock()
                                .unwrap()
                                .write_audio(&pcm, pts)
                                .map_err(|_| gst::FlowError::Error)?;
                        }
                        Target::Cast(audio, origin) => {
                            let duration = Duration::from_millis(20);
                            let now = Instant::now() - duration;
                            // Count Opus samples across ordinary scheduling jitter,
                            // then skip the gap when playback resumes after silence.
                            let at = next
                                .filter(|t: &Instant| {
                                    now.saturating_duration_since(*t) < duration * 2
                                })
                                .unwrap_or(now.max(*origin));
                            next = Some(at + duration);
                            let frame = EncodedFrame::new(
                                FrameDependency::KeyFrame,
                                data.to_vec().into(),
                                at - *origin,
                                at,
                            )
                            .with_duration(duration);
                            match runtime.block_on(audio.send(frame)) {
                                Ok(_) | Err(EnqueueError::ReachedIdSpanLimit) => {}
                                Err(_) => return Err(gst::FlowError::Error),
                            }
                        }
                    }
                    Ok(gst::FlowSuccess::Ok)
                })
                .build(),
        );
        // With autoconnect disabled, PipeWire can wait for the first
        // playback client during negotiation. Never block video or Stop.
        let bus = pipeline.bus().unwrap();
        let (stop, closed) = mpsc::channel();
        let worker = std::thread::Builder::new()
            .name("tv-output".into())
            .spawn(move || {
                if pipeline.set_state(gst::State::Playing).is_ok() {
                    let _ = closed.recv();
                }
                let _ = pipeline.set_state(gst::State::Null);
            })?;
        Ok(Self {
            stop,
            bus,
            worker,
            name,
        })
    }

    pub fn check(&self) -> Result<()> {
        ensure!(
            !self.worker.is_finished()
                && self
                    .bus
                    .pop_filtered(&[gst::MessageType::Error, gst::MessageType::Eos])
                    .is_none(),
            "TV audio output disconnected"
        );
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use chromiacast::{Answer, AudioCodec, AudioStreamConfig, Offer, SenderSession, UdpTransport};

    // Run in a private PipeWire instance. Only the test sink is addressed.
    #[test]
    #[ignore = "requires an isolated PipeWire session with WirePlumber and local UDP"]
    fn cast_loopback() -> Result<()> {
        gst::init()?;
        let rt = tokio::runtime::Builder::new_multi_thread()
            .worker_threads(1)
            .enable_all()
            .build()?;
        rt.block_on(async {
            let socket = tokio::net::UdpSocket::bind("127.0.0.1:0").await?;
            let addr = socket.local_addr()?;
            let offer = Offer::builder()
                .audio(AudioStreamConfig::default())
                .build()?;
            let answer: Answer = serde_json::from_value(serde_json::json!({
                "udpPort": addr.port(), "sendIndexes": [0], "ssrcs": [123456]
            }))?;
            let udp = UdpTransport::bind("127.0.0.1:0".parse()?).await?;
            let (sender, _events) =
                SenderSession::start_address(&offer, &answer, addr, udp).await?;
            let target = Target::Cast(sender.audio().unwrap(), Instant::now());
            let output = Output::open(target, "Test TV")?;
            tokio::time::sleep(Duration::from_millis(300)).await;
            output.check()?;
            let tone = gst::parse::launch(&format!(
                "audiotestsrc num-buffers=60 is-live=true ! audioconvert ! pulsesink device={}",
                output.name
            ))?;
            tone.set_state(gst::State::Playing)?;
            let result = tokio::time::timeout(Duration::from_secs(3), async {
                let mut packet = [0; 1600];
                let mut times = Vec::new();
                while times.len() < 4 {
                    let len = socket.recv(&mut packet).await?;
                    if len > 32 && packet[1] & 127 == AudioCodec::Opus.rtp_payload_type() {
                        times.push(u32::from_be_bytes(packet[4..8].try_into().unwrap()));
                    }
                }
                ensure!(times.windows(2).all(|t| t[1].wrapping_sub(t[0]) == 960));
                Ok::<_, anyhow::Error>(())
            })
            .await;
            tone.set_state(gst::State::Null)?;
            output.check()?;
            drop(output);
            sender.shutdown().await?;
            result??;
            Ok(())
        })
    }
}
