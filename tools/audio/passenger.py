"""The bus driver's effort, the call after the rescue and the rear emergency latch."""
import numpy as np

import dsp as d
import distress
import equipment
from encounter import phrase

DIRECTED = {"bus_river_3", "bus_river_6", "bus_present_0", "bus_saved_0", "bus_saved_1",
            "cal_aftermath_0", "cal_aftermath_1"}
LATCH = {"bus_river_3", "cal_aftermath_1"}


def latch():
    """A steel arm sticks halfway. The pawl hits twice and the seal compresses."""
    state = d.rng.bit_generator.state
    d.seed("Rear door on Seven")
    t = d.ticks(.927)
    x = np.zeros_like(t)
    # A loose hoop, a loaded spring, then two close stops in the steel jamb.
    for at, level in ((.004,.24), (.041,.48), (.055,.23), (.224,.19),
                      (.367,1.), (.376,.37), (.481,.83), (.504,.22), (.638,.13)):
        equipment.hit(x, at, level, [184, 396, 716, 1315, 3219], .017, 1.16)
        equipment.hit(x, at+.005, level*.85, [119, 211, 274], .042, .61)
    drag = d.shape(t,[0.,.052,.083,.119,.157,.22,.29,.335,.37,.42],
                   [0.,0.,.65,1.,.58,.24,.34,.89,.13,0.])
    hz = 277 + .67* d.shape(t,[0.,.116,.192,.234,.306,.374], [0.,199.,253.,172.,324.,197.])
    angle = d.wave(t, hz*d.contour(t, 85, .89, 1.13))
    chatter = d.impact(len(t), 340., 1.5)
    tongue = d.ring(chatter, 968., .011) + .53*d.ring(chatter, 2246., .008)
    x += drag*(.051*angle + .097*d.norm(tongue) + .084*d.noise(t, 354, 2716))
    for at, level in ((.367, .17), (.481, .13)):
        s = d.ticks(.421)
        skin = d.modes(s, [169, 338, 581, 1275], .084, .012)
        d.add(x, skin, at, level)
    t = d.ticks(.21)
    d.add(x, d.noise(t, 93, 354)*d.ramp(t,.014,.179), .49,.104)
    result = d.master(d.wet(d.band(x, 182, 3810), .025, .157), -20., -4.)
    d.rng.bit_generator.state = state
    return result


def tail(key, x):
    """The same latch in both versions, softer on the uneventful call."""
    if key not in LATCH:
        return x
    d.seed("bus tail " + key)
    t = d.ticks(1.91)
    doomed = key == "bus_river_3"
    if doomed:
        bed = .028*d.noise(t, 81, 473) + .014*d.noise(t, 564, 2357)
        bed += .006*d.noise(t, 1170, 3780)
        bed *= d.contour(t, 5., .42, 1.)
        d.add(bed, intake(.354, .83), .114, .21)
        d.add(bed, intake(.442, .86), 1.037, .142)
        child(bed, .726, .911, .025)
    else:
        bed = .012*d.noise(t, 82, 307) + .0033*d.noise(t, 487, 3116)
        bed += .0031*d.wave(t,117.)
    bed *= d.ramp(t, .098, .34)
    d.add(bed, latch(), .214 if doomed else .37, .823 if doomed else .177)
    return d.add(np.concatenate((x, d.zero(1.78))), bed, len(x)/d.SR-.13)


def intake(seconds, size=1.):
    """Air breaks briefly in the throat, followed by a few voiced cycles."""
    t = d.ticks(seconds)
    u = t/seconds
    open_air = d.shape(u, [0., .18, .41, .68, .81, 1.], [.04, .52, .87, .62, .37, .22])
    air = (1.-open_air)*d.noise(t, 283*size, 644*size, 3)
    air += open_air*d.noise(t, 511*size, 931*size, 3)
    air += .43*d.noise(t, 1136*size, 1577*size, 3)
    air += .22*d.noise(t, 2591*size, 3652*size)
    gain = d.shape(u, [0.,.11,.32,.46,.627,.77,.92,1.], [0.,.22,.48,.73,.55,.29,.08,0.])
    hz = d.shape(u,[0.,.37,.59,.84,1.], [92.,148.,141.,107.,98.])*size
    catch = d.wave(t,hz) + .62*d.wave(t,hz*2.) + .33*d.wave(t,hz*3.)
    return (.24*air + .23*catch*open_air)*gain*d.contour(t, 44., .67, 1.)


def child(x, at, length, level):
    # Just off the mouthpiece. Avoid an identifiable word over Cal's instructions.
    t = d.ticks(length)
    f = d.shape(t/length, [0.,.15,.35,.43,.63,.74,.85,1.],
                [264.,351.,325.,292.,257.,240.,279.,237.])
    catch = d.wave(t, f) + .63*d.wave(t, f*2.) + .49*d.wave(t,f*3.)
    catch += .31*d.wave(t, f*5.) + .4*d.noise(t, 830, 3178)
    catch *= d.shape(t/length,[0.,.09,.16,.47,.56,.81,1.],[0.,.38,.61,.22,.01,.16,0.])
    d.add(x, d.wet(catch,.043,.16), at, level)
    d.add(x, intake(.214, 1.31), at+length*.71, level*.71)


def inflect(x, contour, roughness=.025):
    t = np.arange(len(x))/d.SR
    pitch = [(pos*t[-1], hz) for pos, hz in contour]
    return distress.project(x, pitch, None, roughness)*d.ramp(t,.004,.013)


def read(studio, text, contour, roughness=.025):
    return inflect(phrase(studio, "Cal", text), contour, roughness)


