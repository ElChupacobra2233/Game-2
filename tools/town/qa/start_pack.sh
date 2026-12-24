#!/bin/sh
# tools/town/qa/start_pack.sh HighWaterHotline-...-x64.zip [HighWaterHotline-Update-....zip]
# Unpacks the download (and an update over it) as a player would and starts the program itself with an empty
# profile, the Windows one with an empty Wine. tools/qa/package_audit.py looks into the
# pack with the engine of the host and never starts this program. It has to come to the
# title, begin the night, answer the first call (first_step.gd here rides along), leave by
# itself and report no error. With DISPLAY it draws (SIZE=640x360, 4 GB), without one it
# runs headless (1.3 GB). PICTURE=FILE.png keeps what stands on that display at the end,
# for a display that nobody else uses. ARGS=--rehearse lets it prepare itself first, as it does
# on a real graphics card. The last line is START  ok or START  NOT OK, and the
# exit code follows it. The log lies beside the zip.
[ -f "$1" ] || { sed -n '2,12s/^# //p' "$0"; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
zip=$(realpath "$1"); log=${zip%.zip}.start.log
home=$(mktemp -d); trap 'rm -rf "$home"' EXIT
mkdir "$home/data" "$home/config" "$home/cache" "$home/game"
unzip -q "$zip" -d "$home/game" || { echo "START  NOT OK  the archive does not open"; exit 1; }
if [ -n "$2" ]; then
	unzip -qo "$2" -d "$home/game" || { echo "START  NOT OK  the update does not open"; exit 1; }
	version=$(tr -d '\r' < "$home/game/HighWaterHotline/update.gd" | sed -n 's/.*config\/version","\(.*\)").*/\1/p')
	log=$(realpath "$2"); log=${log%.zip}.over_$(basename "${zip%.zip}").log
fi
cd "$home/game/HighWaterHotline" || { echo "START  NOT OK  no folder HighWaterHotline"; exit 1; }
export HOME="$home" XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" XDG_CACHE_HOME="$home/cache"
case "$zip" in
*Windows*)
	command -v wine >/dev/null || { echo "START  NOT OK  there is no Wine here"; exit 1; }
	export WINEPREFIX="$home/prefix" WINEDEBUG=-all WINEDLLOVERRIDES="mscoree,mshtml,dinput8="
	unset TMPDIR	# Wine 9 falls over it: free(): invalid pointer
	# Wine makes its folders first. That is not the game's time.
	wineboot -i >/dev/null 2>&1; wineserver -w
	run="wine HighWaterHotline.exe"; drive=Z: ;;
*)
	[ -x HighWaterHotline.x86_64 ] || { echo "START  NOT OK  the program may not be executed"; exit 1; }
	run="./HighWaterHotline.x86_64"; drive= ;;
esac
printf '\n[autoload]\nFirstStep="*%s%s/first_step.gd"\n' "$drive" "$here" >> override.cfg
mode=--headless; [ -n "$DISPLAY" ] && mode="--windowed --resolution ${SIZE:-640x360}"
start=$(date +%s)
nice timeout "${LIMIT:-900}" $run $mode --audio-driver Dummy ${ARGS:+-- $ARGS} >"$log" 2>&1 &
game=$!
if [ -n "$PICTURE" ] && [ -n "$DISPLAY" ]; then
	while kill -0 $game 2>/dev/null; do
		sleep 5
		import -window root "$PICTURE.new.png" 2>/dev/null && kill -0 $game 2>/dev/null && mv "$PICTURE.new.png" "$PICTURE"
	done
	rm -f "$PICTURE.new.png"
fi
wait $game; code=$?
if [ $code = 0 ] && grep -q "^STEP  ok.*${version:+version $version}" "$log" && ! grep -Eq "ERROR:|Failed loading|[Ll]eaked at exit" "$log"; then
	echo "START  ok  $(basename "$zip") in $(( $(date +%s) - start )) s: $(tr -d '\r' < "$log" | sed -n 's/^STEP  ok  //p')"
else
	grep -E "^STEP|ERROR:|Failed loading|[Ll]eaked at exit" "$log" | head -8
	echo "START  NOT OK  exit $code after $(( $(date +%s) - start )) s, see $log"; exit 1
fi
