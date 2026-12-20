"""Direct the optional open line and the two halves of the visitor's performance."""
import numpy as np

import dsp as d
import equipment


def phrase(studio, speaker, words):
    raw = studio.take("phrase", {"speaker":speaker, "text":words})
    active = np.flatnonzero(abs(raw) > .0024)
    take = raw[max(0, active[0]-120):active[-1]+180]
    return d.norm(d.band(take, 97, 8980))*d.ramp(np.arange(len(take))/d.SR, .003, .009)


def visitor(studio, line, whisper):
    """A closed door filters the first phrase. The room goes away on 'home'."""
    front, back = line["text"].split(". ", 1)
    first = phrase(studio, line["speaker"], front + ".")
    last = phrase(studio, line["speaker"], back)
    if len(first) > 1.15*d.SR or len(last) > 1.55*d.SR:
        raise ValueError("Visitor phrase overlaps a timed gesture. Recheck mouth and chair positions.")
    far = .81*first + .36*whisper(first)
    far = d.band(far, 444, 2210, 4)
    far = d.wet(d.wet(far, .016, .2), .049, .19)
    close = .86*last + .31*whisper(last)
    close = d.band(close, 116, 7980)
    x = d.zero(4.20)
    d.add(x, d.master(far, -21.9, -6.), .175)
    # She covers the mouthpiece, silencing the return before the spindle moves.
    t = d.ticks(1.603)
    air = .28*d.noise(t, 338, 1212) + .38*d.noise(t, 961, 2710)
    d.add(x, air*d.ramp(t,.071,.342), .005, .013)
    cloth = d.ticks(.245)
    palm = d.noise(cloth, 113, 518) + .61*d.noise(cloth, 830, 1730)
    d.add(x, palm*d.ramp(cloth,.051,.122), 1.302, .014)
    equipment.hit(x, 1.427, .063, [143, 356, 697], .024, .2)
    # The live mixer plays the chair separately on the effects bus at 1.64.
    breath = d.ticks(.179)
    draw = d.noise(breath, 395, 887) + .59*d.noise(breath, 1390, 2595)
    d.add(x, draw*d.ramp(breath,.066,.097), 2.245, .019)
    d.add(x, d.master(close, -17.4, -4.), 2.445)
    return x


def window(studio, line, whisper):
    """One breath and a single warning, just above the long-line noise."""
    a, b = line["text"].split(". ", 1)
    first, last = [phrase(studio, line["speaker"], part) for part in (a + ".", b)]
    x = d.zero(4.17)
    for at, voice, level in [(.169, first, .94), (2.079, last, .82)]:
        t = np.arange(len(voice))/d.SR
        quiet = voice*.37 + .79*whisper(voice)
        distance = d.shape(t/t[-1], [0,.15,.48,.72,.94,1.], [.92,1.07,.87,.98,.71,.66])
        d.add(x, quiet*distance, at, level)
    s = d.ticks(.247)
    breath = d.noise(s, 360, 861) + .61*d.noise(s, 1250, 2940)
    d.add(x, breath*d.ramp(s, .093, .138), 1.706, .064)
    t = np.arange(len(x))/d.SR
    x = d.wet(d.band(x, 186, 4070, 3), .011, .057)
    x += d.noise(t, 851, 3370)*.015 + .017*d.wave(t,120)
    return d.master(x, -20.1, -5.)
