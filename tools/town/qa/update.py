#!/usr/bin/env python3
"""A small update: only those files of a new version that the delivered one does not have like that.

    python3 tools/town/qa/update.py OLD NEW OUT.zip VERSION ["what is new" ...]
    python3 tools/town/qa/update.py --list PACK [PACK ...] LIST.json.gz    keeps the list of a delivered version

OLD and NEW are packs (HighWaterHotline.pck) or the archives with one in it, OLD may be such a
list. With --list the first pack is the Windows one, the others only add their length: an update
lays itself over no other version than the delivered one.

OUT.zip holds the folder HighWaterHotline with update.pck, update.gd, override.cfg, UPDATE.txt and
UPDATE.bat. Windows unpacks it into a folder of its own, so UPDATE.bat looks for the game and lays
the others beside it. The engine reads override.cfg beside the program, that names update.gd, and a
path that is not in the pack is read from the folder. update.gd lays update.pck over the old files
before the main scene is read. tools/town/qa/bats.sh tries UPDATE.bat in many places.

What an update cannot bring is read before that: project.godot, the sheets that it names (shader
globals) and new names of classes. When a setting has changed, the tool asks for it with
--setting "[section] key=value", otherwise nothing is written. A new start picture it puts up itself.
"""
import gzip
import hashlib
import json
import os
import pathlib
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import textwrap
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[3]
FOLDER = "HighWaterHotline"
FILES = ("update.pck", "update.gd", "override.cfg", "UPDATE.txt")
LOADER = '''extends Node
## Lays update.pck over the files of the game before anything else of it is read.

const MADE_FOR := {sizes}

func _init() -> void:
	var folder := OS.get_executable_path().get_base_dir()
	var game := FileAccess.open(folder.path_join("{game}.pck"),FileAccess.READ)
	if not game or game.get_length() not in MADE_FOR:
		push_warning("This update belongs to another version of the game.")
	elif ProjectSettings.load_resource_pack(folder.path_join("update.pck"),true):
		ProjectSettings.set_setting("application/config/version","{version}")
{picture}	else: push_error("update.pck cannot be read")
'''
# The engine has put up its start picture before it knows of the update. A new one takes its place
# now and stays while the main scene is read.
PICTURE = '''		var image := Image.load_from_file("{path}")
		if image: RenderingServer.set_boot_image_with_stretch(image,{color},{stretch})
'''
TEXT = """HIGH WATER HOTLINE, small update
Version {version}

1. Unzip this download, no matter where.
2. Start UPDATE.bat in the new folder once. It looks for the game and puts
   the update beside it.
3. Start HighWaterHotline.exe as always.

The game itself has to be there and joined (JOIN.bat) before. Your saved
nights stay. "Credits" on the title shows this version: {version}

If UPDATE.bat does not find the game, move these four files yourself into
the folder in which HighWaterHotline.exe lies, and replace older ones:

    update.pck   update.gd   override.cfg   UPDATE.txt

What is new:
{news}

If something goes wrong: close the window of the game, which saves the night
as it stands. Press the Windows key and R, type %APPDATA%\\Godot\\app_userdata
and press Enter. Open the folder High Water Hotline and send the folder logs
and the files that end in .hwh.

To take the update away again, delete override.cfg and update.pck.
"""
# Explorer unpacks every download into a folder of its own, so the update seldom lies where it belongs.
BAT = r"""@echo off
rem Puts this update beside the game. Start it once, from wherever Windows has unpacked it.
setlocal
pushd "%~dp0"
set "HERE=%~dp0"
set "LAID="
set "BROKEN="
if not exist "update.pck" goto packed
for %%D in (. .. ..\.. ..\..\..) do call :look "%%D"
for /d %%D in (* ..\* ..\..\* ..\..\..\*) do call :both "%%~D"
for %%U in (Downloads Desktop Documents OneDrive\Desktop OneDrive\Documents) do call :all "%USERPROFILE%\%%U"
if defined BROKEN goto broken
if not defined LAID goto missing
echo Done. The update is beside the game now, in
echo   "%LAID%"
echo Start HighWaterHotline.exe there as always. "Credits" on the title shows version {version}.
if not "%~1"=="quiet" pause
exit /b 0
:all
if not exist "%~1" goto :eof
pushd "%~1"
for /d %%D in (*) do call :both "%%~fD"
popd
goto :eof
:both
call :look "%~1"
call :look "%~1\{game}"
goto :eof
:look
for %%F in ("%~1\{game}.pck") do for %%S in ({sizes}) do if "%%~zF"=="%%S" call :lay "%%~dpF"
goto :eof
:lay
if /i not "%~1"=="%HERE%" for %%U in ({files}) do call :one "%%U" "%~1"
set "LAID=%~1"
goto :eof
:one
copy /y "%HERE%%~1" "%~2%~1" >nul 2>nul
if errorlevel 1 set "BROKEN=%~2"
for %%A in ("%HERE%%~1") do for %%B in ("%~2%~1") do if not "%%~zA"=="%%~zB" set "BROKEN=%~2"
goto :eof
:packed
echo Unzip the whole download first: right click on it, then "Extract All".
echo Then start UPDATE.bat in the new folder.
if not "%~1"=="quiet" pause
exit /b 1
:missing
echo The game was not found near this folder. If you have not started its JOIN.bat yet, do that first.
echo Otherwise move the files update.pck, update.gd, override.cfg and UPDATE.txt from here into the
echo folder in which HighWaterHotline.exe lies. Then start the game as always.
if not "%~1"=="quiet" pause
exit /b 1
:broken
echo The update could not be written into "%BROKEN%"
echo Close the game if it is running, and start UPDATE.bat again.
if not "%~1"=="quiet" pause
exit /b 2
"""
# Lays the files of LIST ("path in the game<TAB>file") into the pack OUT, and takes away those of GONE.
PACKER = '''extends SceneTree
func _init() -> void:
	var packer := PCKPacker.new()
	var error := packer.pck_start(OS.get_environment("OUT"))
	for row in FileAccess.get_file_as_string(OS.get_environment("LIST")).split("\\n",false):
		if error==OK: error = packer.add_file("res://"+row.get_slice("\\t",0),row.get_slice("\\t",1))
	for row in FileAccess.get_file_as_string(OS.get_environment("GONE")).split("\\n",false):
		if error==OK: error = packer.add_file_removal("res://"+row)
	if error==OK: error = packer.flush(false)
	print("PACKED  ",error_string(error))
	quit(error)
'''


