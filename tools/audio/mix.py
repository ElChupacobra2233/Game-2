"""Perform, filter and pre-mix the cue sheet into one timed Ogg per caption."""
from __future__ import annotations

import argparse
import os
import math
import hashlib
import json
from pathlib import Path

import numpy as np
from scipy import ndimage, signal
import soundfile as sf

from actors import Studio, cue_sheet
from inventory import digest
import dsp as d
import field
import distress
import campaign
import clues
import encounter
import passenger
import opening

DUBS = d.RES / "vo"
MANIFEST = Path(__file__).parent / "takes.json"
CODA_DUBS = d.RES / "coda"
CODA_MANIFEST = Path(__file__).parent / "coda_takes.json"
LONG_DUBS = d.RES / "campaign" / "vo"
LONG_MANIFEST = Path(__file__).parent / "campaign_takes.json"
CHAPTERS = tuple(f"c{i}_" for i in range(2,7))

# The private studio can supply these approved pre-channel masters without
# installing a synthesis model. Do not silently pair a new script with old audio.
EARLY_CALLS = {
    "handover_0": ("cup", "Saturday night handover. It's Kit. I warmed the cup first this time."),
    "handover_3": ("map", "Check in with Sheriff Vega on one fifty-five point seven. Try a pin at the Pine Rest on the wall map."),
    "handover_4": ("directory", "Give Ora a call. The number's in the directory. Beige phone. Ask how many rooms she can spare."),
    "handover_6": ("clock", "Oh. If the red one rings, take down the time. The clock on that thing runs fast."),
    "weather_1": ("forecast", "Avoid Quarry Bridge. Report obstructions to the county sheriff. Next bulletin at one."),
    "checkin_0": ("roof", "Bellwether, I've got you. They moved the kids out of the school gym after the roof started bowing."),
    "checkin_1": ("school", "Cal's taking the last nine over in Seven. See if the Pine Rest has beds for them. Shelter's down to folding chairs."),
    "motel_1": ("suite", "Well, it was a suite. My husband sleeps there now. You can have the other three."),
    "bus_clue_0": ("lowroad", "I'll take the low road under the packing shed. Railroad arm's still working. Why?"),
    "bus_confirm_0": ("floating", "Seven on the Ridge. There's a piece of the bridge floating down by the turn. You called it."),
}
# Per-take headroom keeps the pickups at or below the original integrated
# level. This only applies when the corresponding studio source is selected.
PICKUP_TRIM = {
    **dict.fromkeys(EARLY_CALLS, -.4),
    "bus_lost_0": -.28,
    "bus_present_0": -.34,
    "bus_saved_1": -.28,
    "medic_saved_1": -.28,
    "coda_ora_0": -.24,
    "c2_check_ora_2_0": -.28,
    "c5_lights_danger_3": -.19,
    "c5_lights_loss_0": -.24,
    "c6_end_staffed_0": -.31,
    "c6_end_chorus_0": -.31,
}
MASTERS = {
    **EARLY_CALLS,
    "cal_early_0": ("loading", "Seven. Still loading up. The little one's asking if they'll let a rabbit into the shelter."),
    "cal_early_1": ("jacket", "I told him they will if he keeps it in his jacket."),
    "bus_present_0": ("wheel", "Mercer. Hang on. I'm getting mustard off the wheel."),
    "bus_present_1": ("route", "I've got nine little ones out of the gym. Just passed the school. Is there a change?"),
    "cross_cider_0": ("crossing", "Cider. That's the one by the tracks. You want me to turn up the dam road?"),
    "bus_warn_0": ("climb", "Cider? All right. I'll swing wide and take the Ridge. Tell traffic I'm slow on that climb."),
    "cal_ridge_0": ("question", "Seven. You got a question about that detour?"),
    "bus_river_1": ("panic", "The bridge is gone! Oh God, the whole bridge is gone! We're going into the river!"),
    "bus_river_2": ("passenger", "[Glass breaks. Children cry.] “I can’t get up!”"),
    "bus_river_3": ("effort", "Seven to dispatch! Please, I can't get the back door open!"),
    "bus_river_5": ("bins", "I can't see the sign. There's apple bins. That packing place, right by the tracks."),
    "bus_river_6": ("light", "Sweetheart, you keep that chin up. Look up at the light. Look at the light."),
    "bus_saved_0": ("mirror", "Seven to dispatch. Just saw the bridge go out in my mirror. Right where we would've been."),
    "bus_saved_1": ("count", "All nine aboard. All nine. I don't know who called it in, but you tell them thank you."),
    "bus_saved_2": ("ridge", "I'm partway up the Ridge. There's a set of lights trying to pass. There's nowhere to pull off."),
    "bus_lost_0": ("yellow", "Bellwether. I need lights at Cider. Bring everything. There's a yellow roof down there."),
    "cal_aftermath_0": ("rabbit", "Funny thing. That boy with the rabbit. He keeps thanking me for getting the back door open."),
    "cal_aftermath_1": ("august", "I haven't used that door since they did the inspection in August."),
    "behind_0": ("visit", "Give me the book. You can go home."),
    "medic_blocked_1": ("cut", "Medic Three. That school bus owns the whole cut. I've had my lights on him for a mile."),
    "medic_blocked_2": ("oxygen", "Pine Rest, room six. The man's out of oxygen. There's no shoulder. Can you send somebody over on foot?"),
    "medic_blocked_4": ("place", "Oh, Ora. She says he's gone. I could see the place from here."),
    "medic_saved_1": ("certify", "County’s asking me to confirm his time of death. You want me to put him on?"),
    "coda_ora_0": ("chairs", "There’s a girl at six asking for her dad. Says she can’t sleep. Says the chairs keep sliding apart."),
    "c2_check_ora_2_0": ("openline", "If I set this phone down, the room gets very quiet. Let’s leave it a minute."),
    "c2_grange_danger_1": ("smoke", "It’s the Grange. There’s smoke coming out of the breaker room on the west side."),
    "c2_grange_danger_2": ("kitchen", "They’ve taken the old folks into the kitchen. The kitchen’s filling up too!"),
    "c2_grange_danger_3": ("cecil", "Cecil? His chair’s here. He couldn’t have got far without it."),
    "c2_spur_danger_1": ("spur", "Those four cars are moving. There’s nobody on them! Hugo’s got his truck across the spur."),
    "c2_spur_danger_3": ("hugo", "Hugo, leave the damn apples! Get out of there!"),
    "c2_wren_danger_1": ("machine", "My daughter just called me. She said she was under a machine that makes rocks for drinks."),
    "c2_wren_danger_2": ("six", "She’s six. She calls ice rocks. She said there was a big six on the door too."),
    "c2_wren_danger_3": ("moved", "She went looking for me. I told her to stay put and I was the one who moved."),
    "c4_ident_danger_0": ("two_lines", "[A child sobs. The very same sob follows on another line.]"),
    "c4_ident_danger_1": ("cold", "One of them says she’s cold. The other one says she’s afraid to come in."),
    "c4_ident_danger_2": ("song", "They both know the song I made up when I was nursing her. Nobody else knows it."),
    "c4_ident_danger_3": ("door", "You tell me which door to open. I’m afraid I’ll get it wrong."),
    "c5_lights_danger_1": ("bench", "Fourteen West Bench. The dispatch office. The water’s in the wall behind your desk."),
    "c5_lights_danger_2": ("main", "Pat’s got his hand on the junction outside. Turn the main off!"),
    "c5_lights_danger_3": ("shunt", "If you let that woman in, you’ve got two feeds. Put the desk on the shunt too!"),
    "c5_lights_loss_0": ("cabseat", "Tell Pat’s wife I was standing right beside him. I saw what he did for you."),
    "c5_sign_0_0": ("label", "That boy with the rabbit asked what your name was. Said he had room on the tag."),
    "c6_slope_danger_1": ("bank", "I’ve got six lights moving on the lower bank. They’re up on the pipe. There’s nowhere to go from there."),
    "c6_slope_danger_2": ("clear", "All the channels look the same from up here. I need to know which one you left clear."),
    "c6_slope_danger_3": ("south", "Don’t make me throw South again."),
    "c6_end_staffed_0": ("welcome", "Bellwether. Tell me where you are. Take your time."),
    "c6_end_chorus_0": ("raining", "Hello? Yes. It’s me. Is it still raining where you are?"),
}


