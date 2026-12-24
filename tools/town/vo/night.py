"""Record the spoken lines of the new night, straight from docs/town/night.txt.

    venv/bin/python night.py out                      every line that is new or has changed
    venv/bin/python night.py out 1 2                  only these parts of the night
    venv/bin/python night.py out --who Voice Kit      only what these two say
    venv/bin/python night.py out owen_ kit_first      only scenes whose names begin like this
    venv/bin/python night.py casting --casting        one sample of each new voice

Every line becomes out/t_<scene>_<number>.ogg, counted from 0 as in the script, sounds included.
The channel is part of the recording, a closed door too. The game plays the files as they are.
out/takes.json says for each of them when the last word ends ("said") and where the voice rests
("rests"), in seconds.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import re
import sys
import time
import zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.dont_write_bytecode = True
from say import MODELS, PROJECT, actors, inspect, mix, open_studio, praat  # First, it finds the project's tools.

import numpy as np
import onnxruntime
import parselmouth as pm
from parselmouth.praat import call
from scipy import ndimage, signal

import campaign
import dsp as d
import opening
import wire

SCRIPT = PROJECT / "docs/town/night.txt"

# Speed and blend of the new people. Voice and Kit are one man to the ear.
KIT = actors.ACTORS["Kit"][1]
CAST = {
    "Voice": (.93, KIT),
    "Kit": (.96, KIT),
    "Owen": (.88, {"af_heart": .46, "af_nicole": .22, "af_sky": .32}),
    "Alice": (.97, {"af_sarah": .41, "bf_emma": .33, "af_river": .26}),
    "Sol": (.93, {"am_liam": .46, "am_eric": .31, "am_onyx": .23}),
    "Dell": (1.03, {"am_adam": .47, "am_santa": .30, "am_fenrir": .23}),
    "Woman": (.90, {"af_nicole": .58, "af_aoede": .42}),
    "Child": (.92, {"af_heart": .46, "af_nicole": .22, "af_sky": .32}),
    "Tomas": (.92, {"em_alex": .38, "am_michael": .36, "am_echo": .26}),
    "Joe": (1.06, {"am_liam": .60, "am_adam": .40}),
    "Manny": (.94, {"am_onyx": .44, "em_santa": .31, "am_michael": .25}),
}
# How much smaller the mouth and throat are than those of the reader.
SIZE = {"Owen": 1.17, "Child": 1.17, "Alice": 1.03, "Joe": 1.15, "Manny": .95}
actors.ACTORS.update({who: (speed / SIZE.get(who, 1.), blend) for who, (speed, blend) in CAST.items()})

# What the reader gets wrong, spelled the way it has to sound.
SPELLING = {
    "Vega": "Vayga", "Amos": "Aimus", "Loomis": "Loomiss", "Tomás Ríos": "Tomas Reeohss", "Romero": "Rohmero",
    r"\bhon\b": "hun", "rabbit live": "rabbit liv", "used to it": "yoost to it",
    "made it in to": "made it in, to", "It says me": "It says, me",
    "I'm not lying": "I'm nott lying",  # He leans on that word.
    "oh oh oh nine": "oh. Oh. Oh. Nine", "road's under all": "road's under, all",  # So that they can be counted.
}
# A few lines have a pace, a share of the melody, a register and a lowest note of their own, some also a note to end on.
OWN = {
    "t_owen_told_0": (1.08, 1., 1.04, -4.),  # Friendly, a little pleased, and no darker than anything before it.
    "t_owen_way_0": (1.16, .95, 1.02, -4.5),  # Quick, ordinary, kind.
    "t_intro_room_1": (1.1, .95, 1.03, -4.5),  # In passing, as if it were nothing.
    "t_intro_light_0": (.95, .6, 1., -3.5),  # Plain and close. It also stands alone in silence, in the last scene.
    "t_intro_there_0": (.95, 1., 1.03, -3.5),  # He is pleased. So does this one.
    "t_owen_go_0": (.96, .8, 1., -5.),  # Calm. He takes his time over the first word.
    "t_line_hold_4_0": (.9,),
    # Next door, low, to somebody who has come up behind them. Nobody is frightened.
    "t_room_owen_0": (.95, 1., 1., -5., 4.),  # He really wants to know.
    "t_room_alice_0": (1., 1., .97, -5.),  # Friendly, and quite clear in her head.
    "t_room_ora_0": (.95, 1., .97, -5., 2.),  # Kind. She waits for the answer.
    "t_room_sol_0": (.95, .7, .96, -4.5),  # Dry.
    "t_room_dell_0": (.96, 1.1, .96),  # Stubborn, he goes all the way down.
    "t_room_lyle_0": (1., .75, .98, -4.5),  # A plain fact.
}
# The word somebody leans on where the reader does not: the second it is spoken at, and semitones.
LEAN = {"t_room_ora_0": (.87, 3.4)}
# How much air there is in a low voice.
AIR = {"Dell": .035, "Sol": .05, "Lyle": .03}
# Close and quiet, the lights have just gone out.
QUIET = {"t_intro_light_0", "t_intro_there_0"}
# A smile draws the lips back, and the mouth gets a little shorter.
SMILE = {"t_intro_there_0": 1.035}
# Names, numbers and places that were misheard. Every sentence is read alone and ends with its last sound.
CLEAR = {f"t_{key}" for key in """school_roll_7 tape_school_1 walk_owen_0 walk_ora_0 kit_first_0 kit_last_0 kit_second_1
    court_2_0 count_five_0 school_find_2_0 line_hold_4_0 intro_first_2
    intro_room_0 intro_speaker_1_0 intro_notyet_1 intro_notyet_2 desk_owen_b_0 desk_cable_0 desk_sheet_1_0
    catwalk_there_0 house_there_3_0 shed_2_0 six_2_0 pin_wrong_0 dell_pin_1_0 ride_school_0 ride_ora_out_0
    school_everybody_0 sheet_full_1 out_you_2_0
    walk_lost_owen_1 walk_lost_alice_1 walk_lost_ora_1""".split()}
# Seconds between two sentences, where a line has pauses of its own.
RESTS = {"t_intro_room_1": (.30,), "t_owen_go_0": (1.05, .62, .80), "t_kit_second_0": (.15, .15, .15, .42, .42, .42)}
# Seconds between two sentences.
PAUSE = {"Voice": .58, "Owen": .44, "Lyle": .42, "Alice": .36, "Tomas": .36}
LEVEL = -16.5  # Of the speech itself, as in the recordings the game already has.


def script(path=SCRIPT):
    """Yield every line with its id. Sounds and old recordings are counted, but not spoken."""
    scene = channel = part = None
    parts = 0
    for row in path.read_text(encoding="utf-8").splitlines():
        row = row.strip()
        if row.startswith("########"):
            parts += 1
            part = str(parts)
        elif row.startswith("=="):
            scene, channel = (piece.strip() for piece in row[2:].split("|"))
            number = 0
        elif row and not row.startswith("#"):
            spoken = re.fullmatch(r"(\w+)(?: \((\w+)\))?(?: \[(\w+)\])?: (.+)", row)
            child = re.fullmatch(r"\[.*\] “(Here\.)” \| (here_left|here_last)", row)
            if spoken and spoken[1] not in actors.ACTORS:
                raise SystemExit(f"{scene}: nobody is called {spoken[1]}")
            if not spoken and not row.startswith(("[", "= ")):
                raise SystemExit(f"{scene}: what is this? {row}")
            who, delivery, own, text = (spoken.groups() if spoken else ("Child", child[2], None, child[1]) if child
                                        else (None,) * 4)
            if who:
                yield {"id": f"t_{scene}_{number}", "part": part, "speaker": who, "text": text,
                       "delivery": delivery or "", "channel": own or channel}
            number += 1


def spoken(line):
    text = line["text"]
    for word, sound in SPELLING.items():
        text = re.sub(word, sound, text)
    return text


# The voice

def loudness(x, seconds=.02):
    return np.sqrt(ndimage.uniform_filter1d(x * x, round(seconds * d.SR)).clip(1e-12))


def edges(x, floor=.012):
    """Where the speech begins and ends."""
    level = loudness(x)
    on = np.flatnonzero(level > floor * np.percentile(level, 95))
    return on[0], on[-1] + 1


def stops(x):
    """Where the voice rests inside the line."""
    level = loudness(x)
    quiet = level < .03 * np.percentile(level, 95)
    marks = np.flatnonzero(np.diff(np.concatenate(([0], quiet, [0]))))
    return [(start, end) for start, end in zip(marks[::2], marks[1::2])
            if end - start > .15 * d.SR and start > 0 and end < len(x)]


def read(studio, scene, line, words):
    """Every full stop is meant. Where the reader runs through one, each sentence is read alone."""
    who = line["speaker"]
    texts = re.split(r"(?<=[.?!]) ", words)
    asks = [wants_answer(line, text) for text in texts]
    clear, alone = line["id"] in CLEAR, line["id"] in CLEAR or line["id"] in RESTS
    if not any(asks) and not alone and (who != "Voice" or len(texts) == 1):
        whole = studio.take(scene, dict(line, say=words))
        if len(stops(whole)) >= len(texts) - 1:
            return whole
    out = []
    rests = RESTS.get(line["id"], ()) + (PAUSE.get(who, .31),) * len(texts)
    for text, asking, rest in zip(texts, asks, rests):
        x = (question(studio, line, text) if asking else closed(studio, line, text) if clear
             else studio.take(scene, dict(line, say=text)))
        start, end = edges(x)
        x = x[max(0, start - round(.03 * d.SR)):end + round(.05 * d.SR)]
        out += [x * d.ramp(np.arange(len(x)) / d.SR, .012, .045), d.zero(rest)]
    return np.concatenate(out[:-1])


def wants_answer(line, text):
    """A yes or a no. The trainer never goes up, he knows the answer, and a whisper has no pitch."""
    return (text.endswith("?") and not re.match(r"(Who|What|Where|When|Why|How|Which)", text)
            and line["speaker"] != "Voice" and not breathed(line))


def breathed(line):
    return line["speaker"] in ("Owen", "Woman") and line["delivery"] == "whisper"


def timed(studio, line, text):
    """The reading together with the moments at which its sounds begin and end."""
    _, speed, blend = actors.performance("c2_", line)
    voice = sum(studio.tts.voices[name] * share for name, share in blend.items())
    x, _, sounds = studio.tts.create_timed(text, voice, speed=speed, lang="en-us", sentence_pause=0.)
    return x.astype(float), sounds


def closed(studio, line, text):
    """One sentence that ends with its last sound. The reader likes to let a hiss or a hum follow, and swallows a t."""
    x, sounds = timed(studio, line, text)
    sounds = [sound for sound in sounds if sound.phoneme not in "ˈˌː.,?!… "]
    first, last = sounds[0], sounds[-1]
    t = np.arange(len(x)) / d.SR
    pitch = pm.Sound(x, d.SR).to_pitch_ac(time_step=.005, pitch_floor=62., pitch_ceiling=480.)
    sung = pitch.xs()[pitch.selected_array["frequency"] > 0]
    if first.phoneme == "f":  # He hums it like a v. Air instead, and as much of it as survives the line.
        level = loudness(d.band(x, 80, 1000))
        vowel = t[np.argmax(level > .5 * level.max())]
        front = np.interp(t, [vowel - .035, vowel + .005], [1., 0.])
        lips = d.noise(t, 900, 7000) * d.shape(t, [0., max(.01, vowel - .11), vowel - .03, vowel + .01], [0., .4, 1., 0.])
        x = x * (1. - front) + .4 * shade(x, [700., 1400.], [-50., 0.]) * front + .17 * level.max() * lips
    if last.phoneme in "ptk":
        level = loudness(x)
        level[t > last.start] = 0.
        peak = np.argmax(np.where(t > last.start - .22, level, 0.))
        shut = t[peak + np.argmax(level[peak:] < .45 * level[peak])]  # The mark comes late, the vowel is over before it.
        loud = np.sqrt(np.mean(x[(t > shut - .10) & (t < shut)]**2))
        x = x[:round(shut * d.SR)] * np.interp(t[:round(shut * d.SR)], [shut - .014, shut], [1., 0.])
        s = d.ticks(.075)
        low, high, much = {"p": (450, 2300, .30), "t": (1900, 5200, .55), "k": (1300, 3600, .36)}[last.phoneme]
        puff = d.noise(s, low, high) * np.exp(-s / .017) * d.ramp(s, .001, .03)
        if line["speaker"] == "Voice":  # He never hisses.
            low, high, much = 2300, 6200, .273
        return np.concatenate((x, d.zero(.062), puff * much * loud))
    if last.phoneme in "szʃʒfθ":
        hiss = loudness(d.band(x, 1700, 8000))
        peak = np.argmax(np.where(t > last.start - .16, hiss, 0.))
        over = t[min(len(t) - 1, peak + np.argmax(np.append(hiss[peak:], 0.) < .3 * hiss[peak]))]
        thin = shade(x, [350., 900.], [-50., 0.])
        away = np.interp(t, [t[peak] - .02, t[peak] + .02], [0., 1.])
        return (x * (1. - away) + thin * away) * np.interp(t, [over, over + .045], [1., 0.])
    after = sung[-1] - .012
    dull = shade(x, [700., 1700.], [0., -50.])
    away = np.interp(t, [after, after + .016], [0., 1.])
    return (x * (1. - away) + dull * away) * np.interp(t, [after + .03, after + .13], [1., 0.])


def question(studio, line, text):
    """The reader lets a question fall. Before an "or" he has to stay up, and there he is cut off."""
    for more in (", or what?", "... or what?"):
        x, spoken = timed(studio, line, text[:-1] + more)
        mark = [sound for sound in spoken if sound.phoneme in ",…."][-1]
        start, end = round((mark.start - .04) * d.SR), round((mark.end + .06) * d.SR)
        level = loudness(x) / np.percentile(loudness(x), 95)
        quiet = np.flatnonzero(level[start:end] < .03)
        if len(quiet):
            return rise(x[:start + quiet[0] + round(.03 * d.SR)])
    return rise(studio.take("c2_", dict(line, say=text)))  # He ran on into the "or".


def tune(x, change, reach=.7):
    """Hand the melody to somebody, as times and frequencies, and sing what comes back."""
    hz = pm.Sound(x, d.SR).to_pitch_ac(time_step=.01, pitch_floor=62., pitch_ceiling=480.).selected_array["frequency"]
    if np.count_nonzero(hz) < 8:
        return x
    low, high = np.percentile(hz[hz > 0], (25, 75))  # Everybody has a range of his own.
    sound = call(pm.Sound(x, d.SR), "To Manipulation", .008, max(62., reach * low), 1.9 * high)
    tier = call(sound, "Extract pitch tier")
    points = [(call(tier, "Get time from index", i + 1), call(tier, "Get value at index", i + 1))
              for i in range(call(tier, "Get number of points"))]
    if len(points) < 8:
        return x
    at, hz = np.array(points).T
    call(tier, "Remove points between", 0, len(x) / d.SR + 1)
    for point in zip(at, change(at, hz)):
        call(tier, "Add point", *point)
    call([tier, sound], "Replace pitch tier")
    return d.add(np.zeros_like(x), call(sound, "Get resynthesis (overlap-add)").values[0])


def melody(x, share, register=1., lowest=-99.):
    """Keep a share of the ups and downs, move the whole voice up or down, end no lower than this (in semitones)."""
    def change(at, hz):
        middle = np.exp(np.mean(np.log(hz)))
        steps = 12 * np.log2(hz / middle) * share
        steps = np.where(steps < lowest, lowest + .2 * (steps - lowest), steps)
        return middle * register * 2**(steps / 12)
    return tune(x, change, .7 if lowest < -90 else .5)  # The lowest notes are the ones to be lifted.


def rise(x, by=3.2):
    """Whoever wants a yes or a no goes up at the end."""
    def change(at, hz):
        middle, end = np.exp(np.mean(np.log(hz))), np.median(hz[-6:])
        goal = middle * 2**(by / 12)
        if end >= goal:
            return hz
        turn = np.interp([at[-1] - .34, at[-1] - .20], at, hz)
        low = min(turn[1], middle * 2**(-1.2 / 12))
        last = at >= at[-1] - .34
        hz[last] = np.exp(np.interp(at[last], at[-1] - np.array([.34, .20, .09, 0.]),
                                    np.log([turn[0], low, (low * goal)**.5, goal])))
        return hz
    return tune(x, change)


def lean(x, second, by):
    """Put weight on the word that is spoken at this moment."""
    x = tune(x, lambda at, hz: hz * 2**(by / 12 * np.exp(-((at - second) / .085)**2)))
    return x * d.db(1.5 * np.exp(-((np.arange(len(x)) / d.SR - second) / .11)**2))


def steady(x, *manner):
    """He keeps the same distance, the same tone and all the time in the world."""
    x = melody(x, *(manner or (.74,)))
    level = loudness(x, .09)
    even = (level / np.percentile(level, 80)).clip(.12, None)**-.34
    x = x * ndimage.gaussian_filter1d(even, .03 * d.SR)
    return x + .30 * d.band(x, 150, 420)  # Close to the ear.


def shade(x, hz, gain):
    """More of this and less of that, and nothing moves in time."""
    f = np.fft.rfftfreq(len(x), 1. / d.SR).clip(20.)
    return np.fft.irfft(np.fft.rfft(x) * d.db(np.interp(np.log(f), np.log(hz), gain)), len(x))


def low(x, air):
    """Under the breath. The voice gives less, so the top of it goes first, and air comes in."""
    breath = d.noise(np.arange(len(x)) / d.SR, 1500, 5800) * loudness(x, .012)
    return shade(x, [90., 260., 900., 2200., 5200.], [1., 2., 0., -3., -4.5]) + air * breath


def hushed(x, voiced=.03):
    """Air only. Without the voice a mouth has hardly anything below 600 Hz."""
    air = d.band(mix.whisper(x), 620, None)
    return voiced * d.norm(x) + d.norm(air + .5 * d.band(air, 1900, None, 1))


def shiver(x):
    """Cold gets into the breath first, then into the vowels."""
    t = np.arange(len(x)) / d.SR
    bout = d.contour(t, 1.4, 0., 1.)**2
    x = x * (1. + (.05 + .17 * bout) * d.wave(t, d.contour(t, 3., 7.6, 10.8)))
    campaign.intake(x, .30, .92)
    return x


def aged(x):
    t = np.arange(len(x)) / d.SR
    slow = np.interp(np.arange(len(x)) + 9.5 * d.wave(t, 5.1) * d.contour(t, 1.3, .3, 1.), np.arange(len(x)), x)
    dry = d.noise(t, 900, 3400) * loudness(slow, .012)
    return slow * (1. + .085 * d.wave(t, 5.1, .7)) + .10 * dry


def hush():
    """The sound itself, which no spelling gives."""
    t = d.ticks(.74)
    x = d.noise(t, 1900, 7400) + .9 * d.noise(t, 2300, 3300) + .4 * d.noise(t, 4600, 6100)
    return d.norm(x * d.shape(t, [0., .07, .19, .47, .74], [0., .8, 1., .62, 0.]))


def act(studio, scene, line):
    who, delivery = line["speaker"], line["delivery"]
    words = spoken(line)
    shh = words.startswith("Shh. ")
    pace, *manner = OWN.get(line["id"], (1.,))
    smile = SMILE.get(line["id"], 1.)
    speed, blend = actors.ACTORS[who]
    try:
        actors.ACTORS[who] = speed * pace / smile, blend
        raw = read(studio, scene, line, words.removeprefix("Shh. "))
    finally:
        actors.ACTORS[who] = speed, blend
    size = SIZE.get(who, 1.) * smile
    if size != 1.:
        raw = signal.resample(raw, round(len(raw) / size))
    if who == "Child":
        # The same word twice. Once he says it. Once it is only repeated, level and without a breath.
        x = d.norm(mix.perform(scene, dict(line, delivery=""), raw))
        return melody(x, .15) if delivery == "here_last" else x + .10 * hushed(x, 0.)
    x = mix.perform(scene, dict(line, delivery="" if breathed(line) else delivery), raw)
    if manner and who != "Voice":
        x = melody(x, *manner[:3])
        if len(manner) > 3:
            x = rise(x, manner[3])
    if line["id"] in LEAN:
        x = lean(x, *LEAN[line["id"]])
    if breathed(line):
        # If he wants to know, there is a little voice in the last word.
        t = (np.arange(len(x)) - edges(x)[1]) / d.SR
        x = hushed(x, .03 + (1. if manner else 0.) * ((t + .5) / .26).clip(0, 1))
    elif who == "Voice":
        if smile != 1.:
            manner[1] /= smile
        x = steady(x, *manner)
        if line["id"] in QUIET:
            x = low(x, .03)
    elif who == "Kit" and line["channel"] == "phone":
        x = shiver(x)
    elif who == "Alice":
        x = aged(x)
    if manner and who != "Voice" and not breathed(line):
        x = low(x, AIR.get(who, .07))
    if shh:
        x = np.concatenate((d.zero(.06), .55 * hush(), d.zero(.31), x))
    return d.norm(x)


# The way it reaches the ear

def finish(x, level=LEVEL, peak=-2.2):
    """Bring the speech itself to its level. A pause does not count."""
    e = loudness(x)
    x = x / np.sqrt(np.mean(x[e > .1 * np.percentile(e, 95)]**2)) * d.db(level)
    t = np.arange(len(x)) / d.SR
    ceiling = d.db(peak)
    return np.tanh(x * d.ramp(t, .002, .018) / ceiling) * ceiling


def his(channel, x):
    """The trainer. The same filters as for everybody else, and nothing at all behind him."""
    grit = {"radio": .40, "loudspeaker": .52}.get(channel, .245)
    low, high = {"speaker": (205, 4300), "radio": (235, 3590), "loudspeaker": (390, 3700)}.get(channel, (235, 3870))
    x = d.norm(d.band(x, low, high, 3))
    if channel == "speaker":  # A small cone in a plastic box.
        x += .22 * d.band(x, 690, 1090) + .19 * d.band(x, 2150, 2900)
    x = np.tanh(grit * x) / grit
    if channel == "loudspeaker":  # A horn at the end of an empty hall.
        x = x + .5 * d.band(x, 1100, 1900)
        x = wire.room(d.wet(x, .067, .21), 1.7, .33, 1900., .041)
    return finish(x)


def drowned(x):
    """Water has got into the cable. It takes the top off a word here and there, never the word."""
    t = np.arange(len(x)) / d.SR
    deep = d.contour(t, 1.1, 0., 1.)**2 * ((t[-1] - t) / .5).clip(0, 1)  # The last word comes through.
    x = (1. - .48 * deep) * x + .55 * deep * d.band(x, 180, 1250)
    x *= d.contour(t, 2.3, .78, 1.08)
    x += .085 * mix.flood(t) * d.contour(t, .8, .5, 1.3)
    gurgle = d.noise(t, 310, 860) * d.contour(t, 11., 0., 1.)**3
    return x + .11 * gurgle * deep


def room(x):
    """Beside you, in a kitchen or in the truck. The place brings its own air."""
    return finish(d.wet(d.band(x, 84, 9300), .0117, .13), -18.)


def wool(x):
    """An arm's length off, under a blanket, the face to the wall. All that comes back is the wall."""
    return finish(d.wet(shade(x, [900., 3000., 7000.], [0., -1., -4.]), .0031, .11), -19.5)


