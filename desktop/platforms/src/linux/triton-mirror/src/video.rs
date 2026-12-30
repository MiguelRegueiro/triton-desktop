use crate::capture::Format;
use anyhow::{anyhow, bail, ensure, Context, Result};
use gst::prelude::*;
use std::time::Duration;

#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Quality {
    pub width: u32,
    pub height: u32,
    pub kbps: u32,
    pub fps: u32,
}

// A receiver gets a fresh SPS/PPS and IDR at each change. Recover slowly to
// avoid repeatedly switching sizes at the edge of a Wi-Fi cell.
pub const LEVELS: [Quality; 4] = [
    Quality {
        width: 854,
        height: 480,
        kbps: 950,
        fps: 18,
    },
    Quality {
        width: 1280,
        height: 720,
        kbps: 2200,
        fps: 24,
    },
    Quality {
        width: 1600,
        height: 900,
        kbps: 4000,
        fps: 30,
    },
    Quality {
        width: 1920,
        height: 1080,
        kbps: 6500,
        fps: 30,
    },
];

pub struct Rate {
    pub level: usize,
    pub ceiling: usize,
    clean: u8,
}

impl Rate {
    pub fn new(ceiling: usize) -> Self {
        Self {
            level: ceiling,
            ceiling,
            clean: 0,
        }
    }

    pub fn sample(&mut self, congested: bool, active: bool) {
        if congested {
            self.clean = 0;
            self.level = self.level.saturating_sub(1);
        } else if active {
            self.clean += 1;
            if self.clean == 6 {
                self.level = self.ceiling.min(self.level + 1);
                self.clean = 0;
            }
        }
    }
}

pub struct Encoder {
    pipeline: gst::Pipeline,
    input: gst_app::AppSrc,
    output: gst_app::AppSink,
    pub quality: Quality,
    pub backend: &'static str,
}

impl Drop for Encoder {
    fn drop(&mut self) {
        let _ = self.pipeline.set_state(gst::State::Null);
    }
}

impl Encoder {
    pub fn open(format: Format, quality: Quality, backend: &'static str) -> Result<Self> {
        let Quality {
            width,
            height,
            kbps,
            fps,
        } = quality;
        let size = format!("width={width},height={height},pixel-aspect-ratio=1/1");
        let encode = match backend {
            "vah264enc" => format!("vapostproc add-borders=true ! video/x-raw(memory:VAMemory),format=NV12,{size} ! vah264enc rate-control=cbr b-frames=0 key-int-max=60"),
            "nvh264enc" => format!("videoconvertscale ! video/x-raw,format=NV12,{size} ! nvh264enc zerolatency=true bframes=0 gop-size=60"),
            "x264enc" => format!("videoconvertscale ! video/x-raw,format=I420,{size} ! x264enc tune=zerolatency speed-preset=ultrafast threads=3 key-int-max=60 bframes=0"),
            _ => bail!("Unknown video encoder"),
        };
        let pipeline = gst::parse::launch(&format!(
            "appsrc name=screen format=time is-live=true ! {encode} name=encoder bitrate={kbps} ! h264parse config-interval=-1 ! video/x-h264,stream-format=byte-stream,alignment=au ! appsink name=encoded sync=false async=false enable-last-sample=false"
        ))?.downcast::<gst::Pipeline>().unwrap();
        let input = pipeline
            .by_name("screen")
            .unwrap()
            .downcast::<gst_app::AppSrc>()
            .unwrap();
        let output = pipeline
            .by_name("encoded")
            .unwrap()
            .downcast::<gst_app::AppSink>()
            .unwrap();
        input.set_caps(Some(
            &gst::Caps::builder("video/x-raw")
                .field("format", format.pixel)
                .field("width", format.width as i32)
                .field("height", format.height as i32)
                .field("pixel-aspect-ratio", gst::Fraction::new(1, 1))
                .field("framerate", gst::Fraction::new(fps as i32, 1))
                .build(),
        ));
        let encoder = Self {
            pipeline,
            input,
            output,
            quality,
            backend,
        };
        encoder.pipeline.set_state(gst::State::Playing)?;
        Ok(encoder)
    }

    // AirPlay's encoded input requires a stable decoder configuration.
    // Keep the frame size and nominal rate, change bitrate and capture cadence.
    pub fn retune(&mut self, quality: Quality) {
        self.pipeline
            .by_name("encoder")
            .unwrap()
            .set_property("bitrate", quality.kbps);
        self.quality = quality;
    }

    pub fn encode(
        &self,
        mut pixels: gst::Buffer,
        pts: Duration,
        key: bool,
    ) -> Result<(Vec<u8>, bool)> {
        if key {
            self.output.send_event(
                gst_video::UpstreamForceKeyUnitEvent::builder()
                    .all_headers(true)
                    .build(),
            );
        }
        let buffer = pixels.make_mut();
        buffer.set_pts(gst::ClockTime::try_from(pts)?);
        buffer.set_duration(gst::ClockTime::SECOND / u64::from(self.quality.fps));
        self.input.push_buffer(pixels)?;
        let sample = self
            .output
            .try_pull_sample(gst::ClockTime::from_mseconds(600))
            .ok_or_else(|| {
                let msg = self
                    .pipeline
                    .bus()
                    .unwrap()
                    .pop_filtered(&[gst::MessageType::Error]);
                anyhow!("No encoded frame: {msg:?}")
            })?;
        let encoded = sample.buffer().context("Empty H.264 frame")?;
        let bytes = encoded.map_readable()?;
        ensure!(!bytes.is_empty());
        Ok((
            bytes.to_vec(),
            !encoded.flags().contains(gst::BufferFlags::DELTA_UNIT),
        ))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bounded_hysteresis() {
        let mut rate = Rate::new(2);
        for _ in 0..10 {
            rate.sample(true, true);
        }
        assert_eq!(rate.level, 0);
        for _ in 0..10 {
            rate.sample(false, false);
        }
        for _ in 0..5 {
            rate.sample(false, true);
        }
        assert_eq!(rate.level, 0);
        rate.sample(false, true);
        assert_eq!(rate.level, 1);
        for _ in 0..30 {
            rate.sample(false, true);
        }
        assert_eq!(rate.level, 2);
    }

    #[test]
    fn encode_synthetic_frames() -> Result<()> {
        gst::init()?;
        let format = Format {
            width: 1024,
            height: 768,
            pixel: "BGRx",
        };
        let backend = if std::env::var_os("TRITON_TEST_VA").is_some() {
            "vah264enc"
        } else {
            "x264enc"
        };
        for level in LEVELS {
            let mut encoder = Encoder::open(format, level, backend)?;
            for i in 0..6 {
                if i == 3 {
                    encoder.retune(Quality {
                        kbps: level.kbps / 2,
                        ..level
                    });
                }
                let pixels = gst::Buffer::from_slice(vec![i as u8; 1024 * 768 * 4]);
                let (frame, idr) = encoder.encode(pixels, Duration::from_millis(i * 42), i == 4)?;
                if i == 0 || i == 4 {
                    assert!(idr);
                    assert!(frame
                        .windows(4)
                        .any(|s| s[..3] == [0, 0, 1] && s[3] & 31 == 7));
                }
            }
        }
        Ok(())
    }
}
