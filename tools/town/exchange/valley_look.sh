#!/bin/sh
# Pictures of the high windows, by seconds after the key:
#   tools/town/exchange/valley_look.sh "seat 0,6,12,20,30,40,48" "stand 48" "lot 0,48"
# Its own log and profile, so it can run beside walk.sh.
here=$(cd "$(dirname "$0")/../../.." && pwd)
dir=$here/build/town/exchange_valley
mkdir -p "$dir/profile/data" "$dir/profile/config"
export DISPLAY=${DISPLAY:-:44} LP_NUM_THREADS=${LP_NUM_THREADS:-2}
export XDG_DATA_HOME="$dir/profile/data" XDG_CONFIG_HOME="$dir/profile/config" XDG_CACHE_HOME=${XDG_CACHE_HOME:-$HOME/.cache/high-water-hotline/look/cache}
timeout "${LOOK_LIMIT:-600}" godot --path "$here/game" --audio-driver Dummy --disable-render-loop --fixed-fps 60 \
	--resolution "${LOOK_SIZE:-1600x900}" -s ../tools/town/exchange/valley_look.gd -- "$@" > "$dir/look.log" 2>&1
code=$?
grep -v -e '^Godot Engine' -e '^OpenGL API' -e '^$' "$dir/look.log" | head -60
exit $code
