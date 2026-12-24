#!/bin/sh
# listen.sh OUT	Records a walk through the school in the real game (5 minutes, real time) and has it judged.
here=$(cd "$(dirname "$0")/../../.." && pwd); mkdir -p "$1"; OUT=$(cd "$1" && pwd); export OUT; cd "$here" || exit 1
data=$(mktemp -d "$OUT/data.XXXXXX"); mkdir -p "$data/data" "$data/config"
export XDG_DATA_HOME=$data/data XDG_CONFIG_HOME=$data/config XDG_CACHE_HOME=$OUT/cache HWH_PLAIN_PLACES=1
timeout "${LIMIT:-580}" godot --headless --path game --audio-driver Dummy -s "$here/tools/town/school/listen.gd" > "$OUT/listen.log" 2>&1
grep -E "ERROR|^FAIL|LISTENED" "$OUT/listen.log" | cut -c1-240
"${PY:-python3}" tools/town/common/hear.py "$OUT" school
