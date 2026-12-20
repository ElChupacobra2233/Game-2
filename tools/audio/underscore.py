"""Write short score cues for the extended night. No continuously looping music."""
from __future__ import annotations

import argparse
import numpy as np

import dsp as d
import field
from score import bowed, dip, felt, hz, key, put, tails

BANK = d.RES / "campaign/score"
ENDINGS = {
    "long_book": (33, [57, 64, 65, 69, 72, 71, 64, 57, 59]),
    "staffed": (29, [53, 60, 62, 55, 57, 52, 53, 45, 48]),
    "chorus": (32, [56, 63, 62, 68, 67, 66, 62, 63, 56]),
    "county_line": (26, [50, 57, 62, 60, 52, 58, 55, 54, 57]),
    "relief": (28, [52, 51, 59, 58, 56, 47, 51, 45, 46]),
    "low_count": (31, [55, 54, 49, 48, 47, 42, 41, 38, 36]),
    "lost_station": (34, [58, 57, 63, 51, 53, 45, 44, 41, 42]),
}


def canvas(seconds):
    return np.zeros((round(d.SR * seconds), 2))


def finish(out, fade=2.61):
    out = tails(out)
    t = np.arange(len(out))/d.SR
    for c in range(2):
        out[:, c] = d.band(out[:, c], 37, 5750)
    return d.master(out * d.ramp(t, .034, fade)[:,None], -21.3)


def coil(note, length):
    t = d.ticks(length)
    pitch = hz(note) * d.contour(t, .7, .993, 1.007)
    resonant = d.wave(t, pitch) + .73*d.wave(t, pitch*1.026)
    resonant += .19*d.wave(t, pitch*2.041) + .23*d.noise(t, hz(note)*.78, hz(note)*1.11)
    return resonant * d.ramp(t, length*.38, length*.62) * d.contour(t, 1.8, .23, .87)


def gate():
    out = canvas(32.7)
    for at, note, length, level in [(0,33,17,.42),(8,29,16,.41),(15,28,17,.47)]:
        put(out,bowed(note,length,.18),at,level,.05)
        put(out,bowed(note+12.23,length*.8),at+1.,level*.34,-.3)
    for i,at in enumerate([.4,1.3,2.2,4.,8.5,13.,15.7,16.6,21.1]):
        force = 1. if i in (0,3,6,8) else .58
        put(out,dip(1.35),at,.44*force,-.02)
        put(out,field.tap(d.ticks(.64),133,.094),at+.056,.044*force,d.random(-.56,.56))
    for at,note in [(2.5,45),(5.2,52),(13.2,53),(17.7,52),(22.1,46)]:
        put(out,felt(note,7.),at,.184,d.random(-.45,.45))
    put(out,coil(64,11.),12.41,.24,.5)
    put(out,key(64,4.8)[::-1],21.24,.093,-.35)
    return finish(out)


def antenna():
    out = canvas(35.76)
    for at,note,length in [(.1,38,16.),(6.,45,11.),(12.35,34,17.),(19.13,32,16.)]:
        put(out,bowed(note,length,.23),at,.28,d.random(-.32,.32))
    for i,note in enumerate([69,68.96,69.09,63,64.12,76,68,69,62]):
        put(out,coil(note,6.74),i*3.28,.23 if i%2 else .18,-.53 if i%2 else .47)
    for at,note in [(2.16,57),(7.26,60),(14.2,59),(19.37,58),(25.11,51)]:
        put(out,key(note,6.18),at,.104,.18)
    return finish(out)


def copies():
    out = canvas(39.34)
    for at, note in [(.2,32),(9.34,33),(18.69,28),(27.3,27)]:
        put(out,bowed(note,11.64),at,.33,-.05)
    for i,note in enumerate([56,63,64,59,57,56,61,63,50]):
        at = .94+i*2.73
        put(out,felt(note,5.5),at,.239,-.37)
        put(out,felt(note+.16,5.5),at+9.,.178,.37)
        if i%2:
            put(out,key(note+12,4.77)[::-1],at+4.24,.068,.29)
    return finish(out)


def inside():
    out = canvas(18.16)
    for at,note,length in [(.1,37,10.4),(4.78,36.67,11.68),(9.36,35.,7.66)]:
        put(out,coil(note,length),at,.32,.08)
    for at in [1.43,4.18,6.92,11.1]:
        put(out,dip(.92),at,.102,.0)
        put(out,dip(.51),at+.243,.05,.0)
    put(out,bowed(51,8.24,.32),3.51,.059,-.44)
    put(out,key(62,5.74)[::-1],6.3,.034,.54)
    return finish(out)