def master_take(studio, key, line):
    if key not in MASTERS or studio is None:
        return None
    name, words = MASTERS[key]
    root = studio.folder / "selected_sources"
    relative = f"audio/{name}_prechannel.wav"
    if not (root / relative).exists():
        return None
    checks = {path: checksum for checksum, path in
              (row.split(None, 1) for row in (root / "SHA256SUMS").read_text().splitlines())}
    if hashlib.sha256((root / relative).read_bytes()).hexdigest() != checks.get(relative):
        raise ValueError(f"Check the private master for {key}")
    if words != line["text"]:
        raise ValueError(f"Review the existing performance for changed line {key}")
    samples, rate = sf.read(root / relative)
    assert rate == d.SR and samples.ndim == 1
    return samples


def flood(t):
    water = d.noise(t, 60, 480) + .53 * d.noise(t, 450, 1640)
    froth = d.noise(t, 1130, 3430) * d.contour(t, 7., .24, 1.)
    return d.norm((water + .52*froth) * d.contour(t, 3.7, .36, 1.))


def train():
    t = d.ticks(3.43)
    water = .48*flood(t)
    out = np.zeros_like(t)
    for i, start in enumerate(np.arange(.20, 3.1, .382)):
        s = d.ticks(1.08)
        metal = field.crossing_bell(s, i*.57)
        # Armature, striker and return. Keep the eight impacts on the crossing beat.
        pull = .55*field.tap(s, 142, .028, .83) + .46*field.tap(s, 310, .023, .29)
        d.add(out, pull, start-.021, .57)
        d.add(out, metal, start, d.random(1.86, 2.24))
        d.add(out, field.tap(s, 252, .029, .52), start+.079, .325)
        d.add(out, field.tap(s, 386, .016, .84), start+.234, .27)
    return d.wet(out, .091, .12) + water


