//! One named Wayland output. Keep one damage request outstanding and reuse
//! shared memory only after both the compositor and encoder have finished.
use anyhow::{bail, ensure, Context, Result};
use memmap2::Mmap;
use rustix::{
    event::{poll, PollFd, PollFlags, Timespec},
    fs::{memfd_create, MemfdFlags},
};
use std::{fs::File, os::fd::AsFd, sync::Arc, time::Duration};
use wayland_client::{
    delegate_noop,
    globals::{registry_queue_init, GlobalListContents},
    protocol::{wl_buffer, wl_output, wl_registry, wl_shm, wl_shm_pool},
    Connection, Dispatch, EventQueue, QueueHandle, WEnum,
};
use wayland_protocols_wlr::screencopy::v1::client::{
    zwlr_screencopy_frame_v1::{self as frame, ZwlrScreencopyFrameV1 as Frame},
    zwlr_screencopy_manager_v1::ZwlrScreencopyManagerV1 as Manager,
};

#[derive(Clone, Copy, PartialEq)]
pub struct Format {
    pub width: u32,
    pub height: u32,
    pub pixel: &'static str,
}

struct Slot {
    buffer: wl_buffer::WlBuffer,
    data: Arc<Mmap>,
}

pub struct Pixels(Arc<Mmap>);
impl AsRef<[u8]> for Pixels {
    fn as_ref(&self) -> &[u8] {
        &self.0
    }
}

#[derive(Default)]
struct State {
    outputs: Vec<(wl_output::WlOutput, String)>,
    shm: Option<wl_shm::WlShm>,
    format: Option<Format>,
    slots: Vec<Slot>,
    pending: Option<usize>,
    last: Option<usize>,
    ready: bool,
    failed: bool,
}

impl Dispatch<wl_registry::WlRegistry, GlobalListContents> for State {
    fn event(
        _: &mut Self,
        _: &wl_registry::WlRegistry,
        _: wl_registry::Event,
        _: &GlobalListContents,
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
    }
}

impl Dispatch<wl_output::WlOutput, ()> for State {
    fn event(
        state: &mut Self,
        output: &wl_output::WlOutput,
        event: wl_output::Event,
        _: &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        if let wl_output::Event::Name { name } = event {
            state.outputs.push((output.clone(), name));
        }
    }
}

delegate_noop!(State: ignore Manager);
delegate_noop!(State: ignore wl_shm::WlShm);
delegate_noop!(State: ignore wl_shm_pool::WlShmPool);
delegate_noop!(State: ignore wl_buffer::WlBuffer);

impl State {
    fn prepare(
        &mut self,
        q: &QueueHandle<Self>,
        format: wl_shm::Format,
        width: u32,
        height: u32,
        stride: u32,
    ) -> Result<()> {
        use wl_shm::Format::*;
        let pixel = match format {
            Xrgb8888 | Argb8888 => "BGRx",
            Xbgr8888 | Abgr8888 => "RGBx",
            Xrgb2101010 | Argb2101010 => "BGR10A2_LE",
            Xbgr2101010 | Abgr2101010 => "RGB10A2_LE",
            _ => bail!("Unsupported display format"),
        };
        let next = Format {
            width,
            height,
            pixel,
        };
        ensure!(
            width > 0 && height > 0 && width <= 16384 && height <= 16384 && stride == width * 4
        );
        ensure!(
            self.format.is_none_or(|old| old == next),
            "Display format changed"
        );
        self.format = Some(next);
        let free = self
            .slots
            .iter()
            .enumerate()
            .position(|(i, s)| Some(i) != self.last && Arc::strong_count(&s.data) == 1);
        let index = if let Some(i) = free {
            i
        } else {
            ensure!(self.slots.len() < 4, "Encoder retained too many frames");
            let size = stride * height;
            let file = File::from(memfd_create(c"triton-mirror", MemfdFlags::CLOEXEC)?);
            file.set_len(size as u64)?;
            // Only our compositor can write this private memfd. Its Ready event
            // precedes every read, and a live Pixels prevents reuse for writes.
            let data = Arc::new(unsafe { Mmap::map(&file)? });
            let pool = self
                .shm
                .as_ref()
                .unwrap()
                .create_pool(file.as_fd(), size as i32, q, ());
            let buffer =
                pool.create_buffer(0, width as i32, height as i32, stride as i32, format, q, ());
            pool.destroy();
            self.slots.push(Slot { buffer, data });
            self.slots.len() - 1
        };
        self.pending = Some(index);
        Ok(())
    }
}

