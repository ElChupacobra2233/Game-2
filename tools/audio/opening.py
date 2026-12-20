"""Delivery and breath cues for the start of the shift."""
import numpy as np
from scipy import ndimage

import dsp as d
from encounter import phrase


def air(seconds, register, tight):
    """A moving mouth and a little air caught at the back of the throat."""
    t = d.ticks(seconds)
    u = t/seconds
    opening = d.shape(u,[0.,.11,.21,.36,.54,.69,.79,.93,1.],[.16,.28,.63,.95,.78,.77,.64,.31,.09])
    air = d.noise(t,188*register,631*register,3)*(1.-opening)
    air += d.noise(t,583*register,943*register,3)*opening
    air += d.noise(t,1315*register,1781*register,3)*(.37+.28*opening)
    air += d.noise(t,2262*register,3491*register,3)*(.16+.26*(1.-opening))
    air += .17*d.noise(t,3900,6708)
    f0 = d.shape(u,[0.,.19,.41,.54,.74,.96,1.],[95,135,162,130,116,101,87])*register
    caught = d.wave(t, f0) + .59*d.wave(t,f0*2.) + .28*d.wave(t,f0*3.)
    interrupted = d.shape(u,[0.,.06,.28,.37,.51,.63,.74,.95,1.],[.04,.18,.36,.85,.49,.15,.61,.07,.02])
    air += caught*tight*interrupted
    air *= d.shape(u,[0.,.08,.27,.34,.67,.94,1.],[0.,.23,.83,1.,.48,.07,0.])
    air *= d.contour(t, 67.,.58,1.09)
    return d.norm(air)


def voice(x, marks, tilt, stress):
    """Move emphasis and pace within a phrase, keeping the cut points fixed."""
    import parselmouth as pm
    from parselmouth.praat import call
    t = np.arange(len(x))/d.SR
    length = len(x)/d.SR
    times, semitones, pace, gain = np.array(marks).T
    obj = call(pm.Sound(x,d.SR),"To Manipulation",.007,73,428)
    pitch = call(obj,"Extract pitch tier")
    points = [ (call(pitch,"Get time from index",i+1),call(pitch,"Get value at index",i+1))
                for i in range(call(pitch,"Get number of points"))]
    call(pitch,"Remove points between",0,length+.2)
    # Keep the contours of voiced consonants as the vowels change register.
    for at,hz in points:
        amount = np.interp(at,times,semitones)
        octave = 2.**((amount+d.random(-.11,.11))/12.)
        call(pitch,"Add point",at,np.clip(hz*octave,73.,375.))
    call([pitch,obj],"Replace pitch tier")
    duration = call("Create DurationTier","pace",0,length)
    normalizer = np.interp(t,times,pace).mean()
    for at,value in zip(times,pace):
        call(duration,"Add point",float(at),float(value)/normalizer)
    call([duration,obj],"Replace duration tier")
    y = np.zeros_like(x)
    d.add(y,call(obj,"Get resynthesis (overlap-add)").values[0])
    y = d.norm(y*d.ramp(t,.006,.014))
    if stress:
        env = np.sqrt(ndimage.uniform_filter1d(y*y,411).clip(0))
        tension = d.shape(t,times,np.minimum(gain,1.))**2
        tremor = d.wave(t,d.contour(t,13.,5.2,11.8))*.27 + .47*d.contour(t,45.,-1.,1.)
        croak = d.wave(t,d.contour(t,21.,46.,71.)) + d.contour(t,113.,-.79,.88)
        air = d.noise(t,446,1190)*.37 + d.noise(t,936,2830)*.43
        y += (y*(tremor+croak*.37)+env*air*.55)*stress*tension
    exposed = d.contour(t,4.3,.82,1.10)
    y += tilt*exposed*d.band(y,1230,3981)
    return y*d.shape(t,times,gain)*d.contour(t, 7.7,.94,1.066)