def door(x):
    """Wood takes the edges off. What is left of them comes through the gap below."""
    x = d.band(x, 95, 1150, 1) + .33 * d.band(x, 1150, 5200, 1)
    return finish(wire.room(d.wet(x, .013, .16), .34, .13, 2100.), -19.5)


def hall(x, delivery):
    """A long way down an empty school. The echo follows the word. The other time it comes first."""
    x = d.band(x, 190, 3100, 2)
    if delivery == "here_left":
        return finish(wire.room(d.wet(x, .053, .30), 1.9, 1.3, 1700., .031), -21.)
    x = wire.room(d.wet(x[::-1], .053, .30), 1.9, .4, 1700., .031)[::-1]  # More echo, and nobody understands the word.
    t = np.arange(edges(x)[1] + round(.02 * d.SR)) / d.SR
    return finish(np.concatenate((x[:len(t)] * d.ramp(t, .5, .03), d.zero(.5))), -21.)  # And after it nothing at all.


def headset(x):
    """A line of 1965, six posts and a river long, on a carbon capsule."""
    t = np.arange(len(x)) / d.SR
    x = wire.carbon(d.wet(x, .024, .12), .46)
    x += .055 * d.wave(t, 60) + .034 * d.wave(t, 180) + .050 * d.noise(t, 520, 3100) * d.contour(t, 2.6, .5, 1.2)
    crackle = d.band(d.impact(len(t), 13., 5.), 500, 3300)
    x += .8 * crackle / max(1e-9, abs(crackle).max())
    return finish(d.band(x, 260, 3300))


