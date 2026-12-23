#!/bin/sh
# Pictures of a place outdoors. See look.gd here.
#	tools/town/air/look.sh sample_road --dir=/tmp/out "d=8,1.5:a=n" "d=20,1:a=down+torch"
# LOOK_GAME is another copy of game/, to try something that nobody else should meet.
here=$(cd "$(dirname "$0")/../../.." && pwd)
profile=$here/build/town/look_profile
mkdir -p "$profile/data" "$profile/config"
export DISPLAY=${DISPLAY:-:44} LP_NUM_THREADS=${LP_NUM_THREADS:-2}
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME=${XDG_CACHE_HOME:-$HOME/.cache/high-water-hotline/look/cache}
timeout "${LOOK_LIMIT:-900}" godot --path "${LOOK_GAME:-$here/game}" --audio-driver Dummy --disable-render-loop --fixed-fps 60 \
	--resolution "${LOOK_SIZE:-1600x900}" -s ../tools/town/air/look.gd -- "$@" 2>&1 | grep --line-buffered -v -e '^Godot Engine' -e '^OpenGL API' -e '^$'