def alarm():
    # The double warning signal, separated by a quiet quarter-second.
    x = .28*flood(d.ticks(3.18))
    t = d.ticks(1.01)
    for at in [.21, 1.535]:
        f = d.shape(t, [0., .23, .68, 1.01], [368, 512, 532, 448])
        horn = d.wave(t, f) + .43*d.wave(t, 2*f) + .19*d.wave(t, 3*f)
        horn += .8*d.wave(t, f*1.24) + .27*d.wave(t, 2.48*f)
        d.add(x, horn*d.ramp(t, .104, .205), at, 1.13)
    return d.wet(x, .082, .18)


cries = distress.cries
glass = distress.shatter


def medic_horn():
    # Both ends of the obstruction hear the same three air horns and release.
    s = d.ticks(1.11)
    horn = sum(d.wave(s, f*n) / n for f in [311., 369., 466.] for n in range(1, 8))
    return horn * d.ramp(s, .046, .26)


def engine():
    t = d.ticks(2.61)
    cycles = d.shape(t,[0,.41,1.04,1.66,2.61],[38.,46.,68.,53.,39.])
    x = d.noise(t, 58, 329)*.46
    for n in range(1, 13):
        x += d.wave(t, cycles*n) / n**.6
    d.add(x, medic_horn(), 1.094, .84)
    return d.wet(x, .075, .18)


def bus_aisle():
    """Hear Medic Three through rear glass. A bottle rolls under a seat."""
    t = d.ticks(2.96)
    x = .19*d.noise(t, 74, 283) + .12*d.wave(t, 103*d.contour(t, 1., .94, 1.07))
    x += .029*d.noise(t, 623, 3530)
    # Preserve horn intervals through the glass and the driver's handset.
    d.add(x, d.band(medic_horn(), 190., 864., 3), .151, .33)
    # Ribbed aisle mat, then the loose cup ringing against a steel seat post.
    roll = d.ticks(1.05)
    contact = d.noise(roll, 197, 982) * d.contour(roll, 54., .18, .87)
    contact *= 1.+.41*d.wave(roll, d.shape(roll, [0., 1.05], [38., 23.]))
    d.add(x, contact*d.ramp(roll, .29, .08), 1.183, .28)
    for at, gain in ((1.212, .44), (1.338, .22), (2.197, 1.), (2.339, .36), (2.408, .14)):
        s = d.ticks(.35)
        shell = d.modes(s, [543., 1027., 1613., 2387.], .064, .004)
        d.add(x, field.tap(s, 217., .049), at, .92*gain)
        d.add(x, shell, at+.006, .68*gain)
    return d.wet(x, .018, .193)