def carry(scene, line, x):
    who, channel = line["speaker"], line["channel"]
    air = -3. if line["delivery"] == "whisper" else 0.
    if who == "Child":
        x = hall(x, line["delivery"])
        return finish(mix.channel(scene, dict(line, channel="phone"), x), -19.) if channel == "red" else x
    if who == "Voice":
        if scene == "c2_t_tape_school":  # The loudspeaker in the hall, heard through a telephone.
            x = d.norm(his("loudspeaker", x))
        return his(channel, x) * d.db(-2. if line["id"] in QUIET else 0.)
    if who == "You" and channel == "speaker":  # She sits before it and says it into the room.
        return room(x)
    if channel in ("local", "door", "headset"):
        beside = wool if scene.startswith("c2_t_room_") else room
        return {"local": beside, "door": door, "headset": headset}[channel](x) * d.db(air)
    if who == "Kit" and channel == "phone":
        x = drowned(x)
    if who == "Cal" and "_open_" in scene:  # At home there is no bus round him.
        line = dict(line, speaker="Nobody")
    return finish(mix.channel(scene, dict(line, channel="radio" if channel == "radio" else "phone"), x)) * d.db(air)


def made(line):
    key = line["id"]
    parts = [line, spoken(line), actors.ACTORS[line["speaker"]], *OWN.get(key, ()), *LEAN.get(key, ()),
             *RESTS.get(key, ()), *(["clear"] if key in CLEAR else []), *(["quiet"] if key in QUIET else []), *([SMILE[key]] if key in SMILE else [])]
    return hashlib.sha256(json.dumps(parts, ensure_ascii=False, sort_keys=True).encode()).hexdigest()