# Seconds, relative semitones, local length and gain.
KIT = {
    "handover_0": [
        (0.0, -0.7, 1.0, 0.81), (0.42, -1.9, 0.92, 0.91), (0.83, -1.0, 0.91, 0.84),
        (1.37, -1.4, 1.0, 0.75), (1.55, 0.2, 1.09, 0.87), (1.88, -0.6, 0.96, 1.0),
        (2.22, -0.2, 0.84, 0.82), (2.34, 0.7, 0.91, 0.86), (2.65, -0.9, 0.91, 0.93),
        (3.1, 0.91, 1.07, 1.0), (3.42, 1.74, 1.3, 0.94), (3.66, 0.3, 1.1, 0.63),
        (3.99, -1.7, 0.94, 0.59), (4.2, -2.0, 1.0, 0.38),
    ],
    "handover_1": [
        (0.0, -1.0, 1.0, 0.81), (0.15, -0.3, 1.14, 0.82), (0.32, 0.5, 1.23, 1.15),
        (0.49, 0.3, 0.95, 1.07), (0.92, -1.4, 0.87, 0.79), (1.26, -2.0, 0.84, 0.74),
        (1.63, -1.0, 1.0, 0.79), (1.84, -0.5, 0.94, 0.95), (2.21, -1.7, 1.12, 0.91),
        (2.69, -2.0, 1.21, 0.81), (3.01, -1.1, 1.16, 0.73), (3.21, -0.1, 1.21, 0.86),
        (3.52, -1.8, 0.86, 0.69), (3.82, -0.9, 0.88, 0.62), (4.14, -2.4, 1.09, 0.49),
        (4.48, -2.0, 1.0, 0.43),
    ],
    "handover_2": [
        (0.0, -0.4, 1.0, 0.87), (0.35, -1.7, 0.92, 0.88), (0.6, -0.2, 0.85, 1.0),
        (0.98, -2.4, 1.2, 1.1), (1.17, -2.0, 1.18, 0.96), (1.44, -2.1, 0.91, 0.72),
        (1.74, -1.4, 0.89, 0.79), (2.04, -2.6, 0.91, 0.78), (2.49, -0.2, 1.07, 0.92),
        (2.86, -0.7, 0.88, 0.86), (3.38, -1.9, 1.1, 0.77), (3.71, -2.8, 1.12, 0.53),
        (4.09, -2.0, 0.93, 0.56),
    ],
    "handover_3": [
        (0.0, -2.0, 0.93, 0.76), (0.35, -1.2, 0.9, 0.78), (0.77, -0.5, 0.94, 0.82),
        (1.01, 0.7, 1.14, 1.0), (1.39, -1.0, 0.91, 0.72), (1.79, 0.48, 1.12, 1.0),
        (2.43, -0.79, 1.12, 0.96), (2.89, -0.94, 1.18, 1.0), (3.27, -1.22, 0.96, 0.63),
        (3.49, -0.8, 0.8, 0.66), (3.75, 0.76, 0.94, 0.91), (4.03, -1.0, 0.84, 0.79),
        (4.36, -0.11, 1.1, 0.94), (4.65, -0.74, 1.0, 0.95), (4.92, -1.86, 0.88, 0.71),
        (5.12, -1.79, 0.91, 0.78), (5.38, -2.0, 1.05, 0.78), (5.88, -2.0, 0.99, 0.57),
    ],
    "handover_4": [
        (0.0, -0.7, 1.0, 0.8), (0.26, -0.1, 1.01, 1.0), (0.54, -0.6, 0.97, 0.83),
        (0.91, -1.0, 1.18, 0.83), (1.2, -1.5, 0.9, 0.74), (1.39, -1.8, 0.93, 0.77),
        (1.74, -1.3, 0.89, 0.79), (2.03, -1.1, 1.0, 0.83), (2.45, -1.67, 1.04, 0.58),
        (2.68, -0.97, 1.1, 0.72), (3.11, 0.6, 1.13, 1.1), (3.5, -0.76, 0.96, 0.9),
        (3.8, 0.2, 0.92, 0.81), (4.23, -0.5, 0.93, 0.97), (4.59, 0.41, 1.14, 1.0),
        (4.96, -1.0, 0.91, 0.77), (5.32, -1.37, 1.06, 0.73), (5.69, -1.84, 1.0, 0.52),
    ],
    "handover_5": [
        (0.0, -1.6, 0.97, 0.86), (0.57, -1.8, 0.91, 0.73), (0.82, -0.76, 0.88, 0.87),
        (1.14, 0.13, 1.21, 1.0), (1.46, -1.24, 1.22, 0.76), (1.76, -1.7, 0.91, 0.79),
        (2.04, -1.1, 0.86, 0.79), (2.36, -0.33, 0.99, 0.92), (2.61, 0.47, 1.14, 1.0),
        (2.94, -2.0, 0.91, 0.68), (3.27, -2.4, 1.21, 0.5), (3.7, -2.0, 1.12, 0.44),
    ],
    "handover_6": [
        (0.0, -0.7, 1.0, 0.77), (0.36, -1.1, 1.2, 0.78), (0.55, -1.2, 1.14, 0.75),
        (0.73, -0.3, 0.79, 0.91), (0.99, -2.0, 1.12, 1.04), (1.34, -1.3, 1.06, 0.9),
        (1.68, -0.2, 0.96, 1.0), (2.26, -1.7, 0.91, 0.98), (2.65, -2.0, 1.11, 0.79),
        (2.94, -1.26, 1.04, 0.72), (3.27, -2.0, 0.99, 0.78), (3.59, -1.4, 0.86, 0.68),
        (3.82, -2.1, 0.97, 0.66), (4.12, -1.1, 1.08, 0.87), (4.37, -1.7, 1.13, 0.53),
        (4.68, -2.0, 0.94, 0.46),
    ],
}

