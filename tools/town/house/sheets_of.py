"""Finishes that only this house has: python tools/town/house/sheets_of.py"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2]/"kit"))
from sheets import *

HERE = Path(__file__).resolve().parents[3]/"game/town/house"


def bead():
    """Beaded boards under forty years of kitchen paint, eight of them on 66 cm."""
    s = Sheet(.66, 1.32, 1024, 2048, 19260411)
    wide = .0825
    x = np.broadcast_to(s.x % wide, s.shape)
    groove = np.exp(-(np.minimum(x, wide-x)/.0016)**2)
    bead_ = np.exp(-((x-.0085)/.0016)**2)
    roll = np.clip(1-((x-.0046)/.0032)**2, 0, 1)
    brush = s.noise(.010, .0010, .5, (1., 50.))+.5*s.noise(.03, .003, 1., (1., 20.))
    chip = fade(2.7, 2.95, s.noise(.05, .0025, 1.)+.5*s.noise(.4, .05, 1.5)+.35*roll)
    board = np.take(s.rng.normal(0, 1, 8), (np.broadcast_to(s.x, s.shape)//wide).astype(int) % 8)
    c = flat(s, 'a9b09a')*(1.+.018*brush+.025*board+.04*s.noise(.5, .05, 1.6))[..., None]
    c = cover(c, flat(s, '6f6a55'), .55*np.clip(groove+.7*bead_, 0, 1)*(.7+.3*unit(s.noise(.2, .01, 1.4))))
    c = cover(c, flat(s, '8a6a45'), chip)
    h = brush*.00002-.0024*groove-.0016*bead_+.0010*roll-chip*.0003
    save(HERE/"bead", s, c, np.clip(.40+.05*brush+.35*chip+.2*groove, .2, .95), h.astype(F), s.open(h, .002, .006))


def boards():
    """Fir floor of the parlor, varnished once, walked on since. Runs along Y."""
    s = Sheet(.83, 2.49, 1024, 3072, 19260412)
    wide = .083
    n = (np.broadcast_to(s.x, s.shape)//wide).astype(int) % 10
    x = np.broadcast_to(s.x % wide, s.shape)
    tone, pore = grain(s, .4, ring=.0045, knots=3)
    joint = np.exp(-(np.minimum(x, wide-x)/.0011)**2)
    ends = s.rng.uniform(0, 2.49, 10)[n]
    butt = np.exp(-(((np.broadcast_to(s.y, s.shape)-ends+1.245) % 2.49-1.245)/.0011)**2)
    shade = s.rng.normal(0, 1, 10)[n]
    scratch = fade(1.9, 2.6, s.noise(.02, .001, .6, (1., 14.)))
    c = lerp(rgb('4a2f1a'), rgb('80552e'), np.clip(tone+.10*shade, 0, 1)[..., None])
    c = c*(1.+.05*s.noise(.6, .05, 1.6))[..., None]
    c = cover(c, flat(s, '17110c'), .9*np.clip(joint+butt, 0, 1))
    c = cover(c, flat(s, '8d7350'), .30*scratch)
    h = tone*.00010-.0022*np.clip(joint+butt, 0, 1)-scratch*.00005+.0004*shade*0
    save(HERE/"boards", s, c, np.clip(.36+.10*unit(s.noise(.3, .01, 1.3))+.25*scratch+.4*joint, .15, .95), h.astype(F), s.open(h, .002, .006))


if __name__ == "__main__": bead(); boards()
