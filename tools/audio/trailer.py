"""Render a private 60-second trailer sound edit, separate score and caption file."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
from textwrap import fill

import numpy as np
from scipy import signal
import soundfile as sf

from actors import SCRIPT
import dsp as d
import score


def stamp(seconds):
    minutes, ms = divmod(round(seconds*1000), 60_000)
    whole, decimal = divmod(ms, 1000)
    return f"00:{minutes:02d}:{whole:02d},{decimal:03d}"


def render(folder, *, sync_dial=False):
    folder.mkdir(parents=True, exist_ok=True)
    lines = json.loads(SCRIPT.read_text())
    music = score.room(True)
    sf.write(folder / "trailer_music.wav", signal.resample_poly(music, 2, 1), d.SR*2, subtype="PCM_24")
    t = d.ticks(60)
    out = music * d.shape(t, [0,.5,9.26,9.67,11.8,12.9,19.7,20.9,25.2,26.,36.,37.,40.7,42.,52.,53.],
                          [.96,.46,.44,.68,.65,.32,.43,.39,.41,.43,.29,.22,.27,.52,.52,.71])[:,None]
    captions = []
    def clip(name, at, gain, pan=0., duration=None, bank="field", fade=.21):
        x, sr = sf.read(d.RES/bank/f"{name}.ogg")
        assert sr == d.SR
        if duration:
            x = x[:round(duration*sr)]
            x = x * d.ramp(np.arange(len(x))/sr, .011, fade)
        if x.ndim == 2:
            d.add(out,x,at,gain)
        else:
            score.put(out, x, at, gain*2**.5, pan)
        return at + len(x)/d.SR

    def voice(name, at, gain=1.):
        scene, idx = name.rsplit("_",1)
        line = lines[scene][int(idx)]
        end = clip(name,at,gain,bank="vo")
        captions.append((at,end,line["speaker"].upper()+"   "+line["text"]))
        return end

    # The ordinary room, before the call.
    atmosphere = np.zeros_like(out)
    for key, at, gain in [("roof", 0., .22), ("roof", 28.6, .18), ("wind", 0., .18),
                          ("wind", 33., .13), ("fan", 0., .12), ("thunder1", 7.6, .41),
                          ("thunder0", 28., .28), ("undertow", 20., .22)]:
        x, _ = sf.read(d.RES/"field"/f"{key}.ogg")
        d.add(atmosphere, x if x.ndim == 2 else np.column_stack((x,x)), at, gain)
    ambience = d.shape(t, [0.,.09,8.65,9.42,19.68,19.8,20.6,32.,40.,42.32,42.55],
                       [0.,1.,1.,.43,.43,.03,.64,.74,.67,.56,0.])
    out += atmosphere * ambience[:,None]
    clip("switch",0,.43)
    voice("handover_0",.225)
    voice("handover_6",4.624)
    clip("red",9.49,.95,.14)
    captions.append((9.49,11.75,"[The red telephone rings.]"))
    clip("pickup",11.59,.67,.08)
    clip("bus_river_0",11.84,.83,0.,2.11,"vo")
    captions.append((11.84,13.59,"[Water. A crossing bell.]"))
    voice("bus_river_1",13.64,1.025)
    # Let the end of the child's phrase through under the receiver click.
    clip("bus_river_2",18.25,1.,.02,1.773,"vo",fade=.127)
    glass = lines["bus_river"][2]["text"].replace("] ", "]\n", 1)
    captions.append((18.28,20.04,glass))
    clip("hangup",19.84,.6)
    if sync_dial:
        # Beige keypad highlights in the 24 fps cut, including the final CALL.
        clip("pickup",20.058,.55,-.14)
        clip("dial",20.119,.34,-.12,.081,fade=.017)
        for digit, frame in zip("2174", (485,494,503,512)):
            clip("dial_key",frame/24,.30,-.14)
            clip("dial_"+digit,frame/24,.43,-.14)
        clip("dial_key",521/24,.30,-.14)
    else:
        clip("pickup",20.16,.57,-.14)
        clip("dial",20.39,.45,-.12,.42)
        for i, digit in enumerate("2174"):
            clip("dial_key",20.845+i*.225,.30,-.14)
            clip("dial_"+digit,20.845+i*.225,.43,-.14)
    captions.append((20.12,21.83,"[Dialing the beige telephone.]"))
    voice("bus_present_0",21.98)
    clip("clear",25.24,.56)
    voice("bus_saved_1",25.73)
    clip("medic_blocked_0",30.85,.68,0.,1.73,"vo")
    voice("medic_blocked_1",31.81,1.04)
    clip("static",37.13,.6)
    voice("exchange_1",37.67,.96)
    clip("wet_step0",40.56,.62,-.34)
    clip("wet_step1",41.21,.67,.27)
    clip("breath",40.57,.32,.1,1.98)
    captions.append((40.56,42.59,"[Wet footsteps. Breathing.]"))
    end = voice("self_0",43.18,.98)
    clip("knock",end+2.997,1.05,.02)
    captions.append((end+3,end+5.2,"[Three knocks.]"))
    clip("red",53.22,.73,.0)
    clip("wind",53.33,.17,0.,6.58)
    clip("click",59.68,.52)
    captions.append((53.22,55.54,"[The red telephone rings.]"))
    # Tame transient intersample peaks, retaining the three seconds of true silence.
    out = .84 * np.tanh(out/.84) * d.ramp(t,.009,.072)[:,None]
    final = signal.resample_poly(out, 2, 1)
    sf.write(folder/"trailer_full.wav",final,d.SR*2,subtype="PCM_24")
    text = ""
    previous = 0.
    for i,(start,end,body) in enumerate(captions):
        assert previous <= start < end <= 60
        previous = end
        wrapped = "\n".join(fill(row, 44) for row in body.splitlines())
        text += f"{i+1}\n{stamp(start)} --> {stamp(end)}\n{wrapped}\n\n"
    (folder/"trailer.srt").write_text(text)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--sync-dial", action="store_true",
                        help="Align 2174 and CALL with the 24 fps in-engine camera edit")
    args = parser.parse_args()
    render(args.folder, sync_dial=args.sync_dial)
