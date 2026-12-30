use crate::{
    audio::{SharedStream, Target, AIRPLAY_RATE},
    stopped,
    video::{Quality, LEVELS},
};
use anyhow::{bail, ensure, Context, Result};
use chromiacast::*;

use serde_json::json;
use std::{
    net::SocketAddr,
    sync::{mpsc::Receiver, Arc, Mutex},
    time::{Duration, Instant},
};
use tokio::{
    sync::{broadcast, mpsc},
    time::timeout,
};

const CAST_DELAY: Duration = Duration::from_millis(220);

pub enum ReceiverLink {
    Cast(Box<Cast>),
    AirPlay(Box<AirPlay>),
}

pub struct AirPlay {
    stream: SharedStream,
    origin: Option<Instant>,
    drops: u64,
}

impl AirPlay {
    fn send(&mut self, data: &[u8], idr: bool, captured: Instant) -> Result<bool> {
        // tvpipe anchors PTS zero when the video channel starts. Including
        // SETUP in subsequent timestamps puts every frame that far ahead.
        let pts = self.origin.map_or(Duration::ZERO, |t| captured - t);
        let info = tvpipe::H264::new(pts, idr, true);
        if self.stream.lock().unwrap().write_h264(data, info)? != tvpipe::Written::Queued {
            return Ok(false);
        }
        if self.origin.is_none() {
            // stream() waits for the control connection. The first
            // keyframe then supplies the configuration for video SETUP.
            loop {
                ensure!(!stopped(), "Mirroring cancelled");
                match self.stream.lock().unwrap().state() {
                    tvpipe::SessionState::Streaming => break,
                    tvpipe::SessionState::Ended => bail!("AirPlay ended"),
                    _ => {}
                }
                std::thread::sleep(Duration::from_millis(5));
            }
            self.origin = Some(Instant::now());
        }
        Ok(true)
    }
}

pub struct Cast {
    connection: CastConnection,
    app: CastApp,
    control: broadcast::Receiver<ControlEvent>,
    session: SenderSession,
    events: mpsc::Receiver<SenderEvent>,
    video: StreamHandle,
    previous: StreamStatistics,
    start: Instant,
    last_key: Option<Instant>,
}

#[derive(Default)]
pub struct Feedback {
    pub key: bool,
    pub pause: bool,
    pub congested: bool,
}

impl ReceiverLink {
    pub async fn connect(
        protocol: &str,
        address: SocketAddr,
        pin: Receiver<String>,
    ) -> Result<(Self, usize)> {
        let ceiling = LEVELS.len() - 1;
        if protocol == "airplay" {
            let mode = LEVELS[ceiling];
            let options = tvpipe::Options::new()
                .to(format!("airplay:{address}"))
                .storage(tvpipe::Storage::app("triton-mirror"))
                .h264(mode.width, mode.height, mode.fps)
                .reconnect(Duration::ZERO)
                .on_pin(move |request| {
                    println!(
                        "{}",
                        json!({"state": "pairing", "password": request.password})
                    );
                    let answer = pin.recv_timeout(Duration::from_secs(90)).ok()?;
                    println!("{}", json!({"state": "connecting"}));
                    Some(answer)
                });
            // An explicit latency overrides BOTH playout buffers. Keep
            // tvpipe's wireless profile for sound (170 ms audio, 100 ms
            // video on Samsung) so Wi-Fi jitter has room for retransmits.
            let video_only = || {
                tvpipe::stream(
                    options
                        .clone()
                        .no_audio()
                        .latency(Duration::from_millis(65)),
                )
            };
            let stream = if gst::ElementFactory::find("pipewiresrc").is_some() {
                match tvpipe::stream(options.clone().audio(AIRPLAY_RATE, 2)) {
                    // Retry only when the TV offers no compatible audio codec.
                    Err(e) if !stopped() && e.to_string().contains("use --no-audio") => {
                        video_only()?
                    }
                    result => result?,
                }
            } else {
                video_only()?
            };
            let air = AirPlay {
                stream: Arc::new(Mutex::new(stream)),
                origin: None,
                drops: 0,
            };
            return Ok((Self::AirPlay(Box::new(air)), ceiling));
        }

        ensure!(protocol == "cast");
        let connection = CastConnection::connect_address(address).await?;
        ensure!(
            connection.get_app_availability(APP_MIRRORING).await? == AppAvailability::Available,
            "Mirroring unavailable"
        );
        let app = connection.launch(APP_MIRRORING).await?;
        let control = connection.subscribe();
        let negotiated = async {
            let mut offer = Offer::builder();
            if gst::ElementFactory::find("pipewiresrc").is_some()
                && gst::ElementFactory::find("opusenc").is_some()
            {
                offer = offer.audio(AudioStreamConfig {
                    target_delay: CAST_DELAY,
                    ..Default::default()
                });
            }
            let offer = offer
                .video(VideoStreamConfig {
                    codec: VideoCodec::H264,
                    max_bit_rate: LEVELS[ceiling].kbps * 1000,
                    max_frame_rate: Framerate::new(30, 1)?,
                    resolutions: LEVELS
                        .iter()
                        .rev()
                        .map(|q| Resolution::new(q.width, q.height))
                        .collect::<Result<_, _>>()?,
                    target_delay: CAST_DELAY,
                })
                .build()?;
            let answer = connection.exchange_offer(&offer, &app).await?;
            let limit = answer.constraints.as_ref().and_then(|c| c.video.as_ref());
            let display = answer.display.as_ref().and_then(|d| d.dimensions);
            let ceiling = LEVELS
                .iter()
                .rposition(|q| fits(*q, limit, display))
                .context("No compatible video mode")?;
            let udp = UdpTransport::bind("0.0.0.0:0".parse()?).await?;
            let (session, events) =
                SenderSession::start_address(&offer, &answer, address, udp).await?;
            let video = session.video().context("TV refused video")?;
            Ok::<_, anyhow::Error>((session, events, video, ceiling))
        }
        .await;
        let (session, events, video, ceiling) = match negotiated {
            Ok(result) => result,
            Err(error) => {
                let _ = timeout(Duration::from_secs(1), connection.stop(&app)).await;
                return Err(error);
            }
        };
        Ok((
            Self::Cast(Box::new(Cast {
                connection,
                app,
                control,
                session,
                events,
                video,
                previous: StreamStatistics::default(),
                start: Instant::now(),
                last_key: None,
            })),
            ceiling,
        ))
    }

