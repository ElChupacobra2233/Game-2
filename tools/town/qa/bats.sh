#!/bin/bash
# tools/town/qa/bats.sh [NAME ...]
# Tries the two batch files that come with the downloads under Wine, with packs that are empty but have the
# right length: UPDATE.bat (update.py) and JOIN.bat (parts.py) in every place where Windows may unpack them.
# NAME runs only the cases whose name holds it. The last line is BATS  ok or BATS  NOT OK, the exit code follows it.
here=$(cd "$(dirname "$0")" && pwd)
home=$(mktemp -d); trap 'rm -rf "$home"' EXIT
export WINEPREFIX=${BATS_PREFIX:-$home/prefix} WINEDEBUG=-all WINEDLLOVERRIDES="mscoree,mshtml,dinput8=" DISPLAY=
unset TMPDIR	# Wine 9 falls over it.
[ -d "$WINEPREFIX" ] || { wineboot -i >/dev/null 2>&1; wineserver -w; }
F=HighWaterHotline SIZE=936363868 PACK=$F.pck bad=0 ran=0
user=$(find "$WINEPREFIX/drive_c/users" -mindepth 1 -maxdepth 1 -type d ! -name Public | head -1)
only=("$@")
python3 - "$here" "$home" $SIZE <<'P'
import pathlib,sys
sys.path.insert(0,sys.argv[1])
import update
new=pathlib.Path(sys.argv[2],"new"); new.mkdir()
for name in update.FILES: (new/name).write_text("the new "+name)
(new/"UPDATE.bat").write_text(update.bat([int(sys.argv[3]),7],"1.2-test"),newline="\r\n")
P
# A small archive as tools/package.py makes them, with everything in it but in little.
python3 - "$home" "$here" <<'P'
import os,pathlib,random,subprocess,sys,zipfile
home,here=pathlib.Path(sys.argv[1]),sys.argv[2]
sys.path.insert(0,here)
import parts
pack=random.Random(7).randbytes(300_000)
(home/"pack").write_bytes(pack)
with zipfile.ZipFile(home/"small.zip","w",zipfile.ZIP_DEFLATED) as z:
    for path,data in {"HighWaterHotline.exe":b"the program","HighWaterHotline.pck":pack,"PLAY.txt":"HOTLINE\n\n"+parts.WHOLE+" More.\n","Notices/ENGINE.txt":"notice"}.items():
        z.writestr("HighWaterHotline/"+path,data)
