#!/bin/sh
# Walk through one place of the town without the station. See README.md here.
#   tools/town/walk.sh blank "go 0,1" "use fuse" "shot fuse"
# It takes DISPLAY from outside, or :44 if there is none.
here=$(cd "$(dirname "$0")/../.." && pwd)
place=$1
case "$place" in ""|-*) name=walk ;; *) name=$(printf %s "$place" | sed 's/.*>//;s/:.*//') ;; esac
profile=$here/build/town/$name/profile
mkdir -p "$profile/data" "$profile/config" "$here/build/town/$name"
log="$here/build/town/$name/walk.log"
export DISPLAY=${DISPLAY:-:44} LP_NUM_THREADS=${LP_NUM_THREADS:-2} WALK_FROM=$PWD
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME=${XDG_CACHE_HOME:-$HOME/.cache/high-water-hotline/look/cache}
timeout "${WALK_LIMIT:-900}" godot --path "$here/game" --audio-driver Dummy --disable-render-loop --fixed-fps 60 \
	--resolution "${WALK_SIZE:-1600x900}" -s ../tools/town/walk.gd -- "$@" > "$log" 2>&1
code=$?
grep -v -e '^Godot Engine' -e '^OpenGL API' -e '^$' "$log"
if grep -q -e 'ERROR:' -e 'eaked at exit' "$log"; then
	echo "WALK  the log has an error line, see $log"
	[ $code -eq 0 ] && code=1
fi
exit $code
