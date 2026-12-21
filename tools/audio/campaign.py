"""Original campaign foley and reusable performance directions for chapter scripts."""
from __future__ import annotations

import numpy as np
from scipy import ndimage, signal

import distress
import dsp as d
import field


def _rushing(t):
    force = d.noise(t, 48, 323) + .58*d.noise(t, 813, 2700)
    return force * d.contour(t, 1.4, .48, 1.13)


def dam():
    """A hydraulic gate takes up the slack, then releases water."""
    t = d.ticks(4.67)
    x = d.noise(t, 43, 202) * .27 + .11*d.wave(t, 120)
    speed = d.shape(t, [0,.26,.96,2.82,3.33,4.67], [0,0,1,1,0,0])
    rev = (46 + 72*speed) * d.contour(t,2.,.979,1.021)
    drive = sum(d.wave(t,rev*k)/k**.86 for k in [1,2,3,4,6])
    x += speed*(drive+.41*d.noise(t,130,410))
    x += .21*speed*d.wave(t,rev*8.6)*d.contour(t, 6., .19,1.)
    for at in [.114,.31,2.96]:
        d.add(x, field.tap(d.ticks(.95),96,.196), at,1.35)
    for at in np.arange(.84,2.93,.192):
        d.add(x, field.tap(d.ticks(.31),191,.036),at,.48)
    x += _rushing(t)*d.shape(t,[0,1.24,2.7,3.55,4.67],[.05,.07,.34,.85,.54])
    return d.wet(x,.077,.27)


def freight():
    t = d.ticks(4.67)
    x = d.noise(t, 46, 427) + .37*d.noise(t, 620,1970)
    approach = d.shape(t,[0,1.85,2.62,4.67],[.11,.81,1.,.48])
    x *= .59*approach
    for at in np.arange(.104,4.66,.64):
        for offset in (0.,.14):
            wheel = field.tap(d.ticks(.36),133,.057,.97) + field.tap(d.ticks(.36),341,.031,.72)
            d.add(x,wheel,at+offset,.92)
    bend = 1.02 - .054 / (1 + np.exp(-2.44*(t-2.01)))
    horn = np.zeros_like(t)
    for f in [266.,323.,384.,441.]:
        horn += d.wave(t,bend*f) + .38*d.wave(t,bend*f*2) + .18*d.wave(t,bend*f*3)
    x += horn * d.shape(t,[0,.18,.32,1.71,1.9,2.44,2.58,2.93,3.16],[0,0,.74,.8,0,0,.49,.46,0])
    return d.wet(x,.087,.18)


def carrier():
    t = d.ticks(2.86)
    x = d.noise(t,186,3130)*.22 + d.noise(t,640,1380)*.12
    x += d.wave(t,60.)*.11 + d.wave(t,180.)*.09
    x += .082*d.wave(t,d.contour(t,3.,973.,1006.))*d.contour(t,9)
    x *= d.contour(t,6.,.21,1.1)
    d.add(x,field.clack("click"),.23,.6)
    d.add(x,field.static(),1.93,.41)
    return x


def switchboard():
    t = d.ticks(2.96)
    x = d.noise(t,138,922)*.053 + .073*d.wave(t,120)
    for start, number, rate in [(.095,4,.096),(.931,2,.122),(1.553,9,.091)]:
        for j in range(number):
            d.add(x, field.clack("click"), start+j*rate, .62)
            d.add(x, field.tap(d.ticks(.16),272,.029), start+j*rate+.014)
    d.add(x,field.clack("switch"),2.56,.91)
    return d.wet(x,.018,.13)


def alarm():
    t = d.ticks(2.37)
    rate = d.shape(t,[0,.42,1.18,2.21],[299,508,513,370])
    horn = d.wave(t,rate) + .43*d.wave(t,rate*2.) + .23*d.wave(t,rate*3.)
    horn += .66*d.wave(t, rate*1.24)
    return d.wet(horn*d.ramp(t,.32,.95),.088,.27)+.22*_rushing(t)


def keypad():
    x = d.zero(2.71)
    for j, key in enumerate("0009"):
        d.add(x,field.dtmf(key),.143+j*.407)
    d.add(x,field.clack("switch"),2.31)
    return x


def footsteps():
    x = d.zero(3.204)
    for at, volume in [(.081,.27),(.82,.38),(1.49,.59),(2.03,.72),(2.56,.91)]:
        d.add(x,field.step(lino=True),at,volume)
    return d.wet(x,.042,.2)


