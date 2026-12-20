"""Pitch-synchronous performance direction and original nonverbal sounds."""
import numpy as np
from scipy import ndimage

import dsp as d


def gasp(length, voice=1.):
    """Short, unsteady glottal intake with a voiced catch."""
    t = d.ticks(length)
    u = t / length
    texture = d.noise(t, 320*voice, 840*voice, 3)
    texture += .56*d.noise(t, 1180*voice, 1710*voice, 3)
    texture += .32*d.noise(t, 2710*voice, 3910*voice)
    texture += .23*d.noise(t, 125*voice, 490*voice)
    hiss = d.noise(t, 1610, 6200)
    env = d.shape(u, [0,.082,.23,.48,.61,.71,.89,1], [0,.22,.91,.76,.46,.71,.45,0])
    voice = d.wave(t, d.shape(u, [0,.3,.78,1],[97,138,191,161])*voice)
    throat = texture + .19*hiss + .24*voice
    return throat * env * d.contour(t, 82, .59, 1.12)


def project(x, pitch, stretch, harshness=.14, flutter=1.):
    """Redraw pitch and emphasis on a take with PSOLA. Preserve the mouth formants."""
    import parselmouth as pm
    from parselmouth.praat import call
    length = len(x)/d.SR
    t = np.arange(len(x))/d.SR
    ratio = .889 if harshness > .17 else (.941 if harshness > .10 else .984)
    stretched = np.interp(np.arange(0,len(x),ratio), np.arange(len(x)), x)
    obj = call(pm.Sound(stretched,d.SR), "To Manipulation", .008, 69, 415)
    tier = call(obj, "Extract pitch tier")
    n = call(tier, "Get number of points")
    if n == 0:
        return x
    pts = [(call(tier,"Get time from index",i+1), call(tier,"Get value at index",i+1)) for i in range(n)]
    call(tier,"Remove points between",0,length/ratio+.1)
    times, hz = np.array(pts).T
    xx, yy = np.array(pitch).T
    # Large values paint an absolute register. Smaller values are offsets in Hz.
    if min(yy) > 100:
        offsets = (np.interp(times * ratio, xx, yy)-hz)*.736
    else:
        offsets = np.interp(times * ratio, xx, yy) * .79
    jitter = d.random(-1,1,n) * offsets * .061
    shake = np.sin(times * 6.9 * d.TAU) * offsets * .069
    for at, frequency in zip(times, np.clip(hz + offsets + jitter * flutter + shake * flutter, 78., 366.)):
        call(tier, "Add point", at, frequency)
    call([tier,obj],"Replace pitch tier")
    if not stretch:
        stretch = [(0.,1.),(length,1.)]
    if stretch:
        dur = call("Create DurationTier","delivery",0,len(stretched)/d.SR)
        sx,sy=np.array(stretch).T
        normalizer = np.mean(np.interp(t, sx, sy))
        for at,val in stretch:
            call(dur,"Add point",float(at)/ratio,val*ratio/normalizer)
        call([dur,obj],"Replace duration tier")
    transformed = call(obj,"Get resynthesis (overlap-add)").values[0]
    y = np.zeros_like(x)
    d.add(y,transformed)
    # Vocal strain adds a rough, irregular subcycle and a brighter resonant edge.
    level = np.sqrt(ndimage.uniform_filter1d(y*y, round(.015*d.SR)).clip(0))
    rough = d.wave(t,d.contour(t,25.,39.,76.)) * d.contour(t,31.,.47,1.)
    harmonics = d.band(y, 1360, 3640)
    hiss = d.noise(t, 960, 2770) + d.noise(t, 420, 1210)*.45
    f0 = np.interp(t, times*ratio, hz+offsets)
    ventricular = d.wave(t,f0*.5)
    effort = np.clip((f0-132)/115,.1,1.24)
    pressure = harshness * effort
    y = y * (1 + rough*pressure*2.56 + ventricular * pressure*1.87) + 1.02*harmonics
    y += hiss * level * pressure * .48
    attack = np.tanh(y*1.72) + .35*y
    y = (1-effort*.72)*y + effort*.72*attack
    y = y * (.52+.62*effort)
    y = np.interp(np.arange(len(y)) + 1.41 * rough, np.arange(len(y)),y)
    return d.norm(y)


