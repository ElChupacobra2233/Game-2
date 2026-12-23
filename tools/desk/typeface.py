"""Write a TrueType file from outlines, with as many forms of a letter as somebody's hand has.

Nothing but NumPy is needed. A glyph is its advance and its closed outlines in
units of one thousandth of the size. Every character has a first form. Those
that have more of them take turns: which one is written depends on the letter
before it and on the form that one had. So a word keeps its shape while more is
written behind it, and looks different in the next line. The features ss01 and
up begin a line with another form.
"""
import struct

import numpy as np


def simplify(points, tolerance):
    """Leave out what lies less than this from the line between its neighbours."""
    if len(points) < 3:
        return points
    along = points[-1]-points[0]
    if not along.any():
        mid = len(points)//2
        return np.vstack([simplify(points[:mid+1], tolerance)[:-1], simplify(points[mid:], tolerance)])
    off = points-points[0]
    error = np.abs(off[:, 0]*along[1]-off[:, 1]*along[0])/np.hypot(*along)
    n = error.argmax()
    if error[n] < tolerance:
        return points[[0, -1]]
    return np.vstack([simplify(points[:n+1], tolerance)[:-1], simplify(points[n:], tolerance)])


# Where the outline enters and leaves a square of four samples: the upper, the
# right, the lower and the left side. What is covered lies on its left.
WAYS = {1: [(3, 0)], 2: [(0, 1)], 4: [(1, 2)], 8: [(2, 3)], 3: [(3, 1)], 6: [(0, 2)], 12: [(1, 3)], 9: [(2, 0)],
    7: [(3, 2)], 14: [(0, 3)], 13: [(1, 0)], 11: [(2, 1)], 5: [(3, 0), (1, 2)], 10: [(0, 1), (2, 3)],
    21: [(1, 0), (3, 2)], 26: [(0, 3), (2, 1)]}


def outlines(cover, level):
    """The closed lines along which a picture has this level, as x and y."""
    over = cover > level
    high, wide = cover.shape
    kind = over[:-1, :-1]*1+over[:-1, 1:]*2+over[1:, 1:]*4+over[1:, :-1]*8
    middle = (cover[:-1, :-1]+cover[:-1, 1:]+cover[1:, 1:]+cover[1:, :-1])*.25 > level
    kind = kind+16*(((kind == 5) | (kind == 10)) & middle)
    onward = {}
    for r, c in zip(*np.nonzero((kind != 0) & (kind != 15))):
        sides = ((r, c, 0), (r, c+1, 1), (r+1, c, 0), (r, c, 1))
        for come, go in WAYS[int(kind[r, c])]:
            onward[sides[come]] = sides[go]

    def place(side):
        r, c, down = side
        a = cover[r, c]
        b = cover[r+1, c] if down else cover[r, c+1]
        t = (level-a)/(b-a)
        return (c, r+t) if down else (c+t, r)
    lines = []
    while onward:
        first = min(onward)
        at, line = first, []
        while at in onward:
            line.append(place(at))
            at = onward.pop(at)
        lines.append(np.array(line+line[:1]))
    return lines


def _glyph(contours):
    if not contours:
        return b""
    points = np.vstack(contours)
    low, high = points.min(0), points.max(0)
    ends = np.cumsum([len(c) for c in contours])-1
    out = struct.pack(">hhhhh", len(contours), *low, *high)+struct.pack(">%dH" % len(ends), *ends)+b"\0\0"
    steps = np.diff(points, axis=0, prepend=[[0, 0]])
    flags, sides = [], (bytearray(), bytearray())
    for step in steps:
        flag = 1
        for i, d in enumerate(int(v) for v in step):
            if d == 0:
                flag |= 16 << i
            elif abs(d) < 256:
                flag |= (2 << i) | ((16 << i) if d > 0 else 0)
                sides[i].append(abs(d))
            else:
                sides[i].extend(struct.pack(">h", d))
        flags.append(flag)
    return out+bytes(flags)+bytes(sides[0])+bytes(sides[1])


