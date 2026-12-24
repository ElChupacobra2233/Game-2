#!/bin/sh
# Pictures of a list of places in the school, and all of them on one sheet.
#   tools/town/school/sheet.sh shots [flags]
here=$(cd "$(dirname "$0")/../../.." && pwd); out=$here/build/town/school/$1; mkdir -p "$out"
# What was made since the last time has to be imported, or the pictures show the old one.
mark=$here/build/town/school/imported
if [ ! -e "$mark" ] || [ -n "$(find "$here/game/town/school" "$here/game/sound/town/school" -newer "$mark" ! -name '*.gd*' ! -name '*.import' -type f | head -1)" ]; then
	godot --headless --path "$here/game" --import 2>&1 | grep "^ERROR"; touch "$mark"
fi
WALK_SIZE=${WALK_SIZE:-960x540} LP_NUM_THREADS=${LP_NUM_THREADS:-4} "$here/tools/town/walk.sh" "ride>school" --flags=${FLAGS:-school_called} --script="$here/tools/town/school/$1.txt" --dir="../build/town/school/$1" --quiet | grep -E "^(FAIL|ERROR|WALK  (ok|NOT)|COST)"
python3 - "$out" "$here/tools/town/school/$1.txt" <<'P'
import sys,pathlib
from PIL import Image
d=pathlib.Path(sys.argv[1]); p=[d/(l.split()[1]+".png") for l in open(sys.argv[2]) if l.startswith("shot ")]	# Only those of this list, not older ones.
s=Image.new("RGB",(1920,360*((len(p)+2)//3)))
for i,q in enumerate(p): s.paste(Image.open(q).convert("RGB").resize((640,360)),(i%3*640,i//3*360))
s.save(d/"sheet.png")
P