def direct(key, x):
    if key == "handover_0":
        # A familiar greeting, then a small smile about the warmed cup.
        x = project(x, [(0, -4), (.4, -16), (1.11, -8), (1.54, -2), (1.76, 3),
                        (2.37, -7), (2.73, -14), (3.07, -2), (3.38, 13),
                        (3.66, 7), (3.91, -7), (4.2, -8)],
                    [(0, 1.), (.73, .94), (1.43, .97), (1.81, 1.07), (2.26, .94),
                     (2.94, .96), (3.4, 1.02), (3.71, 1.18), (4.2, .85)], .022)
        t = np.arange(len(x))/d.SR
        x *= d.shape(t, [0, 1.2, 1.84, 2.39, 3.03, 3.29, 3.79, 4.2],
                        [.92, .93, .8, 1., .92, .88, .67, .62])
        inhale = d.ticks(.226)
        air = d.noise(inhale, 386, 993) + .56*d.noise(inhale, 1530, 2640)
        d.add(x, air*d.ramp(inhale, .097, .14), 1.947, .033)
    if key == "handover_6" and len(x) > 3*d.SR:
        # A hesitation after "Oh". Borrow the time back from the pause before
        # "The clock" and the tape tail, keeping the original sample count.
        pause = round(.196*d.SR)
        start, reset = round(.369*d.SR), round(2.578*d.SR)
        y = x.copy()
        y[start:start+pause] = 0.
        y[start+pause:reset+pause] = x[start:reset]
        tail = round(.064*d.SR)
        y[reset+pause:] = x[reset+pause-tail:-tail]
        fade = round(.027*d.SR)
        y[start-fade:start] *= np.linspace(1., 0., fade)
        y[start+pause:start+pause+fade] *= np.linspace(0., 1., fade)
        x = project(y, [(0, -5), (.16, 0), (.23, -29), (.318, -76),
                        (.377, -87), (.563, -36), (.648, -15),
                        (.94, -8), (1.34, -12), (2.08, -5), (2.5, -1), (2.97, -17),
                        (3.15, -15), (3.59, -12), (3.88, -8), (4.34, -3)], None, .017)
        t = np.arange(len(x))/d.SR
        x *= d.shape(t, [0, .31, .58, .96, 2.04, 2.32, 2.77, 3.12, 4.25],
                        [.79, .58, .89, 1., .98, 1., .81, .83, .68])
    if key == "coda_ora_0":
        # She holds steady until the girl's description of the chairs.
        x = project(x,
            [(0, 1), (1.57, 4), (2.42, -3), (2.83, 4), (3.68, -4),
             (4.32, 3), (4.59, 4), (4.86, -12), (5.19, -5), (6.38, -16)], None, .042)
        t = np.arange(len(x))/d.SR
        x *= d.shape(t, [0, 3.68, 4.33, 4.63, 4.91, 5.33, 6.38],
                        [1., 1., .92, .93, .71, .81, .65])
        d.add(x, gasp(.198, 1.11), 3.957, .062)
    if key == "bus_river_1":
        x = project(x,
            [(0,152),(.18,185),(.29,250),(.39,243),(.52,188),(.60,167),(.68,235),(.76,257),(.84,250),(.90,210),(1.05,184),
             (1.35,220),(1.50,273),(1.68,292),(1.81,261),(1.95,177),(2.07,229),(2.2,254),(2.34,188),(2.47,261),(2.56,293),(2.70,268),(2.83,180),
             (3.17,179),(3.32,229),(3.46,213),(3.64,227),(3.78,188),(3.92,202),(4.04,250),(4.13,290),(4.24,273),(4.3,248),(4.4,200)],
            [(0,.77),(.55,.64),(.73,2.08),(.92,1.34),(1.12,.43),(1.34,.69),(1.57,1.49),
             (1.77,1.16),(1.93,.72),(2.32,.77),(2.59,2.1),(2.76,1.1),(2.91,.46),
             (3.21,.79),(3.66,.85),(3.99,1.25),(4.24,1.76),(4.32,1.86),(4.4,.82)],.201, flutter=.79)
        d.add(x,gasp(.204,.81),1.02,.35)
        d.add(x,gasp(.195,.77),2.91,.36)
    if key == "bus_river_3":
        x = project(x,
            [(0,176),(.19,233),(.37,247),(.58,204),(.83,248),(1.04,228),(1.13,170),(1.46,181),(1.64,251),(1.77,266),(1.92,253),(2.06,162),
             (2.37,187),(2.63,266),(2.78,247),(2.85,192),(3.09,258),(3.22,236),(3.35,195),(3.55,232),(3.71,224),(3.88,185)],
            [(0,.83),(.43,.93),(.75,.77),(.98,1.33),(1.41,.61),(1.62,1.57),(1.83,1.47),
             (2.19,.87),(2.48,.97),(2.78,1.13),(3.17,1.04),(3.56,.99),(3.83,.81)],.178, flutter=.79)
        d.add(x,gasp(.26,.73),1.12,.39)
        d.add(x,gasp(.175,1.16),2.14,.21)
    if key == "bus_river_5":
        x = project(x,
            [(0,44),(.43,69),(1.13,65),(1.47,39),(1.78,29),(2.18,42),(2.46,55),
             (2.72,29),(3.25,37),(3.67,44),(4.31,46),(4.65,19)],None,.088)
        d.add(x,gasp(.128,.84),.007,.24)
        d.add(x,gasp(.14,1.26),1.305,.22)
        d.add(x,gasp(.191,.73),2.481,.22)
    if key == "bus_river_6":
        x = project(x,
            [(0,31),(.28,22),(.76,36),(1.63,29),(1.87,42),(2.55,23),(2.93,34),
             (3.42,31),(3.72,22),(4.02,16),(4.35,29),(4.71,16),(5.21,0)],None,.072)
        d.add(x,gasp(.364,.82),.989,.29)
        d.add(x,gasp(.153,.86),2.769,.161)
        d.add(x,gasp(.149),3.865,.15)
    if key == "bus_saved_1":
        x = project(x,
            [(0,23),(.29,28),(.71,11),(.92,34),(1.45,29),(1.67,53),(1.95,33),
             (2.62,13),(3.15,8),(3.93,16),(4.25,31),(4.66,19),(4.96,6)],None,.049)
        d.add(x,gasp(.17,1.05),1.20,.16)
        d.add(x,gasp(.231,.78),2.134,.24)
    if key == "medic_blocked_4":
        x = project(x,
            [(0,159),(.25,184),(.62,177),(.97,164),(1.52,169),(1.95,145),
             (2.25,177),(2.43,201),(2.9,174),(3.39,133)],None,.021)
        d.add(x,gasp(.194,1.08),.78,.105)
    if key == "relay_shock_3":
        warning = x.copy()
        x = project(x,
            [(0,281),(.22,330),(.54,241),(.82,307),(1.1,263),(1.37,318),(1.61,325),(1.97,332),
             (2.21,300),(2.43,351),(2.74,324),(2.92,346),(3.21,385),(3.43,301)],
            [(0,.84),(.78,.72),(1.33,1.09),(1.81,.86),(2.05,1.16),(2.41,1.33),(2.71,.89),(2.89,.84),(3.13,1.63),(3.24,1.39),(3.48,.75)],.164)
        # Preserve the intelligible first warning. Push only the repeated plea.
        cross = np.clip((np.arange(len(x))/d.SR - 1.66)/.116, 0, 1)
        x = x*cross + warning*(1.-cross)
        d.add(x,gasp(.188,1.32),2.532,.51)
    return x


