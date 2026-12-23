#!/bin/sh
# run.sh SCRIPT [seconds] [lines]   One of these scripts in the whole game, headless, with data folders of its own.
#   SHOW=1   on the display, for pictures (SIZE=1920x1080 FPS=15)
#   FPS=30   without a picture: as many steps a second for the game, and as fast as it goes
#   DATA=x   data folder x instead of one named after the script, KEEP=1 does not empty it first
#   OUT=dir  where data and logs go
#   NICE=-10 ahead of everything else on this machine, only for a short while
# The whole game takes 1.5 GB headless and 3.5 GB with a picture. One at a time.
here=$(cd "$(dirname "$0")" && pwd)
cd "$here/../../.." || exit 1
out=${OUT:-${TMPDIR:-/tmp}/town-host}
name=$(basename "$1" .gd)
data=$out/data/${DATA:-$name}
[ -n "$KEEP" ] || rm -rf "$data"
mkdir -p "$data/data" "$data/config" || exit 1
export XDG_DATA_HOME=$data/data XDG_CONFIG_HOME=$data/config XDG_CACHE_HOME=${XDG_CACHE_HOME:-$out/cache} LP_NUM_THREADS=${LP_NUM_THREADS:-2}
log=$out/$name.log
mode="--headless${FPS:+ --fixed-fps $FPS}"
[ -n "$SHOW" ] && mode="--resolution ${SIZE:-1280x720} --disable-render-loop --fixed-fps ${FPS:-15}"
timeout "${2:-300}" godot $mode --path game --audio-driver Dummy -s "$here/$name.gd" > "$log" 2>&1 &
# nice counts for nothing between two shells, each is a group of its own.
[ -n "$NICE" ] && { sleep 1; echo "$NICE" > "/proc/$!/autogroup"; }
wait $!
code=$?
grep -v -e '^Godot Engine' -e '^$' "$log" | tail -"${3:-60}" | cut -c1-230
grep -q -e 'ERROR' -e '^FAIL' "$log" && [ $code = 0 ] && code=1
echo "exit $code, log $log"
exit $code
