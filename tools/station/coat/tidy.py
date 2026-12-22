"""Pull layers apart that have poked through one another."""
import numpy as np
from scipy.sparse import coo_matrix, diags
from cross import crossings


def ring(c):
    a, b = c.edge.T
    A = coo_matrix((np.ones(2 * len(a)), (np.r_[a, b], np.r_[b, a])), (c.n, c.n)).tocsr()
    return A


def untangle(c, x, rounds=12, grow=2, quiet=False, hold=None):
    # the elbows are meant to be creased
    if hold is None:
        hold = np.ones(c.n)
        m = np.char.startswith(c.pn.astype(str), 'sleeve') & (np.abs(c.uv[:, 1] - .35) < .085)
        hold[c.part[m]] = 0.
    A = ring(c)
    d = np.asarray(A.sum(1)).ravel()
    W = diags(1 / d) @ A
    x = x.copy()
    n0 = None
    for r in range(rounds):
        h = crossings(x, c.face, c.edge)
        n = int(h.sum())
        n0 = n if n0 is None else n0
        if n < 6:
            break
        m = np.zeros(c.n)
        m[c.edge[h].ravel()] = 1
        for _ in range(grow + (r > 5)):
            m = np.maximum(m, (A @ m > 0) * 1.)
        soft = m.copy()
        for _ in range(2):
            soft = np.maximum(m, .5 * soft + .5 * (W @ soft))
        if hold is not None:
            soft = soft * hold
        for _ in range(6):
            x = x + (W @ x - x) * (.6 * soft)[:, None]
    if not quiet:
        print('   crossing', n0, '->', int(crossings(x, c.face, c.edge).sum()), flush=True)
    return x
