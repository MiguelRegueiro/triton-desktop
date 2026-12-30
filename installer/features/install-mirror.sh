#!/bin/sh
set -eu

repo=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
source_dir=$repo/desktop/platforms/src/linux/triton-mirror
build_dir=${XDG_CACHE_HOME:-$HOME/.cache}/triton-desktop/mirror
destination=$HOME/.local/libexec/triton-desktop
binary=$destination/triton-mirror
manifest=${XDG_STATE_HOME:-$HOME/.local/state}/triton-desktop/generated/triton-mirror.sha256
checksum() {
    sha256sum "$1" | awk '{ print $1 }'
}

if [ -L "$manifest" ] || [ -L "$binary" ] || { [ -e "$binary" ] &&
    { [ ! -f "$manifest" ] || [ "$(checksum "$binary")" != "$(cat "$manifest")" ]; }; }; then
    echo "Preserving existing mirroring helper or ownership record. Check $binary and $manifest." >&2
    exit 1
fi

cargo build --manifest-path "$source_dir/Cargo.toml" --locked --release --target-dir "$build_dir"
mkdir -p "$destination" "$(dirname "$manifest")"
temporary=$(mktemp "$destination/.mirror.XXXXXX")
trap 'rm -f "$temporary"' EXIT
install -m 755 "$build_dir/release/triton-mirror" "$temporary"
mv -f "$temporary" "$binary"
checksum "$binary" >"$manifest"
