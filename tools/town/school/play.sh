#!/bin/sh
# The school from the truck to the truck, with the night of the game. 15 s, no pictures.
here=$(cd "$(dirname "$0")/../../.." && pwd); cd "$here/game" || exit 1
exec godot --headless --fixed-fps 60 --path . -s ../tools/town/school/play.gd -- "ride>school" --script="$here/tools/town/school/${1:-play}.txt" 2>&1
