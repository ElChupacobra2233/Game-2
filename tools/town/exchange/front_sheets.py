"""The two finishes of the front that tools/kit does not have.

	python tools/town/exchange/front_sheets.py		# about a minute

front_wood is no tile: it is both doors as they hang, frame and sill with them, so
that the varnish can go where rain, feet and hands took it. WOOD says which part of
the front it covers. front_bark is a tile of old apple bark, 30 x 60 cm.
"""
from math import pi
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]/"kit"))
import numpy as np
from scipy import ndimage
import sheets as kit
from sheets import F, Sheet, cover, fade, grain, lerp, rgb, save, unit

OUT = HERE.parents[2]/"game"/"town"/"exchange"
kit.note = lambda *_: None			# The rooms know nothing of these two.
WOOD = (-.86, -.14, 1.72, 2.30)		# Left, foot, width, height in metres of the place.
STILE, RAILS = .160, ((.012, .247), (1.0, 1.125), (1.902, 2.067))


def wood():
    s = Sheet(WOOD[2], WOOD[3], 1536, 2048, 19510412, wrap=(False, False))
    x, y = s.x+WOOD[0], WOOD[1]+WOOD[3]-s.y
    X, Y = np.broadcast_to(x, s.shape), np.broadcast_to(y, s.shape)
    rng = s.rng
    up, upore = grain(s, .5, ring=.0036, knots=3)
    lie, lpore = grain(s, .5, ring=.0036, along="x")
    # Which board a point lies on. Every board is cut from another place of the tree.
    from_hinge = .78-abs(X)
    in_leaf = from_hinge > 0
    middle = in_leaf & (from_hinge > STILE) & (from_hinge < .773-STILE)
    rail = np.zeros(s.shape, bool); board = np.zeros(s.shape, int)
    for k, (a, b) in enumerate(RAILS):
        q = middle & (Y > a) & (Y < b); rail |= q; board[q] = 20+k+3*(X[q] > 0)
    head, sill = Y > 2.069, Y < .013
    rail |= head | sill; board[head] = 30; board[sill] = 31
    low = middle & (Y > .247) & (Y < 1.0)
    board[low] = 1+np.clip((from_hinge[low]-STILE)/.0755, 0, 5).astype(int)+6*(X[low] > 0)
    left = in_leaf & (from_hinge <= STILE); board[left] = 14+(X[left] > 0)
    right = in_leaf & (from_hinge >= .773-STILE); board[right] = 16+(X[right] > 0)
    board[~in_leaf & ~rail] = 18
    tone, pore = np.zeros(s.shape, F), np.zeros(s.shape, F)
    shade = np.zeros(s.shape, F)
    for k in np.unique(board):
        q = board == k
        roll = (int(rng.integers(0, s.shape[0])), int(rng.integers(0, s.shape[1])))
        across = k >= 20
        tone[q] = np.roll(lie if across else up, roll, (0, 1))[q]; pore[q] = np.roll(lpore if across else upore, roll, (0, 1))[q]
        shade[q] = rng.normal(0, .10)
    # How much weather a place has had. Rain comes from below, off the steps.
    broad = s.noise(.5, .05, 1.4)
    long_ = np.where(rail, s.noise(.05, .0016, .9, (9., 1.)), s.noise(.05, .0016, .9, (1., 9.)))
    crumbs = s.noise(.012, .0016, .7, (1., 2.2))
    spent = 1.02-1.12*fade(-.05, 1.50, Y)+.16*broad
    # Water stands on the rails under the panes and on the bottom rail.
    for a in (1.125, .247): spent += .42*np.exp(-np.maximum(0, abs(Y-a+.02)-.012)/.035)*middle
    spent += .30*np.exp(-abs(from_hinge-.773)/.025)*fade(1.3, .2, Y)
    limb = Y-(1.33+.36*(X+.78-.30))
    spent += .75*np.exp(-(limb/.055)**2)*((X < -.02) & in_leaf)
    spent -= .5*(~in_leaf | head)*fade(.3, .9, Y)
    loose = .42*long_+.30*crumbs
    bare = fade(.86, .93, spent+.24*loose)
    lifting = fade(.70, .86, spent+.24*loose)*(1-bare)
    # Hands: around the pull, along the free stile, on the lock.
    hand = np.exp(-(((X-.069)/.060)**2+((Y-.90)/.17)**2))+.6*np.exp(-(((X-.080)/.075)**2+((Y-1.27)/.13)**2))
    hand *= np.clip(.9+.25*s.noise(.05, .006, 1.2), 0, 1.3)
    water = fade(.26, .03, Y+.05*long_+.03*broad)*in_leaf
    for a in (.247, 1.0, 1.125): water = np.maximum(water, .55*fade(.045, .0, a-Y+.012*long_)*(Y < a)*middle)
    runs = fade(.9, 1.9, s.noise(.03, .003, .8, (1., 30.)))*fade(.2, 1., 1-abs(Y-.65)/.7)*in_leaf

    varnish = lerp(rgb("2e1d11"), rgb("63422a"), np.clip(tone*.95+shade, 0, 1)[..., None])
    varnish = cover(varnish, rgb("1b0f07"), pore*.65)*(1-.16*unit(broad))[..., None]
    raw = lerp(rgb("4f463a"), rgb("8e8069"), np.clip(tone*.9+.25*shade+.10*unit(long_), 0, 1)[..., None])
    raw = cover(raw, rgb("241d15"), np.clip(pore*.85, 0, 1))
    c = cover(varnish, rgb("957350"), lifting*.38)
    c = cover(c, raw, bare)
    c = cover(c, c*tuple_(.52, .44, .36), np.clip(runs*.6, 0, 1))
    c = cover(c, rgb("150e08"), np.clip(hand*.72, 0, .80))
    c = cover(c, rgb("17130d"), np.clip(water*.95, 0, .90))
    # Dirt in the corners of the panels.
    seams = np.minimum(abs(from_hinge-STILE), abs(from_hinge-.773+STILE))
    c = c*(1-.35*np.exp(-seams/.006)*middle)[..., None]
    rough = lerp(.36+.10*unit(broad)+.10*pore, .86, bare)
    rough = lerp(rough, .60, lifting*.6); rough = lerp(rough, .40, np.clip(hand, 0, .8)); rough = lerp(rough, .74, water*.8)
    edge = np.clip(bare-ndimage.gaussian_filter(bare, 1.6), 0, 1)
    h = (1-bare)*.00016+lifting*(.00013+.00010*crumbs)-pore*(.00005+.00016*bare)+tone*(.00002+.00015*bare)-edge*.00005
    save(OUT/"front_wood", s, c.astype(F), np.clip(rough, .15, .95), h.astype(F))


