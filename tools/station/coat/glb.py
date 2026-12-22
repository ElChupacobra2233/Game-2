"""Minimal glTF binary writer: one mesh, one surface."""
import json
import struct


def write(path, name, p, n, t, uv, col, f, uv2=None):
    blobs = []
    views = []
    acc = []
    off = 0

    def put(a, comp, kind, target, mm=False, norm=False):
        nonlocal off
        b = a.tobytes()
        b += b'\0' * (-len(b) % 4)
        views.append(dict(buffer=0, byteOffset=off, byteLength=len(b), target=target))
        q = dict(bufferView=len(views) - 1, componentType=comp, count=len(a), type=kind)
        if mm:
            q['min'] = [float(x) for x in a.min(0)]
            q['max'] = [float(x) for x in a.max(0)]
        if norm:
            q['normalized'] = True
        acc.append(q)
        blobs.append(b)
        off += len(b)
        return len(acc) - 1
    at = dict(POSITION=put(p.astype('<f4'), 5126, 'VEC3', 34962, True),
            NORMAL=put(n.astype('<f4'), 5126, 'VEC3', 34962), TANGENT=put(t.astype('<f4'), 5126, 'VEC4', 34962),
            TEXCOORD_0=put(uv.astype('<f4'), 5126, 'VEC2', 34962),
            COLOR_0=put((col.clip(0, 1) * 65535 + .5).astype('<u2'), 5123, 'VEC4', 34962, norm=True))
    if uv2 is not None:
        at['TEXCOORD_1'] = put(uv2.astype('<f4'), 5126, 'VEC2', 34962)
    idx = put(f.astype('<u4').reshape(-1, 1), 5125, 'SCALAR', 34963)
    d = dict(asset=dict(version='2.0', generator='coats.py'), scene=0, scenes=[dict(nodes=[0])],
            nodes=[dict(mesh=0, name=name)], meshes=[dict(name=name, primitives=[dict(attributes=at, indices=idx)])],
            accessors=acc, bufferViews=views, buffers=[dict(byteLength=off)])
    j = json.dumps(d, separators=(',', ':')).encode()
    j += b' ' * (-len(j) % 4)
    body = b''.join(blobs)
    out = struct.pack('<4sII', b'glTF', 2, 12 + 8 + len(j) + 8 + len(body)) + struct.pack('<I4s', len(j),
            b'JSON') + j + struct.pack('<I4s', len(body), b'BIN\0') + body
    open(path, 'wb').write(out)
    return len(out)