def directory(path):
    """path in the game -> [offset, size, md5]"""
    with open(path, "rb") as f:
        magic, version, major, minor, patch, flags = struct.unpack("<6I", f.read(24))
        assert magic == 0x43504447 and version >= 3, f"{path} is no pack of this engine"
        base, where = struct.unpack("<QQ", f.read(16))
        f.seek(where)
        found = {}
        for _ in range(struct.unpack("<I", f.read(4))[0]):
            name = f.read(struct.unpack("<I", f.read(4))[0]).rstrip(b"\0").decode().removeprefix("res://")
            at, size = struct.unpack("<QQ", f.read(16))
            md5 = f.read(16).hex()
            f.read(4)
            found[name] = [at + base, size, md5]
        return found


def pack_of(path, home):
    """The pack itself, or the one in an archive."""
    if path.suffix != ".zip":
        return path
    with zipfile.ZipFile(path) as z:
        name = next(n for n in z.namelist() if n.endswith(".pck"))
        out = home / f"{path.stem}.pck"
        with z.open(name) as a, open(out, "wb") as b:
            shutil.copyfileobj(a, b, 1 << 22)
    return out


def settings_of(pack, where):
    """What project.godot became in the pack: name of the setting -> md5 of its value."""
    with open(pack, "rb") as f:
        f.seek(where)
        assert f.read(4) == b"ECFG"
        text = lambda: f.read(struct.unpack("<I", f.read(4))[0])
        return {text().rstrip(b"\0").decode(): hashlib.md5(text()).hexdigest() for _ in range(struct.unpack("<I", f.read(4))[0])}


def listing(path, home):
    """{"sizes": [length of the pack], "files": {path in the game: [size, md5]}, "settings": {name: md5}}"""
    if path.suffix == ".gz":
        return json.loads(gzip.decompress(path.read_bytes()))
    pack = pack_of(path, home)
    files = directory(pack)
    return {"sizes": [pack.stat().st_size], "files": {k: v[1:] for k, v in files.items()},
            "settings": settings_of(pack, files["project.binary"][0])}


def bat(sizes, version):
    """UPDATE.bat for packs of these lengths."""
    return BAT.format(game=FOLDER, version=version, files=" ".join(FILES), sizes=" ".join(map(str, sizes)))


def too_early(changed):
    """What of it the engine reads before the first script runs."""
    named = re.findall(r'"res://([^"]+)"', (ROOT / "game/project.godot").read_text().partition("[shader_globals]")[2])
    sheets = {hashlib.md5(f"res://{name}".encode()).hexdigest(): name for name in named}
    found = {sheets[key] for file in changed for key in sheets if key in file}
    return sorted(found) + [".godot/global_script_class_cache.cfg"] * (".godot/global_script_class_cache.cfg" in changed)


def start_picture(changed):
    """The lines that put up the start picture that project.godot names, if it is a new one."""
    text = (ROOT / "game/project.godot").read_text()
    value = lambda name, other: (re.search(rf"^boot_splash/{name}=(.*)$", text, re.M) or [0, other])[1]
    path = value("image", '""').strip('"')
    if path.removeprefix("res://") not in changed:
        return ""
    return PICTURE.format(path=path, color=value("bg_color", "Color(.14,.14,.14)"), stretch=value("stretch_mode", "1"))


