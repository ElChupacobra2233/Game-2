# High Water Hotline, the new night: how we build it together

Read this whole file before you touch anything. `DESIGN.md` beside it says what the game is, `night.txt` holds every spoken line, `INTERFACE.md` holds the newest details of the interface and wins over this file, `notes/` holds what readers found out about the existing game. This file says how the parts fit, who owns which file and what "finished" means.

## 0. The short version

- The station at 14 West Bench stays as it is: dispatch room, south hall, line room. It is the hub.
- Everything else is a **place**. One place is loaded at a time, in the same 3D world, with the same player. Between two places the screen is black for a moment, with the sound of a door, a gate or the engine.
- One builder owns one place completely: the ground you walk on, what you see, its light, its sounds, its task, its lines at the right moment, and what is wrong in it.
- **Gray first.** Within the first 45 minutes your place can be walked and its task solved from start to end in plain gray boxes. Only then light, finish and sound. The whole night has to be playable from start to end today, long before it is beautiful.
- The old night (`game/sim`, `game/campaign`) stays in the tree and keeps passing its tests until the new night is finished. Do not edit it, do not delete it.

## 1. Files and owners

| Path | What | Owner |
|---|---|---|
| `game/town/story.gd` | the engine of the night: clock, flags, speech, jobs, saves. Speaks the same language to the host as `sim/shift.gd` | core |
| `game/town/night.gd` | the story itself, beat by beat | lead |
| `game/town/town.gd`, `place.gd`, `tools/town/walk.*` | loads and leaves places, travel, fade; base class of every place; the walker | core |
| `game/town/lines.json` | every spoken line, made from `night.txt` by `tools/town/lines.py` | lead. Send wishes, do not edit it |
| `game/town/night_air.gdshaderinc`, `open_air.gd`, `game/town/air/`, `tools/town/air/`, `tools/kit/shade.py` | light and finishes for everything outdoors | open air |
| `tools/kit/`, `game/town/place_light.*`, `game/town/relief/` | the workshop for rooms; blanket and cup | room kit |
| `game/town/people/`, `tools/town/people/` | **everybody who can be seen**, in all places and in the station; the truck from outside with its one lamp; the wall telephone whose receiver can hang by its cord. Nobody else makes a figure | people |
| `game/sound/sound.gd`, `game/sound/town/common/`, `tools/town/common/` | the sounds every place shares (rain outside and heard from inside, steps by surface, wading, truck doors and engine, folding a blanket), his voice with the knock behind it, and what a door, a telephone, a loudspeaker or a hall does to a voice | sound |
| the south door with both its faces, `game/world/threshold.gd` | shut, open, the pane from inside and from outside | builder of `hub` |
| `game/town/<place>/`, `tools/town/<place>/`, `game/sound/town/<place>/` | scripts, shaders, models, pictures, sounds of one place, and the Python that makes them | builder of that place |
| `game/storm/`, `tools/storm/` | the old ground, lot, truck, call box and sky round the station | builder of `yard` |
| `game/main.gd`, `game/ui/*`, `game/desk/*`, `game/dispatcher.gd`, `game/project.godot`, the rest of `game/world/*`, `tools/qa/*` | shared | core only. A builder who needs a change there writes it into `tools/town/<place>/WISHES.md` with the exact lines, and works round it meanwhile |

Never touch a file you do not own. That is the whole trick that lets fourteen people work at once.

## 2. The places

