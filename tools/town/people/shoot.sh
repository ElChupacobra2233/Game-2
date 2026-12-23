#!/bin/sh
# Pictures of people in a place. See shoot.gd here.
here=$(cd "$(dirname "$0")/../../.." && pwd)
profile=$here/build/town/people_profile
mkdir -p "$profile/data" "$profile/config"
export DISPLAY=${DISPLAY:-:44} LP_NUM_THREADS=${LP_NUM_THREADS:-2}
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME=${XDG_CACHE_HOME:-$HOME/.cache/high-water-hotline/look/cache}
timeout "${LOOK_LIMIT:-900}" nice -n 10 godot --path "$here/game" --audio-driver Dummy --disable-render-loop --fixed-fps 60 \
	--resolution "${LOOK_SIZE:-1600x900}" -s ../tools/town/people/shoot.gd -- "$@" 2>&1 | grep -v -e '^Godot Engine' -e '^OpenGL API' -e '^$'