def reel():
    x = d.zero(2.425)
    t = d.ticks(1.76)
    f = d.shape(t,[0,.35,1.57,1.76],[644,973,1410,518])
    wind = d.wave(t, f) * .46 + d.wave(t, f*2)*.23 + d.noise(t, 660, 2130)*.36
    d.add(x, wind * d.ramp(t,.11,.26), .17)
    d.add(x, field.clack("switch"), 0, 1.38)
    d.add(x, field.clack("hangup"), 1.934, 1.55)
    return x


def exchange():
    t = d.ticks(2.56)
    x = .42*flood(t) + d.wave(t,120) + .56*d.wave(t,240) + .2*d.wave(t,480)
    d.add(x, field.downspout(), .091, 1.1)
    d.add(x, field.downspout(), 1.378, .87)
    return x


def snap():
    x = d.zero(1.67)
    t = d.ticks(.46)
    x[:len(t)] = (d.wave(t, 120) + .37*d.wave(t, 240))*d.ramp(t,.013,.009)
    d.add(x, field.buzz()[:d.zero(.14).size], .36, 1.17)
    d.add(x, field.clack("switch"), .42, 1.32)
    d.add(x, d.noise(d.ticks(.041),230,6410), .48, 2.)
    return x


def intercept():
    x = d.zero(2.345)
    t = d.ticks(.38)
    for i, f in enumerate([1340., 951., 625.]):
        d.add(x, d.wave(t, f)*d.ramp(t,.021,.033), .14+i*.517)
    return x


def payphone():
    t = d.ticks(3.42)
    stream = flood(t) * d.ramp(t, .61, 2.6) * .29
    for start, freq in [(.05, 1530.), (.21, 2270.), (.34, 1264.)]:
        decay = .16
        for i in range(5):
            ring = field.gong(d.ticks(.5), freq * d.random(.976, 1.021), .055)
            d.add(stream, ring, start, 1.3 * .71 ** i)
            start += decay
            decay *= .68
    d.add(stream, field.clack("pickup"), .78, .61)
    for i in range(13):
        d.add(stream, field.drip(), .93 + i**1.42 * .057, d.random(.2, .57))
    return d.wet(stream, .014, .16)


def nonverbal(scene, cue):
    if scene.startswith(CHAPTERS) and cue in campaign.FOLEY:
        return campaign.FOLEY[cue]()
    if scene == "bus_saved" and cue == "aisle":
        return bus_aisle()
    if scene == "booth" and cue == "water":
        return payphone()
    if scene == "relay_shock" and cue == "disconnect":
        return snap()
    if scene == "line_dead" and cue == "static":
        x = d.noise(d.ticks(2.56), 340, 2340)*.084
        d.add(x, field.clack("click"), .72, 1.)
        d.add(x, field.clack("click"), 1.72, .82)
        return x
    if scene == "archive" and cue == "static":
        return reel()
    if scene == "bus_river" and cue == "static":
        t = d.ticks(2.58)
        x = flood(t)*d.ramp(t, .064, 1.12)
        x += .74*d.noise(t, 72., 318.)*d.ramp(t,.39,.53)
        d.add(x, field.static(), .014, 1.26)
        d.add(x, field.clack("click"), 2.14, 1.8)
        return x
    if cue == "static":
        x = d.zero(1.84)
        d.add(x, field.static(), .02)
        d.add(x, field.static(), .88, .72)
        return x
    generate = {"rail": train, "siren": alarm, "glass": glass, "engine": engine, "buzz": exchange,
                "breath": field.breath, "disconnect": intercept, "knock": field.knock,
                "click": lambda: field.clack("click"), "drip": field.drip, "step": field.step,
                "wet_step": lambda: field.step(True), "water": lambda: flood(d.ticks(2.4)),
                "crying": lambda: cries(2.8)}
    return generate[cue]()


def wow(x, pitch, wander, flutter):
    t = np.arange(len(x)) / d.SR
    speed = pitch * (1 + d.contour(t, 4., -wander, wander) + flutter * d.wave(t, 11.2))
    idx = np.cumsum(speed)
    return np.interp(np.arange(round(len(x) / pitch)), idx / speed.mean() / pitch, x)


