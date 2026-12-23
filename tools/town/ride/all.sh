#!/bin/bash
# Everything there is to check about the truck, side by side: nine drives through
# the town and the rules without a picture. SCREENS are the displays it may use,
# one drive on each at a time.
#	SCREENS="60 61 62 63" WALK_SIZE=800x450 tools/town/ride/all.sh
here=$(cd "$(dirname "$0")/../../.." && pwd); cd "$here" || exit 1
export here LP_NUM_THREADS=1 SCREENS=${SCREENS:-60 61 62 63}
mkdir -p build/town/ride
# A slip in a script would fail a hundred thousand times. Find it first.
slip=$(cd game && godot --headless --check-only -s res://town/ride/place.gd 2>&1 | grep -A1 'SCRIPT ERROR')
[ -n "$slip" ] && { echo "$slip"; exit 1; }
one() {	# name, way, flags
	screens=($SCREENS); log=build/town/ride/$1.log
	if [ "$1" = rules ]; then
		(cd game && godot --headless -s ../tools/town/ride/drive_test.gd) > "$log" 2>&1
		echo "rules: $(grep 'failed' "$log" | tail -1)"
	else
		DISPLAY=:${screens[$SLOT]} tools/town/ride/ride.sh "$2" --flags="$3" --script="$here/tools/town/ride/$1.txt" > "$log" 2>&1
		echo "$1: $(grep -E '^WALK  (ok|NOT OK)' "$log" || echo died)"
	fi
	grep -E '^FAIL|ERROR|eaked' "$log" | sort | uniq -c | head -8
}
export -f one
set -- $SCREENS
late=sol_in,lyle_in,school_done,motel_done,cells_done,kit_done
printf '%s\n' "walk yard>ride school_called" "round yard>ride exchange_key" "south exchange>ride exchange_key" \
	"home motel>ride motel_called,motel_done,house_called" "closed yard>ride $late" "shut exchange>ride $late" \
	"first yard>ride school_called" \
	"drown yard>ride $late,exchange_key,exchange_called" "lyle kit>ride sol_in,kit_called,kit_done,school_done,motel_done,cells_done" "rules" |
	xargs -P $# --process-slot-var=SLOT -I{} bash -c 'one $1' _ {}