def wail(length, pitch, kind, size):
    """Synthetic tract with moving vowels, glottal jitter and a break into breath."""
    t = d.ticks(length)
    u = t/length
    if kind == "shout":
        curve = d.shape(u,[0,.085,.29,.44,.59,.78,.9,1],[.73,.99,1.16,1.08,1.04,1.,.8,.61])
        env = d.shape(u,[0,.047,.23,.31,.67,.81,.92,1.],[0,.46,1.,.81,.98,.69,.39,0])
        jaw = d.shape(u,[0,.12,.34,.62,.89,1.],[.35,.96,.89,.76,.45,.2])
    elif kind == "catch":
        curve = d.shape(u,[0,.18,.42,.55,.72,.8,.96,1],[.65,.86,1.12,.96,.81,.98,.71,.67])
        env = d.shape(u,[0,.08,.27,.48,.57,.67,.72,.83,1],[0,.59,1.,.69,.37,.08,.65,.43,0])
        jaw = d.shape(u,[0,.15,.46,.76,.92,1],[.56,.67,.88,.23,.47,.35])
    else:
        curve = d.shape(u,[0,.1,.23,.48,.57,.73,.8,1],[.81,.98,1.06,.91,.96,.83,.69,.58])
        env = d.shape(u,[0,.06,.21,.36,.53,.62,.84,1],[0,.49,.88,.75,.98,.45,.33,0])
        jaw = d.shape(u,[0,.18,.42,.55,.64,.78,.91,1],[.16,.84,.67,.51,.76,.41,.22,.12])
    jaw *= d.contour(t,13,.92,1.07)
    f0 = pitch * curve * d.contour(t,117,.931,1.069) * d.contour(t,7.,.953,1.042)
    f0 *= 1 + .033*d.wave(t,d.contour(t,3.7,5.6,8.9))
    phase = np.cumsum(f0)*d.TAU/d.SR
    f1 = (394+764*jaw)*size
    f2 = (2640-859*jaw)*size
    f3 = (3530-257*jaw)*size
    x = np.zeros_like(t)
    for k in range(1,15):
        f = f0*k
        response = 1. + 6.7 / np.sqrt(1 + ((f-f1)/136)**2)
        response += 8.2 / np.sqrt(1 + ((f-f2)/181)**2)
        response += 6.4 / np.sqrt(1 + ((f-f3)/237)**2)
        x += response*np.sin(phase*k-.18*k)/(k**1.16)
    x = d.norm(x)
    catch = .73 + .27*d.wave(t,d.contour(t,8,6.5,10.2))
    x *= 1. + .19*np.sin(phase*.5) + .13*d.wave(t,d.contour(t,37,28,68))
    air = d.noise(t,714,1818) + .47*d.noise(t,2254,4480)
    x += (.19+.21*(1.-jaw))*air
    return np.tanh(x * .69) * env * catch * d.contour(t,47.,.46,1.11)


