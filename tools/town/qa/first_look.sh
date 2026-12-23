#!/bin/sh
# tools/town/qa/first_look.sh PLACE [cold]
# Does anything stop the picture at the first look into a place? Counts the graphics
# programs that are built after game/town/warm.gd has drawn it. Needs a display and
# Mesa, which writes them down. One place takes one to three minutes with a processor
# that draws. The last line is FIRST LOOK  ok or NOT OK, and the exit code follows it.
[ -n "$1" ] || { sed -n '2,6s/^# //p' "$0"; exit 2; }
cd "$(dirname "$0")/../../.." || exit 2
home=$(mktemp -d); trap 'rm -rf "$home"' EXIT
mkdir "$home/data" "$home/config" "$home/cache" "$home/built"
DISPLAY=${DISPLAY:-:44} MESA_SHADER_CACHE_DISABLE=1 MESA_SHADER_CAPTURE_PATH="$home/built" \
	XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" XDG_CACHE_HOME="$home/cache" \
	nice timeout "${LIMIT:-600}" "${GODOT:-godot}" --path game --audio-driver Dummy --resolution 320x180 \
	-s ../tools/town/qa/first_look.gd -- "$@" >"$home/log" 2>&1
code=$?
grep -E "programs for|FIRST LOOK|SCRIPT ERROR|ERROR:" "$home/log" | head -20
[ $code = 124 ] && echo "FIRST LOOK  NOT OK  $1: not finished after ${LIMIT:-600} seconds"
exit $code