| id | What | You come in by | You leave by |
|---|---|---|---|
| `yard` | the real ground round the station (`grounds()` is true, stands at the world's own origin) and the medics' shed | `station>yard`, `poles>yard` | `yard>station`, `yard>ride` |
| `ride` | the truck on the ring road. It ends in the hall of the station, `ride>station` | `yard>ride`, `station>ride`, `school>ride`, `house>ride`, `motel>ride`, `cells>ride`, `kit>ride`, `exchange>ride` | the same names the other way round, `ride>school` and so on |
| `poles` | the walk home along the telephone poles | `exchange>poles` | `poles>yard` |
| `school`, `house`, `motel`, `cells`, `kit` | the five places of the middle | `ride>…` | `…>ride` |
| `exchange` | the old exchange | `ride>exchange` | `exchange>poles`, before its hour `exchange>ride` |

`hub` is no place but a folder: `game/town/hub/hub.gd` is a node that core hangs into the station.

## 3. What a place is

`game/town/<id>/place.gd` begins with `extends "res://town/place.gd"`. Read that file, it is short and commented. The hooks:

```gdscript
func build() -> void                     # everything is made here, once, while the screen is black
func enter(way: String) -> Dictionary    # {"at": Vector3, "yaw": float, "pitch": 0.} for the way the player comes, "ride>school"
func use(id: String) -> bool             # a thing or an answer ("say:open") was used. True when the place dealt with it
func heard(scene: String) -> void        # a scene has been spoken to its end, or skipped
func frame(dt: float) -> void
func goal() -> String                    # one short sentence: what to do now. "" lets the story's own goal stand
func hints() -> Array                    # three scenes of the trainer: asks back, names the spot, says it outright
func dump() -> Dictionary                # what has to survive a save. Plain values only
func restore(data: Dictionary) -> void
func leave() -> void
func drives() -> bool, seat() -> Transform3D, steer(forward, side, dt)     # only for the ride
```

What you can call: `_hit` (box to stand on, bump into or use), `_soft` (usable, not in the way), `_solid` (modelled ground), `_ramp`, `surface(body,"gravel")`, `exit(parent,centre,size,"school>ride")`, `named(id,"Oxygen bottle")`, `room(centre,size,echo)`, `dress(node)`, `play`, `loop`, `stop`, `level`, `carry`, `lamp`, `lamp_level`, `here()`, `eye()`. Everything is local to the place, and the place stands at ORIGIN (−700,0,−100).

What the night does for you:

```gdscript
night.say("school_roll")            # plays a scene of night.txt. night.busy() while somebody speaks
night.offer({"open":"Open.","go":"Walk away."})   # answers on the screen. The choice arrives as use("say:open")
night.flag("school_power")          # remember, for the whole night. night.flag("school_power",false) forgets
night.has("school_power")
night.clack(1)                      # the clocks jump one minute, with their sound. The only way time passes
night.note("Rabbit: Biscuit.")      # the pencil writes a line on the pad.  night.cross("...") strikes it out
night.board("owen")                 # somebody comes along in the truck
night.lights(false)                 # mains of the whole town
night.tell("card")                  # tell the story that something has happened
night.water                         # 0..1, how far the river has come up tonight
```

**A place runs its own scene.** You say its lines, move its clock and decide when its task is done. The story only strings the places together, by four agreements:

1. `night.has("school_called")`: the call has come in, your hour has struck. Before that the place is shut: one thing can be seen or heard from outside, and there is a way back.
2. When the person comes along you call `night.board("owen")` and `night.flag("school_done")`, and the way out leads to the truck. From then on your place is over: water higher, lamp out, one thing changed.
3. Six clacks belong to the place, one for every step that was right, each with the next sound of the red call happening for real. Three belong to the call and the road.
4. The town is open: other places may have been visited before yours or not. Nobody in your place may know which.
5. It can go wrong: `night.slip()` for a mistake, `night.die(how)` for the player's own death, and `ninth()` of your place takes whoever waited there away while it is black.

People aboard: `owen`, `alice`, `ora`, `sol`, `dell`, `lyle`. `night.state.aboard` is the list.

Units are metres. +x east, −z north, y up. The eye is at 1.51, the player is a capsule of radius .24. Steps up to 18 cm are climbed, higher ones need a `_ramp`. The player walks 1.92 m/s and outdoors can hurry at 3.2.

`tools/town/walk.sh` starts one place without the station (about 1.5 GB instead of 4 to 7), walks it by script, saves and loads, tells where the floor is missing, takes pictures. Use it for nearly everything. `tools/town/walk.sh blank "go 0,1" "look 2.2,1,-1.2" "use fuse" "shot fuse"`; `--help` lists the commands.

## 4. Light and look

The minimum everywhere is the photograph in the owner's head: a flooded corridor at night that looks real. The owner's words: "The image I provided looks real is difference." Whoever stands in your place must be able to look anywhere, from anywhere, and see nothing that gives it away as a model.

- **One scale of light.** White paper under the desk lamp is 1. Finishes hand over linear radiance and end in the same film (`night_film` outside, `ROOM_SURFACE` inside).
- **Outside:** the finishes, ground, water, trees, signs and lamps of the open-air kit (`game/town/air/`, `open_air.gd`), and `lamp()` of the base class. All outdoor finishes read the lamps from one texture, so nobody needs shaders of their own and lamps can fail one after another. What a lamp cannot see is baked once per mesh by `tools/kit/shade.py`.
- **Inside:** the way of the line room, pulled out into `tools/kit/` and `game/town/place_light.gdshaderinc`: walls, floor, ceiling and flat things get charts, everything small reads a volume, one layer per lamp group (at most four), polished things read one picture of the room. Draft while you build, final trace once at the end. `tools/kit/README.md` shows it on room 6 of the Pine Rest.
- **Darkness is the material.** The power is out nearly everywhere. Two or three weak lamps per place, each with a reason to be there, and the player's flashlight, which throws real shadows. One warm lamp burns where the person is. That lamp is the only signpost, and it must be visible from the entrance.
- Black is not empty: in every direction something faint has to be there, a wet edge, a reflection, a tree against the sky.
- Saturated red belongs to the red line, emergency lamps and exit signs. Nothing else.
- People: only from behind, as a shape, behind wet glass, under a blanket or far away. No faces. No gore. **They come from `game/town/people/`, nobody makes his own.** Nobody is ever seen walking, and nobody can be walked round: their front is toward a wall, a window or a light in the player's eyes. One hears them move, and when one looks they are still. When somebody comes along it goes black, two truck doors slam, and they sit in the truck.
- Real sizes, real makes of 1997 and before, wear where hands and boots have been. Text on things is read by players: every sign, label and paper is spelled right and belongs to Bellwether, Washington.
- Hands of the player are never shown in the places. Things are taken, turned and put down by themselves, with the right sound and weight. (The owner has seen enough bad hands.)
- Budgets for one place: 160,000 triangles, 45 MB of files, 60 MB of video memory, 500 draws, no more than 13 textures in a solid finish and 9 in a blended one.

## 5. The task

- The player gets one ordinary job and works it out alone. Everything needed is in the place and can be seen, heard, touched or read there. No key hunts through drawers, no codes that have to be guessed, no timers.
- Three to five steps. After each one something visibly or audibly changes, so that the player knows it was right.
- A wrong try costs a minute and teaches something. Every place has two to four mistakes that somebody can really make, each shown or said beforehand, and each calls `night.slip()`: the third of them in one place is the ninth minute, and whoever waited there is gone. One thing in a place may kill the player (`night.die("shock"|"fall"|"water"|"river")`), and it has given a warning first, which costs nothing. Nobody is ever lost or dead because of being slow, reading, looking round or asking. Section "When something goes wrong" in INTERFACE.md has the calls.
- What is wrong in the place happens **beside** the job, whether or not the player is careful. It is small, ordinary and slightly impossible. Nobody comments on it. No loud noise, no sudden face. It must be impossible to miss and possible to doubt.
- `goal()` always says what the job is in plain words ("Change the oxygen bottle in room 6").
- Somebody who only stands still must not be punished, and must not be left in silence either: after a minute something small happens that points at the next step.
- The person is brought along without a cutscene: they come behind the player, are carried, or sit in the truck when the player gets there.

## 6. Sound

Every place has its own weather loop, one or two sounds that tell where one is with closed eyes, footsteps, and single sounds for each step of the task. They are synthesized (NumPy, as in `tools/audio/line_county.py`, `field.py`, `campaign.py`), mono, 24 kHz, OGG, loops seamless, no downloads. `tools/town/<place>/sounds.py` makes them, `game/sound/town/<place>/register.json` lists each file with one line about how it was made. The sounds named in square brackets in `night.txt` for the red call of your place are the ones that then happen there: make both from the same recipe, the call through the telephone filter.

Speech is recorded by one machine for everybody. Until a line exists, `night.say()` shows it as a caption of the right length.

## 7. Finished means

1. `tools/town/walk.gd` walks from every entrance to every exit, uses every step of the task in the right and in a wrong order, saves and loads in the middle, and ends without an error line. The script lies in `tools/town/<place>/walk.txt`.
2. Twenty pictures at 1600 x 900 from the player's height: every direction from the entrance, the lamp, each step of the task from arm's length, straight up, straight down, the way back, with and without the flashlight. You have looked at each of them and repaired what gave it away. You have asked a second pair of eyes (a fresh subagent that only gets the pictures and the owner's words) for the ten worst things and repaired those.
3. Budgets kept, numbers written down in `tools/town/<place>/README.md` with the commands that rebuild everything, times, and honest limits.
4. All files are in the folders you own. `.import` and `.uid` files are committed, `.godot`, caches and anything in `build/` are not.

Order: gray and playable (45 minutes), then light in draft, finishes, things, sound, second pair of eyes, final trace. Commit at each of these points, so that something whole can be taken over at any time. Cut size before you cut quality: a small place that looks real beats a large one that does not.

## 8. Working rules

- Rules of the repository (`AGENTS.md`): Godot 4.7.2 from `game/`, offline play stays functional, no `.godot`, builds, credentials or foreign assets in git, `git commit --only` with your own paths, test each change, write down limits honestly, everything stays private, nothing paid, nothing published.
- The lead pushes the common parts to `claude/upbeat-keller-rjg9zf`. Fetch and merge it whenever the lead says that something new is there.
- Commit often, locally. **Do not push anything anywhere until the lead tells you that the owner has agreed to it.**
- End commit messages with the two attribution lines the lead gives you, and no other name of a model anywhere.
- Never run two whole games at once on one machine. Picture runs of a single place are fine beside each other.
- If you are stuck on something for more than twenty minutes, take the simpler way and write down what is missing.
- Report in at most 150 words: what is finished, what is not, commit, the five best pictures by path.

## 9. The night's script (for core and lead)

`game/town/story.gd` is the engine: a RefCounted beside `sim/shift.gd` with the same interface towards `main.gd`. `game/town/night.gd` extends it and holds the story as **beats**. Exactly one beat is current. Its name stands in `state.beat`, and everything else a beat needs stands in `state` too, so a save made at any moment starts the beat again and is right.

```gdscript
func on(event: String) -> void        # night.gd overrides it with one match over state.beat
	# "begin"            the beat was entered, or loaded. Must be safe to run twice
	# "heard:<scene>"    a scene has been spoken to its end, or skipped, or cut off by hanging up
	# "use:<id>"         a thing in the station was used: red, beige, speaker, tape, map, notes, lamp, window, coat, door, clock …
	# "did:<id>"         sit, stand, torch, turn, walk (the first two metres), map_open, page_open …
	# "look:<id>"        the eye has rested on a thing for .6 s
	# "say:<id>"         an answer was chosen
	# "there:<place>"    the player stands in a place.   "home": back in the station
	# "place:<word>"     a place reports something: night.tell("bottle")
	# "still:<seconds>"  5, 10, 20, 40, 60, 120 s in this beat without any other event
func go(beat: String) -> void         # leave this beat, enter that one, make a retry point
```

**Two missions can be open at once.** Between the introduction and the exchange the beat is `free`, and each place has its own stage in flags: `<place>_called`, `<place>_done`, `<place>_home` (written on the sheet).

**The clock never makes anybody wait.** `clack(n)` is the only thing that moves the story's time. The hands jump minute by minute, about .55 s each, with a hard mechanical clack that every clock in the place answers. Between two clacks the second hand creeps on to second 50 of the current minute at the most and trembles there. Nothing in the night is ever tied to a number of real seconds except small helps ("still:40").
