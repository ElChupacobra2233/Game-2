"""Listens to a finished mix and tells what somebody would notice in it.

    python3 tools/town/common/hear.py FOLDER NAME     (what hear.gd has left: NAME.wav, its parts, NAME.json)
    python3 tools/town/common/hear.py FILE.wav        (any mix; then nobody can say what was going on)

silence   nothing at all is heard for longer than 1.2 s
click     the wave breaks off or begins in its middle, by more than -30 dBFS from one sample
          to the next
loop      a pattern comes again within 20 s, in the pauses where one could notice
hiss      a telephone, a radio or the speaker sounds above 9 kHz
line      a line stands less than 12 dB above the rest, or falls out of its row
knock     the pipe behind him, where he says nothing, stands less than 5 dB out of the rain;
          where nobody may miss it less than 10, or after "Thank you." it is not at least 5 dB
          above its usual level; or it is not there when he says that she should not mind it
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
JUMP, SHARP = -30., .28
RHYTHM, SOON = 3., 20.
LOUD = {"yard_pipe"}  # He thanks her for the silence, and there it is.
MINDS = "t_intro_room_1"  # "Don't mind the knocking."


def clock(t):
    return f"{int(t//60)}:{t % 60:05.2f}"


def level(x, n):
    """Course of the level in dB, a value every n samples."""
    x = x[:len(x)//n*n].reshape(-1, n, x.shape[1])
    return 10*np.log10(np.maximum(1e-12, (x**2).mean(axis=(1, 2))))


def loudest(x, n):
    """The loudest n samples in a row, in dB."""
    return 10*np.log10(max(1e-12, float(ndimage.uniform_filter1d((x.astype(np.float64)**2).mean(axis=1), n)[n//2:len(x) - n//2].max())))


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
            # The recorders begin together and are switched off one after the other.
            n = min(map(len, [self.x, *self.parts.values()]))
            self.x, self.parts = self.x[:n], {id: part[:n] for id, part in self.parts.items()}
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
        """A wave that breaks off sounds far above 14.5 kHz: .17 of the height it falls from, and more
        than half of what is heard from 4 to 9.5 kHz. The files of the game end at 12 kHz, and what
        the mixer adds is at most an eighth, even with a bell, a clock or a hard drop of rain."""
        rate, out, strokes = self.rate, [], 0
        for name, x in {**self.parts, "the finished mix": self.x}.items():
            y = x + 1e-9*np.random.default_rng(1).standard_normal(x.shape, np.float32)  # Filters crawl over pure zeros.
            top, mid = (np.abs(signal.sosfiltfilt(signal.butter(order, edge, kind, fs=rate, output="sos"), y, axis=0)).max(axis=1)
                        for order, edge, kind in ((8, 14500, "highpass"), (4, [4000, 9500], "bandpass")))
            high = np.flatnonzero(top > .17*10**(JUMP/20))
            for near in np.split(high, np.flatnonzero(np.diff(high) > .02*rate) + 1) if len(high) else []:
                i = int(near[np.argmax(top[near])])
                if top[i] <= SHARP*mid[max(0, i - 30):i + 30].max():
                    strokes += x is self.x
                elif not any(abs(i - k) < .03*rate for k, _, _ in out):
                    out.append((i, db(top[i]/.17), name))
        for i, size, name in sorted(out):
            self.tell("click", i/rate, f"about {size:.0f} dBFS high, in {name}; {self.near(i/rate)}")
        print(f"  clicks: {strokes} hard strokes that are none, bells and clocks and drops")

    def loops(self):
        """The course of twelve bands, compared with itself later. Only where nobody speaks."""
        rate, n = self.rate, self.rate//20
        still = np.ones(len(self.x)//n, bool)
        if "speech" in self.parts:
            talk = level(self.parts["speech"], n)
            still = ~ndimage.binary_dilation(talk > -50., iterations=8)
        # Two telephones, or the switch and a telephone, are no loop.
        for a, b in self.bells() + [(t - .2, t + 2.5) for t, kind, _ in self.marks if kind == "mains"]:
            still[max(0, int(a*20)):int(b*20) + 1] = False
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
            if self.rows.get(id, {}).get("channel") not in WIRED or self.rows[id].get("speaker") == "You" or b - a < .4:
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
        rest = band(self.parts["weather"] + self.parts["room"], rate)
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
            n = rate//50  # Only where he speaks, or a line with a long pause counts as soft.
            e = (y[:len(y)//n*n]**2).mean(axis=1).reshape(-1, n).mean(axis=1)
            said = np.repeat(e > .1*np.percentile(e, 95), n)
            rows.append((id, a, heard(y[:len(said)][said], rate), over))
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
            print(f"  lines: {len(said)} heard, {min(r[2] for r in said):.1f} to {max(r[2] for r in said):.1f} LUFS while somebody speaks, at the least {min(r[3] for r in said):.1f} dB above the rest")

    def ringing(self, which):
        """From when to when a telephone rings: "rings" on the desk, "booth" in the yard."""
        turns = [(t, what) for t, kind, what in self.marks if kind == which] + [(len(self.x)/self.rate, "")]
        return [(a, b) for (a, what), (b, _) in zip(turns, turns[1:]) if what]

    def bells(self):
        """Telephones and clocks. They are not the rain."""
        return (self.ringing("rings") + [(t, t + 3.) for t, kind, _ in self.marks if kind == "peal"]
                + [(t - .05, t + .5) for t, kind, what in self.marks if kind == "effect" and what == "clack"])

    def knocks(self):
        """The pipe behind him, where he says nothing: how loud it is on the line, and how far it
        stands out of everything else in the third of an octave in which it is heard best."""
        if "speech" not in self.parts:
            return
        rate, groups = self.rate, {}
        spans = sorted((a, b, id) for id, a, b in self.spans())
        struck = [t for t, kind, _ in self.marks if kind == "pipe"]
        calls = [t for t, kind, what in self.marks if kind == "opens"]
        over = self.bells()  # What knocks under one is not judged, and nothing is judged by it.
        mono = self.x.mean(axis=1).astype(np.float64)
        thirds = [signal.butter(3, [f*2**(-1/6), f*2**(1/6)], "bandpass", fs=rate, output="sos") for f in 250*2**(np.arange(11)/3)]
        for t, kind, what in self.marks:
            if kind != "pipe" or what not in ("his", "beside") or any(a - .1 <= t <= b for a, b, _ in spans):
                continue
            line = self.parts["speech" if what == "his" else "room"][round(t*rate):round((t + .5)*rate)].astype(np.float64)
            if len(line) < .4*rate:
                continue
            # It begins a tenth of a second late, and the marks of a busy machine come late as well.
            course = level(line, rate//200)
            at = int(np.argmax(course > course.max() - 14.))*(rate//200)
            loud = 10*np.log10(max(1e-12, float((line[at:at + round(.15*rate)]**2).mean())))
            # What is heard before it and after it while nobody speaks and nothing else knocks.
            on = t + at/rate
            alone = [a for a in np.r_[np.arange(on - 1.8, on - .16, .05), np.arange(on + .9, on + 2.2, .05)]
                     if a > .1 and not any(x < a + .13 and a < y for x, y in over)
                     and not any(x - .05 < a + .13 and a < y + .1 for x, y, _ in spans) and not any(p - .05 < a + .13 and a < p + .9 for p in struck if p != t)]
            out = None
            if len(alone) > 3 and on + 2.4 < len(mono)/rate and not any(x < on + .2 and on < y for x, y in over):
                first = max(0., on - 2.)
                x = mono[round(first*rate):round((on + 2.4)*rate)]
                out = 0.
                for sos in thirds:
                    y = signal.sosfilt(sos, x)**2
                    mean = lambda a: float(y[round((a - first)*rate):round((a + .13 - first)*rate)].mean())
                    out = max(out, 10*np.log10(mean(on)/max(1e-14, float(np.percentile([mean(a) for a in alone], 70)))))
            last = max(((b, id) for _, b, id in spans if b <= t), default=(0., ""))
            scene = last[1].removeprefix("t_").rpartition("_")[0]
            called = [c for c in calls if last[0] <= c <= t]  # It opens with the end of his last word.
            channel = "radio" if called else self.rows.get(last[1], {}).get("channel", "?")
            where = "the open line" if called else f"after {scene}" if scene in LOUD else "after a sentence"
            if where == "after a sentence" and t - last[0] > 6.:
                where = "going away"
            groups.setdefault((channel, where), []).append((t, loud, out))
        for a, b, id in spans:
            if id != MINDS:
                continue
            near = [t for t, kind, what in self.marks if kind == "pipe" and what == "his" and a - 2.3 <= t <= b + .3]
            loud = [loudest(self.parts["speech"][round((t + .09)*rate):round((t + .35)*rate)], round(.13*rate)) for t in near] or [-99.]
            print(f"  knock: when he speaks of it: {len(near)}, at the least {min(loud):.0f} dBFS")
            if len(near) < 4 or min(loud) < -33.:
                self.tell("knock", a, f"he speaks of a knocking: {len(near)}, at the least {min(loud):.0f} dBFS")
        usual = {channel: float(np.median([row[1] for row in rows])) for (channel, where), rows in groups.items() if where == "after a sentence"}
        for (channel, where), rows in sorted(groups.items()):
            level_, clear = np.median([row[1] for row in rows]), [row[2] for row in rows if row[2] is not None]
            out = np.median(clear) if clear else 99.
            more = f", {level_ - usual[channel]:+.1f} dB against the usual one" if channel in usual and where != "after a sentence" else ""
            print(f"  knock: {channel or 'phone'}, {where}: {len(rows)}, {level_:.0f} dBFS{more}, {f'{out:.0f} dB' if clear else 'nobody can say how far'} out of the rain")
            if where.startswith("after ") and where != "after a sentence":
                for t, loud, far in rows:
                    print(f"         at {clock(t).strip()} {loud:.1f} dBFS" + (f", {far:.0f} dB out of the rain" if far is not None else ""))
                if len(rows) < 3 or channel in usual and level_ - usual[channel] < 5.:
                    self.tell("knock", rows[0][0], f"{where}: {len(rows)} knocks{more}")
            if where != "going away" and out < (5. if where == "after a sentence" else 10.):
                self.tell("knock", rows[0][0], f"{where} on the {channel}: only {out:.0f} dB out of the rain")

    def falls(self):
        n = self.rate//20
        course = ndimage.uniform_filter1d(level(self.x, n), 5)
        bells = [(t - .2, t + 1.5) for t, kind, what in self.marks if kind == "mains"]  # That is what it is there for.
        bells += self.ringing("rings") + self.ringing("booth")  # Between two peals it is quiet.
        k = 0
        while k < len(course) - 24:
            before, after = np.median(course[max(0, k-14):k+1]), np.median(course[k+4:k+24])
            speech = any(a - .2 <= k*n/self.rate <= b + .3 for _, a, b in self.spans()) or any(a <= k*n/self.rate <= b + .3 for a, b in bells)
            if k > 14 and before - after > 12. and not speech:
                self.tell("fall", k*n/self.rate, f"from {before:.0f} to {after:.0f} dBFS; {self.near(k*n/self.rate, .6, .3)}")
                k += 30
            k += 1

    def all(self):
        print(f"{self.name}: {clock(len(self.x)/self.rate)}, {heard(self.x, self.rate):.1f} LUFS, highest sample {db(float(np.abs(self.x).max())):.1f} dBFS")
        for each in (self.silence, self.clicks, self.loops, self.hiss, self.lines, self.knocks, self.falls):
            each()
        bad = sum(bad for _, bad in self.found)
        print(f"{self.name}: {bad or 'nothing'} to repair")
        return bad


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    sys.exit(1 if Scene(sys.argv[1:]).all() else 0)
