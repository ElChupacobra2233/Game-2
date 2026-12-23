"""Listens to a finished mix and tells what somebody would notice in it.

    python3 tools/town/common/hear.py FOLDER NAME     (what hear.gd has left: NAME.wav, its parts, NAME.json)
    python3 tools/town/common/hear.py FILE.wav        (any mix; then nobody can say what was going on)

silence   nothing at all is heard for longer than 1.2 s
click     the wave jumps by more than -30 dBFS from one sample to the next, or a small one
          that no sound of the game can make: they all end at 12 kHz, a cut does not
loop      a pattern comes again within 20 s, in the pauses where one could notice
hiss      a telephone, a radio or the speaker sounds above 9 kHz
line      a line stands less than 12 dB above the rest, or falls out of its row
fall      everything drops by more than 12 dB in a moment and stays there
Ends with 1 when there is something to repair.
"""
import json
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import ndimage, signal

from levels import band, db, heard, spoken

ROOT = Path(__file__).resolve().parents[3]
SOUND = ROOT / "game/sound"
WIRED = {"phone", "red", "speaker", "radio", "headset", "intercom"}
NOTHING, SILENT = -62., 1.2
JUMP, SMALL = -30., -46.
RHYTHM, SOON = 3., 20.


def clock(t):
    return f"{int(t//60)}:{t % 60:05.2f}"