def blocked(studio, line):
    first, rest = line["text"].split("! ", 1)
    please, words = rest.split(", ", 1)
    x = d.zero(4.38)
    voice = read(studio, first+"!", [(0,156),(.21,269),(.36,198),(.61,223),(.81,280),(1,175)], .123)
    d.add(x, voice, .061, 1.03)
    d.add(x, intake(.287,.9), 1.249, 2.477)
    voice = read(studio, please+"!", [(0,176),(.32,291),(.50,305),(.78,232),(1,153)], .154)
    d.add(x, voice, 1.503, 1.19)
    d.add(x, intake(.277,.94), 2.091, 2.51)
    voice = read(studio, words, [(0,157),(.18,294),(.32,179),(.47,233),(.62,262),
                                 (.69,189),(.78,249),(.84,270),(.91,224),(1,192)], .158)
    d.add(x, voice, 2.373, 1.12)
    d.add(x, intake(.297,.84), 4.022, 2.28)
    child(x, .805, .69, .33)
    return x


def comfort(studio, line):
    name, words = line["text"].split(", ",1)
    chin, up, light = words.split(". ")
    x = d.zero(5.69)
    # Turn from the mouthpiece and come down to the child's level.
    d.add(x, intake(.193, .99), .001, .44)
    voice = read(studio, name+"...", [(0,36),(.18,58),(.39,39),(.63,16),(.81,12),(1,9)], .045)
    d.add(x, voice, .146, .97)
    d.add(x, intake(.244,.89), 1.036, 1.27)
    voice = read(studio, chin.capitalize()+".", [(0,23),(.25,31),(.47,19),(.65,37),(.87,24),(1,5)], .052)
    d.add(x, voice, 1.26, .82)
    child(x, 2.207, .637, .26)
    voice = read(studio, up+".", [(0,25),(.27,29),(.5,17),(.65,8),(.84,11),(1,-3)], .038)
    d.add(x, voice, 2.823, .78)
    d.add(x, intake(.312,.96), 3.947, .89)
    child(x, 3.736, .737, .29)
    voice = read(studio, light+"..", [(0,14),(.27,23),(.43,11),(.73,1),(.87,6),(1,-6)], .017)
    # Cal leans closer to the child and drops his voice almost to a whisper.
    breath = d.noise(d.ticks(len(voice)/d.SR), 970, 1680)
    voice = .86*voice + .18*breath*abs(voice)
    d.add(x, voice, 4.38, .45)
    d.add(x, intake(.208,.9), 5.391, .21)
    return x


def relieved(studio, line):
    first, _, last = line["text"].split(". ", 2)
    x = np.zeros(125192)
    d.add(x, read(studio, first+"!", [(0,17),(.24,22),(.46,19),(.77,27),(1,1)]), .063)
    d.add(x, intake(.147), 1.148, .43)
    # Lift the second count from a whole sentence, keeping the nasal release of "nine".
    dry = studio.take("bus_saved", line)
    start = np.flatnonzero(abs(dry) > .0024)[0]
    count = dry[start+round(1.25*d.SR):start+round(2.12*d.SR)]
    count = inflect(d.norm(count), [(0,9),(.24,21),(.38,26),(.67,3),(1,-5)])
    d.add(x, count, 1.303, .77)
    d.add(x, intake(.253,.93), 2.119, .94)
    voice = read(studio, last, [(0,5),(.14,14),(.3,9),(.48,-2),(.65,11),(.76,16),(.85,7),(1,-12)])
    t = np.arange(len(voice))/d.SR
    voice *= d.shape(t/t[-1], [0.,.36,.6,.73,.89,1.],[.94,.86,.87,.78,.73,.61])
    d.add(x, voice, 2.453)
    return x


def direct(studio, key, line):
    """Return one dry take with the delivery shaped before the call filter."""
    if key == "bus_river_3":
        return blocked(studio, line)
    if key == "bus_river_6":
        return comfort(studio, line)
    if key == "bus_saved_1":
        return relieved(studio, line)
    contour = {
        "bus_present_0": [(0,5),(.16,-8),(.37,-11),(.48,5),(.61,7),(.73,-6),(.93,-3),(1,-11)],
        "bus_saved_0": [(0,13),(.13,19),(.25,-2),(.32,13),(.43,26),(.54,22),(.63,8),
                        (.75,12),(.89,4),(1,-7)],
        "cal_aftermath_0": [(0,8),(.13,3),(.23,-2),(.32,13),(.43,9),(.51,-8),
                            (.58,8),(.69,5),(.78,11),(.88,-4),(1,-11)],
        "cal_aftermath_1": [(0,7),(.19,11),(.27,4),(.44,-3),(.62,6),(.74,3),(.85,-8),(1,-11)]
    }[key]
    x = read(studio, line["text"], contour)
    if key == "bus_present_0":
        out = np.zeros(76246)
        d.add(out,x,.127)
        s = d.ticks(.251)
        d.add(out, d.noise(s,314,2304)*d.ramp(s,.09,.156),1.185,.061)
        return out
    if key == "cal_aftermath_0":
        d.add(x, intake(.197,.88), 2.475,.22)
    if key == "cal_aftermath_1":
        split = round(2.995*d.SR)
        x = np.concatenate((x[:split], d.zero(.149), x[split:]))
        t = np.arange(len(x))/d.SR
        x *= d.shape(t, [0.,1.,2.68,3.07,3.8], [1.,.94,.83,.75,.69])
    return np.concatenate((d.zero(.139), x, d.zero(.221)))
