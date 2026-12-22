"""Which edges pass through another layer of cloth."""
import ctypes
import numpy as np
from hang import lib, d_, i_, pd, pi


def crossings(x, F, edge):
    x = d_(x)
    F = i_(F)
    e = i_(edge)
    h = np.zeros(len(e), np.uint8)
    lib.crossing(int(len(x)), pd(x), len(e), pi(e), len(F), pi(F), ctypes.c_double(.012),
            h.ctypes.data_as(ctypes.POINTER(ctypes.c_uint8)))
    return h.astype(bool)
