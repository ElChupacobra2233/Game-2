"""Recreate private desktop archives from an exact Git snapshot with matching Godot templates."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import zipfile

root = Path(__file__).resolve().parents[1]
def git(*args):
    return subprocess.check_output(["git", "-C", root, *args], text=True).strip()

def main():
    opts = argparse.ArgumentParser()
    opts.add_argument("--ref", default="HEAD")
    opts.add_argument("--out", type=Path, default=root/"build"/"packages")
    opts.add_argument("--engine", default="godot")
    opts.add_argument("--edition", choices=("town","demo","extended"), default="extended",
                      help="town is the night that leaves the station, without the two old ones")
    opts.add_argument("--draft", action="store_true",
                      help="town only: lines without a recording and gray rooms are allowed, for a private trial")
    opts.add_argument("--first-part", action="store_true",
                      help="town only: ends at the south door, for a trial before the places are joined (allows what --draft allows)")
    opts.add_argument("--tested", action="store_true",
                      help="the stages have passed on this commit on other machines: import, export and hash only")
    opts.add_argument("--imported", type=Path,
                      help="copy the import cache (.godot) of another checkout to save the ten minutes of a cold import")
    args = opts.parse_args()
    rev = git("rev-parse", "--verify", args.ref+"^{commit}")
    town = args.edition=="town"
    first = args.first_part
    if first and not town: opts.error("--first-part belongs to --edition town")
    args.draft = args.draft or first
    # There is one edition of the new night, so its archives do not name it.
    prefix = "HighWaterHotline-"+("" if town else args.edition.title()+"-")+("FirstPart-" if first else "draft-" if args.draft else "")+rev[:8]
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    stage = root/"build"/"sources"/(rev+"-"+args.edition)
    if stage.exists():
        shutil.rmtree(stage)
    stage.mkdir(parents=True)
    subprocess.run(["git", "archive", rev, "-o", str(stage/"game.tar")], cwd=root,check=True)
    with tarfile.open(stage/"game.tar") as archive:
        archive.extractall(stage,filter="data")
    (stage/"game.tar").unlink()
    if town:
        # What only the old nights can reach stays out. The list has a reason for each file.
        subprocess.run([sys.executable,"tools/town/qa/pack_list.py",*(["--first"] if first else []),"--drop",stage],cwd=stage,check=True)
        # The credits show which version this is.
        project = stage/"game"/"project.godot"
        settings = project.read_text()
        assert settings.count("\nrun/main_scene=")==1 and "config/version" not in settings and "[hotline]" not in settings
        settings = settings.replace("\nrun/main_scene=",f'\nconfig/version="{rev[:7]}"\nrun/main_scene=')
        # The one difference between the first part and the whole night. The game reads it at the start.
        if first: settings = settings.rstrip("\n")+"\n\n[hotline]\n\nfirst_part=true\n"
        project.write_text(settings)
    elif args.edition == "demo":
        # Use the same opening and host, with the extended script and dialogue bank absent.
        # This deletion only affects the disposable Git archive in build/sources.
        for name in ["campaign","sound/campaign/vo"]:
            directory=stage/"game"/name
            if directory.exists():
                shutil.rmtree(directory)
        for test in (stage/"game/tests").glob("campaign*"):
            test.unlink()
    else:
        if not (stage/"game/campaign/campaign.gd").is_file():
            raise RuntimeError("Choose --edition demo for a revision before the extended shift.")
    print("Building",args.edition,rev,flush=True)
    # Inspect only the files in this edition's archive. Godot's import pass
    # can otherwise hide a missing sidecar, even in a clean staged build.
    if town:
        subprocess.run([sys.executable,root/"tools/town/qa/notes.py",rev],cwd=root,check=True)
        heard = root/"build/qa/town/heard.json"
        if args.tested and heard.is_file():
            # What the clumsy players have heard. They do not play again here.
            (stage/"build/qa/town").mkdir(parents=True,exist_ok=True)
            shutil.copy(heard,stage/"build/qa/town")
        subprocess.run([sys.executable,"tools/town/qa/story.py",*([] if args.draft else ["--release"])],cwd=stage,check=True)
    checker = stage/"tools/audio/inventory.py"
    if not checker.is_file():  # Snapshots from before the pre-import check.
        checker = root/"tools/audio/inventory.py"
    if not town:
        subprocess.run([sys.executable, checker, "--root", stage,
                        "--edition", args.edition], cwd=stage, check=True)
    # Each staged build owns its editor state and test saves. Only the
    # installed engine templates are shared across archive runs.
    settings = stage/"profile"
    templates=Path(os.environ.get("XDG_DATA_HOME",Path.home()/".local"/"share"))/"godot"/"export_templates"
    env = dict(os.environ,GODOT=args.engine)
    for name in ("data","config","cache"):
        path=settings/name
        path.mkdir(parents=True,exist_ok=True)
        env["XDG_"+name.upper()+"_HOME"]=str(path)
    if templates.is_dir():
        dest=settings/"data"/"godot"/"export_templates"
        dest.parent.mkdir(parents=True,exist_ok=True)
        dest.symlink_to(templates.resolve(),target_is_directory=True)
    target = stage/"build"
    if args.imported:
        # Godot compares every source with its hash and imports again what differs.
        shutil.copytree(args.imported/"imported",stage/"game"/".godot"/"imported")
    def godot(*arguments,log):
        path = target/(log+".log")
        with path.open("wb") as f:
            result=subprocess.run([args.engine,"--headless","--path","game",*arguments],cwd=stage,env=env,stdout=f,stderr=subprocess.STDOUT)
        output=path.read_text(errors="replace")
        if result.returncode or "ERROR:" in output or "Failed loading" in output:
            raise RuntimeError("Build failed in "+str(path)+"\n"+output[-3200:])
    if args.tested:
        target.mkdir(exist_ok=True)
        godot("--import",log="import")
        print("Stages not run here (--tested)",flush=True)
    elif town:
        # The old stages need the old files. They run on the whole tree, before anything is packed.
        target.mkdir(exist_ok=True)
        godot("--import",log="import")
        subprocess.run([sys.executable,"tools/town/qa/run.py"],cwd=stage,env=env,check=True)
    else: subprocess.run(["bash", "tools/qa/verify.sh"],cwd=stage,env=env,check=True)
    if args.edition=="extended":
        godot("-s","../tools/audio/test_audio.gd","--","--campaign",log="campaign-voice-bank")
    godot("-s","../tools/qa/notices.gd",log="licenses")
    hashes=[]
    for platform,folder,ext in [("Windows","windows","exe"),("Linux","linux","x86_64")]:
        build=target/folder
        build.mkdir(exist_ok=True)
        godot("--export-release",platform,log="export-"+folder)
        binary=build/("HighWaterHotline."+ext)
        pack=build/"HighWaterHotline.pck"
        assert binary.stat().st_size>10000000 and pack.stat().st_size>10000000
        with binary.open("rb") as f:
            assert f.read(2)==(b"MZ" if platform=="Windows" else b"\x7fE")
        readme=(stage/"docs"/("town/PLAY_FIRST.txt" if first else "town/PLAY.txt" if town else "PLAY.txt")).read_text()
        edition = ("Demo   /   The Wrong Time" if args.edition=="demo" else "Extended shift   /   Includes the opening demo")
        instructions=readme.replace("{executable}",binary.name).replace("{edition}",edition)+"\nRevision "+rev+"\n"
        if args.edition=="extended":
            instructions+="\n"+(stage/"docs"/"EXTENDED.txt").read_text()
        dest=out/(prefix+"-"+platform+"-x64.zip")
        temp=dest.with_suffix(".partial")
        with zipfile.ZipFile(temp,"w",zipfile.ZIP_DEFLATED,compresslevel=6) as z:
            z.write(binary, "HighWaterHotline/"+binary.name)
            z.write(pack, "HighWaterHotline/"+pack.name)
            z.writestr("HighWaterHotline/PLAY.txt",instructions)
            z.write(target/"ENGINE.txt","HighWaterHotline/Notices/ENGINE.txt")
            for license_file in (stage/"game/ui/fonts").glob("*.txt"):
                z.write(license_file, "HighWaterHotline/Notices/"+license_file.name)
            z.write(stage/"tools/map/fonts/OFL.txt","HighWaterHotline/Notices/Caveat-OFL.txt")
            z.write(stage/"tools/desk/skin_source.txt","HighWaterHotline/Notices/Hand-CC0.txt")
        with zipfile.ZipFile(temp) as z:
            assert z.testzip() is None
            assert len(z.namelist())>=8
        temp.replace(dest)
        with dest.open("rb") as f:
            hashes.append(hashlib.file_digest(f,"sha256").hexdigest()+"  "+dest.name)
        print(hashes[-1],flush=True)
    (out/(prefix+"-SHA256SUMS.txt")).write_text("\n".join(hashes)+"\n")
if __name__=="__main__":
    main()