def record(studio, line, out):
    scene = "c2_" + line["id"].rsplit("_", 1)[0]  # The campaign's way of acting.
    praat.run(f"random_initializeWithSeedUnsafelyButPredictably ({zlib.crc32(line['id'].encode())})")
    d.seed(line["id"])
    voice = act(studio, scene, line)
    x = carry(scene, line, voice)
    said = edges(x if line["delivery"] == "here_last" else voice)[1]
    hold = math.ceil(max(1.72, len(line["text"]) / 18.) * d.SR)  # Time to read the caption.
    if len(x) < hold:
        x = np.pad(x, (0, hold - len(x)))
    path = out / f"{line['id']}.ogg"
    d.write(path, x, .70)
    inspect(path)
    return {"speaker": line["speaker"], "text": line["text"], "frames": len(x), "made": made(line),
            "said": round(float(said) / d.SR, 3),
            "rests": [[round(float(at) / d.SR, 3) for at in rest] for rest in stops(voice) if rest[1] - rest[0] > .25 * d.SR]}


# The session

def begin(models):
    """One reader for each process, and one thread for each reader."""
    global STUDIO
    session = onnxruntime.InferenceSession

    def single(path, options, **rest):
        options.intra_op_num_threads = 1
        return session(path, options, **rest)
    onnxruntime.InferenceSession = single
    STUDIO = open_studio(models)