def tuple_(r, g, b): return kit.tint((r, g, b))


def bark():
    """Old apple: scales that lift at their edges, furrows that run along, lichen."""
    s = Sheet(.30, .60, 512, 1024, 19310501)
    plate, rim = s.cells(.026, (1., 2.3), .006)
    small, rim2 = s.cells(.009, (1., 1.8), .002)
    high = s.per_plate(plate)
    furrow = fade(.0052, .0004, rim+.0010*s.noise(.02, .002, .8))
    deep = fade(.9, 2.1, s.noise(.05, .004, 1.1, (1., 6.)))
    crack = fade(.0011, .0001, rim2)*(.4+.6*unit(s.noise(.06, .01, 1.)))
    fine = s.noise(.006, .0007, .6, (1., 2.5))
    lift = high*.0011*fade(.0, .010, rim)
    h = lift-furrow*.0030-deep*.0026-crack*.0006+fine*.00016+s.noise(.05, .008, 1.4)*.0004
    c = lerp(rgb("4a4035"), rgb("80746a"), np.clip(.35*high+.35*unit(fine)+.30*s.per_plate(small), 0, 1)[..., None])
    c = cover(c, rgb("5f3f28"), .38*fade(.80, .98, high+.08*fine)*fade(.001, .004, rim))		# Fresh under a scale that fell.
    c = cover(c, rgb("15110d"), np.clip(furrow*.80+deep*.75+crack*.40, 0, .92))
    grey = fade(1.15, 1.9, s.noise(.09, .006, 1.1))*fade(.0, .003, rim)*(1-deep)
    c = cover(c, rgb("858a78"), np.clip(grey*(.45+.3*fine), 0, .7))
    moss = fade(1.1, 2., s.noise(.12, .005, 1.1))*np.clip(furrow+deep+.25, 0, 1)
    c = cover(c, rgb("2b2f1a"), moss*.55)
    h = h+grey*(.0004+.0002*s.noise(.004, .001, .5))+moss*.0006
    save(OUT/"front_bark", s, c.astype(F), np.clip(.90-.06*unit(fine), .1, .97).astype(F), h.astype(F))


if __name__ == "__main__":
    for make in ([globals()[n] for n in sys.argv[1:]] or (wood, bark)): make()
