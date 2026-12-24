#!/bin/sh
# hunt.gd in the whole game, headless, with a data folder of its own. About a minute.
here=$(cd "$(dirname "$0")/../../.." && pwd); cd "$here" || exit 1
data=${TMPDIR:-/tmp}/town-host/data/school_hunt; rm -rf "${TMPDIR:-/tmp}/town-host/data/school_hunt"; mkdir -p "$data/data" "$data/config"
export XDG_DATA_HOME=$data/data XDG_CONFIG_HOME=$data/config XDG_CACHE_HOME=${TMPDIR:-/tmp}/town-host/cache
timeout 170 godot --headless --fixed-fps 30 --path game --audio-driver Dummy -s "$here/tools/town/school/hunt.gd" > "$data/hunt.log" 2>&1
grep -E "ok      |^FAIL|ERROR|end:" "$data/hunt.log" | cut -c1-260
! grep -qE "^FAIL|SCRIPT ERROR" "$data/hunt.log" && grep -q "second step into it" "$data/hunt.log"
