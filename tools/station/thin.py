"""Take out the vertices nobody would miss.

A mesh arrives as positions, triangles and any number of attributes per vertex,
each with the error that may be made in it. One vertex at a time is drawn into
a neighbour as long as the old point still lies on the new faces, with the same
picture, tone and shading, within those limits. Seams and open edges only
shorten along themselves. Everything is done in rounds over the whole mesh, so
some hundred thousand triangles take seconds.
"""
import numpy as np


def _group(keys, count):
    """Order that brings equal keys together, and where each key starts."""
    order = np.argsort(keys, kind="stable")
    return order, np.searchsorted(keys[order], np.arange(count+1))


def _spread(start, count):
    """Indices start[i] .. start[i]+count[i]-1, one after another, and i for each."""
    owner = np.repeat(np.arange(len(count)), count)
    first = np.cumsum(count)-count
    return np.arange(len(owner))-np.repeat(first, count)+np.repeat(start, count), owner


def thin(p, t, marks, reach=.0004, rounds=40, turn=.35):
    """marks is a list of (values per vertex, error allowed). Returns the triangles kept."""
    p = np.asarray(p, float)
    t = np.asarray(t, np.int64).copy()
    a = np.concatenate([np.asarray(v, float).reshape(len(p), -1)/limit for v, limit in marks], 1)
    # Which columns belong to one mark: the error of a mark is a length.
    owner = np.concatenate([np.full(np.asarray(v).reshape(len(p), -1).shape[1], k) for k, (v, _) in enumerate(marks)])
    _, place = np.unique(np.round(p/2e-6).astype(np.int64), axis=0, return_inverse=True)
    place = place.reshape(-1)
    n = place.max()+1
    at = np.zeros((n, 3)); at[place] = p
    spent = np.zeros(n)
    for _ in range(rounds):
        c = place[t]
        t = t[(c[:, 0] != c[:, 1]) & (c[:, 1] != c[:, 2]) & (c[:, 2] != c[:, 0])]
        c = place[t]
        if not len(t): break
        # Edges between places, with the number of faces on each.
        one = np.concatenate([c[:, [0, 1]], c[:, [1, 2]], c[:, [2, 0]]])
        key = np.sort(one, 1)
        key = key[:, 0]*n+key[:, 1]
        edges, faces = np.unique(key, return_counts=True)
        ends = np.stack([edges//n, edges % n], 1)
        rim, knot = np.zeros(n, bool), np.zeros(n, bool)
        rim[ends[faces == 1]] = True
        knot[ends[faces > 2]] = True
        # Every way of drawing one end of an edge into the other.
        w = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
        w = np.concatenate([w, w[:, ::-1]])
        w = np.unique(w[:, 0]*len(p)+w[:, 1])
        w = np.stack([w//len(p), w % len(p)], 1)
        A, B = place[w[:, 0]], place[w[:, 1]]
        pair, back, copies = np.unique(A*n+B, return_inverse=True, return_counts=True)
        PA, PB = pair//n, pair % n
        used = np.unique(t)
        wedges = np.bincount(place[used], minlength=n)
        low = np.minimum(PA, PB)*n+np.maximum(PA, PB)
        shared = faces[np.searchsorted(edges, low)]
        good = (copies == wedges[PA]) & ~knot[PA] & ~knot[PB] & (~rim[PA] | (shared == 1))
        # The two ends may have no neighbour in common but those across the faces that go.
        both = np.concatenate([ends, ends[:, ::-1]])
        order, start = _group(both[:, 0], n)
        near = both[order, 1]
        idx = np.flatnonzero(good)
        i, o = _spread(start[PA[idx]], (start[1:]-start[:-1])[PA[idx]])
        x, b = near[i], PB[idx][o]
        k = np.minimum(x, b)*n+np.maximum(x, b)
        hit = np.searchsorted(edges, k)
        hit = (x != b) & (edges[np.minimum(hit, len(edges)-1)] == k)
        good[idx] = np.bincount(o[hit], minlength=len(idx)) == shared[idx]
        keep = good[back]
        w, back = w[keep], back[keep]
        if not len(w): break
        # Faces that stay with each corner once it has moved.
        corner = t.reshape(-1)
        order, start = _group(corner, len(p))
        i, o = _spread(start[w[:, 0]], (start[1:]-start[:-1])[w[:, 0]])
        spot = order[i]
        face, side = spot//3, spot % 3
        x, y = t[face, (side+1) % 3], t[face, (side+2) % 3]
        b = w[o, 1]
        stay = (place[x] != place[b]) & (place[y] != place[b])
        o, x, y, b = o[stay], x[stay], y[stay], b[stay]
        a0 = w[o, 0]
        P, X, Y, B3 = at[place[a0]], at[place[x]], at[place[y]], at[place[b]]
        old, new = np.cross(X-P, Y-P), np.cross(X-B3, Y-B3)
        lo, ln = np.linalg.norm(old, axis=1), np.linalg.norm(new, axis=1)
        flat = (old*new).sum(1) < np.cos(turn)*lo*ln
        thin_ = ln < 1e-3*np.maximum(((X-B3)**2).sum(1), ((Y-B3)**2).sum(1))
        # Where the old point falls on the new face.
        nn = np.maximum(ln*ln, 1e-24)
        d = P-B3
        v = (np.cross(d, Y-B3)*new).sum(1)/nn
        u = (np.cross(X-B3, d)*new).sum(1)/nn
        bary = np.stack([1-u-v, v, u], 1)
        inside = bary.min(1)
        m = len(w)
        bad = np.bincount(o, weights=(flat | thin_), minlength=m) > 0
        # The face that holds it, for each corner of the point that moves.
        rank = np.lexsort((-inside, o))
        first = np.ones(len(rank), bool)
        first[1:] = o[rank][1:] != o[rank][:-1]
        pick = rank[first]
        q = np.clip(bary[pick], 0, None)
        q /= q.sum(1, keepdims=True)
        spot = q[:, :1]*B3[pick]+q[:, 1:2]*X[pick]+q[:, 2:]*Y[pick]
        err = np.full(m, 9.)
        off = np.linalg.norm(spot-P[pick], axis=1)/reach
        seen = q[:, :1]*a[b[pick]]+q[:, 1:2]*a[x[pick]]+q[:, 2:]*a[y[pick]]-a[a0[pick]]
        for k in range(owner.max()+1): off = np.maximum(off, np.linalg.norm(seen[:, owner == k], axis=1))
        err[o[pick]] = off
        # A corner none of whose faces survive takes nothing with it.
        gone = np.bincount(o, minlength=m) == 0
        err[gone] = 0
        err[bad] = 9.
        cost = np.zeros(len(pair))
        np.maximum.at(cost, back, err)
        # Nothing disappears altogether.
        cost[np.bincount(back, weights=~gone, minlength=len(pair)) == 0] = 9.
        cost[~good] = 9.
        cost += spent[PA]
        open_ = np.flatnonzero(cost < 1.)
        if not len(open_): break
        # Best way for each point, then those that beat all their neighbours.
        order = open_[np.lexsort((((at[PA[open_]]-at[PB[open_]])**2).sum(1), np.round(cost[open_], 2)))]
        _, firsts = np.unique(PA[order], return_index=True)
        best = order[np.sort(firsts)]
        turn_ = np.full(n, len(best)+1)
        turn_[PA[best]] = np.arange(len(best))
        lowest = np.full(n, len(best)+1)
        np.minimum.at(lowest, both[:, 0], turn_[both[:, 1]])
        go = best[turn_[PA[best]] < lowest[PA[best]]]
        if not len(go): break
        spent[PB[go]] = np.maximum(spent[PB[go]], cost[go]*.5)
        take = np.zeros(len(pair), bool); take[go] = True
        move = np.arange(len(p))
        chosen = take[back]
        move[w[chosen, 0]] = w[chosen, 1]
        t = move[t]
    return t


def packed(t, *columns):
    """Drop the vertices no triangle asks for."""
    used, index = np.unique(t, return_inverse=True)
    return (index.reshape(-1, 3), *(np.asarray(c)[used] for c in columns))
