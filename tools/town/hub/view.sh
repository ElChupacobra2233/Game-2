#!/usr/bin/env bash
# Photographs of the station's new things. See view.gd.
set -eu
cd "$(dirname "$0")/../../.."
mkdir -p build/hub
: "${DISPLAY:=:9}"
export DISPLAY
if [[ "${1:-}" == start ]]; then
  rm -f build/hub/orders.txt build/hub/done.txt
  XDG_DATA_HOME="$PWD/build/hub/data" MESA_SHADER_CACHE_MAX_SIZE=4G GALLIVM_PERF=brilinear,rho_approx \
    nohup "${GODOT:-godot}" --path game --audio-driver Dummy --resolution "${2:-1280x720}" -s ../tools/town/hub/view.gd >build/hub/view.log 2>&1 &
  exit 0
fi
rm -f build/hub/done.txt
printf '%s\n' "$@" >build/hub/orders.part
mv build/hub/orders.part build/hub/orders.txt
until [[ -e build/hub/done.txt ]]; do sleep .3; pgrep -f town/hub/view.gd >/dev/null || { tail -20 build/hub/view.log; exit 1; }; done
