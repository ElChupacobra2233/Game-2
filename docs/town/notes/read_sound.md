S = game/sound/sound.gd, D = game/dialogue.gd, M = tools/audio/mix.py, A = tools/audio/actors.py; other .py names are in tools/audio. "Measured" = I ran it; the rest is read in the code (commit 4604a42). Nothing was edited.

## 1. How it works now
- **Line to sound.** Script JSON: `scene: [{speaker, text, channel?, delivery?, cue?, say?}]`. `_clip` (game/sim/shift.gd:281-289) emits `<scene>_<index>` → `dialogue.enqueue` (game/main.gd:285) → serial queue → `sound.voice(id)` (S:576) plays `<id>.ogg`. The prefix picks the bank (S:552-560): `coda_`; `c2_`–`c6_` → `sound/campaign/vo`; all else → `sound/vo`. Today: 640 spoken lines, 53 sound clues.
- **Captions** last as long as the recording (D:48-57) and wait for a late mixer (D:64-76). Without a recording: length/15 s, 1.5–8 s (D:52). Subtitles off: only lines without a speaker show (D:126). `heard(id)` fires after each line, `finished` when the queue is empty (D:141-142): good hooks for a trainer. Speech runs on real seconds, not the shift clock (main.gd:2560).
- **Placement.** Every voice is centred (S:84, 190-192). Only `behind_0` and `self_door_0` come from a point, hard-coded at the front door (S:598-609).
- **State.** `sync(state)` (S:471, called at main.gd:497) reads a dictionary: time, rain, power, fan, horror, ringing, receiver, silent, title, listener_position. Each has a default, so a new simulation can feed it piece by piece.
- **Buses** (S:169-182): output (limiter) ← weather, room (reverb), speech ← wire. Weather ducks to .55 under speech, .7 on an open line, .36 under a placed voice (S:1142-1147).
- **Ambience.** Eleven loops at fixed station coordinates (S:198-208), gains per frame from rain, power, fan, hall (S:1157-1172). Small noises at least 13–21 s apart (S:1087-1120). Drone `undertow` rises with `horror` (S:1187). Music only in campaign chapters 2–6 (game/sound/underscore.gd:58).
- **One-shots.** `fx(id)` (S:877-1017), nearly all at fixed station points. Bells ring in real time at the desk (S:1190-1202).
- **Footsteps.** One `footfall` per .75 m (game/dispatcher.gd:337-340) → `fx("step")` (main.gd:1187). Surface by coordinate: `lino` at z ≥ 4, else `step` (S:953-958).
- **Synthesis:** numpy only, seeded by name: field.py (LOOPS 637, EFFECTS 641), weather.py, equipment.py, campaign.py; line.py, line_county.py (rooms heard through a telephone); score.py, underscore.py.

## 2. Reuse as it is
**Calls**
- `dialogue.enqueue(id, speaker, text)`. Each started line also enters the player's log, which keeps 250 (main.gd:1258-1267).
- `sound.from_desk(take, position)`: any `sound/field` file at any point (S:1020), a ringing phone (`beige`) included. `sound.thunder_at(origin)` (S:813).
- `sound.hold_line("phone"|"radio")`, `let_go()`: the line stays open after the voice (S:743-768).
- `sound.far.open("motel")`, `say`, `fade_to`, `close`: through a laid-down receiver you hear bus, hall, store, motel, mill or booth (game/sound/far_end.gd:8-17, 64-106), only while `state.receiver` is set (S:520).
- For unease: `fx("silence")` takes all ambience away for 7 s (S:901); `stir()` forces the next rare noise (S:1056); `play_memory()` repeats the player's own noises from behind the door (S:693).

**Recipe for 250 lines**
1. Python 3.12 environment, `pip install -r tools/audio/requirements.txt` (measured: this machine has Python 3.12, numpy, scipy and soundfile, but not kokoro-onnx or parselmouth).
2. Into `$MODELS`, outside the repository, from `https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.1/`:
   - `kokoro-v1.0.onnx`, 325,505,369 bytes, sha256 `beb0d1848dee9a49da392cc3df26958d46cfa35d321edf434f52949153f0df3a`
   - `voices-v1.0.bin`, 28,214,398 bytes, sha256 `bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d`

   Measured today: both match A:19-22.