def rain():
    t = d.ticks(3.36)
    impacts = d.impact(len(t),293,3)
    x = d.noise(t,386,1770) + .4*d.noise(t,1730,5320)
    for freq in [374,603,1449,3813]:
        x += .49*d.norm(d.ring(impacts,freq,.003))
    return x * d.contour(t,1.66,.56,1.1)


def heartbeat():
    t = d.ticks(3.38)
    x = d.noise(t,83,303)*.052
    for i in range(4):
        at = i*.77+.084
        d.add(x,field.tap(d.ticks(.229),72,.047,.09),at)
        d.add(x,field.tap(d.ticks(.29),91,.073,.08),at+.164,.71)
    return d.band(x,53,412)


def broken_window():
    x = d.zero(2.35)
    d.add(x,field.tap(d.ticks(.31),118,.093),.036,2.14)
    for i in range(104):
        t = d.ticks(d.random(.074,.29))
        f = d.random(943,4238)
        hit = d.modes(t,[f,f*1.41,f*1.9],.018,.02)
        d.add(x,hit,.071+d.random()**2*1.02,d.random(.2,1.))
    d.add(x,rain(),.22,.094)
    return x


FOLEY = {"freight":freight, "dam":dam, "switchboard":switchboard, "carrier":carrier,
         "alarm":alarm, "keypad":keypad, "footsteps":footsteps, "rain":rain,
         "thunder":lambda: field.thunder()[:d.zero(4.31).size], "glass":broken_window,
         "heartbeat":heartbeat, "water":lambda: _rushing(d.ticks(3.21))}


def intake(x, level, pitch=1.):
    """Use one genuine internal pause from the read as a catch of breath."""
    t = np.arange(len(x))/d.SR
    rms = np.sqrt(ndimage.uniform_filter1d(x*x, round(.032*d.SR)).clip(0))
    candidates = np.where((t > .44) & (t < t[-1]-.29) & (rms < .044))[0]
    if len(candidates):
        gaps = np.split(candidates, np.flatnonzero(np.diff(candidates) > 1)+1)
        gap = max(gaps, key=len)
        if len(gap) > .117*d.SR:
            duration = min(len(gap)/d.SR, .36)
            d.add(x, distress.gasp(duration, pitch), gap[0]/d.SR, level)


def alarmed(x, speaker, text):
    """Accelerate weak syllables and lean into stressed vowels under strain."""
    t = np.arange(len(x))/d.SR
    power = ndimage.uniform_filter1d(x*x, round(.049*d.SR))
    level = np.sqrt(power.clip(0))
    peaks, _ = signal.find_peaks(level, height=.32, distance=round(.137*d.SR), prominence=.24)
    if len(peaks) < 2:
        return x
    register = 151 if speaker in ("Ira", "Kit", "Cal", "Lyle", "Vega") else 211
    stress = np.interp(t, t[peaks], d.random(.37, .89, len(peaks)))
    stress = stress*.51 + .53 * np.clip(level/np.percentile(level, 91), 0, 1.)
    stress *= d.contour(t, 4., .78, 1.09)
    for p in [peaks[0], peaks[-1]]:
        stress = np.maximum(stress, np.exp(-((t-t[p])/.153)**2)*.86)
    g = np.arange(0, len(t), round(.041*d.SR))
    pitch = register + stress*124
    stretch = .64 + .78*stress
    rough = .203 if register < 160 else .174
    if speaker == "June":
        # The operator must recognize June on the radio and the phone.
        # Let her own register show through as she demands the order.
        pitch = 14 + stress*43
        stretch = .81 + .34*stress
        rough = .087
    if speaker == "Ira" and text.startswith("Hugo,") and 2.91 < t[-1] < 3.31:
        # First get his attention, then turn away from the handset to shout.
        knots = [0, .19, .32, .44, .59, .71, .84, .97, 1.09, 1.27, 1.50, 1.93,
                 2.10, 2.24, 2.33, 2.49, 2.61, 2.73, 2.86, 3.03]
        pitch = d.shape(t, knots, [181, 208, 243, 273, 181, 223, 206, 284, 245,
                                   269, 178, 175, 256, 226, 310, 275, 195, 264, 301, 213])
        stretch = d.shape(t, knots, [.87, .78, .94, 1.34, 1.32, .76, .81, 1.43,
                                     .81, 1.13, .64, .39, .51, .72, 1.31, 1.13,
                                     .83, 1.67, 1.93, 1.52])
        rough = .229
    x = distress.project(x, list(zip(t[g], pitch[g])), list(zip(t[g], stretch[g])), rough)
    intake(x, .33, .83 if register < 160 else 1.09)
    x *= d.contour(t, 5.17, .62, 1.21)
    return d.norm(x)


