#!/bin/sh
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
script="$repo_dir/desktop/quickshell/.config/quickshell/scripts/launcher-rasterize-icons.sh"
tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/triton-icon-test.XXXXXX")
trap 'rm -rf "$tmp_dir"' EXIT
export HOME="$tmp_dir" PATH="$tmp_dir/bin:$PATH"
mkdir -p "$HOME/bin" "$HOME/.config/gtk-3.0"
echo 'gtk-icon-theme-name=hicolor' > "$HOME/.config/gtk-3.0/settings.ini"

cat > "$HOME/bin/magick" <<'MOCK'
#!/bin/sh
for output do :; done
cp "$3" "${output#png:}"
echo render >> "$HOME/renders"
MOCK
chmod +x "$HOME/bin/magick"

icon="$HOME/app.png"
render() {
    sh "$script" "$HOME/cache" icon:app "$icon" "" | cut -f2
}

printf old > "$icon"
touch -t 202501010000 "$icon"
first=$(render)
cmp "$icon" "$first"
[ "$(render)" = "$first" ]
[ "$(wc -l < "$HOME/renders")" -eq 1 ]

printf new > "$icon"
touch -t 202501010000 "$icon"
second=$(render)
[ "$second" != "$first" ]
cmp "$icon" "$second"

: > "$second"
[ "$(render)" = "$second" ]
cmp "$icon" "$second"
