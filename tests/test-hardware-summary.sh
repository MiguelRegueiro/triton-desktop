#!/bin/sh
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/triton-hardware-test.XXXXXX")
trap 'rm -rf "$tmp_dir"' EXIT
mkdir -p "$tmp_dir/bin" "$tmp_dir/home/.local/bin"
ln -s "$repo_dir/desktop/scripts/.local/bin/triton-hardware-summary" "$tmp_dir/home/.local/bin/triton-hardware-summary"

cat >"$tmp_dir/bin/fastfetch" <<'MOCK'
#!/bin/sh
if [ "$#" -ne 8 ] || [ "$1 $2" != '--config none' ]; then exit 2; fi
if [ "${FASTFETCH_FAIL:-no}" = yes ]; then exit 3; fi
cat <<'JSON'
[
  {"type":"CPU","result":{"cpu":"Test CPU","frequency":{"max":4600}}},
  {"type":"GPU","result":[{"name":"GPU One","vendor":"Example","type":"Integrated","frequency":1150}]}
]
JSON
MOCK
cat >"$tmp_dir/bin/lspci" <<'MOCK'
#!/bin/sh
printf '%s\n' '00:01.0 "VGA compatible controller" "Example" "GPU One"' \
    '00:02.0 "3D controller" "Example" "GPU Two"'
MOCK
cat >"$tmp_dir/bin/pciconf" <<'MOCK'
#!/bin/sh
cat <<'PCI'
vgapci0@pci0:0:1:0: class=0x030000
    vendor = 'Example'
    device = 'GPU One'
    class = display
vgapci1@pci0:0:2:0: class=0x030200
    vendor = 'Example'
    device = 'GPU Two'
    class = display
PCI
MOCK
chmod +x "$tmp_dir/bin/"*
export HOME="$tmp_dir/home" PATH="$tmp_dir/bin:$PATH"
"$HOME/.local/bin/triton-hardware-summary" >"$tmp_dir/summary"
grep -Fq 'Test CPU (up to 4.6 GHz)' "$tmp_dir/summary"
grep -Fxq "$(printf 'gpu\tExample GPU One (Integrated)')" "$tmp_dir/summary"

for platform in linux freebsd; do
    backend=$repo_dir/desktop/platforms/$platform/.local/bin/triton-$platform-system-details
    "$backend" about >"$tmp_dir/about"
    grep -Fq 'Test CPU (up to 4.6 GHz)' "$tmp_dir/about"
    grep -Fq 'Example GPU Two' "$tmp_dir/about"
    FASTFETCH_FAIL=yes "$backend" about >"$tmp_dir/about"
    grep -Fq 'Example GPU One' "$tmp_dir/about"
    grep -Fq 'Example GPU Two' "$tmp_dir/about"
    if grep -q '^processor' "$tmp_dir/about"; then exit 1; fi
done
echo "Fastfetch hardware and native GPU fallback checks passed."