def main():
    args, settings = sys.argv[1:], []
    while "--setting" in args:
        i = args.index("--setting")
        settings.append(args[i + 1])
        del args[i:i + 2]
    with tempfile.TemporaryDirectory(dir=os.environ.get("UPDATE_TMP")) as home:
        home = pathlib.Path(home)
        if args[0] == "--list":
            found = listing(pathlib.Path(args[1]), home)
            for other in args[2:-1]:
                found["sizes"] = sorted({*found["sizes"], *listing(pathlib.Path(other), home)["sizes"]})
            pathlib.Path(args[-1]).write_bytes(gzip.compress(json.dumps(found, sort_keys=True).encode(), 9, mtime=0))
            print(f"UPDATE  {len(found['files'])} files listed, packs of {found['sizes']} bytes")
            return 0
        delivered = listing(pathlib.Path(args[0]), home)
        old, out, version, news = delivered["files"], pathlib.Path(args[2]).resolve(), args[3], args[4:]
        pack = pack_of(pathlib.Path(args[1]), home)
        new = directory(pack)
        changed = sorted(k for k, v in new.items() if old.get(k) != v[1:] and k != "project.binary")
        gone = sorted(k for k in old if k not in new)
        trouble = [f"{k} has changed, and it is read before an update" for k in too_early(changed)]
        before, now = delivered["settings"], settings_of(pack, new["project.binary"][0])
        for key in sorted(k for k in before.keys() | now.keys() if before.get(k) != now.get(k) and k != "application/config/version"):
            section, _, rest = key.partition("/")
            if rest.startswith("boot_splash/") and start_picture(changed):
                continue
            if not any(s.startswith((f"[{section}] {rest}=", f"-{key}")) for s in settings):
                trouble.append(f"the setting {key} has changed: --setting '[{section}] {rest}=...' or, if it does not matter, --setting -{key}")
        for line in trouble:
            print("UPDATE  NOT OK ", line)
        if trouble:
            return 1
        folder = home / FOLDER
        folder.mkdir()
        rows = []
        with open(pack, "rb") as f:
            for number, name in enumerate(changed):
                at, size, md5 = new[name]
                f.seek(at)
                data = f.read(size)
                assert hashlib.md5(data).hexdigest() == md5, name
                (home / str(number)).write_bytes(data)
                rows.append(f"{name}\t{home / str(number)}\n")
        (home / "list.txt").write_text("".join(rows))
        (home / "gone.txt").write_text("".join(f"{k}\n" for k in gone))
        (home / "empty").mkdir()
        (home / "empty/project.godot").write_text("config_version=5\n")
        (home / "empty/pack.gd").write_text(PACKER)
        env = dict(os.environ, LIST=str(home / "list.txt"), GONE=str(home / "gone.txt"), OUT=str(folder / "update.pck"),
                   **{f"XDG_{n}_HOME": str(home) for n in ("DATA", "CONFIG", "CACHE")})
        run = subprocess.run([os.environ.get("GODOT", "godot"), "--headless", "--path", str(home / "empty"), "-s", "pack.gd"],
                             env=env, capture_output=True, text=True, timeout=600)
        made = directory(folder / "update.pck") if "PACKED  OK" in run.stdout else {}
        wrong = [k for k in changed if made.get(k, [0, 0, ""])[1:] != new[k][1:]]
        if run.returncode or wrong:
            print("UPDATE  NOT OK ", len(wrong), "files are wrong in the pack", run.stdout[-300:], run.stderr[-600:])
            return 1
        (folder / "update.gd").write_text(LOADER.format(sizes=delivered["sizes"], game=FOLDER, version=version, picture=start_picture(changed)))
        config = {"[autoload]": ['Update="*res://update.gd"']}
        for line in (s for s in settings if s.startswith("[")):
            section, _, rest = line.partition(" ")
            config.setdefault(section, []).append(rest)
        (folder / "override.cfg").write_text("\n".join(f"{k}\n" + "\n".join(v) + "\n" for k, v in config.items()), newline="\r\n")
        (folder / "UPDATE.txt").write_text(TEXT.format(version=version, news="\n".join(textwrap.fill(n, 76, initial_indent="- ", subsequent_indent="  ") for n in news) or "- repairs"), newline="\r\n")
        (folder / "UPDATE.bat").write_text(bat(delivered["sizes"], version), newline="\r\n")
        out.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
            for name in ("UPDATE.bat", *FILES):
                z.write(folder / name, f"{FOLDER}/{name}")
        print(f"UPDATE  ok  {len(changed)} files changed, {len(gone)} gone, {sum(new[k][1] for k in changed) / 2**20:.1f} MB, "
              f"{out.name} {out.stat().st_size / 2**20:.1f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