def _single(pairs):
    """One glyph for another."""
    pairs = sorted(pairs)
    return struct.pack(">HHH", 2, 6+2*len(pairs), len(pairs))+b"".join(struct.pack(">H", b) for _, b in pairs)+_these([a for a, _ in pairs])


def _these(glyphs):
    """A coverage table, in runs."""
    runs = []
    for g in sorted(glyphs):
        if runs and runs[-1][1] == g-1: runs[-1][1] = g
        else: runs.append([g, g])
    out, n = struct.pack(">HH", 2, len(runs)), 0
    for a, b in runs:
        out += struct.pack(">HHH", a, b, n)
        n += b-a+1
    return out


def _after(before, any_form, lookup):
    """Behind one of these a glyph is changed by that lookup."""
    first, second = _these(before), _these(any_form)
    head = 2+2+2+2+2+2+2+4
    return struct.pack(">HHHHHHHHH", 3, 1, head, 1, head+len(first), 0, 1, 0, lookup)+first+second


def _table(entries, head=b""):
    """Entries behind their offsets."""
    at = len(head)+2+2*len(entries)
    out = head+struct.pack(">H", len(entries))
    for e in entries:
        out += struct.pack(">H", at)
        at += len(e)
    return out+b"".join(entries)


def _turns(forms, kind_of):
    """GSUB. Each block of forms holds the same characters in the same order."""
    count, size, kinds = len(forms), len(forms[0]), max(kind_of)+1
    every = [g for block in forms for g in block]
    lookups = [(1, [_single(zip(forms[0], forms[k]))]) for k in range(1, count)]
    first = len(lookups)+1
    chain = []
    for state in range(count):
        for kind in range(kinds):
            before = [forms[state][i] for i in range(size) if kind_of[i] == kind]
            chain.append(_after(before, every, first+(state+1+kind) % count))
    lookups.append((6, chain))
    for k in range(count):
        lookups.append((1, [_single((g, forms[k][i % size]) for i, g in enumerate(every))]))
    body = _table([_table(parts, struct.pack(">HH", kind, 0)) for kind, parts in lookups])
    names = [(b"calt", count-1)]+[(b"ss%02d" % k, k-1) for k in range(1, count)]
    at = 2+6*len(names)
    features, tail = struct.pack(">H", len(names)), b""
    for tag, n in names:
        features += tag+struct.pack(">H", at+len(tail))
        tail += struct.pack(">HHH", 0, 1, n)
    features += tail
    system = struct.pack(">HHHHH", 4, 0, 0, 0xffff, len(names))+struct.pack(">%dH" % len(names), *range(len(names)))
    scripts = struct.pack(">H", 2)+b"DFLT"+struct.pack(">H", 14)+b"latn"+struct.pack(">H", 14)+system
    at = 10
    return struct.pack(">HHHHH", 1, 0, at, at+len(scripts), at+len(scripts)+len(features))+scripts+features+body


def _characters(mapping):
    runs = []
    for code in sorted(mapping):
        if runs and runs[-1][1] == code-1 and mapping[code]-code == runs[-1][2]: runs[-1][1] = code
        else: runs.append([code, code, mapping[code]-code])
    runs.append([0xffff, 0xffff, 1])
    n = len(runs)
    log = n.bit_length()-1
    body = struct.pack(">HHHH", 2*n, 2 << log, log, 2*n-(2 << log))
    body += b"".join(struct.pack(">H", r[1]) for r in runs)+b"\0\0"+b"".join(struct.pack(">H", r[0]) for r in runs)
    body += b"".join(struct.pack(">H", r[2] & 0xffff) for r in runs)+b"\0\0"*n
    sub = struct.pack(">HHH", 4, 6+len(body), 0)+body
    return struct.pack(">HH", 0, 2)+struct.pack(">HHI", 0, 3, 20)+struct.pack(">HHI", 3, 1, 20)+sub


