"""Whether his first word is covered by the bell or by the click of the receiver.

    python3 tools/town/common/first_word.py FOLDER     (as first_word.gd has left it)
"""
import sys
from pathlib import Path

import numpy as np

from levels import band, db, read

STEP = .02


def course(x, rate):
    n = round(STEP*rate)
    return np.array([db(np.sqrt(np.mean(x[i:i+n]**2))) for i in range(0, len(x)-n, n)])


def main():
    folder = Path(sys.argv[1])
    parts = {}
    for id in ("speech", "weather", "room", "output"):
        x, rate = read(folder/f"first_{id}.wav")
        parts[id] = course(band(x, rate, 300, 3400), rate)
        peak = db(np.abs(x).max())
        print(f"{id:8s} peak {peak:6.1f} dBFS")
    n = min(map(len, parts.values()))
    voice, room, rain = parts["speech"][:n], parts["room"][:n], parts["weather"][:n] - 5.2
    # The first word begins where the speech first comes within 20 dB of its loudest.
    word = int(np.argmax(voice > voice.max()-20))
    other = 10*np.log10(10**(room/10) + 10**(rain/10))
    lift = max(range(word), key=lambda i: room[i] - room[i-1] if i > word-40 else -99)
    ends = word - int(np.argmax(room[word::-1] > voice[word:word+15].max()-20))
    print(f"receiver at {lift*STEP:.2f} s, his first word at {word*STEP:.2f} s, the room was last within 20 dB of it at {ends*STEP:.2f} s")
    print("from the lift on, steps of 20 ms, dB from 300 to 3400 Hz")
    for name, x in (("voice", voice), ("room", room), ("rain", rain)):
        print(f"  {name:5s}", " ".join(f"{v:4.0f}" for v in x[lift-2:word+18]))
    over = voice[word:word+18] - other[word:word+18]
    print(f"over all the rest in his first .36 s: {over.mean():.1f} dB on average, {over.min():.1f} at the least")


if __name__ == "__main__":
    main()
