#!/bin/sh
# Pictures of the three endings, see ends.gd. Out of the saves in $OUT/data/ends, which bot.gd has kept.
cd "$(dirname "$0")/../../.." || exit 1
out=${OUT:-${TMPDIR:-/tmp}/town-host}
XDG_DATA_HOME=$out/data/ends/data XDG_CONFIG_HOME=$out/data/ends/config XDG_CACHE_HOME=$out/cache timeout "${1:-1200}" \
	godot --resolution "${SIZE:-1280x720}" --disable-render-loop --fixed-fps 15 --path game --audio-driver Dummy \
	-s "$PWD/tools/town/hub/ends.gd" > "$out/ends.log" 2>&1
code=$?
grep -a -e PICTURE -e yellow -e '^  *[a-z0-9 ]*: finale' -e "she gets" -e ERROR -e '^FAIL' "$out/ends.log"
echo "exit $code"
