# Configuration and integrations

Triton Desktop uses Hyprland for window management, Quickshell for the desktop UI, hyprpaper for wallpaper, and Kitty for the terminal. The [installation guide](installation.md) covers packages and system services.

## Local overrides

Store machine-specific settings under `$XDG_CONFIG_HOME` (normally `~/.config`), outside Stow and version control.

| File | Purpose |
| --- | --- |
| `hypr-local/monitors.lua` | Replaces the shared monitor layout. Workspace assignments are set in [the workspace configuration](../compositors/hyprland/hypr/.config/hypr/conf/workspaces.lua). The startup display for the cursor is set by `cursor.default_monitor` in [the appearance configuration](../compositors/hyprland/hypr/.config/hypr/conf/appearance.lua). |
| `hypr-local/displays.json` | Created after the first change in Settings → Displays. Stores the display mode, primary output, arrangement, and rotation. Existing monitor overrides apply until this file exists. |
| `hypr-local/xwayland.lua` | Optional XWayland settings loaded at startup and on config reload. |
| `quickshell-local/brightness.json` | Set `step` to 1–100 for linear percentage-point changes and `minimum` to 0–99 for the lower bound (default 2). The preset brightness levels apply without a valid step. Edits reload automatically. |
| `quickshell-local/audio-devices.json` | Stores device visibility, custom names, icons and the last volume selected for each mirrored TV. Restore hidden devices from the same page. |
| `fish-local/config.fish` | Runs after the shared Fish configuration. Define an empty `function fish_greeting; end` to skip Fastfetch on terminal startup. |

The display board snaps monitors to a touching edge and rejects overlapping or disconnected layouts. If a saved layout prevents the pointer from moving between displays, run `~/.config/hypr/scripts/displayctl reset-layout`.

### Fractional scaling for games and XWayland apps

If Steam or a game looks pixelated on a fractionally scaled display, close the affected app and try this in the current Hyprland session.

```sh
hyprctl eval 'hl.config({ xwayland = { force_zero_scaling = true } })'
```