def cries(seconds):
    x = d.zero(seconds)
    # Near the rear exit, by the window and at the far end of the aisle.
    for lead, pitch, shape, level, events in [
        (.014,406,1.,.92,[(.0,.73,"shout"),(.84,.63,"catch"),(1.77,1.03,"sob"),(3.06,.73,"catch"),(4.05,1.13,"sob")]),
        (.209,551,1.09,.53,[(.0,1.26,"shout"),(1.51,.72,"sob"),(2.54,1.16,"shout"),(3.87,.54,"catch")]),
        (.41,338,.92,.69,[(.0,.78,"catch"),(.91,1.34,"sob"),(2.63,.53,"catch"),(3.23,1.02,"sob")]),
    ]:
        z = d.zero(seconds)
        for at,length,kind in events:
            start = lead + at
            if start >= seconds:
                break
            d.add(z, wail(length,pitch*d.random(.88,1.08),kind,shape),start)
            d.add(z, gasp(.197,shape*1.22), start+length-.053, .139)
        x += d.wet(z,.029,.35)*level
    return d.band(d.wet(x,.056,.24),184,4180)


def shatter():
    """A single sheet fractures into many short, non-pitched impacts."""
    import field
    t = d.ticks(2.98)
    x = d.noise(t, 82, 710)*.53 + d.noise(t, 690, 2190)*.21
    x *= d.contour(t,8,.17,1.) * d.ramp(t, .47, 1.31)
    d.add(x, field.tap(d.ticks(.41),113,.091),.047,1.78)
    crunch = d.ticks(.96)
    d.add(x, (d.noise(crunch,280,861) + .59*d.noise(crunch,2300,5320))*np.exp(-crunch*7.6),.066,1.18)
    for _ in range(321):
        length = d.random(.016,.069)
        p = d.ticks(length)
        f = d.random(1159,4861)
        grain = d.wave(p,f) + .64*d.wave(p,1.413*f) + .48*d.wave(p,1.68*f)
        grain *= np.exp(-p*5.7/length)
        d.add(x, grain, .088+d.random()**2*.72,d.random(.093,.45))
    d.add(x,cries(2.68),.23,1.36)
    return x



def cabin(x, line, water):
    """Bleed from the back of the bus and the changing load on the handset."""
    import field
    t = np.arange(len(x))/d.SR
    cue = line.get("cue")
    strain = cue in ("water","crying")
    children = d.norm(cries(len(t)/d.SR))
    level = np.sqrt(ndimage.uniform_filter1d(x*x, int(.041*d.SR)).clip(0))
    low = d.contour(t,2.14,.63,1.16)
    x *= d.contour(t,6.,.73,1.1)
    if strain:
        x = np.tanh(x*.8)/.8
    if cue == "water":
        children *= d.shape(t,[0.,.69,1.06,1.35,2.65,2.97,3.44,4.4],[0.,.23,.71,.61,.42,.73,.38,.97])
        d.add(x,field.gong(d.ticks(.75),739,.181),.07,.39)
        d.add(x,field.gong(d.ticks(.65),734,.182),.463,.24)
        d.add(x,field.tap(d.ticks(.63),66,.156),2.84,.51)
        d.add(x,field.tap(d.ticks(.45),143,.107),4.30,.43)
    if cue == "crying":
        children *= d.shape(t,[0.,.41,.99,1.84,2.33,3.03,3.76],[.92,1.,.46,.74,1.,.46,.8])
        d.add(x,field.tap(d.ticks(.36),124,.088),.944,.51)
        d.add(x,field.tap(d.ticks(.36),214,.071),1.144,.35)
    if not cue:
        if line["text"].startswith("Sweetheart"):
            children *= d.shape(t,[0.,.55,1.09,1.63,2.95,3.46,4.13,5.],[.65,.48,.83,.35,.44,.6,.57,.12])
            x = d.band(x,110.,3080.)
        else:
            children *= d.contour(t,1.72,.025,.38)
    x += children*(.095 + .163*np.maximum(0.,1.-level))
    x += water*(.19 if strain else .115)*low
    x += .062*d.noise(t, 73, 140)*low
    x += .044*d.noise(t, 1720, 2870)*d.contour(t,52.,.22,1.)
    return x
