#!/bin/sh
# station.sh NAME [seconds]   The whole game without a picture, and the motel in it played by host.gd (its variables
# stand there). NAME is the folder for saves and log under build/town/station. 1.5 GB: one at a time.
cd "$(dirname "$0")/../../.." || exit 1
out=$PWD/build/town/station; data=$out/$1; log=$out/$1.log
rm -rf "$data"; mkdir -p "$data/data" "$data/config"
XDG_DATA_HOME=$data/data XDG_CONFIG_HOME=$data/config timeout "${2:-600}" godot --headless $([ "$FPS" = 0 ] || echo "--fixed-fps ${FPS:-30}") --path game \
	--audio-driver Dummy -s ../tools/town/motel_out/host.gd > "$log" 2>&1
code=$?
grep -E "FAIL|ERROR|MOTEL|TAPE|LOAD |GOAL|Ora is|end:|PART" "$log" | cut -c1-230
grep -q -e ERROR -e FAIL "$log" && [ $code = 0 ] && code=1
echo "exit $code"; exit $code