Reopen the game and check that its resolution matches the monitor's native resolution. Native Wayland apps still follow each display's scale. Some XWayland apps may look smaller and need their own UI zoom. [Hyprland XWayland documentation](https://wiki.hypr.land/configuring/extra/xwayland/)

To keep the setting across sessions, put this line in `hypr-local/xwayland.lua` under your config directory and reload Hyprland.

```lua
hl.config({ xwayland = { force_zero_scaling = true } })
```

## Appearance

The installer links bundled fonts and the Bibata cursor theme into `$XDG_DATA_HOME` (normally `~/.local/share`). Apply the links again with `./installer/install-assets.sh`. Existing files and directories are preserved. Quickshell uses Adwaita Sans, Cantarell, and the bundled Symbols Nerd Font Mono. On Arch, install `adwaita-fonts` and `cantarell-fonts`.

The launcher caches PNG icons. Install `rsvg-convert` (`librsvg` on Arch/CachyOS or `librsvg2-tools` on Fedora) or ImageMagick for SVG conversion. The wallpaper picker uses Python 3 and ImageMagick to generate JPEG previews in `$XDG_CACHE_HOME/quickshell/wallpaper-thumbnails-v1`. It creates previews in the background and applies the original image as the wallpaper.

## Portals and the Elio file chooser

Install `xdg-desktop-portal-hyprland` and `xdg-desktop-portal-gtk`. The installer links the Hyprland portal preferences, and startup handles plain and UWSM-managed Hyprland sessions. GNOME retains its own portal selection. If an old `~/.config/xdg-desktop-portal/portals.conf` symlink points into this repository, remove that link and rerun `./install.sh`.

The [Elio file chooser](https://github.com/elio-fm/elio) requires `xdg-desktop-portal-termfilechooser`, `kitty`, and an Elio build that supports `--chooser-file`. GTK is the fallback when termfilechooser is unavailable. If termfilechooser starts but fails, explicitly select GTK by setting `org.freedesktop.impl.portal.FileChooser=gtk` in the Hyprland portal preferences and running `~/.config/hypr/scripts/start-portals.sh`.

## Connectivity and authentication

On Linux, Quick Settings uses NetworkManager via `nmcli` and prompts for secured Wi-Fi credentials in the panel. Bluetooth uses `bluetoothctl` to connect and disconnect paired devices. Install `bluez` and `bluez-utils` on Arch. Blueman supplies the tray applet and the external pairing UI.

On Linux, Triton starts `triton-polkit-agent` with the Hyprland session. It uses GTK 4 and PyGObject with the Polkit and PolkitAgent introspection bindings. If startup fails, the session starts `hyprpolkitagent.service` instead. Existing installations need to restow the Linux package and start a new session.

The dialog shows the command line supplied by Polkit when available. Other requests show the action ID. Scroll or press Page Up and Page Down to review long requests. Enter submits the response and Escape cancels.

Some older X11 applications under XWayland, such as GParted, may also need the `xhost` helper (`xorg-xhost` on Arch).

## Clipboard history

[MimeClip](https://github.com/MiguelRegueiro/mimeclip) provides clipboard history on **Super+V**. For configuration-only installs, supply both `mimeclip` and `mimeclipd`. The default configuration stores up to 500 entries and 256 MiB of payload data. Run `mimeclip config` to change the limits.

Hyprland starts a session-owned supervisor when no daemon is running. It looks for the binaries on the system or under `~/.cargo/bin` and retries daemon exits with bounded backoff. An existing systemd user service keeps ownership and may persist across graphical sessions. Keep MimeClip scoped to compatible sessions because GNOME lacks the required wlroots clipboard protocol.

## Input method

Fcitx 5 provides Spanish and Anthy Japanese input. Install `fcitx5` and `fcitx5-anthy`, plus the GTK and Qt integration packages for broader app support. Press **Super+Space** to switch input sources. Right Ctrl is configured as an additional AltGr key.

Hyprland starts Fcitx, selects Spanish, and stops Fcitx at logout. GNOME retains its IBus sources. The Hyprland session sets `QT_IM_MODULE=fcitx`, `XMODIFIERS=@im=fcitx`, `SDL_IM_MODULE=fcitx`, and `GLFW_IM_MODULE=fcitx`. Leave `GTK_IM_MODULE` unset for native Wayland input. For a legacy GTK/XWayland app that needs Fcitx, launch it with `env GTK_IM_MODULE=fcitx app-command`. The Anki Flatpak override clears `QT_IM_MODULE` to use native Wayland text input. Fully reopen Anki after applying the override.

When upgrading, back up conflicting files before linking the GTK and Fcitx settings. Clean up old global Fcitx environment exports, separate autostart services, and `gtk-im-module=fcitx` in GTK files you manage yourself. Log out and back in. Simultaneous graphical sessions for the same user share input-method D-Bus services and are unsupported.

## Optional apps

Some shortcuts use Elio, Runin, Anitrack, Enzo, NormCap, or Zen Browser. Skip the apps you do not use or edit the [Hyprland bindings](../compositors/hyprland/hypr/.config/hypr/conf/binds.lua). NormCap prefers a native install and falls back to the `com.github.dynobo.normcap` Flatpak. Fish sets `ANI_CLI_PLAYER=enzo-mpv` when the wrapper is installed, so both terminal launches and the **Super+W** shortcut can play media through Enzo. Fish initializes Homebrew when `/home/linuxbrew/.linuxbrew/bin/brew` exists.

Install Zen with `flatpak install flathub app.zen_browser.zen`. The Flatpak configuration gives Zen read-only access to `~/Pictures`. This lets Zen paste screenshots by file URI while MimeClip still offers the filesystem path to text-only apps. Fully reopen Zen after applying or changing the override.

If you have access to Triton Connect's private repository, run `~/.local/bin/triton-connect-bootstrap` to build and install the client. It clones the repository to `~/triton-connect` or fast-forwards the existing checkout. Set `TRITON_CONNECT_DIR` to use another checkout. Hyprland starts the tray client at login and stops it and the host service on logout.

## Screen mirroring

Press **Super+Ctrl+S** and click the cast icon immediately left of Settings. Triton searches the local network for Google Cast and AirPlay displays. Choose a TV you recognize. If it asks for a pairing code, enter the code shown on that TV. With multiple monitors, the first row lets you change the source before connecting. It defaults to the main display configured in Triton.

The TV sees the whole selected display, including the cursor and notifications. Quick Settings closes when the stream starts. Click **Stop** on any visible Triton bar to end the share, or reopen Screen Mirroring for the TV, source and current resolution. Closing the picker during setup cancels the connection. Disconnecting the monitor, locking through Triton, or exiting the shell ends the session. The indicator covers shares started here. Calls and recordings in other apps have their own controls.

With a compatible TV, playback switches to the TV and keeps the current mute setting. The first connection uses the computer’s volume. After you adjust the TV output, Triton remembers that volume locally by the TV’s advertised name, including 0%. Open Quick Settings and click the arrow beside the volume slider to choose speakers, headphones or the TV while you share. The TV appears under its own name with **Screen Mirroring** underneath. When sharing ends, Triton returns to the previous output if you were still using the TV. Apps with their own output selection may need to follow the system default. Only playback routed to the TV is sent. The microphone stays separate.

- **Google TV** needs Google Cast enabled. **Samsung TVs** need AirPlay screen mirroring or Google Cast. A TV offering only Miracast or Smart View will not appear.
- Connect both devices to the same trusted IPv4 network. If the TV is missing, wake it, check multicast DNS and client isolation on the network, then click Refresh. Discovery runs only while looking for a display.
- Triton sends H.264 video at up to 1080p and 30 frames per second. It tries VA-API and NVENC before falling back to x264. Google Cast adapts resolution, bitrate and frame rate to receiver feedback. AirPlay keeps a fixed decoder size and adjusts bitrate and capture rate when video queues fill.
- AirPlay pairings stay under `$XDG_CONFIG_HOME/triton-mirror/tvpipe` (normally `~/.config/triton-mirror/tvpipe`). The screen selection and device list are temporary. Triton never reconnects automatically.

### Mirroring setup

On Linux, select **capture** during guided setup. For an existing installation, run `./install.sh setup` with that group and your other usual groups. The [installer](../installer/features/install-mirror.sh) builds the [Rust helper](../desktop/platforms/src/linux/triton-mirror) from its locked dependencies and installs it at `~/.local/libexec/triton-desktop/triton-mirror`. It runs on demand. No additional system service is required.

For a manually managed Hyprland runtime, use Rust 1.85 or newer, pkg-config, GStreamer core and base development files, and the base, good, bad and ugly plugins. Check for `h264parse`, `videoconvertscale` and `x264enc` with `gst-inspect-1.0`. TV audio uses PipeWire, WirePlumber and the GStreamer `pipewiresrc` plugin (`gst-plugin-pipewire` on Arch, `gstreamer1.0-pipewire` on Debian). Cast also uses `opusenc`. Hardware encoding also needs a working driver and the corresponding GStreamer plugin. Run `./installer/features/install-mirror.sh` and `./install.sh --config-only` from the checkout. The sender uses Hyprland’s Wayland screencopy interface directly. If your compositor requires capture permission, allow it only for the installed helper.

To check discovery alone, run `~/.local/libexec/triton-desktop/triton-mirror discover`. To stop a share from a terminal, run `qs ipc -p "$HOME/.config/quickshell/shell.qml" call mirror stop`.

## Screenshots

| Action | Shortcuts |
| --- | --- |
| Current display | `Print` or `F9` |
| Selected area | `Shift+Print` or `Shift+F9` |
| Active window | `Alt+Print` or `Alt+F9` |