def level(x, n):
    """Course of the level in dB, a value every n samples."""
    x = x[:len(x)//n*n].reshape(-1, n, x.shape[1])
    return 10*np.log10(np.maximum(1e-12, (x**2).mean(axis=(1, 2))))


def runs(mask):
    edge = np.flatnonzero(np.diff(np.r_[0, mask.astype(int), 0]))
    return list(zip(edge[::2], edge[1::2]))


class Scene:
    def __init__(self, where):
        self.found = []
        if where[0].endswith(".wav"):
            self.name, main, folder = Path(where[0]).stem, Path(where[0]), None
        else:
            folder, self.name = Path(where[0]), where[1]
            main = folder / f"{self.name}.wav"
        self.x, self.rate = sf.read(main, always_2d=True, dtype="float32")
        self.parts, self.marks = {}, []
        if folder:
            for id in ("speech", "weather", "room"):
                path = folder / f"{self.name}_{id}.wav"
                if path.exists():
                    self.parts[id] = sf.read(path, always_2d=True, dtype="float32")[0]
            self.marks = json.loads((folder / f"{self.name}.json").read_text())
        script = json.loads((ROOT / "game/town/lines.json").read_text())
        self.rows = {row["id"]: row for rows in script.values() for row in rows}

    def tell(self, kind, at, what, bad=True):
        self.found.append((kind, bad))
        print(f"  {kind:8s}{clock(at)}  {what}")

    def near(self, at, before=.35, after=.12):
        """What happened just then."""
        close = [(abs(t - at), f"{kind} {what} {at-t:+.2f} s") for t, kind, what in self.marks if -after <= at - t <= before]
        return "; ".join(text for _, text in sorted(close)[:3]) or "nothing noted"

    # What one notices ----------------------------------------------------------------

    def silence(self):
        n = self.rate//20
        course = level(self.x, n)
        for a, b in runs(course < NOTHING):
            if (b - a)*n/self.rate > SILENT:
                self.tell("silence", a*n/self.rate, f"for {(b-a)*n/self.rate:.1f} s; before it: {self.near(a*n/self.rate, 3.)}")
        print(f"  quietest second {ndimage.uniform_filter1d(course, 20).min():.0f} dBFS")

    def clicks(self):
        rate, out = self.rate, []
        for ear in range(self.x.shape[1]):
            # The slope of a voice is steep as well, but the samples before and after lead up to it.
            slope = np.diff(self.x[:, ear])
            jump = np.abs(slope - .5*(np.roll(slope, 1) + np.roll(slope, -1)))
            jump[[0, -1]] = 0.
            n = round(.003*rate)
            around = (ndimage.uniform_filter1d(jump, 2*n + 1)*(2*n + 1) - ndimage.uniform_filter1d(jump, 7)*7)/(2*n - 6)
            top = np.abs(signal.sosfiltfilt(signal.butter(8, 14500, "highpass", fs=rate, output="sos"), self.x[:, ear]))
            # A cut has a sixth of its height up there, a voice has a tenth.
            sharp = ndimage.maximum_filter1d(top, 9)[:len(jump)] > .141*jump
            out += [(i, db(jump[i]), False) for i in np.flatnonzero((jump > 10**(JUMP/20)) & (jump > 9*around) & sharp)]
            floor = ndimage.uniform_filter1d(top, round(.05*rate))
            out += [(i, db(top[i]), True) for i in np.flatnonzero((top > 10**(SMALL/20)) & (top > 9*floor))]
        out.sort()
        groups = []
        for i, size, small in out:
            if groups and i - groups[-1][-1][0] < .02*rate:
                groups[-1].append((i, size, small))
            else:
                groups.append([(i, size, small)])
        for group in groups:
            i, size, small = max(group, key=lambda row: (not row[2], row[1]))
            who = [id for id, part in self.parts.items() if self._cut(part, i)]
            self.tell("click", i/rate, f"{size:.0f} dBFS{' above 14.5 kHz' if small else ''}, in {', '.join(who) or 'the mix'}; {self.near(i/rate)}")

    def _cut(self, part, i):
        a, b = max(0, i - 4096), min(len(part), i + 4096)
        if b - a < 2048:
            return False
        top = np.abs(signal.sosfiltfilt(signal.butter(8, 14500, "highpass", fs=self.rate, output="sos"), part[a:b], axis=0)).max(axis=1)
        return top.max() > 10**((SMALL - 4)/20) and top.max() > 6*np.median(top)

    def loops(self):
        """The course of twelve bands, compared with itself later. Only where nobody speaks."""
        rate, n = self.rate, self.rate//20
        still = np.ones(len(self.x)//n, bool)
        if "speech" in self.parts:
            talk = level(self.parts["speech"], n)
            still = ~ndimage.binary_dilation(talk[:len(still)] > -50., iterations=8)
            still = np.r_[still, np.ones(max(0, len(self.x)//n - len(still)), bool)]
        edges = np.geomspace(90, 11000, 13)
        mono = self.x.mean(axis=1)[:, None]
        out = []
        for lo, hi in zip(edges, edges[1:]):
            c = level(band(mono, rate, lo, hi), n)[:len(still)]
            c = c - ndimage.median_filter(c, 61)
            out.append(np.clip(c, -9, 9))
        e = np.array(out)*still
        size = 2*e.shape[1]
        pairs = np.fft.irfft(np.abs(np.fft.rfft(still.astype(float), size))**2, size)[:e.shape[1]]
        both = np.fft.irfft((np.abs(np.fft.rfft(e, size))**2).sum(axis=0), size)[:e.shape[1]]
        alone = both[0]/max(1., pairs[0])
        lags = np.arange(round(.4*20), min(e.shape[1] - 1, round(26*20)))
        lags = lags[pairs[lags] > 160]
        if not len(lags):
            print("  loops: nobody is silent for long enough")
            return
        same = both[lags]/pairs[lags]/alone
        depth = np.sqrt(np.maximum(0, both[lags]/pairs[lags]/len(e)))
        def beat(i):
            """A clock comes again as well. What has the same strength after a second or two is a rhythm."""
            times = lags[i]/lags
            return bool(np.any((lags < RHYTHM*20) & (np.abs(times - np.round(times)) < .05) & (same > .8*same[i])))
        peaks = [i for i in signal.find_peaks(same, height=.12, prominence=.10, distance=4)[0] if lags[i] >= RHYTHM*20 and not beat(i)]
        for i in sorted(peaks, key=lambda i: -same[i])[:6]:
            seconds = lags[i]/20
            files = [p.relative_to(SOUND).as_posix() for p in SOUND.rglob("*.ogg") if "vo" not in p.parts and "voice" not in p.parts and abs(sf.info(p).duration - seconds) < .06 and sf.info(p).duration > 4]
            bad = seconds < SOON and same[i] > .25 and depth[i] > .8
            self.tell("loop" if bad else "(loop)", 0., f"every {seconds:.2f} s, {same[i]:.0%} of the pattern comes again, {depth[i]:.1f} dB deep; as long as {', '.join(files[:4]) or 'no file'}", bad)
        soon = (lags >= RHYTHM*20) & (lags < SOON*20)
        if soon.any():
            print(f"  loops: the strongest return between {RHYTHM:.0f} and {SOON:.0f} s is {same[soon].max():.0%}, heard in {still.sum()/20:.0f} s without a voice")

    def spans(self):
        begun = {}
        for t, kind, what in self.marks:
            if kind == "line":
                begun[what] = t
            elif kind == "end" and what in begun:
                yield what, begun.pop(what), t
        for what, t in begun.items():
            yield what, t, len(self.x)/self.rate

    def hiss(self):
        if "speech" not in self.parts:
            return
        rate, worst = self.rate, []
        sos = signal.butter(8, 9000, "highpass", fs=rate, output="sos")
        for id, a, b in self.spans():
            if self.rows.get(id, {}).get("channel") not in WIRED or b - a < .4:
                continue
            x = self.parts["speech"][round(a*rate):round(b*rate)]
            worst.append((10*np.log10(max(1e-12, float((signal.sosfilt(sos, x, axis=0)**2).mean()))), id, a, 10*np.log10(max(1e-12, float((x**2).mean())))))
        worst.sort(reverse=True)
        for top, id, a, all_ in worst:
            if top > -66. and top > all_ - 46.:
                self.tell("hiss", a, f"{id} has {top:.0f} dBFS above 9 kHz, {all_-top:.0f} below the line itself")
        if worst:
            print(f"  hiss: the most above 9 kHz in {len(worst)} lines on a wire is {worst[0][0]:.0f} dBFS, {worst[0][1]}")

    def lines(self):
        if "speech" not in self.parts:
            return
        rate, rows = self.rate, []
        rest = band(self.parts["weather"] + self.parts["room"][:len(self.parts["weather"])] if len(self.parts["room"]) >= len(self.parts["weather"]) else self.parts["weather"][:len(self.parts["room"])] + self.parts["room"], rate)
        for id, a, b in self.spans():
            i, j = round(a*rate), round(b*rate)
            x = self.parts["speech"][i:j]
            if len(x) < .4*rate or float((x**2).mean()) < 1e-8:
                if id in self.rows and not self.rows[id]["text"].startswith("["):
                    self.tell("line", a, f"{id} is not heard at all", True)
                continue
            y = np.asarray(x, np.float64)
            # The weather falls back by 5.2 dB while somebody speaks. Its recorder does not know that.
            over = 10*np.log10(spoken(band(y, rate), rate)) - 10*np.log10(max(1e-12, float((rest[i:j]**2).mean()))) + 5.2
            rows.append((id, a, heard(y, rate), over))
        kind = lambda id: (self.rows.get(id, {}).get("channel"), self.rows.get(id, {}).get("speaker") == "Voice", (self.rows.get(id, {}).get("delivery") or "") == "whisper")
        for id, a, loud, over in rows:
            if self.rows.get(id, {}).get("text", "[").startswith("["):
                continue
            like = [row[2] for row in rows if kind(row[0]) == kind(id)]
            if over < 12.:
                self.tell("line", a, f"{id} is only {over:.1f} dB above the rest")
            if len(like) > 3 and abs(loud - np.median(like)) > 4.:
                self.tell("line", a, f"{id} is {loud-np.median(like):+.1f} dB against the others on this channel")
        if rows:
            said = [row for row in rows if not self.rows.get(row[0], {}).get("text", "[").startswith("[")]
            print(f"  lines: {len(said)} heard, {min(r[2] for r in said):.1f} to {max(r[2] for r in said):.1f} LUFS, at the least {min(r[3] for r in said):.1f} dB above the rest")

    def falls(self):
        n = self.rate//20
        course = ndimage.uniform_filter1d(level(self.x, n), 5)
        k = 0
        while k < len(course) - 24:
            before, after = np.median(course[max(0, k-14):k+1]), np.median(course[k+4:k+24])
            speech = any(a - .2 <= k*n/self.rate <= b + .3 for _, a, b in self.spans())
            if k > 14 and before - after > 12. and not speech:
                self.tell("fall", k*n/self.rate, f"from {before:.0f} to {after:.0f} dBFS; {self.near(k*n/self.rate, .6, .3)}")
                k += 30
            k += 1

    def all(self):
        print(f"{self.name}: {clock(len(self.x)/self.rate)}, {heard(self.x, self.rate):.1f} LUFS, highest sample {db(float(np.abs(self.x).max())):.1f} dBFS")
        for each in (self.silence, self.clicks, self.loops, self.hiss, self.lines, self.falls):
            each()
        bad = sum(bad for _, bad in self.found)
        print(f"{self.name}: {bad or 'nothing'} to repair")
        return bad


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    sys.exit(1 if Scene(sys.argv[1:]).all() else 0)