subprocess.run([sys.executable,here+"/parts.py",home/"small.zip",home/"parts","Hotline-9"],check=True,stdout=subprocess.DEVNULL)
P
# A folder with the finished game in it, or with one that has another length.
game() { mkdir -p "$1"; truncate -s "${2:-$SIZE}" "$1/$PACK"; echo old > "$1/override.cfg"; }
lay() { mkdir -p "$1"; cp "$home"/new/* "$1"; }
start() { (cd "$1" && timeout 60 wine cmd /c "$2" quiet </dev/null 2>/dev/null | tr -d '\r'; echo "exit ${PIPESTATUS[0]}"); }
has() { for f in update.pck update.gd override.cfg UPDATE.txt; do [ "$(cat "$1/$f" 2>/dev/null)" = "the new $f" ] || return 1; done; }
# case NAME: does it run now? Everything stands in a fresh folder with a blank in its name.
case_() {
	name=$1; [ ${#only[@]} = 0 ] || { local w; for w in "${only[@]}"; do [[ $name == *$w* ]] && break; [ "$w" = "${only[-1]}" ] && return 1; done; }
	D="$home/My Downloads"; rm -rf "$D"; mkdir -p "$D"; ran=$((ran+1))
}
# tell WANTED_EXIT WANTED_WORDS FOLDER ...: these folders have the update now.
tell() {
	local wrong=""; echo "$out" | grep -q "^exit $1$" || wrong="wrong exit"; echo "$out" | grep -qF "$2" || wrong="$wrong, wrong words"; shift 2
	for f in "$@"; do has "$f" || wrong="$wrong, nothing in ${f#$home/}"; done
	if [ -n "$wrong" ]; then echo "  NOT OK  $name: ${wrong#, }"; echo "$out" | sed 's/^/          /'; bad=$((bad+1)); else echo "  ok      $name"; fi
}
U="High Water Hotline Update (1)"
if case_ "update: extract all, both downloads in folders of their own"; then
	game "$D/$F-Windows-part-1/$F"; mkdir -p "$D/$F-Windows-part-2/$F"; lay "$D/$U/$F"; out=$(start "$D/$U/$F" UPDATE.bat); tell 0 "Done." "$D/$F-Windows-part-1/$F"; fi
if case_ "update: unpacked right over the game"; then
	game "$D/$F"; lay "$D/$F"; out=$(start "$D/$F" UPDATE.bat); tell 0 "Done." "$D/$F"; fi
if case_ "update: folder inside the folder of the game"; then
	game "$D/$F"; lay "$D/$F/$U/$F"; out=$(start "$D/$F/$U/$F" UPDATE.bat); tell 0 "Done." "$D/$F"; fi
if case_ "update: folder HighWaterHotline inside the folder of the game"; then
	game "$D/$F"; lay "$D/$F/$F"; out=$(start "$D/$F/$F" UPDATE.bat); tell 0 "Done." "$D/$F"; fi
if case_ "update: beside the unpacked folder HighWaterHotline"; then
	game "$D/$F"; lay "$D/$U/$F"; out=$(start "$D/$U/$F" UPDATE.bat); tell 0 "Done." "$D/$F"; fi
if case_ "update: the folder of the game has another name"; then
	game "$D/Hotline (new)"; lay "$D/$U/$F"; out=$(start "$D/$U/$F" UPDATE.bat); tell 0 "Done." "$D/Hotline (new)"; fi
if case_ "update: the game was moved to the desktop"; then
	game "$user/Desktop/Hotline game"; lay "$D/$U/$F"; out=$(start "$D/$U/$F" UPDATE.bat); tell 0 "Done." "$user/Desktop/Hotline game"; rm -rf "$user/Desktop/Hotline game"; fi
if case_ "update: two copies of the game"; then
	game "$D/one/$F"; game "$D/two/$F"; lay "$D/$U/$F"; out=$(start "$D/$U/$F" UPDATE.bat); tell 0 "Done." "$D/one/$F" "$D/two/$F"; fi
if case_ "update: only the first part of the game is there"; then
	game "$D/first/$F" 700000000; lay "$D/$U/$F"; out=$(start "$D/$U/$F" UPDATE.bat); tell 1 "was not found near"; has "$D/first/$F" && { echo "  NOT OK  $name: laid over another version"; bad=$((bad+1)); }; fi
if case_ "update: not joined yet"; then
	mkdir -p "$D/$F-Windows-part-1/$F"; truncate -s 9 "$D/$F-Windows-part-1/$F/$PACK.part1"; lay "$D/$U/$F"; out=$(start "$D/$U/$F" UPDATE.bat); tell 1 "If you have not started its JOIN.bat yet"; fi
if case_ "update: started inside the archive"; then
	mkdir -p "$D/Temp"; cp "$home/new/UPDATE.bat" "$D/Temp"; out=$(start "$D/Temp" UPDATE.bat); tell 1 "Unzip the whole download first"; fi
if case_ "update: twice"; then
	game "$D/$F-Windows-part-1/$F"; lay "$D/$U/$F"; start "$D/$U/$F" UPDATE.bat >/dev/null; out=$(start "$D/$U/$F" UPDATE.bat); tell 0 "Done." "$D/$F-Windows-part-1/$F"; fi
if case_ "update: a file of the game cannot be written"; then
	game "$D/$F"; mkdir -p "$D/$F/update.pck/update.pck"; lay "$D/$U/$F"; out=$(start "$D/$U/$F" UPDATE.bat); tell 2 "could not be written"; fi

# part NUMBER FOLDER: unzipped there.
part() { mkdir -p "$2"; unzip -qo "$home/parts/Hotline-9-Windows-part-$1.zip" -d "$2"; }
# joined WANTED_EXIT WANTED_WORDS FOLDER: is the game whole there (exit 0), or untouched?
joined() {
	local wrong=""; echo "$out" | grep -q "^exit $1$" || wrong="wrong exit"; echo "$out" | grep -qF "$2" || wrong="$wrong, wrong words"
	if [ "$1" = 0 ]; then
		cmp -s "$home/pack" "$3/$PACK" || wrong="$wrong, another pack"
		[ "$(cat "$3/$F.exe" 2>/dev/null)" = "the program" ] || wrong="$wrong, no program"
		[ -z "$(find "$D" -name '*.part*' -size -2M)" ] || wrong="$wrong, a part is left"
	else
		[ ! -e "$3/$PACK" ] && [ ! -e "$3/$F.exe" ] || wrong="$wrong, something to start"
	fi
	if [ -n "$wrong" ]; then echo "  NOT OK  $name: ${wrong#, }"; echo "$out" | sed 's/^/          /'; bad=$((bad+1)); else echo "  ok      $name"; fi
}
one="Hotline-9-Windows-part-1" two="Hotline-9-Windows-part-2"
# where: folder of part 1, folder of part 2, both below the downloads.
join_() { case_ "$1" || return; part 1 "$D/$2"; part 2 "$D/$3"; out=$(start "$D/$2/$F" JOIN.bat); joined 0 "Done. Now start" "$D/$2/$F"; }
join_ "join: extract all, each in a folder of its own" "$one" "$two"
join_ "join: both into one folder" . .
join_ "join: part 2 extracted into the folder of part 1" "$one" "$one/$F"
join_ "join: part 2 with its own folder in the folder of part 1" "$one" "$one/$F/$two"
join_ "join: part 2 beside the folder HighWaterHotline" . "$two"
join_ "join: part 1 in its own folder, part 2 unpacked here" "$one" .
join_ "join: a number behind the names" "$one (1)" "$two (2)"
if case_ "join: only the file of part 2, moved beside JOIN.bat"; then
	part 1 "$D/$one"; part 2 "$D/x"; mv "$D/x/$F/$PACK.part2" "$D/$one/$F"; rm -r "$D/x"; out=$(start "$D/$one/$F" JOIN.bat); joined 0 "Done. Now start" "$D/$one/$F"; fi
if case_ "join: part 2 lies on the desktop"; then
	part 1 "$D/$one"; part 2 "$user/Desktop/$two"; out=$(start "$D/$one/$F" JOIN.bat); joined 0 "Done. Now start" "$D/$one/$F"; rm -rf "$user/Desktop/$two"; fi
if case_ "join: another part 2 of an older version lies there first"; then
	part 1 "$D/$one"; part 2 "$D/$two"; mkdir -p "$D/Hotline-8-Windows-part-2/$F"; truncate -s 3M "$D/Hotline-8-Windows-part-2/$F/$PACK.part2"
	out=$(start "$D/$one/$F" JOIN.bat); joined 0 "Done. Now start" "$D/$one/$F"; fi
if case_ "join: started twice"; then
	part 1 "$D/$one"; part 2 "$D/$two"; start "$D/$one/$F" JOIN.bat >/dev/null; out=$(start "$D/$one/$F" JOIN.bat); joined 0 "Done. Now start" "$D/$one/$F"; fi
if case_ "join: part 2 is missing"; then
	part 1 "$D/$one"; out=$(start "$D/$one/$F" JOIN.bat); joined 1 "It is in Hotline-9-Windows-part-2.zip" "$D/$one/$F"; fi
if case_ "join: part 2 is cut short"; then
	part 1 "$D/$one"; part 2 "$D/$two"; truncate -s 5000 "$D/$two/$F/$PACK.part2"; out=$(start "$D/$one/$F" JOIN.bat); joined 1 "Part 2 of the game was not found" "$D/$one/$F"; fi
if case_ "join: part 1 is cut short, as on a full drive"; then
	part 1 "$D/$one"; part 2 "$D/$two"; truncate -s 5000 "$D/$one/$F/$PACK.part1"; out=$(start "$D/$one/$F" JOIN.bat); joined 2 "nothing has to be unzipped again" "$D/$one/$F"
	[ -e "$D/$two/$F/$PACK.part2" ] && [ -e "$D/$one/$F/$PACK.part1" ] || { echo "  NOT OK  $name: a part is gone"; bad=$((bad+1)); }; fi
if case_ "join: started inside the archive"; then
	part 1 "$D/x"; mkdir "$D/Temp"; mv "$D/x/$F/JOIN.bat" "$D/Temp"; rm -r "$D/x"; out=$(start "$D/Temp" JOIN.bat); joined 1 "Unzip the whole download first" "$D/Temp"; fi
if case_ "join: the words of PLAY.txt"; then
	part 1 "$D/$one"; part 2 "$D/$two"; tr -d '\r' < "$D/$one/$F/PLAY.txt" | grep -q "^2. Start JOIN.bat in this folder once" && tr -d '\r' < "$D/$two/$F/READ ME.txt" | grep -q "Hotline-9-Windows-part-1.zip" \
		&& echo "  ok      $name" || { echo "  NOT OK  $name"; bad=$((bad+1)); }; fi
wineserver -k 2>/dev/null
[ $bad = 0 ] && [ $ran -gt 0 ] && echo "BATS  ok  $ran cases" || { echo "BATS  NOT OK  $bad of $ran cases"; exit 1; }
