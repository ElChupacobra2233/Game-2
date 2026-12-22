"""The two inner loops are C++. They are built once, without fused multiplies, so that a coat falls the same way on every
machine."""
import ctypes, subprocess
from pathlib import Path
HERE = Path(__file__).resolve().parent
KEEP = HERE.parents[2] / 'build/coats'


def load(name):
    source = HERE / (name + '.cpp')
    made = KEEP / (name + '.so')
    if not made.exists() or made.stat().st_mtime < source.stat().st_mtime:
        KEEP.mkdir(parents=True, exist_ok=True)
        subprocess.run(['g++', '-O3', '-march=x86-64-v3', '-ffp-contract=off', '-shared', '-fPIC', '-o', str(made),
                str(source)], check=True)
    return ctypes.CDLL(str(made))
