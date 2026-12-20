"""Recreate private desktop archives from an exact Git snapshot with matching Godot templates."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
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
    args = opts.parse_args()
    rev = git("rev-parse", "--verify", args.ref+"^{commit}")
    prefix = "HighWaterHotline-"+rev[:8]
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    stage = root/"build"/"sources"/rev
    if stage.exists():
        shutil.rmtree(stage)
    stage.mkdir(parents=True)
    subprocess.run(["git", "archive", rev, "-o", str(stage/"game.tar")], cwd=root,check=True)
    with tarfile.open(stage/"game.tar") as archive:
        archive.extractall(stage,filter="data")
    (stage/"game.tar").unlink()
    print("Building",rev,flush=True)
    subprocess.run(["bash", "tools/qa/verify.sh"],cwd=stage,check=True)
    target = stage/"build"
    def godot(*arguments,log):
        path = target/(log+".log")
        with path.open("wb") as f:
            result=subprocess.run([args.engine,"--headless","--path","game",*arguments],cwd=stage,stdout=f,stderr=subprocess.STDOUT)
        output=path.read_text(errors="replace")
        if result.returncode or "ERROR:" in output or "Failed loading" in output:
            raise RuntimeError("Build failed in "+str(path)+"\n"+output[-3200:])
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
        readme=(stage/"docs"/"PLAY.txt").read_text()
        instructions=readme.replace("{executable}",binary.name)+"\nRevision "+rev+"\n"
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
