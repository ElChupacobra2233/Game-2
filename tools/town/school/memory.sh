#!/bin/sh
# What lies in the video memory while a place stands (without a name: the school). 25 s, needs a display.
here=$(cd "$(dirname "$0")/../../.." && pwd); cd "$here/game" || exit 1
export DISPLAY=${DISPLAY:-:44} LP_NUM_THREADS=2
exec timeout 110 godot --path . --audio-driver Dummy --disable-render-loop --fixed-fps 60 --resolution 1600x900 -s ../tools/town/school/memory.gd -- "ride>${1:-school}" "wait .2" memory 2>&1
