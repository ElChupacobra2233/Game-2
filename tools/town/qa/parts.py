#!/usr/bin/env python3
"""A Windows download in two parts that each fit through a door of 400 MiB.

    python3 tools/town/qa/parts.py ARCHIVE.zip OUT [NAME]

ARCHIVE is what tools/package.py makes. In OUT stand NAME-Windows-part-1.zip and -part-2.zip,
NAME is HighWaterHotline unless told otherwise. The first one holds the game and JOIN.bat, the
second one the rest of HighWaterHotline.pck. JOIN.bat puts the two together. Until then the program
is called HighWaterHotline.exe.part, so nobody starts it over half a game.

Windows unpacks each download into a folder of its own, or both into one, or one into the other.
JOIN.bat looks for the second part in all of these places. tools/town/qa/bats.sh tries them.
"""
import hashlib
import pathlib
import sys
import zipfile

GAME = "HighWaterHotline"
MOST = 400 * 2**20
BAT = r"""@echo off
rem Puts the two parts of the game together. Run it once, then start {game}.exe.
setlocal
pushd "%~dp0"
set "PART2="
for %%F in ("{game}.pck") do if "%%~zF"=="{size}" goto ready
set "MISSING=1"
if not exist "{game}.pck.part1" goto missing
for %%D in (. .. ..\.. ..\..\..) do call :both "%%D"
for /d %%D in (* ..\* ..\..\* ..\..\..\*) do call :both "%%~D"
for %%U in (Downloads Desktop Documents OneDrive\Desktop OneDrive\Documents) do call :all "%USERPROFILE%\%%U"
set "MISSING=2"
if not defined PART2 goto missing
echo Putting the game together. This takes a moment.
copy /b /y "{game}.pck.part1"+"%PART2%" "{game}.pck" >nul
for %%F in ("{game}.pck") do if not "%%~zF"=="{size}" goto broken
del "{game}.pck.part1"
del "%PART2%"
:ready
if exist "{game}.exe.part" move /y "{game}.exe.part" "{game}.exe" >nul
echo Done. Now start {game}.exe in this folder.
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
if not defined PART2 for %%F in ("%~1\{game}.pck.part2") do if "%%~zF"=="{size2}" set "PART2=%%~fF"
goto :eof
:missing
if not exist "{game}.exe.part" if not exist "{game}.exe" goto packed
echo Part %MISSING% of the game was not found. It is in {name}-Windows-part-%MISSING%.zip.
echo Unzip that download, and move the file {game}.pck.part%MISSING% from it into this folder:
echo   "%~dp0"
echo Then start JOIN.bat again.
if not "%~1"=="quiet" pause
exit /b 1
:packed
echo Unzip the whole download first: right click on it, then "Extract All".
echo Then start JOIN.bat in the new folder.
if not "%~1"=="quiet" pause
exit /b 1
:broken
if exist "{game}.pck" del "{game}.pck"
echo The two parts could not be put together. Both are still here, nothing has to be unzipped again.
echo Make {room} MB of room on this drive, or move this folder to another one, and start JOIN.bat again.
echo If that does not help, a download is damaged. Then fetch both again.
if not "%~1"=="quiet" pause
exit /b 2
"""
FIRST = f"""This download comes in two parts, because it is so large.

1. Unzip both, no matter where.
2. Start JOIN.bat in this folder once. It finds the second part and puts
   the game together.
3. Start {GAME}.exe, which is here from then on.

You need 3 GB of room for that, and Windows 10 or 11 with 64 bits.
Windows may show a blue window, because this private build carries no
signature: choose More info, then Run anyway."""
SECOND = f"""HIGH WATER HOTLINE, second part

This is only the rest of the game. Nothing can be started here.

Unzip the first download as well, {{name}}-Windows-part-1.zip,
and start JOIN.bat there. It looks for this part by itself. If it does not
find it, move the file {GAME}.pck.part2 into the folder in which
JOIN.bat lies.
"""
# What PLAY.txt says for a download in one piece.
WHOLE = """Extract the entire archive and keep the executable and
HighWaterHotline.pck in the same directory. Run HighWaterHotline.exe. Linux may
need execute permission."""


def bat(size, size2, name=GAME):
    """JOIN.bat for a pack of this length, the last size2 bytes of it in the second part."""
    return BAT.format(game=GAME, name=name, size=size, size2=size2, room=-(-size // 10**8) * 100)


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    out, name = pathlib.Path(sys.argv[2]), (sys.argv[3:] or [GAME])[0]
    out.mkdir(parents=True, exist_ok=True)
    files = [out / f"{name}-Windows-part-{i}.zip" for i in (1, 2)]
    with zipfile.ZipFile(sys.argv[1]) as whole:
        pack = whole.getinfo(f"{GAME}/{GAME}.pck")
        others = [i for i in whole.infolist() if i is not pack]
        rate, rest = pack.compress_size / pack.file_size, sum(i.compress_size for i in others)
        first = int(((pack.compress_size + rest) / 2 - rest) / rate)
        assert 0 < first < pack.file_size
        parts = [zipfile.ZipFile(f, "w", zipfile.ZIP_DEFLATED, compresslevel=6) for f in files]

        def add(part, path, data):
            parts[part].writestr(zipfile.ZipInfo(f"{GAME}/{path}", pack.date_time), data, zipfile.ZIP_DEFLATED, 6)

        for i in others:
            path, data = i.filename.removeprefix(f"{GAME}/"), whole.read(i)
            if path == "PLAY.txt":
                text = data.decode().replace("\r\n", "\n")
                assert text.count(WHOLE) == 1, "PLAY.txt says something else about unpacking now"
                data = text.replace(WHOLE, FIRST).replace("\n", "\r\n").encode()
            add(0, path + ".part" * (path == f"{GAME}.exe"), data)
        add(0, "JOIN.bat", bat(pack.file_size, pack.file_size - first, name).replace("\n", "\r\n"))
        add(1, "READ ME.txt", SECOND.format(name=name).replace("\n", "\r\n"))
        with whole.open(pack) as f:
            for number, left in enumerate((first, pack.file_size - first)):
                entry = zipfile.ZipInfo(f"{GAME}/{GAME}.pck.part{number + 1}", pack.date_time)
                entry.compress_type = zipfile.ZIP_DEFLATED
                with parts[number].open(entry, "w", force_zip64=False) as g:
                    while left:
                        data = f.read(min(left, 1 << 22))
                        g.write(data)
                        left -= len(data)
        for part in parts:
            part.close()
    for f in files:
        print(f"PARTS  {'ok' if f.stat().st_size < MOST else 'TOO LARGE'}  {f.name} {f.stat().st_size / 2**20:.1f} MiB "
              f"{hashlib.sha256(f.read_bytes()).hexdigest()[:16]}")
    return int(any(f.stat().st_size >= MOST for f in files))


if __name__ == "__main__":
    sys.exit(main())
