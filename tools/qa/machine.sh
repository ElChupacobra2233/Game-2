#!/usr/bin/env bash
# Prepare a bare Ubuntu machine for the test suite, the exports and the launch
# tests: the engine with its export templates, a virtual display, Wine, fonts
# and the first import.
#   tools/qa/machine.sh [--no-wine] [--no-import]
# The packager imports an archive of its own and does not need the import here.
set -eu
cd "$(dirname "$0")/../.."
version=4.7.2
store=${HWH_ENGINE:-$HOME/.cache/high-water-hotline}
templates=${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$version.stable
base=https://github.com/godotengine/godot/releases/download/$version-stable
mkdir -p "$store" "$templates" build/qa

fetch() {
  local file=$1
  if [[ ! -s "$store/$file" ]]; then
    curl -sSfL --retry 4 -o "$store/$file.part" "$base/$file"
    mv "$store/$file.part" "$store/$file"
  fi
  (cd "$store" && grep " $file\$" SHA512-SUMS.txt | sha512sum -c --quiet)
}

packages() {
  local list=(xvfb xdotool unzip fonts-liberation fonts-urw-base35 fonts-dejavu-core
    fonts-dejavu-extra fonts-freefont-ttf libgl1 libgl1-mesa-dri libxcursor1
    libxinerama1 libxrandr2 libxi6)
  if [[ " $* " != *" --no-wine "* ]]; then list+=(wine); fi
  apt-get update -q >build/qa/machine-apt.log 2>&1 || true
  DEBIAN_FRONTEND=noninteractive apt-get install -y -q "${list[@]}" >>build/qa/machine-apt.log 2>&1
  python3 -c "import numpy, PIL, Xlib" 2>/dev/null ||
    pip install -q --break-system-packages numpy pillow python-xlib >>build/qa/machine-apt.log 2>&1
  # Without this folder the Wine of Ubuntu 24.04 aborts at once ("free():
  # invalid pointer") when WINEPREFIX is set. A login would have made it.
  local seat=/run/user/$(id -u)
  [[ -d "$seat" ]] || mkdir -p -m 700 "$seat"
}

curl -sSfL --retry 4 -o "$store/SHA512-SUMS.txt" "$base/SHA512-SUMS.txt"
packages "$@" & system=$!
(fetch Godot_v$version-stable_export_templates.tpz
  python3 - "$store/Godot_v$version-stable_export_templates.tpz" "$templates" <<'PY'
import sys, zipfile, pathlib
with zipfile.ZipFile(sys.argv[1]) as pack:
    for name in pack.namelist():
        if not name.endswith("/"):
            pathlib.Path(sys.argv[2], pathlib.Path(name).name).write_bytes(pack.read(name))
PY
) & parts=$!
fetch Godot_v$version-stable_linux.x86_64.zip
python3 -c "import sys,zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])" \
  "$store/Godot_v$version-stable_linux.x86_64.zip" "$store"
chmod +x "$store/Godot_v$version-stable_linux.x86_64"
ln -sf "$store/Godot_v$version-stable_linux.x86_64" /usr/local/bin/godot
echo "engine $(godot --version)"
if [[ " $* " != *" --no-import "* ]]; then
  start=$SECONDS
  timeout 1800 godot --headless --path game --import >build/qa/machine-import.log 2>&1
  echo "imported in $((SECONDS-start))s"
fi
wait "$parts" && echo "export templates ready"
wait "$system" && echo "system packages ready"
