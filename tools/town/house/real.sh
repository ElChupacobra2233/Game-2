#!/bin/sh
# Alice's house in the real night, in both orders, with nothing to see. Four walks, one after the other.
cd "$(dirname "$0")/../../.."
out=$PWD/build/town/house/real; mkdir -p "$out"; bad=0
for order in first second; do for walk in walk wrong; do
	# As far as the truck, and then home with her.
	sed '/^expect place ride/q' tools/town/house/$walk.txt > "$out/$walk.txt"
	printf 'night_goal\nboard alice\nhome\n' >> "$out/$walk.txt"
	log=$out/$order-$walk.log
	ORDER=$order timeout 280 godot --headless --path game --audio-driver Dummy --fixed-fps 60 -s ../tools/town/house/real.gd -- "ride>house:road" --script="$out/$walk.txt" > "$log" 2>&1
	grep -a '^REAL\|^FAIL\|ERROR\|^WALK  [oN]' "$log" | cut -c1-260 | sed "s/^/$order $walk  /"
	grep -aq '^WALK  ok' "$log" || bad=1
done; done
exit $bad