impl Dispatch<Frame, ()> for State {
    fn event(
        s: &mut Self,
        frame: &Frame,
        event: frame::Event,
        _: &(),
        _: &Connection,
        q: &QueueHandle<Self>,
    ) {
        match event {
            frame::Event::Buffer {
                format: WEnum::Value(fmt),
                width,
                height,
                stride,
            } => {
                if let Err(e) = s.prepare(q, fmt, width, height, stride) {
                    eprintln!("Screen buffer: {e}");
                    s.failed = true;
                }
            }
            frame::Event::BufferDone => {
                if let Some(i) = s.pending {
                    if s.last.is_none() {
                        frame.copy(&s.slots[i].buffer);
                    } else {
                        frame.copy_with_damage(&s.slots[i].buffer);
                    }
                } else {
                    s.failed = true;
                }
            }
            frame::Event::Flags {
                flags: WEnum::Value(f),
            } if f.contains(frame::Flags::YInvert) => s.failed = true,
            frame::Event::Ready { .. } => {
                frame.destroy();
                s.last = s.pending.take();
                s.ready = true;
            }
            frame::Event::Failed => s.failed = true,
            _ => {}
        }
    }
}

pub struct Screen {
    state: State,
    queue: EventQueue<State>,
    manager: Manager,
    output: wl_output::WlOutput,
}

impl Screen {
    pub fn open(name: &str) -> Result<Self> {
        let connection = Connection::connect_to_env()?;
        let (globals, mut queue) = registry_queue_init(&connection)?;
        let q = queue.handle();
        let manager = globals.bind(&q, 3..=3, ())?;
        let mut state = State {
            shm: Some(globals.bind(&q, 1..=1, ())?),
            ..Default::default()
        };
        for global in globals.contents().clone_list() {
            if global.interface == "wl_output" && global.version >= 4 {
                globals
                    .registry()
                    .bind::<wl_output::WlOutput, _, _>(global.name, 4, &q, ());
            }
        }
        queue.roundtrip(&mut state)?;
        let output = state
            .outputs
            .iter()
            .find(|(_, n)| n == name)
            .context("Monitor disconnected")?
            .0
            .clone();
        Ok(Self {
            state,
            queue,
            manager,
            output,
        })
    }

    pub fn format(&self) -> Format {
        self.state.format.unwrap()
    }

    pub fn request(&mut self) {
        self.manager
            .capture_output(1, &self.output, &self.queue.handle(), ());
    }

    pub fn pixels(&self) -> Pixels {
        Pixels(self.state.slots[self.state.last.unwrap()].data.clone())
    }

    pub fn wait(&mut self, timeout: Duration) -> Result<bool> {
        let start = std::time::Instant::now();
        loop {
            self.queue.dispatch_pending(&mut self.state)?;
            ensure!(!self.state.failed, "Screen capture interrupted");
            if std::mem::take(&mut self.state.ready) {
                return Ok(true);
            }
            self.queue.flush()?;
            let Some(read) = self.queue.prepare_read() else {
                continue;
            };
            let fd = read.connection_fd();
            let mut fds = [PollFd::new(&fd, PollFlags::IN)];
            let Some(left) = timeout.checked_sub(start.elapsed()) else {
                return Ok(false);
            };
            if poll(&mut fds, Some(&Timespec::try_from(left)?))? == 0 {
                return Ok(false);
            }
            read.read()?;
        }
    }
}
