# Lock screen and power settings

Press **Super+L** or use the power menu to lock the session. Suspend also uses the standalone Quickshell locker. Type to reveal the password field, then press Enter or select the arrow to authenticate with your Linux password. Escape clears the field and returns to the clock. The visibility toggle resets to hidden after submission or cancellation.

The lock screen shows battery, charging, and volume status. Volume, mute, and brightness changes briefly appear on the lock screen itself. Set `LOCK_WALLPAPER=file:///absolute/path/to/image` to override the lock wallpaper.

In **Settings → Power**, configure idle screen-off, automatic locking, automatic suspend, and the power button. The default locks after 20 minutes and leaves automatic screen-off and suspend disabled. **Keep awake** pauses automatic idle actions for the current session. Preferences and generated hypridle policy live under `~/.config/hypr-local/`, with preferences stored in `power.json`.

## Recovery

To lock from the command line, run `~/.local/bin/triton-lock`. If automatic locker recovery fails, sign in on a TTY and find the correct Hyprland instance with `hyprctl instances`. Substitute its ID for `INSTANCE` in the command below.

```sh
hyprctl -i INSTANCE dispatch 'hl.dsp.exec_cmd("~/.local/bin/triton-lock")'
```

Keep the compositor's session lock in place while restarting the locker.

## Implementation

[The standalone locker](../desktop/quickshell/.config/quickshell/lock.qml) uses Wayland's `ext-session-lock-v1` on every display and authenticates through `/etc/pam.d/login`, retaining the system's password and failed-attempt policy. The launcher runs separately from the bar with file watching, core dumps, and external input-method integration disabled. Passwords are kept out of files and logs. QML strings may retain in-memory copies.

[The locker supervisor](../desktop/session/quickshell-lock) retries up to three times after an unexpected exit. Hyprland's `allow_session_lock_restore` keeps the session locked during recovery. Hypridle uses `inhibit_sleep = 3` to wait for the compositor's lock notification, and the power menu waits for lock confirmation before suspending. The power menu uses `qs ipc call powermenu` and requires the Quickshell daemon started at login. The `powerctl` helper starts and reloads hypridle for the active Hyprland session and stops it when the compositor exits. The legacy Hyprlock theme remains inactive.

QML authentication tests cover password handling. Compositor crashes, suspend and resume, and graphics-driver failures require separate validation.
