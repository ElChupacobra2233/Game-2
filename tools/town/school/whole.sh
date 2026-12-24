#!/bin/sh
# whole.sh shut|open|out [SAVES]	The whole night headless with the real school. One at a time, 1.5 GB.
here=$(cd "$(dirname "$0")/../../.." && pwd); cd "$here" || exit 1
out=/tmp/school-whole; mkdir -p "$out"; data=$(mktemp -d "$out/data.XXXXXX"); mkdir -p "$data/data" "$data/config"	# New each time, else the last night goes on.
export XDG_DATA_HOME=$data/data XDG_CONFIG_HOME=$data/config XDG_CACHE_HOME=$out/cache
export ENDING=${1:-shut} SAVES=$2 HWH_PLAIN_PLACES=1
timeout "${LIMIT:-900}" godot --headless --path game --audio-driver Dummy -s "$here/tools/town/school/whole.gd" > "$out/$1$2.log" 2>&1
echo "exit $?"; grep -E "ERROR|^FAIL|end:|after the end|school" "$out/$1$2.log" | cut -c1-260