3. Write the scenes into the bank's JSON. A new voice is one row in ACTORS (A:25-44). `Kit` (A:28, male blend) already is the outgoing dispatcher (casting.py:19) and defaults to the phone (A:49-59): a ready trainer. A sound clue has an empty speaker, a `[caption]` and a `cue` from M:292-296 or campaign.py:127-130.
4. `python tools/audio/mix.py "$MODELS" --changed` (plus the bank's flag, today `--campaign`).
5. `godot --headless --path game --import` writes the `.ogg.import` files. Commit JSON, ogg, sidecars, manifest.
6. `python3 tools/audio/inventory.py`, `python tools/audio/verify.py`, `godot --headless --path game --script ../tools/audio/test_audio.gd`.

Time per line is recorded nowhere in the repository; time the first eight. 250 lines are about 20 minutes of sound, 10 MB (measured on today's banks). Rendering is serial, two threads (A:203). Dry reads are cached (A:217-219), so changing a treatment is cheap.

**Treatment** by `channel` (M:375-433): phone 235–3870 Hz, hiss, hum (default); radio 235–3590 Hz, more distortion, squelch first (default for Tess, Vega, Lenora, June, Ira); tape 116–5670 Hz, level drift; `local` (in the room) 116–5670 Hz, longer reflections. Level −17.6 dB RMS, local −18.8, clues −21.5. There is no door channel: use `local` plus `_muffle(true)` in the game (S:628-637), or bake it like encounter.py:15-42.

**Ambience of new places.** Copy line.py:334-363 into a new `town.py`, without `carbon()`; loops end with `d.seam`, then `d.master(x,-19,loop=True)`; one-shots −21. It writes a register with source and licence; check it beside inventory.py:153. Builders (line_county.py unless named):
- Street: weather.py `shower` 10, `distant_siren` 161; field.py `wind` 17, `downspout` 627, `cruiser` 163 (a car passes); feet `foot("gravel")` 33, equipment.py `wet_step` 220.
- Motel room: `motel_room` 507 (window, heater, clock), weather.py `glass(True)` 42; feet "carpet".
- Shop: `store_rain` 384, `store_cooler` 368, `_shop_bell` 396; feet "lino".
- Dam tunnel: campaign.py `threshold` 403, `_rushing` 12, `dam` 17 (gate); weather.py `transformer` 142; field.py `drip` 516; all through wire.py `room` 16 with a long tail; feet "iron".

line_county's builders contain almost nothing below 270 Hz, because the telephone cuts it (24-30, 49): add a low layer for direct hearing.

## 3. Obstacles and smallest changes
1. **Both old banks reject new scenes.** The old simulation must play every scene (game/tests/shift_authoring.gd:151, campaign_authoring.gd:42-45), and test_production.py needs a note for each (production.py:29-31; measured on a scratch copy: KeyError in both banks). Make a third bank: prefix `t_` (free today), `game/town/lines.json`, `game/sound/town/vo`, own manifest. Edit A:13-18, 62-70; M:26-29 (`t_` in CHAPTERS switches on acting, 340, and background sounds, 418), 496, 533-545; S:552-574; inventory.py:151 (only if the file exists: test_inventory.py:12-24 builds a root without it); test_audio.gd:188.
2. **Voices only at the front door.** In `voice()` (S:598-618) look up a table scene → position, wood yes/no; set `_local`, `_muffle`, `_carrier = 0` (else telephone hiss lies under a person in the room). Limit `_visitor()` (S:1128) to `behind_0`: it moves any unmuffled placed voice to the desk chair after 1.64 s (S:664-670). Unmuffled, `_local` does not fade with distance (S:632).
3. **The station follows the player.** Add `state.place`. In `_mix` (S:333) multiply every loop except `line`, `reel`, `undertow`, `title` by 0 when away; let `_protected()` (S:1042) return true to stop the small noises.
4. **No town ambience.** Add a second far_end.gd instance on `_buses.weather`: make BANK and BEDS variables (far_end.gd:6-8), call its `frame()` in `_process`, ignore the result, close it in `shutdown()` (S:242). Then `air.open("street")`, `air.say("sign")`. No new bus or track, so test_audio.gd:142 and 146 hold.
5. **Reverb and feet depend on z** (S:178, 1154-1156, 955). Take reverb from a table per place, the surface from `state.ground`; add new surfaces to `_family` (S:352).
6. **Clock.** If `state.time` falls, `sync` resets everything and cuts a running voice (S:485). Forward jumps cut nothing. Only the wall clock's tick (S:493) and the passing patrol car (S:452-469) need flowing time.
7. `radio_playing` is true for any line without a raised desk receiver (main.gd:461) and keys the desk radio (game/desk/desk.gd:530): exclude the town.

## 4. Traps
- **Never run mix.py on old lines without `--changed`.** 48 approved performances (M:60-109) come from private masters; without that folder it silently makes others (M:112-119). I found none on this machine.
- **Wrong model:** tag `model-files-v1.0` holds a file of the same name with another hash (measured); A:200 refuses it.
- **Builders collide.** Each manifest is one JSON, rewritten whole (M:507-510, 571). Let everybody write text and one machine render.
- **tools/qa/verify.sh:10-12 run first and stop everything** (`set -eu`): missing ogg or sidecar, text changed without rendering, file without script. Until rendered, keep text out of the banks and prototype with `enqueue`. A test log with "No recorded take" fails (line 51); "Missing sound on the line" (far_end.gd:127) passes unnoticed.
- Lines last at least 1.72 s and length/18 s, padded with silence (M:493-495): write short.
- `channel:"tape"` is only recognised in the campaign bank (S:562-574). `delivery` changes speed everywhere (A:177), pitch only for CHAPTERS. You and Operator are always half whispered (M:351-354).
- Registers accept only mono 24 kHz (inventory.py:47-49).
- Bus names are made at runtime (S:217). A player on Master escapes volume, ducking and limiter; set `sound._buses.weather`, `room` or `speech` in code.
- At most 20 effects at once, 3 of a family (S:376-381).
- The demo drops `game/campaign` and `game/sound/campaign/vo` (tools/package.py:42).
- Deleting old scenes breaks test_inventory.py (`handover`, `coda_ora`, `bus_seat`, `beige_once`, `c4_ident_*`) and test_production.py:111 (every role needs lines).
- **Audio tests:** verify.sh:10-12; 135-139 (playback, dispatch_audio, mixer_lag, warning_gap, visitor_audio); 177 (test_audio, test_mix, test_encounter, test_score); 182 (audio_overlap). By hand: verify.py (levels, exact file lists), test_signals.py, test_sessions.py. Mixer stages run alone afterwards (77).

Memory notes: none used. Worth saving: the right model tag, and that the private masters are not on this machine.