def surge():
    out = canvas(38.4)
    for i,note in enumerate([33,29,34,28]):
        at = i*8.25
        put(out,bowed(note,13.76),at,.37,.05)
        put(out,coil(note+19.07,10.46),at+1.01,.16,-.32)
        put(out,dip(1.34),at+1.5,.39,.0)
    for i,note in enumerate([57,64,65,64,63,57,52,51,45]):
        at = 1.27+i*3.64
        put(out,felt(note,7.5),at,.269,-.36 if i%2==0 else .36)
        if i in (0,2,5,6,8):
            put(out,key(note+12,5.71),at+.36,.085,.17)
    put(out,bowed(60,19.41,.23),16.47,.088,.37)
    return finish(out)


def risk(index):
    out = canvas(21.6)
    note = [29,33,28][index]
    put(out,bowed(note,20.86,.27),.08,.318,.0)
    put(out,bowed(note+18.92,16.2,.22),2.81,.092,.48)
    put(out,coil(note+31,11.26),5.76,.13,-.43)
    for j in range(9):
        at = 1.24 + j * 1.92 - .027*j*j
        put(out,dip(.97),at,.26+.021*j,0.)
        if j%3 == index:
            put(out,felt(note+12+index,4.15),at+.11,.136,.19)
        if index==2:
            put(out,dip(.74),at+.291,.172,-.09)
    return finish(out)


def revision(index):
    out = canvas(3.58)
    note = [52,53,51.08][index]
    put(out,key(note+12,1.39)[::-1],0.,.18,.28)
    put(out,key(note+11.73,2.38),1.11,.134,-.28)
    put(out,felt(note-12,2.6),.86,.26,-.08)
    put(out,dip(1.24),1.14,.39,.0)
    return finish(out, .83)


def trace(index):
    out = canvas(15.32)
    note = [35,30,33,31,28][index]
    put(out,bowed(note,14.63,.32),.16,.231,.11)
    put(out,coil(note+19.2,10.26),3.24,.147,-.32)
    freqs = [note+24,note+18,note+25]
    for i, f in enumerate(freqs):
        sound = key(f+index,4.96)
        put(out,sound[::-1] if i==1 else sound,.82+i*3.26,.057,d.random(-.46,.46))
    return finish(out)


def close(name):
    """Final notes depend on who survived and who handles the next call."""
    root, notes = ENDINGS[name]
    out = canvas(37.33)
    interval = {
        "long_book":7,"staffed":5,"chorus":1,"county_line":7,
        "relief":-1,"low_count":-6,"lost_station":-5
    }[name]
    for i, offset in enumerate([0,interval,0]):
        at = i*10.
        put(out,bowed(root+offset,15.92,.14),at,.285,.0)
        put(out,coil(root+12+offset+.034,13.94),at+1.,.148,-.34)
    for i,note in enumerate(notes):
        at = .71+i*3.27
        pan = d.random(-.36,.36)
        length = 6.64 if i<8 else 8.67
        if name in ("relief","lost_station"):
            put(out,key(note,length)[::-1],at,.173,pan)
            put(out,felt(note-12,3.85),at+.24,.091,-pan)
        else:
            put(out,felt(note,length),at,.24,pan)
        if name in ("long_book","chorus","staffed"):
            echo = 12 if name != "chorus" else 11.71
            put(out,key(note+echo,length),at+.37,.072,-pan)
        if name in ("low_count","chorus"):
            put(out,dip(2.3),at,.326,.0)
    for at in [1.47,10.47,19.47]:
        put(out,bowed(notes[int(at/9)],12.95,.21),at,.08,.49)
    return finish(out, 4.5)


SCORES = {"c2":gate, "c3":antenna, "c4":copies, "c5":inside, "c6":surge}
for family, fn, size in [("risk",risk,3),("revision",revision,3),("trace",trace,5)]:
    for k in range(size):
        SCORES[f"{family}{k}"] = lambda k=k, fn=fn: fn(k)
for ending in ENDINGS:
    SCORES["ending_"+ending] = lambda ending=ending: close(ending)

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("only", nargs="*")
    args = parser.parse_args()
    for name, build in SCORES.items():
        if args.only and name not in args.only:
            continue
        d.seed("Bellwether_"+name)
        track = build()
        d.write(BANK/f"{name}.ogg",track,.57)
        print(f"{name:26s} {len(track)/d.SR:.2f}s {np.max(abs(track)):.3f}", flush=True)