def whisper(x):
    # Replace part of the harmonics with aperiodic air through the same formants.
    _, _, spectrum = signal.stft(x, d.SR, nperseg=512, noverlap=384)
    envelope = ndimage.gaussian_filter(abs(spectrum), sigma=(2.85, 1.))
    noise = np.exp(1j*d.random(0., d.TAU, spectrum.shape))
    _, air = signal.istft(envelope*noise, d.SR, nperseg=512, noverlap=384)
    return d.norm(d.band(air[:len(x)], 171, 6310))


def perform(scene, line, raw, recorded=False):
    speaker = line["speaker"]
    distress = scene in ("bus_river", "booth") or (scene == "relay_shock" and "!" in line["text"])
    peak = .0024
    active = np.flatnonzero(abs(raw) > peak)
    if not len(active):
        raise ValueError(f"No audible voice samples for {scene}")
    x = raw[max(0,active[0]-1200):active[-1]+2040]
    if recorded:
        pass
    elif distress:
        x = wow(x, 1.093 if "!" in line["text"] else 1.041, .061, .018)
    elif scene in ("motel_alarm", "bus_saved", "relay_call"):
        x = wow(x, 1.027, .026, .007)
    elif speaker in ("June", "Bea", "Lyle", "Maris", "Ira"):
        pitch = {"June":.941,"Bea":1.049,"Lyle":.974,"Maris":.982,"Ira":.949}[speaker]
        x = wow(x,pitch,.016,.003)
    elif speaker in ("Ora", "Ruth"):
        x = wow(x, .953, .011, .0021)
    elif scene == "handover":
        x = wow(x, 1.0, .0038, .0031)
    else:
        x = wow(x, 1., .007, .0016)
    x = d.norm(d.band(x, 81, 8230))
    if not recorded and scene.startswith(CHAPTERS):
        x = campaign.direct(x, line)
    # Maris is close to her daughter. Ruth is listening for dispatch.
    # Keep both women clear in the quiet. On the readback the dispatcher
    # finally speaks in her own register.
    whisper_level = {"c4_ident_wait": .28, "c4_check_maris_2": .28, "c6_readback": .14}
    if scene == "c6_end_unattended" and line.get("delivery") == "whisper":
        whisper_level[scene] = .26
    if not recorded and scene in whisper_level:
        mix = whisper_level[scene]
        x = (1.-mix)*x + mix*whisper(x)
    elif not recorded and (speaker == "You" or line.get("delivery") == "whisper"):
        x = x*.51 + .68*whisper(x)
    elif not recorded and speaker == "Operator":
        x = x*.86 + .34*whisper(x)
    # Wait on the open wire for an answer before asking about the desk.
    if scene == "c6_end_unattended" and "again" in line["text"]:
        x = np.concatenate((x, d.zero(1.28)))
    before = .20 if speaker in ("You", "Operator") else .077
    return np.concatenate((d.zero(before), x, d.zero(.17)))


def gravel_message(studio, scene, line):
    """Ira speaks into the phone, then lifts it away to call across the steps."""
    close, _, distant = line["text"].partition(". ")
    if not distant.startswith("Sol,"):
        raise ValueError("Review the turn towards Sol in c4_gravel_word_0")
    # Use the same voice throughout. Give Ira time to catch Sol's eye.
    first = perform(scene, line, studio.take(scene, dict(line, say=close + ".")))
    call = studio.take(scene, dict(line, say=distant.replace("Sol, your", "Sol! Your")))
    second = perform(scene, line, call)
    second = d.wet(d.band(second, 154., 3060.), .043, .21) * d.db(-2.7)
    return np.concatenate((first, d.zero(.142), second))


def route(scene, line):
    """Share monitoring and script directions with the recording sheets."""
    if line.get("channel"):
        return line["channel"]
    if scene in ("handover", "archive"):
        return "tape"
    if scene == "behind":
        return "local"
    if line["speaker"] in ("Tess", "Vega", "Lenora", "June", "Ira") or scene == "weather":
        return "radio"
    return "phone"


