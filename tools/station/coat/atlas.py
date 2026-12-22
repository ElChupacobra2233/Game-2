"""Where every panel lies on the shared sheet, in metres."""
import numpy as np
import cut
SIDE = 1.73


# panel: lower corner of its place on the sheet, mirrored or not
def places():
    P = cut.panels()
    o = {}

    def box(n):
        q = np.concatenate([np.asarray(c) for _, c in P[n]])
        return q.min(0), q.max(0)

    def put(n, at, flip=False):
        lo, hi = box(n)
        if flip:
            lo, hi = np.array([-hi[0], lo[1]]), np.array([-lo[0], hi[1]])
        o[n] = (np.array(at) - lo, flip)
        return at[0] + hi[0] - lo[0], at[1] + hi[1] - lo[1]
    g = .014
    x, y = put('back', (g, g), True)
    x1, y1 = put('front_r', (x + g, g))
    x2, y2 = put('front_l', (x1 + g, g))
    low = max(y, y1, y2) + g
    a, b = put('sleeve_l', (g, low), True)
    a2, b2 = put('sleeve_r', (a + g, low))
    a3, b3 = put('leaf', (a2 + g, low), True)
    a4, b4 = put('collar', (a2 + g, b3 + g), True)
    o['_free'] = (a2 + g, b4 + g, SIDE - g, SIDE - g)
    o['_extent'] = (max(x2, a3), max(b2, b4))
    return o
PLACES = places()


def sheet(panel, uv):
    """pattern point -> point on the sheet, 0..1"""
    o, f = PLACES[panel]
    q = np.asarray(uv, float) * np.array([-1. if f else 1., 1.])
    return (q + o) / SIDE


def pattern(panel, st):
    o, f = PLACES[panel]
    q = np.asarray(st, float) * SIDE - o
    return q * np.array([-1. if f else 1., 1.])
