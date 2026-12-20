"""Check the private film against the synced trailer stems and the game recordings."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import subprocess

import numpy as np
from scipy import signal
import soundfile as sf

from dsp import RES, SR

RATE = 48000
FPS = 24


def decode(movie, *args, seek=None):
    start = ["-ss", str(seek)] if seek is not None else []
    return subprocess.check_output([
        "ffmpeg", "-nostdin", "-v", "error", "-threads", "1", *start, "-i", str(movie),
        "-threads", "1", *args, "-"
    ])


def tracks(movie, folder):
    info = json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", "-show_streams", "-of", "json", str(movie)
    ]))
    video, audio, captions = info["streams"]
    assert video["width"] == 1920 and video["height"] == 1080
    assert video["avg_frame_rate"] == f"{FPS}/1" and int(video["nb_frames"]) == FPS*60
    assert audio["channels"] == 2 and int(audio["sample_rate"]) == RATE
    for stream in (video, audio):
        assert float(stream["duration"]) == 60. and float(stream["start_time"]) == 0.
    assert captions["tags"]["language"] == "eng" and captions["disposition"]["default"]
    srt = decode(movie, "-map", "0:s:0", "-f", "srt").decode().replace("\r", "")
    assert srt.strip() == (folder / "trailer.srt").read_text().strip(), "Embedded captions changed"
    assert srt.count("-->") == 15, "Missing trailer captions"
    print("TRACK QA  1,440 frames, 60 s, 48 kHz stereo and 15 English captions")


def audio_mix(movie, folder):
    master, rate = sf.read(folder / "trailer_full.wav")
    assert rate == RATE and master.shape == (60*RATE, 2)
    pcm = decode(movie, "-map", "0:a:0", "-f", "f32le")
    # Decode only the declared duration. AAC may pad the final packet.
    stereo = np.frombuffer(pcm, "<f4").reshape(-1, 2)[:len(master)]
    mono = stereo.mean(axis=1)
    error = 20*np.log10((stereo-master).std() / master.std())
    assert error < -24., f"Mix differs from selected master by {error:.1f} dB relative RMS"
    cal = slice(round(13.64*RATE), round(18.25*RATE))
    loss = 20*np.log10(mono[cal].std() / stereo[cal].std())
    assert loss > -.5, "Cal loses level in mono"
    # Leave one AAC packet either side of the silence before the knock.
    gap = mono[round(46.326*RATE):round(49.270*RATE)]
    assert np.max(abs(gap)) < .0003, "Sound leaked into the three seconds before the knock"
    print(f"MIX QA  Residual {error:.1f} dB, Cal in mono {loss:+.2f} dB, clear gap before knocks")
    return mono


def cue(mono, name, at, threshold, length=None):
    reference, rate = sf.read(RES / (name + ".ogg"))
    assert rate == SR and reference.ndim == 1
    pattern = signal.resample_poly(reference, RATE, SR)
    if length is not None:
        pattern = pattern[:round(length*RATE)]
    t, pad = round(at*RATE), RATE//10
    window = mono[t-pad:t+len(pattern)+pad]
    peak = np.argmax(signal.correlate(window, pattern, mode="valid", method="fft"))
    correlation = np.corrcoef(window[peak:peak+len(pattern)], pattern)[0, 1]
    offset = 1000*(peak-pad)/RATE
    assert correlation >= threshold, f"Missing or masked {name} at {at:.3f} s"
    assert abs(offset) < 5., f"{name} slipped {offset:+.1f} ms"


def keypad(movie, mono):
    # In the 1080p edit, measure the actual buttons for the two-second dial shot.
    # A focused key is darker than the eleven surrounding ivory caps.
    raw = decode(movie, "-map", "0:v:0", "-frames:v", "45", "-vf",
                 "crop=444:420:150:348,format=gray", "-f", "rawvideo", seek=20)
    grid = np.frombuffer(raw, "uint8").reshape(45, 4, 105, 3, 148)
    caps = grid[:, :, 16:81, :, 12:136].mean(axis=(2, 4)).reshape(45, 12)
    for key, index, frame in zip(("2", "1", "7", "4", "CALL"), (1, 0, 6, 3, 11),
                                 (485, 494, 503, 512, 521)):
        t = frame - 20*FPS
        assert caps[t-1, index] - caps[t, index] > 60, f"No visible {key} press on frame {frame}"
        sound = "key" if key == "CALL" else key
        cue(mono, "field/dial_" + sound, frame/FPS, .4)
    print("DIAL QA  2, 1, 7, 4 and CALL match their visible button presses")


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("folder", type=Path, help="Output of trailer.py --sync-dial")
    args.add_argument("movie", type=Path)
    options = args.parse_args()
    tracks(options.movie, options.folder)
    mono = audio_mix(options.movie, options.folder)
    keypad(options.movie, mono)
    for name, at in (("handover_0", .225), ("handover_6", 4.624), ("bus_river_1", 13.64),
                     ("bus_present_0", 21.98), ("bus_saved_1", 25.73), ("medic_blocked_1", 31.81),
                     ("exchange_1", 37.67), ("self_0", 43.18)):
        cue(mono, "vo/" + name, at, .75)
    cue(mono, "vo/bus_river_0", 11.84, .7, 1.74)
    cue(mono, "vo/bus_river_2", 18.25, .7, 1.60)
    cue(mono, "field/red", 9.49, .7, 1.55)
    cue(mono, "field/knock", 49.295, .85, 2.10)
    cue(mono, "field/red", 53.22, .45, 1.72)
    print("CUE QA  Eight spoken takes, crossing bell, glass break with child, rings and three knocks")


if __name__ == "__main__":
    main()
