# Installation and maintenance

Use the [README quick start](../README.md#install) for a fresh interactive installation. The installer deploys Hyprland and Quickshell configuration with GNU Stow, linking files from the checkout into your home directory. Run it as your regular user. When packages need administrator access, the installer uses `sudo` or `doas`.

## Platform support

| Platform | Setup |
| --- | --- |
| Arch Linux and CachyOS | Run `./install.sh` interactively for guided setup. |
| Debian 13 (Trixie) | Enable the official `trixie-backports` repository and refresh the package index with `sudo apt update` before running guided setup. |
| Other Linux distributions | Supply the Hyprland runtime and use `./install.sh --config-only`. Fedora's package profile is disabled because its stable repositories lack a matching package set. Void's Hyprland packages require a community repository. |
| FreeBSD 14.4, 14.5, and 15.1 | An experimental package profile is available. See the [FreeBSD backend notes](../desktop/platforms/docs/freebsd.md) for hardware and service requirements. |

The [package catalogs](../installer/packages/profiles) list the runtime packages and their groups. On FreeBSD, install and configure the [privileged helper](../installer/platforms/freebsd/README.md) for Wi-Fi, Bluetooth, power profiles, shutdown, and the removable-drive fallback.

## Installer options

Run these commands from the checkout.

| Command | Use |
| --- | --- |
| `./install.sh` | Start guided setup on a fresh interactive install. On an existing installation, reapply the saved groups. |
| `./install.sh setup` | Open the package-group selector again and apply the new selection. |
| `./install.sh --config-only` | Deploy configuration and assets for a runtime you manage yourself. Non-interactive installs also skip runtime package installation. The installer can bootstrap GNU Stow if it is missing. |
| `./install.sh packages` | Install Git and GNU Stow for Arch, Fedora, Debian/Ubuntu, Void, or FreeBSD. |
| `./install.sh packages --profile hyprland` | Install the runtime packages without deploying configuration. |

Guided setup installs [MimeClip](configuration.md#clipboard-history) from a pinned upstream commit if its client and daemon are missing. On Linux, the **capture** group also builds the [screen mirroring helper](configuration.md#mirroring-setup). The package-profile command alone installs native packages. The [package selection guide](../installer/features/README.md) covers `--groups`, `--interactive`, and which configuration packages follow the selection.

The installer checks configuration conflicts before deploying links. Back up and move conflicting files when prompted. When you deselect a package group, the installer removes matching optional configuration links owned by the checkout. Machine-specific settings belong in [local overrides](configuration.md#local-overrides).

## System services

On a systemd-based Linux distribution, run the commands for the services you use.

```sh
sudo systemctl enable --now NetworkManager
sudo systemctl enable --now bluetooth
sudo systemctl enable --now power-profiles-daemon
```

On Fedora, you can keep `tuned-ppd` if it already supplies the PowerProfiles interface. On other platforms, use the native service manager. Log in to Hyprland after setup. Portal setup, fonts, and other runtime details are in the [configuration guide](configuration.md).

## Update

Run `git pull` followed by `./install.sh update` from the checkout. This reapplies the saved group selection and links files added or moved since the previous deployment. Run `./install.sh setup` when you want to change groups or install the current profile dependencies. The Fish `up` abbreviation expands to the system and application update commands for your machine so you can review or edit them before running them.

## Uninstall

Log out of Hyprland and open the checkout in a TTY or another session. The current uninstaller leaves the Triton **Settings** launcher link in place. Remove the link first, while GNU Stow is still installed.

```sh
stow --delete --no-folding --dir="$PWD/desktop" --target="$HOME" applications
```

Then run `./install.sh uninstall` before deleting the checkout. Add `--packages` to review newly installed native packages and confirm removal separately for each package manager. Triton records explicitly requested packages under `~/.local/state/triton-desktop/packages/`. Packages you already had and automatic dependencies stay outside that list.

On FreeBSD, the uninstaller removes the generated hardware bridge only while it matches the recorded checksum. Remove any separately installed tools or enabled services through their respective installation methods.