def direct(x, line):
    """Guide new performances by temperament, urgency and channel."""
    speaker = line["speaker"]
    delivery = line.get("delivery", "")
    t = np.arange(len(x))/d.SR
    length = len(t)/d.SR
    if speaker == "Lyle":
        x = distress.project(x, [(0, -8), (length*.45, -19), (length*.87, -12), (length, -16)], None, .072)
        x *= 1 + .075*d.wave(t, 5.48)
        x += .088*d.noise(t, 780, 1820) * np.sqrt(ndimage.uniform_filter1d(x*x, 278).clip(0))
    if speaker == "Maris":
        x = .92*x + .12*d.band(d.noise(t, 210, 3610)*np.abs(x), 74, 2900)
    if delivery == "panic":
        return alarmed(x, speaker, line["text"])
    if delivery in ("urgent", "relief", "grief", "tired"):
        n = max(4, int(length*3.6))
        times = np.linspace(0., length, n)
        lo, hi, rough = {
            "urgent": (12, 49, .095), "relief": (3, 29, .06),
            "grief": (-17, 1, .051), "tired": (-13, 2, .044)
        }[delivery]
        offsets = d.random(lo, hi, n)
        x = distress.project(x, list(zip(times, offsets)), None, rough)
        if delivery in ("urgent", "relief"):
            # Give the name and the driver room on the same radio report.
            intake(x, .08 if "Mrs. Dunn" in line["text"] else .19)
    return x


def environment(x, line, scene):
    t = np.arange(len(x))/d.SR
    speaker = line["speaker"]
    if speaker == "June":
        x += .063*d.wave(t, 120.) + .088*d.noise(t, 120, 367)*d.contour(t, .56, .51, 1.)
    elif speaker == "Bea":
        x += .021*d.wave(t, 240.) + .019*d.noise(t, 940, 2240)
    elif speaker == "Ira":
        x += .075*d.noise(t, 81, 471)*d.contour(t, .78, .34, 1.)
    if scene == "c2_spur_danger":
        # Keep the crossing bell identifiable as he shouts over the wheels.
        x += .115*d.noise(t, 92, 511) + .051*d.noise(t, 860, 1820)
        for at in np.arange(.164, t[-1], .382):
            d.add(x, field.gong(d.ticks(.72), 739.5, .295), at, .084)
        if line["text"].startswith("Hugo,"):
            x += .059*d.wave(t, d.shape(t, [0, 2.3, 3.2], [813, 1041, 1120]))
    elif scene == "c2_grange_danger":
        x += .065*d.noise(t, 154, 470)
        for at in np.arange(.26, t[-1], 1.62):
            s = d.ticks(.53)
            d.add(x, d.wave(s, 1696)*d.ramp(s, .044, .061), at, .067)
        d.add(x, field.clack("locked"), .921, .19)
    elif scene == "c3_sign_danger":
        for at in [.07, .69, 2.82]:
            d.add(x, field.buzz()[:round(.17*d.SR)]*d.ramp(d.ticks(.17)), at, .069)
        x += .059*d.noise(t, 86, 492)
    elif scene in ("c2_release_danger", "c4_return_danger", "c6_slope_danger"):
        x += .123*_rushing(t)
        x += .096*d.noise(t, 51, 283)
    elif scene in ("c3_tower_danger", "c5_rescue_danger"):
        x += .124*d.noise(t, 91, 534)*d.contour(t, .98, .52, 1.)
    elif scene == "c5_lights_danger":
        x += .079*d.wave(t, 120.) + .046*d.wave(t, 480.)
        d.add(x, field.buzz(), .616, .067)
    elif scene == "c5_copy_safe":
        d.add(x, field.paper(), 1.56, .161)
    return x


# The patch sockets are brass sleeves set in a thin metal faceplate. The larger
# gate selector has a ratchet, a detent and a relay behind the cabinet.
def jack(insert):
    t = d.ticks(.52)
    x = d.noise(t, 640, 3600) * d.ramp(t, .08, .37) * .076
    events = [(.005, 1470, .014, .44), (.041, 826, .023, .35),
              (.091, 358, .035, 1.), (.115, 540, .037, .55)]
    for at, freq, decay, gain in events:
        d.add(x, field.tap(d.ticks(.23), freq, decay, .81), at if insert else .133 - at, gain)
    if insert:
        d.add(x, d.modes(d.ticks(.31), [186, 377, 621, 761], .066, .013), .101, .32)
        d.add(x, field.static()[:round(.056 * d.SR)], .082, .115)
    else:
        d.add(x, field.tap(d.ticks(.22), 232, .071), .177, .32)
        d.add(x, d.noise(d.ticks(.084), 173, 714) * d.ramp(d.ticks(.084)), .125, .22)
    return d.wet(x, .014, .16)


