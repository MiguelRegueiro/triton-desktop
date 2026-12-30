#!/bin/sh
set -eu

repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp "$repo/desktop/quickshell/.config/quickshell/services/MirrorService.qml" "$tmp/"
cp "$repo/tests/mirror.qml" "$tmp/shell.qml"

cat >"$tmp/helper" <<'HELPER'
#!/bin/sh
set -eu
echo "$*" >>"$XDG_RUNTIME_DIR/calls"
case "$1" in
    discover)
        echo 'unrelated output'
        echo '{"name":"TV","protocol":"airplay","address":"192.168.1.1:7000"}'
        echo '{"name":"TV","protocol":"cast","address":"192.168.1.2:8009"}'
        exit 0 ;;
    airplay)
        echo '{"state":"pairing","password":false}'
        read -r line
        [ "$line" = 'pin 1234' ] || exit 1 ;;
esac
echo '{"state":"sharing","height":720,"audioSink":"triton-mirror-123"}'
read -r line
[ "$line" = stop ]
echo stopped >>"$XDG_RUNTIME_DIR/calls"
HELPER
chmod +x "$tmp/helper"
QT_QPA_PLATFORM=offscreen QT_QPA_PLATFORMTHEME=generic XDG_RUNTIME_DIR=$tmp \
    timeout 10s qs -p "$tmp/shell.qml"

cat >"$tmp/expected" <<'EOF_CALLS'
discover
airplay 192.168.1.1:7000 DP-1 TV
stopped
discover
cast 192.168.1.2:8009 eDP-1 TV
stopped
discover
airplay 192.168.1.1:7000 eDP-1 TV
EOF_CALLS
diff -u "$tmp/expected" "$tmp/calls"