def channel(scene, line, x):
    speaker = line["speaker"]
    if not speaker:
        gain = -31. if scene == "line_dead" else -21.5
        if scene == "bus_saved":
            gain = -24.
        return d.master(d.band(x, 130., 4740.), gain)
    t = np.arange(len(x)) / d.SR
    feed = route(scene, line)
    tape = feed == "tape"
    hall = feed == "local"
    radio = feed == "radio"
    crisis = scene in ("bus_river", "medic_blocked", "relay_shock", "booth")
    operator = speaker in ("Operator", "You")
    x = d.wet(x, .016 if not hall else .081, .079 if not hall else .28)
    high = 5670 if tape or hall else (3590 if radio else 3870)
    low = 116 if tape or hall else 235
    x = d.norm(d.band(x, low, high, 3))
    grit = .40 if radio or crisis else .245
    x = np.tanh(grit * x) / grit
    hiss = d.noise(t, 623, 4060) * d.contour(t, 8., .28, 1.)
    if scene != "coda_present":
        x += hiss * (.092 if radio else .036)
        x += (.027 * d.wave(t, 120) + .014*d.wave(t, 240))
    if radio:
        x += .045*d.noise(t, 215, 1690)
        d.add(x, field.static()[:round(.085*d.SR)], .0, .31)
    if tape:
        x += d.noise(t, 2210, 6610) * (.034 if scene == "archive" else .014)
        x *= d.contour(t, 9., .90 if scene == "archive" else .965, 1.)
    if speaker == "Cal":
        x += .102*d.noise(t, 74, 283)
        x += .047*d.wave(t, 103*d.contour(t, 1., .94, 1.07))
    if scene == "bus_river":
        x = distress.cabin(x, line, flood(t))
    elif scene == "booth":
        x += flood(t)*.122 + .051*d.noise(t, 73, 140)
        d.add(x, field.drip(), .921, .39)
        d.add(x, x.copy(), -.087, -.129)
    elif scene == "relay_shock":
        x += flood(t)*.098 + .105*d.wave(t, 120) + .063*d.wave(t, 240)
    elif scene == "medic_blocked":
        x += .114*d.noise(t, 62, 252)
    if scene.startswith(CHAPTERS):
        x = campaign.environment(x,line,scene)
        if line.get("cue"):
            layer = nonverbal(scene, line["cue"])
            d.add(x,d.norm(layer)*d.ramp(np.arange(len(layer))/d.SR),.0,.17)
    if operator or scene == "readback":
        delayed = wow(x, .981, .004, .004)
        d.add(x, delayed, .032, .16 if operator else .081)
        d.add(x, x.copy(), -.116, -.123 if speaker == "Operator" else -.054)
    x = d.band(x, 72, high * 1.23)
    gain = -18.8 if hall else -17.6
    if scene == "bus_river" and line.get("cue"):
        gain = -16.65
    elif scene == "coda_present":
        gain = -23.
    return d.master(x, gain)


def dry_take(performance):
    raw, rate = sf.read(performance)
    if raw.ndim != 1 or not raw.size or not np.isfinite(raw).all() or np.std(raw) < .002:
        raise ValueError(f"Expected one audible dry mono line at {performance}")
    return signal.resample_poly(raw, d.SR, rate)


def mix(studio, scene, key, line, performance=None):
    d.seed(key)
    master = None if performance else master_take(studio, key, line)
    if master is not None:
        if key == "bus_river_2":
            samples = d.master(d.band(master, 130., 4740.), -22.349243536505693)
        elif key == "behind_0":
            # One local take with two acoustic positions. The live mixer moves
            # the source in the silent gap and adds the separate chair creak.
            samples = master
        else:
            d.seed(key + ("2" if scene.startswith(CHAPTERS) else "cabin"))
            samples = channel(scene, line, master)
            if key in PICKUP_TRIM:
                samples *= d.db(PICKUP_TRIM[key])
    elif not performance and key == "c4_gravel_word_0":
        samples = channel(scene, line, gravel_message(studio, scene, line))
    elif not performance and key in passenger.DIRECTED:
        samples = channel(scene, line, passenger.direct(studio, key, line))
    elif not performance and scene == "behind":
        samples = encounter.visitor(studio, line, whisper)
    elif not performance and scene == "window_warning":
        samples = encounter.window(studio, line, whisper)
    else:
        if performance:
            if not line["speaker"]:
                raise ValueError(f"A spoken take cannot replace sound clue {key}")
            raw = dry_take(performance)
        else:
            raw = studio.take(scene, line)
        if raw is None:
            if key in clues.REVERSE:
                x = clues.backward(key)
            elif key in clues.BY_TAKE:
                x = clues.BY_TAKE[key]()
            else:
                x = nonverbal(scene, line["cue"])
        else:
            x = perform(scene, line, raw, bool(performance))
        if not performance:
            x = distress.direct(key, x)
            if key in opening.KIT:
                x = opening.handover(studio, key, line, x)
        samples = channel(scene, line, x)
    samples = passenger.tail(key, samples)
    # Keep fast lines on screen long enough to read. The host uses clip duration.
    hold = math.ceil(max(1.72, len(line["text"]) / 18.) * d.SR)
    if len(samples) < hold:
        samples = np.pad(samples, (0, hold-len(samples)))
    folder = CODA_DUBS if scene.startswith("coda_") else (LONG_DUBS if scene.startswith(CHAPTERS) else DUBS)
    target = folder / f"{key}.ogg"
    d.write(target, samples, .70)
    result = {"source": digest(line), "frames": len(samples), "speaker": line["speaker"]}
    if key in clues.DEPENDENCIES:
        result["dependency"] = clues.dependency(key)
    if performance:
        result["recording"] = hashlib.sha256(performance.read_bytes()).hexdigest()
    return result


