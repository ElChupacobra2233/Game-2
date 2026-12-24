#!/usr/bin/env python3
"""Reckons again how open the figures lie on what they rest on, without hanging a cloth.

    python3 tools/town/people/reopen.py [--write] [NAME ...]

Only the alpha of COLOR_0 in the .glb files changes. As a check the way it was reckoned before is
done as well: only where that gives what stands in the file is a corner changed. A few of the
figures were made over something else than ground() has for them, they differ in other places.
"""
import json
import struct
import sys
from pathlib import Path
from types import SimpleNamespace

import numpy as np

from finish import slab, visible
from hang import BEDS

ROOT = Path(__file__).resolve().parents[3]
TYPES = {5126: '<f4', 5123: '<u2', 5125: '<u4'}
WIDE = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}


def bed(which):
    x, z = BEDS[which]['x'], BEDS[which]['z']
    return slab(((x[0] + x[1]) / 2, -.15, (z[0] + z[1]) / 2), ((x[1] - x[0]) / 2, .15, (z[1] - z[0]) / 2))


def ground(name):
    """as make.py has it for this figure"""
    if name == 'gap' or name == 'wall_phone':
        return None                         # they stand in a door and hang on a wall
    if name.startswith('lying_'):
        return bed('motel' if name == 'lying_amos' else 'cot')
    if name.startswith('seated_'):
        return slab((0, -.03, 0), (.24, .03, .22))
    if name.startswith('cardigan_'):
        return slab((0, -.03, .02), (.21, .03, .21))
    if name == 'crouched_owen':
        return slab((0, -.05, 0), (.31, .05, .30))
    return slab((0, -.05, 0), (.8, .05, .8))


def reopen(path, write):
    raw = bytearray(path.read_bytes())
    size = struct.unpack('<I', raw[12:16])[0]
    d = json.loads(raw[20:20 + size])
    start = 28 + size

    def data(i):
        a = d['accessors'][i]; v = d['bufferViews'][a['bufferView']]
        return np.frombuffer(raw, TYPES[a['componentType']], a['count'] * WIDE[a['type']], start + v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, WIDE[a['type']])
    parts, colours, names = [], [], []
    for node in d['nodes']:
        for prim in d['meshes'][node['mesh']]['primitives']:
            at = prim['attributes']
            parts.append(SimpleNamespace(p=data(at['POSITION']).astype(float) + node.get('translation', [0, 0, 0]), n=data(at['NORMAL']).astype(float), f=data(prim['indices']).reshape(-1, 3).astype(int)))
            colours.append(data(at['COLOR_0'])); names.append(node['name'])
    on = ground(path.stem)
    if on is None:
        return
    before = [v[0] for v in visible(parts, on, sunk=False)]
    after = [v[0] for v in visible(parts, on)]
    off = max(np.abs(b - c[:, 3] / 65535.).max() for b, c in zip(before, colours))
    say = []
    for name, c, b, a in zip(names, colours, before, after):
        much = np.where(np.abs(b - c[:, 3] / 65535.) < .01, a - b, 0.)
        if (much > .02).any():
            say.append('%s %d of %d, up to +%.2f' % (name, (much > .02).sum(), len(a), much.max()))
        c[:, 3] = np.where(np.abs(much) > 1e-6, (a.clip(0, 1) * 65535 + .5).astype('<u2'), c[:, 3])
    print('%-22s file and reckoning differ by %.4f  %s' % (path.stem, off, '; '.join(say) or 'nothing sunk'), flush=True)
    if write and say:
        new = path.with_name(path.name + '.new')
        new.write_bytes(raw); new.chmod(path.stat().st_mode); new.replace(path)


if __name__ == '__main__':
    names = [a for a in sys.argv[1:] if not a.startswith('-')]
    for f in sorted((ROOT / 'game/town/people').glob('*.glb')):
        if not names or f.stem in names:
            reopen(f, '--write' in sys.argv)
