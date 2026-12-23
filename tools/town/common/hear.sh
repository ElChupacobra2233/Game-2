#!/bin/bash
## What somebody hears who plays this part of the night, from its first ring to its last
## word: hear.gd plays, hear.py listens, and FOLDER/SCENE.mp3 is there to send.
##
##     bash tools/town/common/hear.sh FOLDER [intro|first|house|school|...] [SECONDS AT MOST]
##
## Movie mode wants a display, and a picture it can write down fast. So FOLDER/game is
## the game in links, with a project file of its own that makes the picture 32 by 18.
set -e
here="$(cd "$(dirname "$0")/../../.." && pwd)"
mkdir -p "$1/game"
folder="$(cd "$1" && pwd)"
scene="${2:-intro}"
for each in $(ls -A "$here/game"); do
	[ "$each" = project.godot ] || ln -sfn "$here/game/$each" "$folder/game/$each"
done
ln -sfn "$here/tools" "$folder/tools"
sed -e 's#^window/size/viewport_width=.*#window/size/viewport_width=32#' \
	-e 's#^window/size/viewport_height=.*#window/size/viewport_height=18#' "$here/game/project.godot" > "$folder/game/project.godot"
touch "$folder/begun"
DISPLAY="${DISPLAY:-:44}" nice -n 5 godot --display-driver x11 --rendering-driver opengl3 --windowed --resolution 32x18 \
	--disable-vsync --max-fps 0 --path "$folder/game" --fixed-fps 60 --write-movie "$folder/movie.avi" \
	-s "$folder/tools/town/common/hear.gd" -- "$folder" "$scene" "${3:-900}" 2>&1 |
	grep -i "error\|marks\|recorded in\|begins at\|hear.gd" | grep -v "leaked\|in use" || true
[ "$folder/$scene.wav" -nt "$folder/begun" ] || { echo "Nothing was recorded."; exit 2; }
status=0
python3 "$here/tools/town/common/hear.py" "$folder" "$scene" || status=$?
python3 - "$folder/$scene" <<'PY'
import sys
import numpy as np, soundfile as sf
x, rate = sf.read(sys.argv[1]+".wav", always_2d=True)
n = len(x); t = np.arange(n)/rate
x *= (np.clip(t/1.2, 0, 1)*np.clip((n/rate-t)/1.5, 0, 1))[:, None]**1.5	# Comes and goes, as the picture does.
sf.write(sys.argv[1]+".mp3", x, rate, format="MP3", subtype="MPEG_LAYER_III", bitrate_mode="VARIABLE", compression_level=.05)
print("%s.mp3: %d min %02d s" % (sys.argv[1], n/rate//60, n/rate % 60))
PY
exit $status