def save_manifest(path, meta):
    temp = path.with_suffix(f".{os.getpid()}.tmp")
    temp.write_text(json.dumps(meta, indent=2, sort_keys=True) + "\n")
    os.replace(temp, path)


def should_render(key, line, previous, audio, performance, changed, recorded_only=False):
    """Protect cleared takes when a local recording folder is unavailable."""
    if recorded_only and line["speaker"] and not performance:
        raise ValueError(f"No dry recording for {key} in recorded-only mode")
    same = previous.get("source") == digest(line) and audio.exists()
    if performance:
        same &= previous.get("recording") == hashlib.sha256(performance.read_bytes()).hexdigest()
    same &= previous.get("dependency") == clues.dependency(key)
    if changed and same:
        return False
    if previous.get("recording") and not performance:
        raise ValueError(f"Missing recording for {key}. Supply --performances to preserve it.")
    return True


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("models", type=Path)
    parser.add_argument("--only", nargs="+", default=[])
    parser.add_argument("--changed", action="store_true")
    bank = parser.add_mutually_exclusive_group()
    bank.add_argument("--campaign", action="store_true", help="Work only on chapters 2 through 6")
    bank.add_argument("--coda", action="store_true", help="Work only on recorded demo aftermaths")
    parser.add_argument("--performances", type=Path, help="Directory of optional dry, mono WAV takes")
    parser.add_argument("--recorded-only", action="store_true", help="Disable synthetic voice fallback")
    args = parser.parse_args()
    if args.recorded_only and not args.performances:
        parser.error("--recorded-only requires --performances")
    studio = Studio(args.models)
    manifest = CODA_MANIFEST if args.coda else (LONG_MANIFEST if args.campaign else MANIFEST)
    dubs = CODA_DUBS if args.coda else (LONG_DUBS if args.campaign else DUBS)
    meta = json.loads(manifest.read_text()) if manifest.exists() else {}
    queue = list(cue_sheet(args.campaign, args.coda))
    expected = {f"{scene}_{i}" for scene, i, _ in queue}
    changed = 0
    # Rebuild all derived evidence when a source take or scene is selected.
    selected = set(args.only)
    selected.update(key for key, source in clues.DEPENDENCIES.items()
                    if source in selected or source.rsplit("_", 1)[0] in selected)
    for scene, i, line in queue:
        key = f"{scene}_{i}"
        if selected and not {scene, key, scene.split("_")[0]}.intersection(selected):
            continue
        performance = args.performances / f"{key}.wav" if args.performances else None
        if performance and not performance.is_file():
            performance = None
        if not should_render(key, line, meta.get(key, {}), dubs/f"{key}.ogg", performance,
                             args.changed, args.recorded_only):
            continue
        meta[key] = mix(studio, scene, key, line, performance)
        changed += 1
        if changed % 8 == 0:
            save_manifest(manifest, meta)
        print(f"{key:24s} {meta[key]['frames']/d.SR:.2f}s", flush=True)
    stale = set(meta) - expected
    if stale:
        print("Obsolete takes, inspect before deleting:", sorted(stale))
    if changed or stale:
        save_manifest(manifest, {k:v for k,v in meta.items() if k in expected})
    print(f"{changed} rendered, {len(expected)} takes in the selected script.")
