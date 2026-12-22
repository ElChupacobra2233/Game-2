"""Measure audible clue patterns in the actual encoded game assets."""
from __future__ import annotations

import argparse
import re

import numpy as np
from scipy import signal
import soundfile as sf

from dsp import RES, SR, band


def read(name):
    samples, rate = sf.read(RES / (name + ".ogg"))
    assert rate == SR and samples.ndim == 1, f"Wrong signal format for {name}"
    return samples


def interval(x, start, end):
    part = x[round(start*SR):round(end*SR)]
    assert len(part), f"Empty interval {start} to {end}"
    return part


def speech_pause(name, frames, before, gap, after):
    """Check a single listening beat on a narrow speaker, including the quieter word."""
    take = read(name)
    assert len(take) == frames, f"Timing changed for {name}"
    small = band(take, 380., 3650.)
    words = min(interval(small, *span).std() for span in (before, after))
    assert words > .03, f"Weak word beside the pause in {name}"
    assert words > 4 * interval(small, *gap).std(), f"Lost pause in {name}"


def spectrum(x, start, end):
    part = interval(x, start, end)
    return np.abs(np.fft.rfft(part * np.hanning(len(part)), SR))


def envelope(x, low, high, step=.01):
    sos = signal.butter(4, [low, high], "bandpass", fs=SR, output="sos")
    y = signal.sosfilt(sos, x)
    n = round(step*SR)
    return np.sqrt(np.mean(y[:len(y)//n*n].reshape(-1, n)**2, axis=1))


def survey():
    wax = [read(f"field/wax_{i}") for i in (1,2,3)]
    for stroke in wax:
        assert len(stroke) == SR//2, "Grease pencil out of sync"
        assert interval(stroke, 0., .009).std() > .02, "Pencil missed the paper"
        assert interval(stroke, .451, .48).std() > 2*interval(stroke, .394, .417).std(), "Missing crossing"
        assert interval(stroke, .493, .50).std() < .012, "Abrupt end of mark"
    assert np.abs(np.corrcoef(wax)-np.eye(3)).max() < .55, "Repeated identical map marks"
    bus = read("field/bus_pin")
    assert interval(bus, 0., .006).std() > .015, "Late contact with the survey"
    axle = band(bus, 1480, 6900)
    assert interval(axle, .068, .10).std() > 4*interval(axle, .182, .24).std(), "Missing axle"
    assert interval(axle, .068, .10).std() > .013, "Inaudible axle"
    print("SURVEY QA  Three half-second circles and the model bus landing on paper")


def ringing():
    emergency = read("field/red")
    daylight = read("field/beige")
    for x, low, high, release in ((emergency,702,851,1.137), (daylight,914,1136,1.289)):
        modes = spectrum(x, .2, 1.14)
        for hz in (low, high):
            assert modes[hz-12:hz+12].max() > .4*modes.max(), f"Missing bell cup near {hz} Hz"
        assert interval(x, release, release+.04).std() > .033, "Missing clapper return"
    assert interval(emergency, .12, .156).std() > interval(emergency, 0., .033).std()*2, "Missing red pre-ring"
    assert interval(emergency, 1.64, 1.78).std() > interval(daylight, 1.64, 1.78).std()*3, "Lost red decay"
    red = envelope(emergency, 2200, 6100, .005)
    peaks, _ = signal.find_peaks(red, prominence=red.max()*.16, distance=8)
    assert len(peaks) == 18, f"Expected nine paired strikes, found {len(peaks)} strikes"
    assert np.allclose(np.diff(peaks[::2])*.005, .112, atol=.018)
    beige = envelope(daylight, 3600, 5100, .005)
    peaks, _ = signal.find_peaks(beige, prominence=beige.max()*.16, distance=8)
    assert len(peaks) >= 21, "Day line sounds like the red bell"
    for key in "1234567890":
        row, column = divmod("123456789*0#".index(key), 3)
        expected = [697, 770, 852, 941][row], [1209, 1336, 1477][column]
        digit = read("field/dial_" + key)
        assert len(digit) == round(.164*SR), "Changed keypad slot"
        assert interval(digit, .012, .070).std() > .08, "Weak touch tone"
        assert interval(digit, .091, .137).std() < .001, "Repeated digits run together"
        mag = spectrum(digit, .011, .079)
        peaks, _ = signal.find_peaks(mag, distance=35, height=mag.max()*.46)
        assert np.allclose(peaks, expected, atol=3.), f"Incorrect DTMF for {key}: {peaks}"


def one_ring():
    """The day set once, by hand. Its cups, and nothing of the way the exchange rings."""
    once, daylight = read("field/beige_once"), read("field/beige")
    modes = spectrum(once, .2, 1.14)
    for hz in (914, 1136):
        assert modes[hz-12:hz+12].max() > .4*modes.max(), f"Not the cup near {hz} Hz"
    assert abs(20*np.log10(once.std()/daylight.std())) < 1.5, "Louder or softer than the bell it is"
    clapper = envelope(once, 3600, 5100, .005)
    strikes = signal.find_peaks(clapper, prominence=clapper.max()*.10, distance=4)[0]*.005
    pairs = np.diff(strikes[::2])
    # The desk shakes and lights its lamp from this list.
    desk = (RES.parent / "desk/desk.gd").read_text(encoding="utf-8")
    listed = [float(n) for n in re.search(r"const SINGLE := \[(.*?)\]", desk, re.S).group(1).split(",")]
    assert len(strikes) == 2*len(listed)-1 and np.allclose(strikes[::2], listed, atol=.009), "The desk moves out of time"
    assert pairs[0] > 1.5*pairs[8] and pairs[-1] > 3.*pairs[8], "It neither gathers speed nor runs down"
    assert np.all(np.diff(pairs[-8:]) > 0.), "It is stopped and does not run down"
    steady = signal.find_peaks(envelope(daylight, 3600, 5100, .005), prominence=clapper.max()*.10, distance=4)[0]
    assert np.diff(steady).max()*.005 < .04, "The exchange rings evenly"
    assert interval(once, 2.6, 2.86).std() < .001, "Cut off while it still sounds"
    print(f"SINGLE RING QA  {len(strikes)} strokes, {1000*pairs[0]:.0f}, {1000*pairs[8]:.0f} and {1000*pairs[-1]:.0f} ms a pair, gone after {listed[-1]:.2f} s")


def red_pencil():
    """The pencil of the survey pulled along a line, for as long as somebody pulls."""
    line = read("field/wax_line")
    marks = [interval(read(f"field/wax_{i}"), .02, .48) for i in (1,2,3)]
    level = np.mean([20*np.log10(mark.std()) for mark in marks])
    assert abs(20*np.log10(line.std())-level) < 1.5, "Not as loud as on the survey"
    for hz in (250, 500, 1000, 2000, 4000):
        share = [20*np.log10(band(x, hz/1.414, hz*1.414).std()/x.std()) for x in [line, *marks]]
        assert abs(share[0]-np.mean(share[1:])) < 2.5, f"Another pencil near {hz} Hz"
    # A seam or a repeating grain would turn the hand into a machine.
    assert abs(line[0]-line[-1]) < np.quantile(np.abs(np.diff(line)), .95), "Click at the seam"
    drag = envelope(line, 300, 6500, .01)
    drag = drag-drag.mean()
    again = np.correlate(np.r_[drag, drag], drag, "valid")[8:len(drag)//2]/np.dot(drag, drag)
    assert again.max() < .35, "The paper repeats itself"
    assert len(line) >= 2*SR, "One stroke hears the seam"
    tone = spectrum(line, 0., 2.)
    assert tone.max() < 12.*np.median(tone[300:3000]), "A tone in the scratch"
    print(f"PENCIL QA  {len(line)/SR:.2f} s without a seam, {20*np.log10(line.std()):.1f} dB beside {level:.1f} dB on the survey")


def crossing(name, first):
    bell = envelope(read(name), 690, 795, .035)
    strong = 0
    for time in np.arange(first, 3.1, .382):
        start = round(time/.035)
        strong += bell[start:start+4].max() >= .43*bell.max()
    assert strong >= 7, f"Crossing bell obscured in {name}"


def bus_line():
    """Bus 7 with the telephone on the dash, measured through the wire of sound.gd."""
    tape, dry = (band(read(name), 320., 2900.) for name in ("vo/bus_river_0", "line/bus_bell"))
    assert len(tape) == len(dry), "The bell is as long as it was on the tape"
    strokes = [envelope(read(name), 690, 795, .01) for name in ("vo/bus_river_0", "line/bus_bell")]
    assert np.corrcoef(*strokes)[0, 1] > .9, "Not the strokes of the tape"
    # Between two strokes, and between the tones of the bell, there is water.
    under = []
    for x in (tape, dry):
        part = band(x, 1850., 2180.)
        gap = np.concatenate([interval(part, at - .10, at - .01) for at in np.arange(.58, 3.0, .382)])
        under.append(20*np.log10(gap.std()/x.std()))
    assert under[0] > under[1] + 4., "Water under the bell on the Ridge"
    for name in ("bus_nine", "bus_nine_again"):
        taps = envelope(read("line/" + name), 1300, 2700, .01)
        peaks = signal.find_peaks(taps, height=taps.max()*.22, distance=14)[0]
        assert len(peaks) == 9, f"{len(peaks)} taps in {name}"
    # The door opens and shuts. In between nobody sets a foot on the iron step.
    halt = band(read("line/bus_halt"), 320., 2900.)
    loudest = [np.sqrt(np.convolve(interval(halt, *part)**2, np.ones(1200)/1200, "valid")).max()
               for part in ((3.4, 4.2), (4.4, 9.9), (10., 10.8))]
    assert loudest[1] < .7*min(loudest[0], loudest[2]), "Somebody gets on"
    clip = read("line/bus_clip")
    assert interval(clip, .70, 1.0).std() < .03*clip.std(), "Something is left after the key has come up"
    wipers = envelope(read("line/bus_road"), 1500, 2300, .02)
    turn = np.array([wipers[(np.arange(len(wipers)) % 65)//5 == i].mean() for i in range(13)])
    assert turn.max() > 1.7*turn.min(), "No wipers"
    print(f"LINE QA  Nine taps twice, a door that nobody uses, wipers every 1.3 s, the bell of the tape. "
          f"Under it {under[0]:.0f} dB on the tape, {under[1]:.0f} dB on the Ridge")


def open_lines():
    """The receivers of the long shift, measured through the same wire."""
    # He counts whoever is on the bus, and one more.
    for name, count in (("bus_one", 1), ("bus_four", 4), ("bus_five", 5)):
        taps = envelope(read("line/" + name), 1300, 2700, .01)
        peaks = signal.find_peaks(taps, height=taps.max()*.22, distance=14)[0]
        assert len(peaks) == count, f"{len(peaks)} taps in {name}"
    # Hung up means that nothing follows. The line dies in this second.
    for name, hook in (("hall_up", 1.76), ("store_up", 1.5), ("motel_up", 1.99), ("mill_up", 1.84),
                       ("booth_up", 1.96), ("hall_small_up", 2.94), ("bus_clip", .63)):
        up = band(read("line/" + name), 320., 2900.)
        assert interval(up, hook - .3, hook).max() > .08, f"No hook at {hook} s in {name}"
        assert interval(up, hook + .09, len(up)/SR).std() < .04*up.std(), f"Something follows the hook in {name}"
    # What never stops must not tick where it starts again.
    for name in ("bus_cab", "bus_road", "hall_roof", "hall_tubes", "hall_kettle", "store_rain", "store_cooler",
                 "motel_room", "mill_roof", "mill_line", "booth_rain", "booth_cord", "other_wire"):
        bed = read("line/" + name)
        seam = np.abs(np.diff(np.concatenate((bed[-3:], bed[:3])))).max()
        assert seam < np.abs(np.diff(bed)).max(), f"Audible seam in {name}"
        assert len(bed) > 5*SR, f"{name} comes round too soon"
    # Drawn from one intake of the take that Maris played, and never the same.
    breaths = [read(f"line/other_breath_{i}") for i in (1, 2, 3, 4)]
    for i, one in enumerate(breaths):
        assert 1. < len(one)/SR < 2.6 and np.abs(one).max() > .05, "No breath"
        for two in breaths[:i]:
            n = min(len(one), len(two))
            assert np.abs(signal.correlate(one[:n], two[:n])).max() < .4*n*one[:n].std()*two[:n].std(), "The same breath"
    print("OPEN LINE QA  One, four and five taps, seven hooks with nothing behind them, thirteen seams, four breaths")


def fire_two(name):
    horn = envelope(read(name), 393, 890, .05)
    pulses = signal.find_peaks(horn, distance=19, prominence=horn.max()*.51)[0]
    assert len(pulses) == 2, f"Expected two pulses, found {len(pulses)} in {name}"
    assert horn[24:31].mean() < horn.max()*.23, f"Lost gap in {name}"


def paperwork():
    stamp = read("field/punch")
    page = read("field/slip")
    cut = read("field/snip")
    onset = np.flatnonzero(np.abs(stamp) > .25 * np.max(np.abs(stamp)))[0] / SR
    assert onset < .010 and interval(stamp, 0., .01).std() > .12, "Late time clock impact"
    assert interval(stamp, .118, .146).std() > 1.5 * interval(stamp, .082, .109).std(), "No metal return"
    assert page.std() < .8 * min(stamp.std(), cut.std()), "Paper too loud beside the tools"
    assert interval(page, .4, .58).std() > 1.4 * interval(page, .11, .24).std(), "Missing paper slide"
    assert interval(cut, .032, .049).std() > 2. * interval(cut, .117, .142).std(), "Weak ticket cut"
    print(f"PAPER QA  Time clock at {1000*onset:.2f} ms, spring return, paper slide and ticket cut")


def seated():
    seat, rise = (read("field/" + name) for name in ("sit", "rise"))
    squeak = read("field/spindle")
    for sound in (seat, rise):
        assert .50 < len(sound)/SR < .72 and np.max(abs(sound)) < .54, "Chair transient too strong"
        assert band(sound, 1250, 5540).std() > .011, "Missing cloth movement"
        loaded = sound[round(.011*SR):][:len(squeak)]
        assert np.corrcoef(loaded, squeak[:len(loaded)])[0, 1] > .30, "Unfamiliar chair sound"
    # The feet take the load early when sitting. When rising the rollers follow.
    def weight_time(sound):
        low = band(sound, 64, 354)**2
        return np.sum(low*np.arange(len(low)))/(low.sum()*SR)
    assert weight_time(rise) > weight_time(seat)+.094, "Caster weight no longer follows standing"
    turn = read("field/turn")
    assert len(turn)==len(rise) and turn.std()<.70*rise.std(), "Empty chair gained the weight of an occupant"
    assert interval(turn,.47,.51).std() > 3*interval(turn,.56,.6).std(), "No swivel stop"
    leaf = read("field/page_down")
    assert interval(leaf,.131,.256).std() > 1.8*interval(leaf,.311,.43).std(), "Page does not settle"
    nibs = [read(f"field/graphite_{i}") for i in (1,2,3)]
    assert len({len(x) for x in nibs}) == 3, "Repeated identical pencil strokes"
    for nib in nibs:
        assert .085 < len(nib)/SR < .125, "Graphite exceeds the 125 ms writing interval"
        assert nib.std() < leaf.std() and abs(nib).max()<.32, "Pencil competes with the page"
        assert band(nib,1870,7110).std() > 5*band(nib,77,390).std(), "Lost graphite texture"
    print("SEATED QA  Chair load, empty spindle, page contact and three fast graphite strokes")


def equipment():
    switch = read("field/dial_key")
    assert interval(switch, 0, .01).std() > .026, "Late key contact"
    down, up = interval(switch, .01, .026), interval(switch, .089, .108)
    assert .21 < up.std()/down.std() < .62, "Missing or heavy phone spring"
    gates = [read(f"field/squelch{i}") for i in range(3)]
    assert np.ptp([len(x) for x in gates]) > .05*SR, "Identical tuning cadence"
    for gate in gates:
        assert len(gate) < .26*SR and interval(gate, 0., .02).std() < .001, "Hiss covered detent"
        assert .032 < gate.std() < .053 and gate[-480:].std() < .003, "Open squelch"
    for key, travel in (("pickup", .161), ("hangup", .315), ("cassette", .035),
                        ("cassette_stop", .078), ("lamp", .022)):
        x = read("field/" + key)
        assert abs(x[:round(.01*SR)]).max() > .09, "No initial " + key
        assert interval(x, travel, travel+.014).std() > .104, "Mistimed equipment contact " + key
    visitor = read("vo/behind_0")
    assert len(visitor) == round(4.2*SR), "Check mouthpiece and chair timing"
    assert interval(visitor, 1.64, 2.24).std() < .0001, "Voice leaked into the spindle sound"
    front, back = interval(visitor, .17, 1.21), interval(visitor, 2.44, 3.69)
    assert front.std() < back.std()*.83, "Voice no longer approaches"
    # The midrange stays legible. Both the bass and air return at the desk.
    for edges in ((100, 350), (3600, 7100)):
        assert band(back, *edges).std() > 3*band(front, *edges).std(), "Lost door filter"
    print("EQUIPMENT QA  Receiver springs, tape key, lamp, two visitor positions")


def storm():
    front, side = (read("field/" + k) for k in ("pane", "side"))
    roof, rate = sf.read(RES / "field/roof.ogg")
    assert rate == SR and roof.shape == (29*SR, 2) and roof.mean(axis=1).std() > .07
    assert len(front) == 16*SR and len(side) == 19*SR, "Repeated window patterns"
    # A delayed copy also fails. The high-water gust may correlate, but not
    # the individual drops along the length of each window.
    same = signal.correlate(front, side, mode="full", method="fft")
    assert abs(same).max() < .08*np.linalg.norm(front)*np.linalg.norm(side)
    for cycle in (front, side, roof[:, 0], roof[:, 1]):
        assert abs(cycle[0] - cycle[-1]) < 5*np.std(np.diff(cycle)), "Discontinuous rain loop"
    core = read("field/transformer")
    assert np.argmax(spectrum(core, 1., 2.)) == 120, "Mains frequency changed"
    assert interval(core, 9., 10.).std() > 1.19*interval(core, 4., 5.).std(), "Static transformer load"
    wail = read("field/siren")
    pitches = [np.argmax(spectrum(wail, t, t+1.)) for t in (1., 3., 6., 8.)]
    assert pitches[1] > 1.5*pitches[0] and pitches[3] > 1.5*pitches[2]
    assert interval(wail, 4., 5.).std() > 1.65*interval(wail, 8., 9.).std(), "Car did not recede"
    drops = [read(f"field/drip{i}") for i in range(4)]
    for drop in drops:
        assert .09 < interval(drop, 0., .01).std() < .24 and drop.std() < .043
        for i in range(5):
            impact = 2.*(.58 + .117*i)/9.81
            assert interval(drop, impact, impact+.008).std() > .007, "Missing splash at visible return"
    assert abs(np.corrcoef(drops)-np.eye(len(drops))).max() < .63, "Reused bucket drop"
    print("STORM QA  Independent panes, roof, live transformer, passing siren and five splash returns")


def room():
    roof, fan, radio = (read("field/" + k) for k in ("ceiling", "bearing", "bleed"))
    assert band(roof, 49, 224).std() > 4*band(roof, 471, 2300).std(), "Lost weight overhead"
    assert band(fan, 289, 963).std() > 5*band(fan, 1710, 4560).std(), "Bearing too bright"
    assert band(radio, 970, 1670).std() > 4*band(radio, 49, 224).std(), "Lost radio band"
    boots = [read("field/wet_step" + str(i)) for i in range(3)]
    for boot in boots:
        heel, toe = interval(boot, 0., .104), interval(boot, .134, .227)
        assert .53*heel.std() < toe.std() < .98*heel.std(), "Wet step lost its heel or toe"
        assert band(toe, 950, 3790).std() > .014, "Dry tread"
        assert interval(boot, .333, .43).std() < .14*toe.std(), "Late water masks next step"
    assert abs(np.corrcoef(boots)-np.eye(len(boots))).max() < .6, "Identical steps"
    print("ROOM QA  Roof strain, turning fan, radio spill and three wet steps")


def orchard():
    car = read("field/cruiser")
    assert len(car) == 12*SR, "The car no longer passes the window at six seconds"
    near = interval(car, 5., 7.).std()
    assert near > 5*max(interval(car, 0., 1.).std(), interval(car, 11., 12.).std())
    radio = spectrum(car, 5.465, 5.536)[1280:1550]
    assert radio.max() > 4*np.median(radio) and abs(np.argmax(radio)+1280-1373) < 12
    print("ORCHARD QA  Twelve-second center pass and short radio chirp")


def coat_ticket():
    single = read("campaign/field/brass_drop")
    pair = read("campaign/field/brass_pair")
    for x in (single, pair):
        onset = np.flatnonzero(abs(x) > .23*np.max(abs(x)))[0]/SR
        assert .50 < onset < .56, "Button overlapped the end of the paper"
    roll = interval(pair, .832, 1.08).std()
    assert roll > 6*interval(single, .832, 1.08).std(), "Missing second rim"
    assert interval(pair, 1.22, 1.286).std() > 2*roll, "No final click"
    print("COAT QA  One brass snap, two rolling rims and a final click")


def door_patterns():
    reference = read("field/knock")
    hits = [interval(reference, at, at+.219).std() for at in (0., .359, .953)]
    inside = [read(f"field/strike_{i}") for i in range(1, 4)]
    outside = [read(f"field/reply_{i}") for i in range(1, 4)]
    for near, far in zip(inside, outside):
        for x in (near, far):
            onset = np.flatnonzero(abs(x) > .23 * np.max(abs(x)))[0]
            assert onset < .003*SR, "Door test starts late"
            level = interval(x, 0., .219).std()
            assert .82*min(hits) <= level <= 1.1*max(hits), "Different door knock level"
            assert x[round(.225*SR):].std() < .02, "Door tail masks the next beat"
        assert band(near, 650, 3700).std() > band(far, 650, 3700).std(), "Missing plate edge"
        assert interval(band(far, 570, 2400), .085, .157).std() > .008, "Loose latch went silent"
    for bank in (inside, outside):
        assert np.max(abs(np.corrcoef(bank)-np.eye(3))) < .84, "Repeated knock sample"
        for seconds in (.25, 1.8):
            step = round(SR*seconds)
            pattern = np.zeros(5*step + len(bank[0]))
            for i, x in enumerate(bank * 2):
                pattern[i*step:i*step+len(x)] += x
            assert np.max(abs(pattern)) < .7, "Clipped knock pattern"
    receipt = read("field/teletype")
    assert .02 < receipt.std() < .5*min(hits), "Terminal alert level"
    assert abs(np.argmax(spectrum(receipt, .033, .118)) - 1229) < 4, "Terminal bell changed"
    print("CONTACT QA  Three plate strikes and replies at 0.25 s and 1.8 s, terminal receipt")


def lamp_test():
    relay = read("field/lamp_relay")
    pane = read("field/lamp_glass")
    assert .018 < np.argmax(abs(relay))/SR < .043, "Indicator armature missed its stop"
    assert .35 < pane.std()/relay.std() < .73, "Window reply should be fainter than the relay"
    assert abs(np.argmax(spectrum(pane, .045, .142)) - 1943) < 5, "Missing glass resonance"
    assert interval(pane, .072, .12).std() > 3*interval(pane, .214, .27).std(), "Pane did not settle"
    print("LAMP QA  Desk relay and quieter sympathetic tick in the window")


def rear_latch():
    first = read("vo/bus_river_3")
    second = read("vo/cal_aftermath_1")
    # Each latch is mixed over a different bus bed. Compare the actual impacts
    # and their relative timing after subtracting low engine and water noise.
    def strikes(x, delay):
        start = len(x)/SR - 1.78 + delay
        part = band(interval(x, start, start+.81), 479, 3480)
        for t in (.367, .481):
            assert interval(part,t,t+.035).std() > 2*interval(part,t-.04,t-.01).std(), "Weak latch"
        return interval(part, .365, .548)
    a = strikes(first, .084)
    b = strikes(second, .240)
    gain = 20*np.log10(b.std()/a.std())
    assert -15. < gain < -11., "Wrong distance on callback"
    assert np.corrcoef(a, b)[0, 1] > .90, "Changed latch between the two calls"
    assert np.argmax(signal.correlate(a,b)) == len(b)-1, "Jamb moved between calls"
    print(f"PASSENGER QA  Both impacts line up, callback {gain:.1f} dB below first call")


def small_speaker():
    # Check a restricted passband before spatialization. test_encounter.gd
    # checks the actual stereo mix for cancellation when folded to mono.
    sos = signal.butter(3, [380., 3650.], "bandpass", fs=SR, output="sos")

    def level(key, start=0., end=None):
        x = read("vo/" + key)
        speech = x[round(start*SR):None if end is None else round(end*SR)]
        filtered = signal.sosfilt(sos, speech)
        db = 20*np.log10(max(1.e-9, filtered.std()))
        assert db > -30., f"Lost speech band in {key} at {start}s"
        return db

    cal = [level(key) for key in ("cross_cider_0", "bus_warn_0", "cal_ridge_0",
                                  "bus_saved_0", "bus_saved_1", "bus_saved_2")]
    # Exact slots matter for the handover, trailer and rescue deadlines.
    # Listen for a few words that can disappear on a narrow speaker.
    for key, frames, start, end in (
        ("handover_0", 100819, 2.89, 3.33),     # first
        ("handover_3", 141879, 1.67, 3.27),     # 155.7
        ("handover_4", 137023, 2.87, 3.66),     # beige phone
        ("handover_6", 112864, .695, .86),      # if
        ("weather_1", 130979, 4.63, 5.21),      # at one
        ("checkin_0", 133331, 4.71, 5.37),      # bowing
        ("checkin_1", 171394, .157, .63),       # Cal's
        ("motel_1", 116972, .82, 1.097),        # was
        ("bus_clue_0", 133343, 4.84, 5.346),    # why
        ("bus_confirm_0", 130570, 4.384, 5.23), # you called it
    ):
        x = read("vo/" + key)
        assert len(x) == frames, f"Opening timing changed for {key}"
        assert 20*np.log10(x.std()) <= -18., f"Opening pickup too loud on {key}"
        level(key, start, end)
    # Check the negative and both landmarks in the emergency, then the
    # head count, the alternate report and the question from room six.
    for key, frames, phrases in (
        ("bus_river_3", 147840, ((2.45, 2.82), (3.59, 4.03))),
        ("bus_river_5", 117263, ((1.66, 2.14), (2.79, 3.23), (3.79, 4.65))),
        ("bus_present_0", 76246, ((.10, .49), (1.32, 1.68), (1.77, 2.15), (2.69, 3.06))),
        ("bus_saved_1", 125192, ((.16, 1.06), (1.32, 2.26), (4.34, 4.976))),
        ("bus_lost_0", 124705, ((.75, 1.77), (1.93, 2.9), (3.45, 4.78))),
        ("medic_saved_1", 104502, ((.10, 1.46), (1.87, 2.49), (3.09, 3.53), (3.79, 4.19))),
    ):
        assert len(read("vo/" + key)) == frames, f"Rescue timing changed for {key}"
        for start, end in phrases:
            level(key, start, end)
    # Check the quiet wipe and the two hesitations in the radio reports.
    for key, first, pause, last in (
        ("bus_present_0", (1.77, 2.15), (2.269, 2.407), (2.69, 3.06)),
        ("bus_lost_0", (1.93, 2.90), (3.03, 3.35), (3.45, 4.78)),
        ("medic_saved_1", (.10, 1.46), (1.51, 1.717), (1.87, 2.49)),
    ):
        radio = signal.sosfilt(sos, read("vo/" + key))
        quiet = interval(radio, *pause).std()
        assert 3 * quiet < min(interval(radio, *first).std(), interval(radio, *last).std()), key
    window = [level("window_warning_0", .19, 1.84), level("window_warning_0", 2.17, 4.06)]
    visitor = [level("behind_0", .21, 1.25), level("behind_0", 2.55, 3.96)]
    assert np.ptp(cal) < 4., "Driver level jumps between phone and revised recording"
    assert cal[-1] - min(window) < 9., "Whisper disappears after the driver's report"
    assert np.ptp(visitor) < 6., "One half of the visitor's reply disappears"
    quietest = min(window + visitor + [level("self_0")])
    print(f"SPEAKER QA  380–3650 Hz, driver spread {np.ptp(cal):.1f} dB, quietest voice {quietest:.1f} dBFS")


def ridge_cut():
    bus = read("vo/bus_saved_3")
    medic = read("vo/medic_blocked_0")
    brighter = []
    for clip, start in ((bus, .151), (medic, 1.094)):
        horn = spectrum(clip, start+.1, start+.85)
        for note in (311, 369, 466):
            assert horn[note] > 8*np.median(horn[290:510]), f"Missing ambulance horn at {note} Hz"
        brighter.append(horn[1320:3200].max()/horn[280:500].max())
    assert brighter[0] < .35*brighter[1], "No glass between children and horn"
    assert bus.std() < .85*medic.std(), "Aisle should be quieter than Medic Three"
    assert interval(bus, 2.19, 2.30).std() > 2*interval(bus, 1.41, 2.10).std(), "No thermos landing"
    print("RIDGE QA  Same three horn pitches across the detour, rolled bottle and stop")


def demo():
    # Ora holds the thought after "keep" as the view moves into the hall.
    speech_pause("coda/coda_ora_0", 160431, (4.98, 5.09), (5.17, 5.51), (5.62, 5.89))
    # The driver has just answered. Lenora has heard something on the line.
    speech_pause("vo/bus_present_0", 76246, (.17, .53), (.596, .695), (.78, 1.12))
    speech_pause("vo/medic_blocked_4", 101274, (1.37, 1.79), (1.98, 2.64), (2.75, 3.41))
    rear_latch()
    ridge_cut()
    small_speaker()
    seated()
    survey()
    equipment()
    storm()
    room()
    orchard()
    door_patterns()
    lamp_test()
    paperwork()
    ringing()
    one_ring()
    red_pencil()
    crossing("vo/bus_river_0", .20)
    crossing("line/bus_bell", .20)
    bus_line()
    fire_two("vo/bus_river_4")
    exchange = read("vo/relay_shock_4")
    assert interval(exchange, .07, .34).std() > .04
    assert interval(exchange, .85, 1.54).std() < .002, "The main did not cut out"
    print("DEMO SIGNAL QA  Both bells, ten DTMF pairs, crossing bell, double siren and power loss")


def pencil_test():
    """Check the encoded handset clues, after filtering and compression."""
    tracks = []
    replies = []
    for location, delay in (("kitchen", .25), ("stockyard", 1.15)):
        take = read(f"campaign/vo/c4_ident_{location}_0")
        assert len(take) == round(3.8*SR)
        tracks.append(interval(take, .1, .60))
        for when in (.18, .49):
            tap = interval(take, when, when+.035)
            assert tap.std() > .08, f"Quiet {location} tap"
            assert interval(take, when-.09, when-.02).std() < .019, f"Early {location} tap"
        reply = .49+delay
        assert interval(take, .62, reply-.015).std() < .019, f"Early {location} reply"
        assert interval(take, reply+.02, reply+.084).std() > .062, f"Late {location} reply"
        assert interval(take, reply+.16, reply+.43).std() > .08, f"Missing {location} sob"
        note = spectrum(take, reply+.84, reply+1.23)
        assert 300 < np.argmax(note) < 345, f"Missing {location} hummed note"
        replies.append(interval(take, reply, reply+1.45))
    assert np.corrcoef(tracks)[0, 1] > .98, "Changed pencil attack"
    similarity = np.corrcoef(replies)[0, 1]
    assert similarity > .98, f"Different girls on the two lines ({similarity:.3f})"
    print(f"GRANGE QA  Two taps, replies 0.25 and 1.15 s later, correlation {similarity:.3f}")


def logbook():
    ruth = envelope(read("campaign/vo/c2_idle_0037_0"),1050,3890)
    assert ruth[:9].max() > .09 and ruth[67:171].mean() > .035, "Missing relay or log entry"
    carbon = envelope(read("campaign/vo/c6_last_safe_0"),1050,3890)
    first = carbon[23:99]
    # The second impression is a little quicker, with the same pause at the colon.
    second = np.interp(np.arange(len(first))*.965+116,np.arange(len(carbon)),carbon)
    assert np.corrcoef(first,second)[0,1] > .83, "Time was not written twice"
    assert 3*carbon[99:116].mean() < min(first.mean(),second.mean()), "No gap between entries"
    chairs = read("campaign/vo/c6_roll_danger_0")
    floor = envelope(chairs,140,426)
    assert floor[319:329].mean() > 2*floor[:25].mean(), "Missing final cabinet impact"
    rails = envelope(chairs,1050,3890)
    hits = signal.find_peaks(rails,prominence=.038,distance=10)[0]
    assert len(hits) >= 11 and hits[0]>=36, "Chair row did not drag before falling"
    print("LOGBOOK QA  Relay, repeated graphite phrase, chair row and last cabinet impact")


def campaign():
    open_lines()
    logbook()
    coat_ticket()
    root = "campaign/vo/"
    # Keep shunt and too separate. On the other branch, leave Kit a
    # moment after naming Pat's wife, clear of the opening radio burst.
    speech_pause(root + "c5_lights_danger_3", 104000, (3.26, 3.47), (3.53, 3.66), (3.74, 3.91))
    speech_pause(root + "c5_lights_loss_0", 115863, (.72, .90), (1.05, 1.29), (1.36, 1.49))
    speech_pause(root + "c6_end_staffed_0", 109077, (2.15, 2.34), (2.62, 2.99), (3.12, 3.28))
    speech_pause(root + "c6_end_chorus_0", 107436, (2.96, 3.19), (3.51, 3.63), (3.68, 3.89))
    ora = read(root + "c2_check_ora_2_0")
    assert len(ora) == 127932, "Ora's open line changed duration"
    phone = band(ora, 380., 3650.)
    for gap, word in (((1.695, 1.868), (1.925, 2.33)), ((3.55, 3.79), (3.84, 4.12))):
        assert 5 * interval(phone, *gap).std() < interval(phone, *word).std(), "Ora lost her pause"
    crossing(root + "c2_spur_danger_0", .15)
    carrier = read(root + "c3_tower_danger_0")
    high = np.argmax(spectrum(carrier, .14, .45))
    low = np.argmax(spectrum(carrier, 2.65, 2.96))
    assert abs(high/low - 2.) < .012, "Tower carrier did not fall a full octave"
    cutoff = read(root + "c3_tower_danger_3")
    assert np.argmax(spectrum(cutoff, .14, .45)) == low, "Tower carrier changed frequency"
    assert interval(cutoff, 1.78, 2.14).std() < .038, "Carrier did not drop"
    contacts = envelope(read(root + "c3_party_danger_0"), 540, 3270)[:95]
    pulses = signal.find_peaks(contacts, distance=9, prominence=contacts.max()*.18)[0]
    assert len(pulses) == 6, f"Expected six contacts, found {len(pulses)}"
    # Ira turns away to reach Sol, then returns for his question.
    speech_pause(root + "c4_gravel_word_0", 111716, (.20, 1.12), (1.29, 1.88), (2.01, 2.55))
    question = band(read(root + "c4_gravel_word_1"), 380., 3650.)
    assert interval(question, .22, .83).std() > .055 and interval(question, 1.62, 1.97).std() > .055
    # Lyle releases “it” before “unless”. Protect the original decision window.
    speech_pause(root + "c6_last_sacrifice_1", 91021, (.61, .74), (.81, .95), (1., 1.18))
    speech_pause(root + "c6_readback_0", 116659, (.4, 1.45), (1.81, 2.04), (2.2, 2.69))
    wire = band(read(root + "c6_end_unattended_0"), 380., 3650.)
    assert interval(wire, 1.54, 2.89).std() < .012, "Ruth did not wait on the wire"
    pencil_test()
    sob = read(root + "c4_ident_danger_0")
    correlation = np.corrcoef(interval(sob, .2, 1.7), interval(sob, 2.2, 3.7))[0, 1]
    assert correlation > .965, f"Expected exactly repeated sob, similarity {correlation:.2f}"
    fire_two(root + "c5_hush_danger_0")
    office = read("field/hum")
    call = read(root + "c5_lights_danger_0")
    assert np.argmax(spectrum(office, .14, .45)) == np.argmax(spectrum(call, .14, .45))
    # The telephone channel changes phase near 120 Hz. Put the room through
    # the same passband before comparing the actual waveform between arcs.
    relayed = band(office, 130., 4740.)
    for start, end in ((.07, .47), (.95, 1.22), (2.01, 3.01)):
        correlation = np.corrcoef(interval(relayed, start, end), interval(call, start, end))[0, 1]
        assert correlation > .97, f"Ballast on the call differs from the room: {correlation:.2f}"
    print("CAMPAIGN SIGNAL QA  Ora's pauses, crossing, octave, carrier, six contacts, repeated sob, siren and ballast")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--campaign", action="store_true")
    args = parser.parse_args()
    demo()
    if args.campaign:
        campaign()
