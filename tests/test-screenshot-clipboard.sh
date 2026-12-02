#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
screenshot="$repo_dir/compositors/hyprland/hypr/.config/hypr/scripts/screenshot.sh"
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

export HOME="$tmp_dir/home"
export PATH="$tmp_dir/bin:$PATH"
mkdir -p "$HOME/.local/bin" "$tmp_dir/bin"

cat >"$tmp_dir/bin/hyprctl" <<'EOF'
#!/bin/sh
printf '%s\n' '[{"name":"test-output","focused":true}]'
EOF
cat >"$tmp_dir/bin/grim" <<'EOF'
#!/bin/sh
printf 'screenshot bytes' >"$3"
EOF
cat >"$tmp_dir/bin/notify-send" <<'EOF'
#!/bin/sh
:
EOF
cat >"$HOME/.local/bin/triton-mimeclip" <<'EOF'
#!/bin/sh
set -eu
[ "$1" = client ] && [ "$2" = screenshot ] && [ -s "$3" ] || exit 99
case "$COPY_TEST_CASE" in
    healthy) cp "$3" "$COPY_TEST_DIR/mimeclip" ;;
    unresponsive) exec sleep 30 ;;
    *) exit 1 ;;
esac
EOF
cat >"$tmp_dir/bin/wl-copy" <<'EOF'
#!/bin/sh
set -eu
[ "$1" = --type ] && [ "$2" = image/png ] || exit 99
cat >"$COPY_TEST_DIR/wl-copy"
[ "$COPY_TEST_CASE" != both-fail ]
EOF
chmod +x "$tmp_dir/bin/"* "$HOME/.local/bin/triton-mimeclip"

for COPY_TEST_CASE in healthy unavailable unresponsive both-fail; do
    COPY_TEST_DIR="$tmp_dir/$COPY_TEST_CASE"
    XDG_PICTURES_DIR="$COPY_TEST_DIR"
    XDG_CACHE_HOME="$COPY_TEST_DIR/cache"
    export COPY_TEST_CASE COPY_TEST_DIR XDG_PICTURES_DIR XDG_CACHE_HOME

    if path="$(timeout 8s bash "$screenshot" full)"; then
        [[ "$COPY_TEST_CASE" != both-fail && -s "$path" ]]
        if [[ "$COPY_TEST_CASE" == healthy ]]; then
            cmp "$path" "$COPY_TEST_DIR/mimeclip"
            [[ ! -e "$COPY_TEST_DIR/wl-copy" ]]
        else
            cmp "$path" "$COPY_TEST_DIR/wl-copy"
        fi
    else
        [[ "$COPY_TEST_CASE" == both-fail ]]
        files=("$XDG_PICTURES_DIR"/Screenshots/*.png)
        [[ ${#files[@]} -eq 1 && -s "${files[0]}" ]]
        grep -q 'Saved to .* but could not copy the image' "$XDG_CACHE_HOME/hypr-screenshot.log"
    fi
done

echo "Screenshot clipboard availability and fallback checks passed."
