#!/bin/sh
# tools/town/qa/start_pack.sh HighWaterHotline-...-Linux-x64.zip [frames]
# Unpacks the download as a player would and starts the program itself with an empty
# profile. tools/qa/package_audit.py looks into the pack with the engine of the host and
# never starts this program. With DISPLAY it draws, without one it runs headless. It has
# to run that many frames (600), leave by itself and report no error. The last line is
# START  ok or START  NOT OK, and the exit code follows it. The log lies beside the zip.
[ -f "$1" ] || { sed -n '2,7s/^# //p' "$0"; exit 2; }
zip=$(realpath "$1"); log=${zip%.zip}.start.log
home=$(mktemp -d); trap 'rm -rf "$home"' EXIT
mkdir "$home/data" "$home/config" "$home/cache" "$home/game"
unzip -q "$zip" -d "$home/game" || { echo "START  NOT OK  the archive does not open"; exit 1; }
cd "$home/game/HighWaterHotline" || { echo "START  NOT OK  no folder HighWaterHotline"; exit 1; }
[ -x HighWaterHotline.x86_64 ] || { echo "START  NOT OK  the program may not be executed"; exit 1; }
mode=--headless; [ -n "$DISPLAY" ] && mode="--resolution 640x360"
XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" XDG_CACHE_HOME="$home/cache" \
	nice timeout "${LIMIT:-900}" ./HighWaterHotline.x86_64 $mode --audio-driver Dummy --quit-after "${2:-600}" >"$log" 2>&1
code=$?
if [ $code = 0 ] && ! grep -Eq "ERROR:|Failed loading|[Ll]eaked at exit" "$log"; then
	echo "START  ok  $(basename "$zip"), ${2:-600} frames"
else
	grep -E "ERROR:|Failed loading|[Ll]eaked at exit" "$log" | head -8
	echo "START  NOT OK  exit $code, see $log"; exit 1
fi
