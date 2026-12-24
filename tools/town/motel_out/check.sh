#!/bin/sh
# Everything that can be checked of the motel without a screen: the three walk
# scripts, Ora never in the beam, and the mission against the real night.gd.
#   tools/town/motel_out/check.sh
cd "$(dirname "$0")/../../.." || exit 1
D=$PWD/tools/town/motel_out; L=$PWD/build/town/motel; mkdir -p "$L"
run() {
	name=$1 tool=$2; shift 2; mkdir -p "$L/$name"
	XDG_DATA_HOME=$L/$name XDG_CONFIG_HOME=$L/$name WALK_FROM=$PWD timeout 110 godot --headless --path game --audio-driver Dummy \
		--fixed-fps 60 --disable-render-loop -s "../$tool" -- "ride>motel" "$@" > "$L/$name.log" 2>&1
}
FULL=--flags=motel_called,bottle_full
run shut tools/town/walk.gd --script=$D/shut.txt &
run walk tools/town/walk.gd $FULL --script=$D/walk.txt &
run wrong tools/town/walk.gd $FULL,alice_done --script=$D/wrong.txt &
wait
run dark_walk tools/town/motel_out/dark.gd $FULL --script=$D/walk.txt &
run dark_wrong tools/town/motel_out/dark.gd $FULL --script=$D/wrong.txt &
run night tools/town/motel_out/night.gd --script=$D/walk.txt &
wait
bad=0
for n in shut walk wrong dark_walk dark_wrong night; do
	echo "== $n"; grep -E "FAIL|ERROR|^DARK|^NIGHT|WALK  (ok|NOT)|eaked|still in use" "$L/$n.log" | head -8
	grep -q "WALK  ok" "$L/$n.log" && ! grep -qE "FAIL|ERROR" "$L/$n.log" || bad=1
done
exit $bad
