<h1 align="left"><img src="desktop/assets/branding/triton-desktop-logo.png" height="72" alt="" align="absmiddle" />&nbsp;Triton Desktop</h1>

A Linux desktop built around a Quickshell panel, with Hyprland for window management and Niri support planned.

## What you get

- Multi-monitor workspace indicators and management, CPU and RAM indicators, notification center, and calendar.
- Quick Settings for Wi-Fi and Bluetooth management, performance profiles, Do Not Disturb, brightness, volume, and audio output.
- [Screen mirroring](docs/configuration.md#screen-mirroring) to Google Cast and AirPlay TVs with a one-click Stop button on the bar.
- Power management with configurable idle screen-off, locking, and suspend.
- App drawer, clipboard history, wallpaper picker, customizable accent colors, and screenshots.
- External drive and SSH session management, plus optional remote control through Triton Connect.
- Multilingual input with Fcitx 5 and on-screen displays for input language, volume, and brightness.
- Local text-to-speech (TTS) and speech-to-text dictation (STT).

## Install

The guided installer has package profiles for Arch Linux, CachyOS, and Debian 13 with `trixie-backports` enabled. See the [installation guide](docs/installation.md) for other Linux distributions and experimental FreeBSD setup.

Install Git first, then run the following commands in a terminal as your regular user.

```sh
git clone https://github.com/MiguelRegueiro/triton-desktop.git ~/triton-desktop
cd ~/triton-desktop
./install.sh
```

Choose the package groups you want and complete any [service setup](docs/installation.md#system-services). Then log in to Hyprland and press **Super+Ctrl+S** to open Quick Settings. Keep the checkout in place because the installed configuration links point into it.

## Update

```sh
cd ~/triton-desktop
git pull
./install.sh update
```

This fetches the latest desktop changes and reapplies your saved configuration selection. Hyprland and Quickshell normally reload configuration changes automatically. Changes to session startup take effect the next time you log in.

## Uninstall

```sh
cd ~/triton-desktop
./install.sh uninstall
```

Uninstall preserves local settings and keeps system packages by default. See the [uninstall guide](docs/installation.md#uninstall) for optional package removal and Settings launcher cleanup.

## Documentation

- [Installation and package options](docs/installation.md)
- [Configuration and optional integrations](docs/configuration.md)
- [Lock screen and power settings](docs/lock-screen.md)
- [Dictation and text-to-speech](features/speech/README.md)
- [Project structure and formatting](desktop/README.md) · [Roadmap](MIGRATION.md)
