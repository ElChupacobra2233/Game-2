# The voices, spoken on this machine

`say.py` speaks new lines in the cast of the game, `night.py` records the whole script of the new night into `game/sound/town/vo`. Both use the project's own `tools/audio/actors.py` and `mix.py`, which are only read. The game ships the finished sound files, nothing here is needed to play it.

Models, downloads and environments (1.1 GB) stay in a folder outside the repository. All commands run from there.

```sh
P=/path/to/the/checkout; T=$P/tools/town/vo
export HOTLINE=$P        # only needed when these scripts lie somewhere else than in $T
```

## Speak

```sh
venv/bin/python $T/say.py $T/example.json out                 # any lines, four read at a time
venv/bin/python $T/night.py $P/game/sound/town/vo             # the new night: what is new or has changed
venv/bin/python $T/night.py out 1 2                           # only parts 1 and 2
venv/bin/python $T/night.py out --who Voice Kit               # only what these two say
venv/bin/python $T/night.py out owen_ kit_first --again       # these scenes, even if they are there
venv/bin/python $T/night.py casting --casting                 # samples of each new voice in casting/samples
venv/bin/python $T/check.py                                   # new takes against the shipped ones, in proof
```

After a change in `docs/town/night.txt` run the second line, then `godot --headless --path game --import`, and commit `game/sound/town/vo`. Lines that have left the script are removed. Put `taskset -c 0,1` in front to keep `say.py` on two cores. `night.py --jobs 2` is two processes with one thread each.

`say.py` takes a JSON list. `say` is what the reader gets to read when the spelling of `text` misleads it. `say`, `delivery` and `channel` may be left out.

```json
[{"id": "c2_lamp_0", "speaker": "Kit", "text": "Leave the lamp on, would you?",
  "say": "Leave the lamp on, would you?", "delivery": "tired", "channel": "phone"}]
```

Speakers are those of `actors.ACTORS`. Deliveries: urgent, panic, tired, grief, relief, whisper. Channels: phone, radio, tape, local. An id ends in a number, what stands before it is the scene. A scene the project does not know is treated like one of the campaign. The new people of the night (Owen, Alice, Sol, Dell, the woman in six, Tomas, Joe, Manny) are cast in `night.py`.

`takes.json` beside the recordings: `frames` at 24 kHz, `said` the second in which the last word ends, `rests` the pauses inside the line longer than a quarter of a second, `made` a fingerprint of words, spelling and actor. A line whose fingerprint has changed is recorded again. After a change of the treatment in `night.py` itself use `--again`.

Directions for single lines stand in tables at the top of `night.py`: `OWN` (pace, melody, register, lowest note), `RESTS` (pauses), `LEAN` (the word that carries the weight), `QUIET`, `SMILE`, and `CLEAR` for a line that is misheard: each sentence is read alone and ends with its last sound. Whoever changes a line there only runs the second command again.

## Time

Measured on this machine, 4 cores shared with other work.

| | |
|---|---|
| `say.py`, two cores | about 2.0 s a line, 1.3 s to load, 0.93 GB |
| `night.py`, two processes | 360 lines, 20.2 minutes of sound: 17 minutes of processor, 2.9 s a line, 0.8 GB each. 46 minutes on the clock while the machine was crowded, with two free cores it would be about 9 |
| the model alone | 0.8 s for 1.7 s of sound, 4.9 s for 8.2 s |

The same line gives the same samples on every run.

## From nothing

Python 3.12. Everything comes from PyPI and npm. No script of a downloaded package is run.

```sh
for x in a b c; do
	mkdir -p get/npm-kokoro-fp32$x-shards
	(cd get/npm-kokoro-fp32$x-shards && npm pack --ignore-scripts kokoro-fp32$x-shards@1.0.0)
done
python3.12 -m pip download --no-deps -d get/pypi-vrp-kokoro-voices vrp-kokoro-voices==1.0.0

python3.12 -m venv venv
venv/bin/pip install numpy==2.3.5 scipy==1.17.0 soundfile==0.14.0 kokoro-onnx==0.6.1 onnxruntime==1.32.0 praat-parselmouth==0.4.7
python3 -m venv work/venv-onnx
work/venv-onnx/bin/pip install onnx==1.24.0
work/venv-onnx/bin/python -I $T/make_models.py get models
```

`make_models.py` checks the hash of both results:

| file | bytes | sha256 |
|---|---|---|
| `kokoro-v1.0.onnx` | 333942115 | `9773998debb159bccfbfa0b0f91cc233f8c463182065463afe841f3e6b8b919c` |
| `voices-v1.0.bin` | 28214398 | `bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d` |

The voices are byte for byte the file the project names. The model is another export of the same weights. `say.py` tells `actors.py` the new hash in memory. The project's own `mix.py` still refuses it, as it should.

`models/dry` holds what the model has read already and may be deleted at any time.

## Licences

Kokoro-82M v1.0, weights and voices: Apache 2.0. kokoro-onnx: MIT. onnxruntime: MIT. numpy, scipy, soundfile: BSD. praat-parselmouth, phonemizer and espeak-ng: GPL 3, used as tools while recording, not part of the game. Nothing of `get`, `models`, `venv` or `work` belongs into git.

## Limits

- **Nobody has listened to anything here.** Everything was judged by measures, spectrograms and a speech recognizer.
- The recognizer (Whisper small) misheard 70 of 2,978 words of the night, 2.4 percent, most of them spelling. On 90 lines the game already had it was 3.9 percent. Names, numbers and places that were really unclear have been read again.
- The reader sometimes hangs a short s on the last word. `CLEAR` takes it away. These lines of the trainer still have it, faintly, and are understood: intro_room_0, intro_speaker_1_0, intro_clock_1, intro_notyet_1, intro_notyet_2, desk_owen_b_0, desk_cable_0, desk_sheet_1_0, catwalk_there_0, house_there_3_0, shed_2_0, six_2_0, pin_wrong_0, dell_pin_1_0, ride_school_0, ride_ora_out_0, school_everybody_0, sheet_full_1, out_you_2_0.
- Same cast, tried on 85 shipped lines: length within 1.4 percent everywhere (the limit was 3), in the median 4 cents and 0.1 dB of spectral envelope apart. Another actor on the same words is 80 to 550 cents and 0.9 to 1.9 dB away. The shipped `self_0` is the exception: same words, same length, another draw of the noise in the breath, 85 cents and 0.7 dB apart.
- That the weights are those of the project's file follows from this and from 540 of 554 weight tables being unchanged against the original publication. The project's file itself was not at hand.
- Lines cut from private masters cannot be made again, among them Kit's handover_0, 3, 4 and 6, weather_1, c5_lights_danger_1 to 3 and c5_lights_loss_0.
- The project's code takes only two-sentence lines in the scenes `behind` and `window_warning`.
- The reader lets every question fall. For everybody but the trainer `night.py` lets it read "…, or what?", cuts at the comma and lifts the end. It does not laugh, sob or shout.
- `door`, `headset`, `loudspeaker` and `speaker` exist only in `night.py`.