def jack_test():
    x = d.zero(.48)
    d.add(x, field.clack("key"), 0)
    t = d.ticks(.137)
    pilot = d.wave(t, 1004) + .21 * d.wave(t, 2008)
    d.add(x, pilot * d.ramp(t, .006, .027), .054, .28)
    d.add(x, field.tap(d.ticks(.24), 280, .036), .214, .47)
    return x


def lift():
    t = d.ticks(.32)
    drag = d.impact(len(t), 420, 1.3)
    x = .026*d.ring(drag, 427, .004) + .08*d.noise(t, 120, 1060)
    x *= d.ramp(t, .06, .19)
    d.add(x, field.tap(d.ticks(.21), 370, .026), .021, .47)
    d.add(x, field.tap(d.ticks(.13), 883, .016), .084, .36)
    return x


def gate():
    t = d.ticks(.93)
    x = .047 * d.noise(t, 92, 344) * d.ramp(t, .02, .76)
    for n in range(6):
        d.add(x, field.tap(d.ticks(.106), 317 + n*11, .022), .008 + n*.048 - n*n*.002, .46)
    d.add(x, field.tap(d.ticks(.265), 133, .076), .203, 1.)
    d.add(x, field.tap(d.ticks(.205), 526, .026), .211, .41)
    d.add(x, field.tap(d.ticks(.39), 97, .128), .254, .72)
    d.add(x, field.clack("switch"), .465, .61)
    t = d.ticks(.388)
    solenoid = d.wave(t, 119.) + .45*d.wave(t, 239.) + .22*d.wave(t, 358.)
    d.add(x, solenoid*d.ramp(t, .016, .24), .482, .26)
    return d.wet(x, .024, .17)


def slider():
    x = d.zero(.35)
    d.add(x, field.tap(d.ticks(.091), 590, .012), .006, .58)
    d.add(x, field.tap(d.ticks(.189), 219, .046), .034, .95)
    d.add(x, field.tap(d.ticks(.16), 357, .025), .052, .38)
    d.add(x, field.tap(d.ticks(.16), 610, .018), .112, .32)
    return d.wet(x, .011, .14)


def latch():
    x = d.zero(.421)
    for at, gain in [(.007, .91), (.073, .52)]:
        d.add(x, field.tap(d.ticks(.24), 173, .067), at, gain)
        d.add(x, field.tap(d.ticks(.11), 512, .011), at + .008, gain*.41)
    d.add(x, field.buzz()[:round(.12*d.SR)] * d.ramp(d.ticks(.12)), .042, .23)
    return x


def brass_buttons(pair=False):
    """A coat snap on the wooden drawer floor, or two rims rolling into each other."""
    x = d.zero(1.117 if not pair else 1.582)

    def hit(at, gain, size, wood=1.):
        s = d.ticks(.187)
        rim = d.modes(s, np.array([1243, 2359, 3829, 5950, 7520])*size, .019, .006, .28)
        rim += .62*d.noise(s, 2100, 8740) * np.exp(-s/.0028)
        bed = field.tap(s, 176, .033, .32) + .38*field.tap(s, 442, .015, .23)
        rim += .48*d.noise(s, 496, 5340) * np.exp(-s/.0037)
        d.add(x, rim*0.528 + wood*0.77*bed, at, gain)
        d.add(x, field.tap(s, 1177*size, .006, .51), at+.004, .17*gain)

    # The paper has a small tap at .48 s. Let it clear before the first impact.
    hit(.532, 1., 1.)
    hit(.617, .548, 1., .74)
    hit(.669, .34, 1., .89)
    hit(.701, .184, 1.)
    if pair:
        hit(.735, .75, 1.084)
        hit(.804, .38, 1.084)
        hit(.85, .223, 1.084, .84)
        # Shortening steps of the wobbling rims. Rolling friction stays below the impacts.
        for start, size in ((.751, 1.), (.881, 1.084)):
            at = start
            gap = .058
            while at < 1.21:
                hit(at, d.random(.055, .113), size, .49)
                at += gap
                gap = max(.014, gap*.913)
            t = d.ticks(1.219-start)
            skid = d.noise(t, 458, 1531) + .32*d.noise(t, 2314, 5910)
            d.add(x, skid*d.contour(t, 60., .23, 1.)*d.ramp(t, .04, .11), start, .03)
        # Two metal halves close once, leaving a small wooden knock.
        hit(1.227, .991, 1.084, .61)
        hit(1.231, .91, 1., .24)
        hit(1.277, .126, 1., .48)
        d.add(x, field.tap(d.ticks(.169), 268, .027, .57), 1.236, .39)
    else:
        hit(.728, .109, 1., .79)
        hit(.747, .087, 1., .83)
        hit(.766, .047, 1., .66)
    return d.wet(d.band(x, 116, 8760), .009, .128)