def _names(words):
    entries, store = [], b""
    for n in sorted(words):
        entries.append(struct.pack(">HHHHHH", 3, 1, 0x409, n, 2*len(words[n]), len(store)))
        store += words[n].encode("utf-16-be")
    return struct.pack(">HHH", 0, len(entries), 6+12*len(entries))+b"".join(entries)+store


def write(path, glyphs, mapping, forms, kind_of, family, version, ascent, descent, made):
    """GLYPHS are pairs of an advance and outlines, the first one stands for what is missing."""
    count = len(glyphs)
    glyphs = [(int(wide), [np.rint(c).astype(int) for c in lines]) for wide, lines in glyphs]
    data, places = b"", [0]
    for _, lines in glyphs:
        one = _glyph(lines)
        data += one+b"\0"*(-len(one) % 4)
        places.append(len(data))
    full = [np.vstack(lines) for _, lines in glyphs if lines]
    low = np.min([p.min(0) for p in full], 0)
    high = np.max([p.max(0) for p in full], 0)
    left = [int(np.vstack(lines)[:, 0].min()) if lines else 0 for _, lines in glyphs]
    widest = max(w for w, _ in glyphs)
    most = max(len(p) for p in full), max(len(lines) for _, lines in glyphs)
    codes = sorted(mapping)
    tables = {
        b"OS/2": struct.pack(">HhHHH10hh10sIIII4sHHHhhhHHIIhhHHH", 4, round(np.mean([w for w, _ in glyphs])), 400, 5, 0,
            650, 700, 0, 140, 650, 700, 0, 480, 50, 260, 0, b"\0"*10, 1, 0, 0, 0, b"    ", 64, codes[0], codes[-1],
            ascent, -descent, 0, ascent, descent, 1, 0, 480, 680, 0, 32, 2),
        b"cmap": _characters(mapping),
        b"glyf": data,
        b"head": struct.pack(">IIIIHHqqhhhhHHhhh", 0x10000, round(version*65536), 0, 0x5f0f3cf5, 3, 1000, made, made, *low, *high, 0, 8, 2, 1, 0),
        b"hhea": struct.pack(">IhhhHhhhhhhhhhhhH", 0x10000, ascent, -descent, 0, widest, int(min(left)), 0, int(high[0]), 1, 0, 0, 0, 0, 0, 0, 0, count),
        b"hmtx": b"".join(struct.pack(">Hh", w, l) for (w, _), l in zip(glyphs, left)),
        b"loca": struct.pack(">%dI" % len(places), *places),
        b"maxp": struct.pack(">IHHHHHHHHHHHHHH", 0x10000, count, *most, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0),
        b"name": _names({1: family, 2: "Regular", 3: "%s %.1f" % (family, version), 4: family, 5: "Version %.1f" % version, 6: family.replace(" ", "")}),
        b"post": struct.pack(">IIhhIIIII", 0x30000, 0, -100, 50, 0, 0, 0, 0, 0),
        b"GSUB": _turns(forms, kind_of),
    }

    def total(block):
        return int(np.frombuffer(block+b"\0"*(-len(block) % 4), ">u4").sum(dtype=np.uint64) & 0xffffffff)
    n = len(tables)
    log = n.bit_length()-1
    head = struct.pack(">IHHHH", 0x10000, n, 16 << log, log, 16*n-(16 << log))
    at, body, where = 12+16*n, b"", 0
    for tag in sorted(tables):
        if tag == b"head": where = at+len(body)
        head += tag+struct.pack(">III", total(tables[tag]), at+len(body), len(tables[tag]))
        body += tables[tag]+b"\0"*(-len(tables[tag]) % 4)
    whole = bytearray(head+body)
    whole[where+8:where+12] = struct.pack(">I", (0xb1b0afba-total(bytes(whole))) & 0xffffffff)
    path.write_bytes(whole)