    pub fn audio_target(&self) -> Option<Target> {
        match self {
            Self::AirPlay(air) => {
                let started = air.stream.lock().unwrap().started()?;
                (!started.audio.is_empty())
                    .then_some(Target::AirPlay(Arc::downgrade(&air.stream), air.origin?))
            }
            Self::Cast(c) => Some(Target::Cast(c.session.audio()?, c.start)),
        }
    }

    pub async fn feedback(&mut self, sample: bool) -> Result<Feedback> {
        let mut f = Feedback::default();
        match self {
            Self::AirPlay(air) => {
                let mut stream = air.stream.lock().unwrap();
                ensure!(
                    stream.state() != tvpipe::SessionState::Ended,
                    "TV disconnected"
                );
                f.key = stream.take_keyframe_request();
                for event in stream.poll_events() {
                    match event {
                        tvpipe::Event::Stats(stats) => {
                            // Counters are cumulative. A stalled TCP writer
                            // drops frames and requests a new key frame.
                            let drops = stats
                                .receivers
                                .iter()
                                .map(|r| r.dropped_full + r.dropped)
                                .sum();
                            f.congested |= drops > air.drops;
                            air.drops = drops;
                        }
                        tvpipe::Event::End(_) | tvpipe::Event::Error(_) => bail!("AirPlay ended"),
                        _ => {}
                    }
                }
            }
            Self::Cast(c) => {
                while let Ok(event) = c.control.try_recv() {
                    match event {
                        ControlEvent::ApplicationStopped(app) if app == c.app => {
                            bail!("TV stopped mirroring")
                        }
                        ControlEvent::Closed(_) => bail!("TV disconnected"),
                        _ => {}
                    }
                }
                while let Ok(event) = c.events.try_recv() {
                    match event {
                        SenderEvent::NeedsKeyFrame { .. } | SenderEvent::PictureLoss { .. } => {
                            f.key = true
                        }
                        SenderEvent::FatalError(_) | SenderEvent::ReceiverTimedOut => {
                            bail!("TV disconnected")
                        }
                        _ => {}
                    }
                }
                let s = c
                    .session
                    .statistics()
                    .await?
                    .video
                    .context("No receiver feedback")?;
                let startup = s.frames_acked == 0;
                f.pause = s.in_flight_frames > 0
                    && s.in_flight_media_duration >= s.max_acceptable_in_flight_duration;
                if startup
                    && c.last_key
                        .is_none_or(|t| t.elapsed() >= Duration::from_millis(450))
                {
                    f.key = true;
                    f.pause = false;
                }
                if sample {
                    let sent = s.packets_sent.saturating_sub(c.previous.packets_sent);
                    let retries = s
                        .packets_retransmitted
                        .saturating_sub(c.previous.packets_retransmitted);
                    f.congested = !startup
                        && (retries > 2 && retries * 100 > sent * 3
                            || s.fraction_lost.unwrap_or(0) >= 8
                            || s.current_rtt
                                .is_some_and(|rtt| rtt > Duration::from_millis(145)));
                    c.previous = s;
                }
            }
        }
        Ok(f)
    }

    pub async fn send(&mut self, data: Vec<u8>, idr: bool, at: Instant, fps: u32) -> Result<bool> {
        if stopped() {
            return Ok(false);
        }
        match self {
            Self::AirPlay(air) => air.send(&data, idr, at),
            Self::Cast(c) => {
                let kind = if idr {
                    c.last_key = Some(at);
                    FrameDependency::KeyFrame
                } else {
                    FrameDependency::Delta
                };
                let frame = EncodedFrame::new(kind, data.into(), at - c.start, at)
                    .with_duration(Duration::from_secs(1) / fps);
                match c.video.send(frame).await {
                    Ok(_) => Ok(true),
                    Err(EnqueueError::ReachedIdSpanLimit) => Ok(false),
                    Err(error) => Err(error.into()),
                }
            }
        }
    }

    pub async fn close(self) {
        match self {
            Self::AirPlay(air) => {
                if let Some(stream) = Arc::into_inner(air.stream) {
                    let _ = stream.into_inner().unwrap().stop();
                }
            }
            Self::Cast(c) => {
                let _ = c.session.shutdown().await;
                let _ = c.connection.stop(&c.app).await;
                let _ = c.connection.close().await;
            }
        }
    }
}

fn fits(q: Quality, limit: Option<&VideoConstraints>, display: Option<Dimensions>) -> bool {
    let fits_size = |d: Dimensions| {
        q.width <= d.width
            && q.height <= d.height
            && d.frame_rate
                .is_none_or(|fps| q.fps as f64 <= fps.as_f64() + 0.1)
    };
    display.is_none_or(fits_size)
        && limit.is_none_or(|v| {
            v.max_dimensions.is_none_or(fits_size)
                && v.max_bit_rate.is_none_or(|bps| q.kbps * 1000 <= bps)
                && v.max_pixels_per_second
                    .is_none_or(|p| (q.width * q.height * q.fps) as f64 <= p)
        })
}