# Off-mic air after a thought. Leave the bridge notice clean, with the
# most audible catch just before the warning about the clock.
BREATHS = {
    "handover_0": [(1.966,.23,.89,.83,.068), (3.846,.293,1.14,.71,.032)],
    "handover_3": [(3.197,.322,.93,.19,.046)],
    "handover_4": [(3.625,.199,1.15,.23,.029)],
    "handover_5": [(3.31,.341,.93,.66,.045)],
    "handover_6": [(2.595,.335,.82,.64,.091)],
}


def handover(studio, key, line, x):
    """Kit is recording for a colleague who already knows the job."""
    marks = KIT[key]
    # Give proper names room and separate instructions that run together
    # in a single take. The overall duration stays fixed for the recorder.
    text = line["text"]
    if key == "handover_0":
        greeting, note = text.rsplit(". ", 1)
        x = np.zeros_like(x)
        d.add(x, phrase(studio, "Kit", greeting+"."), .107,.98)
        d.add(x, phrase(studio, "Kit", note.replace("first this","first, this")), 2.212,.94)
    elif key == "handover_3":
        number, chart = text.split(". ", 1)
        x = np.zeros_like(x)
        d.add(x, phrase(studio, "Kit", number.replace("Vega","Vayga")+"."), .102)
        d.add(x, phrase(studio, "Kit", chart), 3.494,.91)
    elif key == "handover_4":
        contact, directory, color, request = text.split(". ")
        x = np.zeros_like(x)
        d.add(x, phrase(studio, "Kit", contact+"."), .081)
        d.add(x, phrase(studio, "Kit", directory+"."), 1.188,.86)
        d.add(x, phrase(studio, "Kit", color+"."), 2.812,.94)
        d.add(x, phrase(studio, "Kit", request), 3.819,.96)
    relaxed = key in ("handover_0", "handover_3")
    if relaxed:
        marks = [(t,s*.63,1.+(p-1.)*.58,g*.81+.19) for t,s,p,g in marks]
    d.seed("night shift "+key)
    y = voice(x, marks, -.123 if relaxed else -.18, .054 if relaxed else .091)
    for at,length,size,tight,level in BREATHS.get(key, ()):
        d.add(y,air(length,size,tight),at,level)
    d.seed(key+"room")
    return y