UTILITY = {
    "brass_drop": brass_buttons, "brass_pair": lambda: brass_buttons(True),
    "patch_in": lambda: jack(True), "patch_out": lambda: jack(False),
    "patch_lift": lift, "patch_test": jack_test,
    "gate": gate, "slider": slider, "latch": latch,
}


def rack():
    """Small ballast and extractor, a sympathetic vibration in the rack cover."""
    t = d.ticks(17.75)
    speed = 82*d.contour(t, .42, .981, 1.021)
    blades = d.wave(t, speed) + .39*d.wave(t, 2*speed) + .15*d.wave(t, 3*speed)
    air = d.noise(t, 128, 731) + .22*d.noise(t, 1172, 2451)
    x = air * (.61 + .19*blades) + .33*blades
    x += .21*d.wave(t, 120.) + .19*d.wave(t, 180.)
    cover = d.ring(d.impact(len(t), 122, 3.), 401, .013)
    x += .31*cover*d.contour(t, 1.2, .04, 1.)**3
    return d.seam(x * d.contour(t, .32, .86, 1.))


def inverter():
    """A partly loaded power inverter cycles softly above the backup cells."""
    t = d.ticks(14.75)
    f = 120 * d.contour(t, .84, .997, 1.003)
    load = d.contour(t, .49, .31, 1.)
    x = d.wave(t, f) + .58*d.wave(t, f*2) + .13*d.wave(t, f*4)
    x += .42*d.noise(t, 128, 380) + .29*d.noise(t, 581, 1007)
    x += .078*d.wave(t, 1731*load*.13+1197)*load
    x += .16*d.ring(d.impact(len(t), 510, 3.), 648, .004)
    return d.seam(x * load)


def threshold():
    """Water outside against the service threshold. The sill filters the spray."""
    t = d.ticks(26.75)
    pressure = d.contour(t, .53, .31, .96)
    x = .54*d.noise(t, 61, 292) * pressure
    x += .26*d.noise(t, 365, 914) * d.contour(t, 2., .26, .92)
    for _ in range(27):
        duration = d.random(.38, 2.7)
        s = d.ticks(duration)
        surge = d.noise(s, 174, 539) + .49*d.noise(s, 546, 1440)
        d.add(x, surge*d.ramp(s, duration*.23, duration*.71), d.random(0., 25.), d.random(.12, .58))
    d.add(x, d.ring(d.impact(len(t), 12, 5), 427, .036), 0., .29)
    d.add(x, d.ring(d.impact(len(t), 36, 3), 991, .011), 0., .14)
    return d.seam(d.band(x, 51, 1650))


def runner():
    """Rubber tread on a hard floor. Absorb the sharp heel and leave a short scrape."""
    x = d.band(field.step(), 64, 637)
    s = d.ticks(.162)
    drag = d.noise(s, 154, 976) * d.contour(s, 34., .24, .71)
    d.add(x, drag*d.ramp(s, .016, .147), .128, .25)
    d.add(x, field.tap(d.ticks(.32), 105, .071, .13), .027, .33)
    return x


BEDS = {"rack": rack, "inverter": inverter, "threshold": threshold}
SURFACES = {f"runner{i}": runner for i in range(3)}


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("only", nargs="*")
    args = parser.parse_args()
    for name, build in {**UTILITY, **BEDS, **SURFACES}.items():
        if args.only and name not in args.only:
            continue
        d.seed(name)
        loop = name in BEDS
        if name in ("brass_drop", "brass_pair"):
            samples = d.master(build(), -26. if name == "brass_drop" else -24.5, peak=-4.7)
        else:
            samples = d.master(build(), -19 if loop else -21, loop=loop)
        d.write(d.RES / "campaign/field" / f"{name}.ogg", samples)
        print(f"{name:15s} {len(samples)/d.SR:.2f}s  {np.std(samples):.3f}")
