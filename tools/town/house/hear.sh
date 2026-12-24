#!/bin/sh
# Alice's house as it is heard, from her call to the ride home: every line of it, in the
# rain and the echo of the place. The sounds of place.gd itself are not in it.
#   tools/town/house/hear.sh        four minutes, leaves build/town/house/ear, then says what is wrong
set -e
cd "$(dirname "$0")/../../.."
OUT=$PWD/build/town/house/ear; mkdir -p "$OUT"
python3 - "$OUT/hear.gd" <<'P'
import sys
s=open("tools/town/common/hear.gd").read()
def sub(a,b):
    global s
    assert s.count(a)==1,"hear.gd has changed: "+a
    s=s.replace(a,b)
sub('night.state.list=="house" or','night.has("house_done") or')
sub('				if to=="school":\n','				if to=="house":\n					ear.there.mouth("door",CHAIR+Vector3(0,.1,-1.3))\n					ear.there.mouth("local",CHAIR+Vector3(0,.1,-2.6))\n				if to=="school":\n')
i=s.index("func _errands("); j=s.index("func _listen(")
s=s[:i]+'''func _errands(_place: String) -> Array:
	var out := ["walk:9","scene:house_there_1","scene:house_there_2","scene:house_there_3","walk:3","in","walk:7"]
	for scene in ["house_extension+house_both","house_knob","house_knob_a","house_knob_b","house_prove","house_prove_1","house_prove_2","house_prove_3",
			"house_yellow","house_whole","house_half","house_curtain_1","house_curtain_2","house_curtain_3","house_boots","house_open","house_down","house_parlor"]:
		out.append("walk:3")
		for each in scene.split("+"): out.append("scene:"+each)
	return out

'''+s[j:]
open(sys.argv[1],"w").write(s)
P
timeout 900 godot --headless --path game --audio-driver Dummy -s "$OUT/hear.gd" -- "$OUT" house 600 2>&1 | grep "house\|SCRIPT" || true
cd tools/town/common; ${PYTHON:-python3} hear.py "$OUT" house
