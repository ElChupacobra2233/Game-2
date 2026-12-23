"""Check a local package.py pair against a trusted Git revision using the host Godot."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import struct
import subprocess
from tempfile import TemporaryDirectory
from zipfile import BadZipFile, ZipFile

ROOT = Path(__file__).resolve().parents[2]
PLATFORMS = {"Linux": "HighWaterHotline.x86_64", "Windows": "HighWaterHotline.exe"}
FOLDER = "HighWaterHotline/"
PACK = "HighWaterHotline.pck"
MIN_BYTES = 10_000_000  # Same lower bound as tools/package.py.
ERRORS = re.compile(r"ERROR:|[Ll]eaked at exit|Failed loading|Missing station sound|No recorded take|Unknown station effect")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def git(*args):
    return subprocess.check_output(["git", "-C", ROOT, *args], env=dict(os.environ, GIT_NO_LAZY_FETCH="1"))


def checksums(folder, prefix):
    names = {f"{prefix}-{platform}-x64.zip" for platform in PLATFORMS}
    manifest = folder / (prefix + "-SHA256SUMS.txt")
    require(not manifest.is_symlink() and manifest.is_file(), f"Missing or linked {manifest}")
    lines = manifest.read_text(encoding="ascii").splitlines()
    require(len(lines) == 2, "Expected exactly two checksums")
    sums = {}
    for line in lines:
        digest, _, name = line.partition("  ")
        require(re.fullmatch("[0-9a-f]{64}", digest) and name in names, "Invalid checksum or archive name")
        sums[name] = digest
    require(sums.keys() == names == {p.name for p in folder.glob(prefix + "-*.zip")},
            "Expected one Linux and one Windows archive for this edition and commit")
    return sums


def guide(read, rev, edition, binary, first=False):
    if edition == "town":
        body = read("docs/town/PLAY_FIRST.txt" if first else "docs/town/PLAY.txt").decode().replace("{executable}", binary) + f"\nRevision {rev}\n"
        return body.replace("\r\n", "\n").encode()
    title = "Demo   /   The Wrong Time" if edition == "demo" else "Extended shift   /   Includes the opening demo"
    body = read("docs/PLAY.txt").decode().replace("{executable}", binary).replace("{edition}", title)
    body += f"\nRevision {rev}\n"
    if edition == "extended":
        body += "\n" + read("docs/EXTENDED.txt").decode()
    return body.replace("\r\n", "\n").encode()


def resources(read, edition):
    if edition == "town":
        # The probe inside the pack counts the lines and their recordings itself.
        return ["res://" + path + "=" + hashlib.sha256(read("game/" + path)).hexdigest()
                for path in ("sim/lines.json", "town/lines.json")], 0
    scripts = ["sim/lines.json", "sound/coda.json"]
    documents = ["art/transcripts.json"]
    if edition == "extended":
        scripts.append("campaign/lines.json")
        documents.extend(["campaign/cases.json", "campaign/callbacks.json", "campaign/checkins.json"])
    scenes, signatures = {}, []
    for path in scripts + documents:
        raw = read("game/" + path)
        data = json.loads(raw)
        if path in scripts:
            for scene, lines in data.items():
                require(scenes.setdefault(scene, lines) == lines, f"Conflicting script for {scene}")
        signatures.append("res://" + path + "=" + hashlib.sha256(raw).hexdigest())
    return signatures, sum(map(len, scenes.values()))


def check_binary(platform, mode, header):
    if platform == "Linux":
        require(mode & stat.S_IXUSR, "Missing Linux execute permission")
        require(header[:6] == b"\x7fELF\x02\x01" and header[18:20] == b"\x3e\0", "Expected Linux x86-64 ELF")
    else:
        offset = int.from_bytes(header[60:64], "little")
        require(header[:2] == b"MZ" and header[offset:offset + 6] == b"PE\0\0\x64\x86"
                and header[offset + 24:offset + 26] == b"\x0b\x02", "Expected Windows x64 PE32+")


def check_archive(path, digest, platform, expected_text, pack):
    binary = FOLDER + PLATFORMS[platform]
    expected = [binary, FOLDER + PACK, *(FOLDER + name for name in expected_text)]
    require(not path.is_symlink() and path.is_file(), f"Missing or linked {path}")
    with path.open("rb") as source:
        require(hashlib.file_digest(source, "sha256").hexdigest() == digest, f"Checksum mismatch for {path.name}")
        source.seek(0)
        with ZipFile(source) as archive:
            require(sorted(archive.namelist()) == sorted(expected), "Unexpected, missing or duplicate archive member")
            for entry in archive.infolist():
                mode = entry.external_attr >> 16
                # writestr creates PLAY.txt without a Unix file-type field.
                require(entry.orig_filename == entry.filename and entry.file_size > 0 and not entry.flag_bits & 1
                        and stat.S_IFMT(mode) in (0, stat.S_IFREG) and mode & stat.S_IRUSR and not mode & 0o7000,
                        f"Unsafe ZIP metadata on {entry.filename}")
            for name, text in expected_text.items():
                info = archive.getinfo(FOLDER + name)
                require(info.file_size == len(text) and archive.read(info) == text, f"Incorrect {name}")
            app = archive.getinfo(binary)
            data = archive.getinfo(FOLDER + PACK)
            require(min(app.file_size, data.file_size) > MIN_BYTES, "Undersized binary or pack")
            # Reading each member to EOF also verifies CRC. Only the PCK goes to disk.
            with archive.open(app) as stream:
                check_binary(platform, app.external_attr >> 16, stream.read(4096))
                while stream.read(1024 * 1024):
                    pass
            with archive.open(data) as stream, pack.open("xb") as output:
                header = stream.read(20)
                require(header[:4] == b"GDPC" and header[8:] == struct.pack("<3I", 4, 7, 2),
                        "Expected Godot 4.7.2 pack")
                output.write(header)
                shutil.copyfileobj(stream, output, 1024 * 1024)
            print(f"{digest}  {path.name}  ({len(expected)} members, {data.file_size} PCK bytes)", flush=True)


def run_engine(engine, cwd, timeout, args, marker=None):
    env = dict(os.environ, HOME=str(cwd))
    for kind in ("DATA", "CACHE", "CONFIG"):
        env["XDG_" + kind + "_HOME"] = str(cwd / kind.lower())
    result = subprocess.run([engine, "--headless", *args], cwd=cwd, env=env, timeout=timeout,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(result.stdout, end="", flush=True)
    require(result.returncode == 0 and not ERRORS.search(result.stdout), f"Godot failed on {args}")
    if marker:
        require(re.search(marker, result.stdout, re.MULTILINE), f"Missing success summary for {args}")


def audit(opts):
    rev = git("rev-parse", "--verify", "--end-of-options", opts.ref + "^{commit}").decode().strip()
    town = opts.edition == "town"
    prefix = "HighWaterHotline-" + ("" if town else opts.edition.title() + "-") + ("FirstPart-" if opts.first_part else "draft-" if opts.draft else "") + rev[:8]
    folder = opts.out.resolve()
    sums = checksums(folder, prefix)
    engine = shutil.which(opts.engine)
    require(engine and opts.timeout > 0, "Supply a host Godot executable and positive timeout")
    engine = Path(engine).absolute()
    print("Auditing", opts.edition, rev, flush=True)

    def read(path):
        return git("show", rev + ":" + path)

    texts = {"Notices/Caveat-OFL.txt": read("tools/map/fonts/OFL.txt"), "Notices/Hand-CC0.txt": read("tools/desk/skin_source.txt")}
    for family in ("barlow", "barlowcondensed", "ibmplexmono"):
        name = family + "-LICENSE.txt"
        texts["Notices/" + name] = read("game/ui/fonts/" + name)
    signatures, count = resources(read, opts.edition)
    campaign = ["--campaign"] if opts.edition == "extended" else []
    with TemporaryDirectory(prefix="hotline-audit-") as temp:
        root = Path(temp)
        # Reproduce the engine notice with the same host editor and the pinned
        # generator, in a blank project with its own ../build directory.
        (root / "build").mkdir()
        (root / "game").mkdir()
        (root / "game/project.godot").write_text("config_version=5\n")
        (root / "notices.gd").write_bytes(read("tools/qa/notices.gd"))
        run_engine(engine, root, opts.timeout, ["--path", "game", "-s", "../notices.gd"])
        notice = (root / "build/ENGINE.txt").read_bytes()
        require(b"Godot Engine 4.7.2" in notice and b"Permission is hereby granted" in notice
                and b"Components and third-party works" in notice, "Incomplete engine notice or wrong host version")
        texts["Notices/ENGINE.txt"] = notice
        for platform, binary in PLATFORMS.items():
            name = f"{prefix}-{platform}-x64.zip"
            work = root / platform
            work.mkdir()
            texts["PLAY.txt"] = guide(read, rev, opts.edition, binary, opts.first_part)
            check_archive(folder / name, sums[name], platform, texts, work / PACK)

        audio = root / "test_audio.gd"
        audio.write_bytes(read("tools/audio/test_audio.gd"))
        probe = Path(__file__).with_name("packed_shift.gd").resolve()
        if town:
            probe = ROOT / "tools/town/qa/pack_probe.gd"
        for platform in PLATFORMS:
            print("Host editor checking the", platform, "pack", flush=True)
            work = root / platform
            args = ["--main-pack", work / PACK, "-s"]
            if town:
                run_engine(engine, work, opts.timeout, [*args, probe, "--", *(["draft"] if opts.draft or opts.first_part else []), *signatures],
                           r"^PACK  ok ")
                continue
            run_engine(engine, work, opts.timeout, [*args, probe, "--", *campaign, *signatures],
                       rf"^EDITION {opts.edition.title()} / 0 failures$")
            run_engine(engine, work, opts.timeout, [*args, audio, "--", *campaign],
                       rf"^AUDIO QA  {count} timed captions / [0-9]+\.[0-9]{{2}} s / 0 failures$")
    print("Verified Linux and Windows packages", opts.edition, rev)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ref", required=True)
    parser.add_argument("--edition", choices=("town", "demo", "extended"), required=True)
    parser.add_argument("--draft", action="store_true", help="town only: a private trial, as in tools/package.py")
    parser.add_argument("--first-part", action="store_true", help="town only: the version that ends at the south door")
    parser.add_argument("--out", type=Path, default=ROOT / "build/packages")
    parser.add_argument("--engine", default="godot")
    parser.add_argument("--timeout", type=int, default=1800, help="seconds per host Godot process")
    try:
        audit(parser.parse_args())
    except (ValueError, OSError, subprocess.SubprocessError, BadZipFile) as error:
        parser.exit(1, f"Package audit failed. {error}\n")
