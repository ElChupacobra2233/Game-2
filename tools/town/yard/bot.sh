#!/bin/sh
# The whole new night with the real yard, headless. ENDING=shut|open|out SAVES=1 DATA=name [seconds]
# FIX="--fixed-fps 60" lets it run as fast as the machine can.
here=$(cd "$(dirname "$0")" && pwd)
cd "$here/../../.." || exit 1
out=${OUT:-${TMPDIR:-/tmp}/town-yard}/${DATA:-${ENDING:-shut}}
rm -rf "$out/data" "$out/config"
mkdir -p "$out/data" "$out/config" || exit 1
XDG_DATA_HOME=$out/data XDG_CONFIG_HOME=$out/config timeout "${1:-1200}" godot --headless --path game --audio-driver Dummy ${FIX:-} -s "$here/bot.gd" > "$out/log" 2>&1
code=$?
grep -e 'ERROR' -e '^FAIL' "$out/log" && [ $code = 0 ] && code=1
grep 'end: list' "$out/log"
echo "exit $code, log $out/log"
exit $code