def one(job):
    line, out = job
    start = time.process_time()
    try:
        return line, record(STUDIO, line, out), time.process_time() - start
    except Exception as error:
        return line, repr(error), time.process_time() - start


CASTING = {
    "voice": "intro_first_0 intro_speaker_0 yard_ask_0", "kit": "kit_first_0 kit_first_1 kit_second_2",
    "owen": "owen_red_0 owen_ask_0 owen_yes_1", "alice": "house_knob_a_0 house_half_0 ride_alice_0",
    "sol": "sol_lamp_0 walk_sol_1", "dell": "dell_red_2 cells_three_1 cells_out_0",
    "lyle": "lyle_lane_0 ride_lyle_0 walk_lyle_1", "woman": "six_woman_0",
    "tomas": "line_tomas_0 line_thanks_1_0", "joe": "line_joe_0 line_thanks_4_0",
    "manny": "line_manny_0 line_thanks_5_0", "you": "walk_here_0 you_red_1",
}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("out", type=Path)
    parser.add_argument("only", nargs="*", help="Numbers of parts or beginnings of scene names")
    parser.add_argument("--who", nargs="+", default=[], help="Speakers")
    parser.add_argument("--again", action="store_true", help="Also what is there already, after a change in here")
    parser.add_argument("--casting", action="store_true")
    parser.add_argument("--script", type=Path, default=SCRIPT)
    parser.add_argument("--models", type=Path, default=MODELS)
    parser.add_argument("--jobs", type=int, default=2, help="Processes, each about 0.8 GB")
    options = parser.parse_args()
    lines = list(script(options.script))
    ids = {line["id"] for line in lines}
    casting = {who: [f"t_{key}" for key in keys.split() if f"t_{key}" in ids] for who, keys in CASTING.items()}
    names = tuple(f"t_{name}" for name in options.only)
    if options.casting:
        lines = [line for line in lines if any(line["id"] in keys for keys in casting.values())]
    if options.only:
        lines = [line for line in lines if line["part"] in options.only or line["id"].startswith(names)]
    if options.who:
        lines = [line for line in lines if line["speaker"] in options.who]
    options.out.mkdir(parents=True, exist_ok=True)
    listing = options.out / "takes.json"
    takes = json.loads(listing.read_text()) if listing.exists() else {}
    for key in takes.keys() - ids:  # The script no longer has it.
        for name in (f"{key}.ogg", f"{key}.ogg.import"):
            (options.out / name).unlink(missing_ok=True)
        del takes[key]
    mix.save_manifest(listing, takes)
    todo = [line for line in lines if options.again or takes.get(line["id"], {}).get("made") != made(line)
            or not (options.out / f"{line['id']}.ogg").exists()]
    start, sound, work, failed = time.perf_counter(), 0., 0., 0
    with ProcessPoolExecutor(options.jobs, initializer=begin, initargs=(options.models,)) as people:
        for line, take, seconds in people.map(one, [(line, options.out) for line in todo]):
            work += seconds
            if isinstance(take, str):
                failed += 1
                print(f"{line['id']} FAILED: {take}", flush=True)
                continue
            takes[line["id"]] = take
            mix.save_manifest(listing, takes)
            sound += take["frames"] / d.SR
            print(f"{line['id']:22s} {take['frames'] / d.SR:5.2f}s of sound, {seconds:5.2f}s of processor  {line['speaker']}", flush=True)
    if options.casting:
        for who, keys in casting.items():
            parts = [part for key in keys for part in (inspect(options.out / f"{key}.ogg"), d.zero(.7))]
            if parts:
                d.write(options.out / "samples" / f"{who}.ogg", np.concatenate(parts[:-1]), .70)
    print(f"{len(todo) - failed} of {len(todo)} lines ({len(lines) - len(todo)} were there already), {sound:.0f}s of sound, "
          f"{work:.0f}s of processor, {time.perf_counter() - start:.0f}s on the clock")
    raise SystemExit(1 if failed else 0)


if __name__ == "__main__":
    main()
