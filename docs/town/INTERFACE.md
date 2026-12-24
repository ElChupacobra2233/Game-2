# Additions to BUILD.md. One line each, with the reason. Newest decisions win over BUILD.md.
(C) = written by the core builder of the host, (S) = by the builder of story.gd. Add your lines below, do not rewrite those of others.

## Places (host builder)
- (C) A place node stands at ORIGIN (-700,0,-100) and **everything a place says or hears is local to it**: `_hit`, `exit`, `play`, `loop`, `lamp`, and `at` in `enter()`. `here()` gives the feet of the player in the same numbers. Reason: nobody wants to add -700 by hand.
- (C) World position in a shader = local + ORIGIN. `town_lamps` holds **world** positions, as **full floats** (RGBAF, 8x4, nearest). Reason: half floats have steps of 50 cm at 700 m.
- (C) `town_lamps` rows: 0 = position.xyz, radius. 1 = colour.rgb times level, level. 2 = aim.xyz, inner edge of the shade. 3 = outer edge, share of haze, number of the baked shade, 1 if the lamp exists. Edges are cosines as in NIGHT_SHADE: smoothstep(inner,outer,dot(-to_lamp,aim)).
- (C) `lamp(i, at, colour:Vector3, aim:=DOWN, shade:=Vector2(-.03,.40), haze:=1., baked:=i, radius:=.2)`, `lamp_level(i, 0..1)`. Colour is radiant intensity, like NIGHT_LAMP.
- (C) Exit ids are `from>to` or `from>to:door` ("motel>street", "blank>station:back"). `to` = `station` is home. The whole id is what `enter(door)` of the other side gets. Reason: two doors between the same two places.
- (C) `gain` of `play`, `loop`, `level` is in decibels. 0 is as recorded, -80 is silence.
- (C) `named("bottle","Oxygen bottle")` gives a thing its name on the screen. Without it the id itself is shown.
- (C) `room(centre,size,echo:=.5)` marks a part of a place as indoors: no hurrying, its own echo, weather loops at a third. Everything outside of rooms is out of doors. A place that is one room calls it once round everything.
- (C) Load models and sheets with `load()` inside `build()`, never with `preload`: a preload stays in memory for the whole night.
- (C) Everything visible of a place is on render layer 1024 (`_layer`). Things you instantiate yourself: `dress(node)` puts a whole tree on it. Reason: mirrors, monitors and lamps of the station leave it alone.
- `town.calm`, `town.mirrors` and `town.casts` are the player's settings "Reduce flashes", "Window reflections" and "Dynamic shadows". Read them every frame, or on arrival for what is built once: with calm on nothing may blink or dip, without mirrors no water draws the place a second time, without casts no lamp of the place throws a shadow.
- (C) A place where the player sits and drives (`ride`): `func drives() -> bool: return true`, `func seat() -> Transform3D` (the eye, local, may move every frame), `func steer(forward:float, side:float, dt:float)` gets the keys (-1..1). Looking round, prompts, `use` and saving work as everywhere.

## Story and host
- (C) The host calls `act(id)`. Things in the station arrive with their old plain id (`red`, `beige`, `speaker`, `tape`, `map`, `notes`, `door`, `window`, `lamp` ...) and `hangup`; the story makes `use:<id>` of it. All else arrives with its prefix: `did:sit`, `look:clock`, `say:open`, `there:motel`, `home`. The story counts `still:` itself in `tick(dt)`.
- (C) `tick(dt)` gets real seconds, also while the player is away. Never time in the pause menu.
- (C) `state.place` ("" = station) is set by the host just before `act("there:<id>")` or `act("home")`. Never write it.
- (C) `state.way` = where the south door leads now, an exit id such as "station>motel", or "" (bolted). The story sets it. `use door` with a way travels, without one it is `act("door")`.
- (C) `offered` = Dictionary of the answers on the screen, {} for none (what `offer()` was given). A choice comes back as `act("say:<id>")`; in a place `place.use("say:<id>")` is asked first. The story empties `offered` when it was answered.
- (C) `hands_free` = the line on the beige phone is on its loudspeaker. The story sets it (true when it gets `speaker` while his line is up, false when the line is over). The host then lays the receiver down without `hangup`, `items.receiver` is "", his voice comes from the phone on the desk. Using `beige` or `speaker` meanwhile arrives as `act("speaker")`: the story decides whether that ends the line.
- (C) `goal()`, `hints()`, `help()`, `replay()` (key R, the last red call from the pocket recorder), `busy()`, `say()`, `clack()`, `note()`, `cross()`, `job()`, `lights()`, `water`, `flag/has`, `tell()` as in BUILD.md. Key T calls `help()`.
- (C) `host` = what the story may ask back: the host sets it once after making the story. `host.speaking()` is true while a line is played or queued (for `busy()`), `host.where()` is the place id.
- (C) Signals of shift.gd stay: `line, alert, effect, trace, checkpoint`. New: `signal dropped` (the other end hangs up: the host puts the receiver down), `signal travel(way)` (the story sends the player somewhere without a door, e.g. "station>ride").

## Open air (builder of night_air, open_air, trees, sample road). Lines for `game/project.godot`, under `[shader_globals]`, after `storm_eyes`
Please put these in exactly as they stand. Until they are there `town/open_air.gd` adds what is missing at run time, and picture scripts call `OpenAir.globals()` before they load a shader.
```
town_lamps={
"type": "sampler2D",
"value": ""
}
town_air={
"type": "vec4",
"value": Vector4(1, 0, 0, 1.2)
}
town_head_at={
"type": "vec4",
"value": Vector4(0, 0, 0, 0)
}
town_head_way={
"type": "vec4",
"value": Vector4(0, 0, -1, 0.62)
}
town_wood_at={
"type": "vec4",
"value": Vector4(0, 0, 1000, 1000)
}
town_wood_way={
"type": "vec4",
"value": Vector4(1, 0, 0, 0)
}
```
- (A) `town_air` = share of the storm's haze, mist on the ground (0 none, 1 as over the flood), world height of that ground, depth of the mist in metres. `air.haze(share, mist, ground, depth)` writes it.
- (A) `town_head_at` = world point in the middle between the two head lamps of the car the player drives, and how bright (0 off, 330 is a county car). `town_head_way` = the way the car looks, and half of the distance between the lamps. `air.headlights(at, way, level)` writes both, every frame if you like. A car that stands still gets ordinary lamps instead, see next line.
- (A) `town_lamps` row 3, fourth number: 0 no lamp, 1 a lamp with a shade, **2 a head lamp on low beam** (aim = the way the car looks, the shade is not used). `place.gd`: a last argument `kind := 1.` of `lamp()` would be enough.
- (A) `town_wood_at` / `town_wood_way` = the clearing the player stands in: middle x and z, half its length and half its width; cosine and sine of the way its length runs, height of what stands round it, share of the sky that comes through it. Only wet and polished things ask, so that they do not mirror a horizon that nobody could see. `air.clearing(...)` writes it.
- (A) Finishes of places are lit materials (like the rooms), not unshaded ones, so the flashlight throws real shadows outdoors too. It must reach render layer 1024, and what stands in a place must keep `cast_shadow` on.
- (A) `OpenAir` is a Node3D the place adds itself: `air = OpenAir.new(); add_child(air); air.build(self)`. It needs no `frame()`.
- (A) 20:50: `air.calm()` is true when the player has chosen Reduce flashes (a place without open air reads `town.calm`). Whatever blinks asks in every frame, and with it nothing may switch: it swells slowly between 35 and 100 per cent. `lamp_level(i, air.blink(seconds, on, shift))` does both, for the neon fir of the motel and for every lamp on the ride. Reason: a light that jumps on a black road is what the setting is there to stop.

## From the lead, 18:20 UTC. These are settled
- (L) `night.board("owen")` puts somebody into `state.aboard` (an Array of ids: owen, alice, ora, sol, dell, lyle). The story empties it when the player is back in the station and writes the names on the sheet.
- (L) Stages are plain flags: `<place>_called` (set by the story), `<place>_done` (set by the place when the person comes along), `<place>_home` (set by the story). No separate job table is needed; `job()` may stay for the pad.
- (L) Between introduction and exchange **two missions are open at once** and the player picks the order. The beat is `free` then.
- (L) `goal()` and `hints()` of the place come first. An empty answer lets the story's own stand.
- (L) At home the next call only comes when the player sits down ("It rings when you sit down"): event `did:sit`, and `use:chair` counts as the same.
- (L) Behind everything the trainer says there is one sound, very low, through the same telephone or radio filter: the loose downspout outside the station window (`sound.gd` `_shot("downspout",…)` is that sound). At the desk it knocks a tenth of a second after the real one. Away from the station it knocks by itself every few seconds while he speaks and half a second after he has stopped. `state.pipe_fixed` silences the real one, never the one behind him. Key of his voice is the speaker `Voice`.
- (L) Place ids are now: yard, ride, poles, school, house, motel, cells, kit, exchange. `street`, `bus`, `dam`, `quarry` are gone.
- (L) **One rescue at a time in the truck.** While `night.state.aboard` holds anybody, the turnouts of all other places stay shut and he says once `ride_home_first`. Sol (on the way home with Ora) and Lyle (at the mailbox) still get in, because they stand at the road.
- (L) The story sets in `night.state`: `box` ("ringing", "lifted", ""), `barred` (south door bolted from inside), `finale` ("" , names, outside, inside, knock, opened, shut, still, dawn, kit, open, out, black), `speaker` (he is on the loudspeaker), `speaker_gone`, `torch`, `radio`, `truck_key`, `cable`, `sheet`, `sheet_date`, `guests`, `aboard`.
- (L) Places tell the story: yard `box_lift`, `window_seen`, `truck_key`, `pipe`, `south_door`. Everything else in a place is its own business.
- (L) place.gd gets `cue(sound_id) -> bool` (a bracketed sound of a scene is due; true = the place plays it itself at its spot) and `voice(scene, at, channel)` (a recorded scene from a point of the place, beside the running dialogue).

- (L) 18:40: every `say(scene)` ends in exactly one `heard:<scene>`, also when it is skipped, replaced or cut off because a receiver was lifted. Only hanging up while the scene comes out of that receiver (channel `phone` or `red`) sends `hangup` alone. What comes out of speaker, radio or the room goes on when she hangs up. Reason: a step of the story that waits for a sentence must never wait for ever.
- (L) 18:40: `hints()` of a place may be `[""]`: he is silent there, key T brings only the knock (`effect("pipe")`). The same happens in the story where there is neither hint nor goal.
- (L) 18:40: `ring(set, "again")` only rings, after the player has hung up too soon. The story goes on where it stopped.

- (L) 18:45, fewer black screens: the story sets `state.way` to `station>yard` only for the first walk to the truck, for the bottle and in the endings, else to `station>ride`. The ride comes home by `ride>station` straight into the hall (black, engine off, a truck door, boots in water, the bolt). `ride>yard` is no longer needed.
- (L) 18:45: while a call is waiting the bolt stays shut (`state.way` is "", `use:door` gets `door_later`).
- (L) 18:45: `bottle_full` is a flag of the night, set by the yard when the full bottle has been taken. Without it the door leads to the yard as long as the motel waits.
- (L) 18:45: somebody else may hold the flashlight: `place.light_at` (a Transform3D local to the place, or null). While it is set the lamp hangs there instead of in the player's hand; -z is the way it shines. The place writes it every frame. Owen holds it on the player's back in the school, Ora behind the player on the walkway. The light key does nothing meanwhile.
- (L) 18:45: a voice in square brackets ("Here.", `here_left`, `here_last`) is speech and is recorded with the other lines. The place only puts it where it belongs.
- (L) 18:45: the south door is never seen to move. Bolt, black on its sound, then it stands open against the wall.
- (L) 18:45: at home, after the first rescue, only two cots stand in the line room. In the last scene its door is open a hand's width and the gap is filled with gray wool; cord 0009 hangs out of it and is pulled from the hall.

- (L) 18:55, after the last two readers. **The script is closed now; only plain errors are still changed.**
- (L) 18:55: the story answers four more questions. `night.keys()` = which keys stand small under the goal line ("replay", "help"; the host draws the key or the button of the controller). `night.tape()` = the scene key R plays (in a place always the call from there, with two waiting one and then the other, when nobody waits the last call as it is now). `night.roll()` = the scenes of the roll call on the poles, in the order of the player's sheet, last `walk_you`. `night.pad()` = `{"done":[...],"coming":[...]}`, the lines on the pad in Kit's kitchen.
- (L) 18:55: `still:5 10 20 40 60` are counted by the story from the last word and the last event of the player; after 60 it starts again.
- (L) 18:55: `run_clock(true)`: the hands run round by themselves to 06:50 in about eight seconds. Meanwhile the rain stops and windows and pane turn from black to gray fog. When they have arrived: `clock:dawn`, and from then on the clock ticks like any other.
- (L) 18:55: `state.finale` is "knock" from the first ring of Kit's last call on: somebody stands behind the glass already, without a sound. The three knocks are `effect("knock")` and come after he has hung up. `look:glass`, `look:door`, `look:palm` must arrive with a receiver at the ear as well.
- (L) 18:55: flags set by places: `bottle_full` (yard), `exchange_key` (kit, when the key falls out of the cup). While Ora waits and `bottle_full` is missing the truck in the lot does not start: `ride_no_bottle`. The bottle may ride along to Alice first.
- (L) 18:55: on the road the truck rolls to a stop at a junction, its sign in the light, unless the player looks into one of the roads. At a place that is waiting it slows down and turns in by itself. At the end of a road it turns round by itself, back is possible. Key T names the next turn to the nearest place that is waiting, or home with somebody aboard: `way_left`, `way_right`, `way_on`, `way_back`.
- (L) 18:55: the exchange is never called locked once `exchange_key` is there. Until `exchange_called` its turnout stays shut and he says `exchange_early` once.
- (L) 18:55: no other car in the lot in the new night (the cruiser and the sedan of the old one stay away), and no "Duty form" in the notebook.
- (L) 18:55: he never names a key of the keyboard. Keys stand on the screen, as keys or as buttons of a controller.

## Host, second round (core, 18:30 UTC)
- (C) Loading a save: `restore(data.shift)`, then `restored_speech(queue, log) -> Array` returns the lines that shall go on (`[]` for none), then `act("begin")`. `host.queued(scene)` is true while a line of that scene is spoken or waits, so that `begin` need not say it a second time. Reason: a save in the middle of a scene.
- (C) A scene that has come to its end reaches the place through the host: the story calls `host.heard(scene)` right where it makes `heard:<scene>` for itself (also for scenes made of old recordings, `= bus_saved_0`). Reason: only the story knows which line was the last.
- (C) After `dropped` the host puts the receiver down and `act("hangup")` follows, as if the player had done it. When a receiver is lifted, whatever was being spoken is cut off without `heard`.
- (C) `did:` events the host sends: `sit stand walk turn torch torch_off step_out turn_away`. `turn` = more than 126 degrees away from where she looked when the step began, `walk` = two metres. `sit`, `stand`, `torch` come every time. The host keeps `state.seated`.
- (C) `look:<id>` also reaches the place: `func looked(what)`. Reason: things that happen when they are seen.
- (C) `place.gd`: `cue(sound_id) -> bool`, `voice(scene, at, channel)`, `mouth(channel, at)` (everything said through `local door loudspeaker intercom phone` comes from there from now on). The hub has the same through the host: `host.mouth(channel, world_position)`, `host.voice(scene, world_position, channel)`.
- (C) The story offers `takes(scene) -> Array` (ids of its recorded lines) for that, and `cue_of(line_id) -> String` (the word after `|`, "" for spoken lines).
- (C) `host.remember(key, value)` and `host.recall(key)` outlast the night (a file of their own beside the saves).
- (C) `state.torch` false or missing: the light key does nothing. `state.radio` false or missing: key T is silent away from the station.
- (C) A `way` to a place that does not exist ("station>morning") is not travelled, the door arrives as `act("door")`.
- (C) `effect("bridge")`, `effect("knock")`, `effect("bolt")` as the lead has asked. While `state.finale` is `knock` somebody stands behind the glass. `opened`: using the door or walking through it leads out into the yard, and `did:step_out` follows `there:yard`.
- (C) `hub.gd` may bring any of the ids `speaker flashlight handset sheet cord bolt`. What it does not bring stands there as a plain box.

## Room kit (tools/kit, place_light)
- (K) Shader globals for all indoor places, exact lines for `project.godot`, section `[shader_globals]`. Until they are there `place_light.gd` adds them at run time, and stops doing so by itself when they are:
```
place_faces={
"type": "sampler2D",
"value": ""
}
place_marks={
"type": "sampler2D",
"value": ""
}
place_corners={
"type": "sampler2D",
"value": ""
}
place_view={
"type": "sampler2D",
"value": ""
}
place_field={
"type": "sampler3D",
"value": ""
}
place_hue={
"type": "sampler3D",
"value": ""
}
place_power={
"type": "vec4",
"value": Vector4(1, 1, 1, 1)
}
```
- (K) A place makes `light = PlaceLight.new(self,"res://town/<id>")` in `build()`, calls `light.dress(node)` for its model and `light.close()` in `leave()`. `dress` puts everything on layer 1024. One light at a time: `close()` of the old place has to run before `build()` of the next.
- (K) `game/tests/rehearsal_test.gd` fails for a spatial shader that is not drawn before the title. The seven `game/town/place_*.gdshader` need to be drawn once in `game/world/rehearsal.gd` (they compile in one to three seconds each on a slow card) or be excepted there.
- (K) Shared finishes lie in `game/town/finishes`, written by `tools/kit/sheets.py`. Do not edit them by hand.

## Story engine as it runs (S = builder of story.gd, 18:57 UTC, commit f784b08)
- (S) A line that was spoken or skipped is reported by `finish_take(id)` alone. The ids come from `line`, `takes(scene)` and `lines.json` (`t_<scene>_<n>`, or the old name of a borrowed recording). `act("heard:...")` from outside is ignored. Reason: only the engine knows which line was the last.
- (S) New signal `hush(scenes)`: these scenes stop at once and leave the dialogue queue, the others stay, nothing is reported. With it the open town needs no `dialogue.clear()` when a receiver goes up or down. Reason: he is cut off when she obeys "Put it down.", and what was lost is said again after half a second.
- (S) `act("begin")` only wakes the engine after a new night or a load. The story hears "begin" once for a new night, and after a load only if the save was made in the middle of its own work (a mark step). Everything that was going on (speech, bells, jumps, answers) goes on by itself. Reason: a begun step must not ask for everything twice (second bridge, minutes twice).
- (S) Both receivers are down after a load, so an open call reaches the story as `hangup`, and it rings again.
- (S) `restored_speech(queue, log)` gives back whatever was being said, from the line that broke off, also when the saved queue is empty (retry points).
- (S) SPEAKER does something only when the story has an answer to `use:speaker`. Then `hands_free` becomes true and the call ends without `hangup`. Please lay the receiver down in the same moment, before the next `dialogue.tick()`. Reason: his first line on the loudspeaker would start in the receiver.
- (S) `offered` is empty while the player is in another place than the one where the answers were offered. Reason: nobody answers through a wall.
- (S) Bells ring while the player is in the station or the yard. `ring()` for a receiver that is up already counts as answered.
- (S) Key T: event `help`, then the hints of the place, then those of the story. No word and no goal, or a hint `""`, gives `effect("pipe")`. Unasked help after 45 and 120 seconds only speaks a hint. Reason: otherwise a step that waits for key T solves itself.
- (S) When something the player does brings the story to its next step, whoever was still asking for it breaks off (`hush`). `say()` of a place waits until the one before is done. `quiet()` breaks off whoever speaks.
- (S) `second_hand()` is where the second hand of every clock points: it stands at 50 and trembles between two clacks. Please never tremble with `time`. Reason: sound and storm start over when time goes back.
- (S) `run_clock(true)`: the hands run round to 06:50 in 12 seconds (`time` rushes through three hours, `effect("clack")` at every quarter), `night.dawn` goes 0..1, `rain` goes to 0, three seconds later the event `clock:dawn`, then real seconds. Whatever ticks by the second must look at `night.jumping()`.
- (S) `night.water` (0..1) rises with the clocks by itself until 03:05. Setting it takes it over. `state.water` stays the old reading in metres for the storm, `state.stood` is what can be seen of it.
- (S) `state.sheet` = rows `{id,name,from,time}`, `state.pad` = rows `{text,at,done}`, `state.pins` = areas in the order they were pinned, `state.pin` the last. `state.works` does not exist: what the engine is busy with lies beside `state` in `night.works`.
- (S) The clock starts at 23:47 as in the old nights (`time` 0). Reason: wall clock, punch clock, date on the monitor and stamps all count from there. The only thing a later start would bring is the faint tick of the desk clock before 00:03 (one condition in sound.gd).
- (C) 19:06: environment for tests: `HWH_PLAIN_PLACES=1` puts a gray room with one box per event in the place of every real one (`town/blank/plain.gd`; `place.solve()` says what is to do now), `HWH_NIGHT=<path>` another story, `HWH_OLD_NIGHTS=1` the two old nights on the title.
- (C) 19:06: `place.expect(id)`: say where she is heading and that place loads while she is still on the road. `town.took[id]` = the seconds each place took. `place.light_at` (Transform3D, local) while somebody else holds the lamp.
- (C) 19:06: every `effect(id)` that comes while she is away asks `place.cue(id)` first. True means the place has made the sound.
- (C) 19:06: `state.barred` is obeyed by the host: every way to the station stays shut and rattles, the place does nothing for it.
- (C) 19:06: a goal may name a key as `{use} {light} {help} {replay} {goal} {hurry}`; the screen puts in the key or the button.
- (C) 19:06: sounds of a place that do not lie in `sound/town/<place>/` are taken from `sound/town/common/`.
- (C) 19:06: `state.second_hand` and `state.dawn` (0 to 1) are in what `station.sync` and `storm.sync` get. With `dawn` the panes of the storm turn gray. Whoever has the pane of the south door can read the same.

## After a reading of the whole tree (S, 20:40 UTC). Newest word on each of these
- (S) `night.refuses(way) -> bool`: `town.use()` asks it before it goes anywhere. True means the way is there and leads nowhere now: the sound `locked`, and nobody moves. Today that is `ride>exchange` until `exchange_called`, `exchange>poles` until `exchange_done`, and `exchange>ride` and `yard>ride` once the flag `truck_lost` is up. Reason: the first step onto the poles begins the last scene, and from a truck that is not there no way leads back to the barred door.
- (S) `night.wants_pin() -> bool`: he waits for a pin, or a place that has called has none yet. `night.replies(event) -> bool`: the story has an answer to this just now. Nobody asks for a name that begins with `_`, the engine test looks after that.
- (S) After the last word of a red call nobody speaks for three and a half to five seconds (`HOLD` in story.gd, `SILENCES` in night.gd). Nothing rings, goal and keys stay, clocks and river stand, the receiver stays at her ear, `night.busy()` is true, and after 1.4 seconds comes the effect `graphite`. Hanging up ends it at once. R plays the call again, and then the silence begins anew.
- (S) Lyle belongs to **kit** alone: lantern, mailbox and work order are built there, and kit calls `night.board("lyle")` together with the flag `kit_done`. The ride has no Lyle any more. Reason: two old men at one mailbox, or none, and with five names the night has no end. Whoever is `<place>_done` and was forgotten by his place is written on the sheet at home all the same.
- (S) The truck: the turnout of the exchange opens with `exchange_called`, and on it the engine dies in the water (`common/engine_dead.ogg`). The truck stays there, drowned to its lamp, in sight of the steps. The story puts up the flag `truck_lost` when she arrives (`there:exchange`). From then on the exchange has no way into the cab and the yard has no truck in the lot, also after a load.
- (S) Yard: it reports `pipe` and draws the downspout from `state.pipe_fixed`, in its clip or loose, also after a load. The story sets that key, also when she does it before he has asked. No knock of its own: `mouth("pipe", position of the clip)` in `build()`, the knocking comes from the sound.
- (S) Yard: `storm.bridge_goes(seconds)`: eight small lamps in a row on the far bank, lit from the first minute, to be seen from the chair through the window. Within `seconds` they go out one after another. Dark for good while the flag `bus_saved` is up, also after a load. The host calls it already.
- (S) Hub: whenever `state.finale` becomes `shut` or `still`, `main.sound.there.pipe.along([...])` in world positions: clock, corners of the pipe on the wall, door of the line room, cord. Reason: in the scene without a goal the knock that runs along the wall is the only thing that shows the way.
- (S) Hub, one more id, `cable` ("Cable end 0009"): a hand's length of copper cable with its lead tag 0009 beside the beige phone while `state.cable` is true, to be read from the chair. Reason: he rings to ask whether she thought he was in the wire, and the number is the way out in the end.
- (S) The scene behind her own lit window belongs wholly to the **hub**: `state.box` `lifted` = the chair faces the west window. `state.finale` `outside` = somebody at the desk with his back to her, blind of the north window down, and after `heard:glass_dell` an empty chair that still turns. `out` = somebody with the receiver up. The yard only leaves the opening in the wall and reports `window_seen`.
- (S) `state.print` is true from `south_door` on, her own hand on the wet pane. The yard plays `common/palm_glass` when it reports `south_door` (the sound builder makes it: a wet palm that lands and slips). The hub draws the five fingers in the film of water, first from outside before her eyes, then from inside, on the very spot where the palm of `threshold.gd` lies later. No hand of hers is shown.
- (S) `state.handed` is true in the ending `open`. The hub then draws the last column of the sheet, HANDED OVER TO, six times "somebody" in her pencil, the same word as on the sheet of 1965 in the exchange.
- (S) Next door in the last scenes, hub. `knock`: the door a hand's width open, the gap gray wool from the floor to the lintel, it breathes, nobody to be seen. `shut`, `still`, `dawn`: the same, and the cord with the tag 0009 hangs out of it. `kit`: the door wide open, all six asleep along the walls, and the spare cot has been slept in. `open`: nobody, six blankets folded, six cups upside down on them, the spare cot turned down. Before that, with people next door: one to two seconds after she has turned away from the doorway one of `blanket_unfold blanket_lay cup_down chair_right` from one of the shapes, once a minute at most.
- (S) Papers that hang in two places are drawn once: each place lays the front of its own as a finished picture into `game/town/papers/`: `chart.png` (house), `pad.png` (motel), `order.png` (kit), `drawing.png` (school). The hub hangs these very files on the corkboard, the drawing with the gold star. Wording: "10:52. Dispatch called. Bolt the door. Don't open to anybody." "10:52. Sit up. Slow breaths. Chain off." "10:52. Stand by the mailbox. One good headlight."
- (S) Cells: `mouth("radio", position of the intercom)` while she is in the cell corridor, so that what he says there comes out of the wall, and `mouth("radio", Vector3.INF)` on the steps.
- (S) The morning (`state.finale` `kit`): three knocks when she has left the cord or stood still for ten seconds, again every twenty, `effect("bolt")` when she uses the door, three seconds later "Morning." For the hub: once the bolt is drawn the south door stands open on gray fog, and nobody stands in it.
- (S) `state.pad`: whoever is home is crossed out (`done`). After the sixth name "Clear the six." stands there without a time and without the sound of a pencil.
- (S) The open line: `state.open_line` is true for the three seconds before `yard_ring`. Nobody speaks, and the sound lets the pipe knock behind him.
- (S) Yard: from `box_lift` on the key counts whenever she takes it (`truck_key`), also when the yard has written it into the state before it says so, and `window_seen` counts also before he has spoken: he then says `yard_looks` instead of `yard_lift`. One of the two everybody hears, whoever has the key already hears it after that, and `state.box` stays `lifted` so long. For two seconds after the lifting and for four after `window_seen` nobody speaks and `night.goal()` is empty: the place shows nothing of its own then either.
- (S) `night.teach` is the key that she should learn just now, `help` while she is to go out for the first time and has never asked him, else an empty string.
- (S) `night.first_part` (false): this version of the game ends at the south door. The host sets it on a new night before `begin`; it is saved with the night, so such a save goes on in the whole game as well. With it on nothing rings outside, `handover` has no step that leads out, and the bolt stays shut until `state.way` becomes `station>yard` after `owen_drive`. The goal is then "Go out to the truck.", and there the host ends it.
- (S) Yard: the booth rings by itself. The shared sound does it as long as `state.box` is `ringing`, in the station and in the yard. The place says where in `build()`, `mouth("booth", position)`, and has no bell of its own.
- (S) From the moment she has the flashlight until she is out in the yard the mains are off: `state.mains` false, also after a load. No list of the night begins in the dark.

## Host, third round (core, 20:50 UTC)
- (C) 21:05: keys. E uses, and never hangs up on anybody. Esc or B hangs up. The right mouse button looks closer everywhere, also with a receiver at the ear, and puts papers away. While answers are on offer E does nothing but take the lit one; with a controller A lights the first and takes the lit one, or takes a single answer at once, as long as no thing with a name is under her eyes. T asks him everywhere, also over the two maps, the green book and the keypad. V turns a paper into plain text (T in the old nights). Reason: three fresh players hung up on him by mistake.
- (C) 20:50: under the goal the host adds one key by itself: `light` while the story waits for `did:torch`, `seat` when the goal begins with "Sit down", `rise` when she sits and the goal begins with "Get up" or "Go ". So a goal that needs one of these begins with these words. T brings goal and key forward again. Walk, look and use stand below the captions until each has been used once.
- (C) 21:35: whoever gets nothing done sees the goal come forward again after 20, 50 and 90 seconds, whether she stands or walks about. Every new goal begins that time again, and it stands still while somebody speaks, over a page and on the way.
- (C) 20:50: in a build from source the log says ERROR when a place leaves her for twelve seconds without a goal of its own or of the story, and when the story waits for a `place:` word that is in no script of that folder.
- (C) 20:50: a save made inside a place draws the place once in the black before she sees it.
- (C) 20:50: next door. Bodies with the actions `owen alice ora sol dell lyle` (gray boxes until the hub has the shapes; there only while that one is in `state.guests`). The host lets them say `room_<id>` once, out of a point 30 cm above the middle of the collision shape, and after that plays wool or a cup from there. Names on the screen come from `hub.words` or are the id with a capital. Not any more once `state.finale` is set.
- (C) 20:50: the host moves the door of the line room and nobody ever sees it: `wing_lean` 31.5 (half open) all night, 90 (a hand's width, edge at (1.05, y, 5.2)) from `knock` to `dawn`, 0 for `kit` and `open`. The tubes in there are off all night. `mouth("local")` lies in that gap from `inside` on, at the south door for `kit`.
- (C) 20:50: the pad on the desk shows the open lines of `state.pad`, the board next door as many cords as there are lines on `state.sheet`. The cup stands elsewhere and steams again after the first way home, prints of boots lie in the hall after Alice.
- (C) 20:50: `hub.frame(dt)` runs in the yard too, because the room is seen from there.
- (C) 20:50: a body with the action `chair` follows the desk chair (E: she walks up to it and sits down). The hub may bring its own.
- (S) `host.pins() -> Array`: the area under every pin that stands in the map now, one entry for each pin, "other" for one that stands nowhere. With it the story knows a lifted pin from a new one: lifting gets no answer. `state.pins` = the areas in which a pin stands now. A pin counts as soon as it stands, also when she has set it before he asks for it.
- (C) 21:05: `use("hangup")` comes to a place when she presses Esc or B there with nothing open. A place with a telephone answers true while a receiver is at her ear, puts it down (`common/` has the sound) and reports to the night what follows. Without it the same press opens the pause menu in the middle of the call.
- (C) 21:05: `place.light_at` set: the key for the flashlight does nothing, the lamp is in somebody else's hand.
- (C) 21:05: `town.calm` is the setting "Reduce flashes". What blinks swells slowly instead.
- (C) 21:05: `host.pins()` gives the area under every pin that stands on the wall map now.
- (C) 21:05: whoever has switched "Hold buttons down" off presses the gas once to drive and once more to stop. `steer()` gets the same numbers as before.
- (C) 21:10: **a way through for the test of the whole night.** `tools/town/host/bot.gd` plays every real place that tells it how. Either the place has `solve() -> Array`, or, better, because it does not belong into the game, `tools/town/<place>/solve.gd` has `extends RefCounted` and `func solve(place, night) -> Array`. It is asked again and again and gives what a player does next, one line or several: `use ID`, `look ID`, `go X,Z` (metres of the place, `X,Y,Z` on another floor), `say ID`, `press F`, `wait 2`, `wait quiet`. `[]` means that nothing is left to do here, then the bot leaves by the way the night wants. The next line follows from the state of the place, not from a counter, so that it goes on after a load as well. `town/blank/plain.gd` is the shortest example. A place without either ends the run with one FAIL that says so.
- (C) 21:35: **an order never stands there twice at the same moment.** A new goal that comes together with a line waits until that line has ended or was skipped, five seconds at the most. A goal without a line comes at once, the old one always leaves at once. So a place says the scene and changes its goal in the same moment, and does not wait with either.
- (C) 21:35: the last sentence before a question stays on the screen as long as the answers to it.
- (C) 21:35: `state.torch` and `state.radio` become true together: one hand takes both off the wall, whichever of the two is used. The hub hides both by these two and by nothing else. The word at both is "Flashlight and radio", at the sheet "Write the date" until `state.sheet_date`.
- (C) 21:35: the yellow coat. The host sends `look:coat` once, when her eyes rest on it, when her light has rested on it for half a second within two metres, or when she passes it within a metre on the way to the bolt, and only while the step has an answer to it. It takes the place from the shape of the body `coat` in the hub.
- (C) 21:35: with `state.mains` false the lamp on the desk goes on burning: it hangs on the battery with the terminal (`lamp_held` in what `station.sync`, `desk.sync` and `storm.sync` get). The EXIT sign comes up as in the old nights.
- (C) 21:35: at the wheel (`drives()`) and on the way nobody is told how to walk or to use something. The first goal of the place names its own key.
- (C) 22:00: next door the console of the spillway fills the north wall (x 1.47 to 2.89, z 4.21 to 4.83, eyes meet it up to 1.24 m). Whoever lies or sits there cannot be looked at. The gray box of `owen` lies at (2.35, .36, 6.5) now.
- (C) 22:00, changed on 24 December: `hub.sitter(on)` is no longer called. The yard shows who sits in her window, and the hub's figure would sit 20 cm beside that one.
- (S) 24 December: `state.door_open` is true from the moment that she draws the bolt on the morning (`finale` "kit"), and before `effect("bolt")`. The hub holds the door open by it, also after a load. When she opens at night, `finale` itself says so ("opened").
- (C) 22:30: at the lit desk her flashlight goes out while she sits there. The little red lamp beside the SPEAKER key belongs to `hub_plain.gd` also when the hub is there: it sits 27 mm to the right of the middle of whatever is called `speaker`, swells once a second while `use:speaker` is waited for, and burns while `hands_free`.
- (C) 22:30: `host.who(name, id)` is the name over a line and in the transcript. Cal is "Driver" as long as the line belongs to `bus_river`.
- (C) 22:30: **the first part** (`hotline/first_part` in the project settings, `HWH_FIRST_PART=1` for tests in a debug build): the line room is shut, nobody and no cord is built, no place is loaded. When she uses the south door and `state.way` is set, it is black within .7 s, rain and wind stay four seconds, then `menu.part_over()`. "Continue" brings her back in front of that door.

## When something goes wrong (lead, evening of 23 December). Newest word on losing
- **A mistake:** the place calls `night.slip()` once for each. It costs a minute, he says "That cost a minute. There's one more to spare.", then "That's two. There isn't a third.", and the third time whoever waits there is lost. When eight minutes are gone already the first one costs none, and he says only "Careful. There's one more to spare." At the desk and at the medics' shed nobody is ever lost: there the third one does not count, and after two wrong pins he puts the right one in himself (`pin_let_me`; the story says "pin", the host moves it to `night.taken`). In kit the third is `die("kit")`, in the exchange `die("valley")`, and there June counts (`dam_1`, `dam_2`). Before it is called for (`<place>_called`), after `<place>_done`, in the introduction, in the first part and in the last scenes `slip()` does nothing, so nobody has to ask first.
- **Nobody makes three mistakes in one second:** as long as he is still saying what the last one has cost (`slip_*`, `dam_*`), the next one costs nothing. A script that loses on purpose waits for the end of the sentence, `bot.gd` does it by itself.
- **Counted by itself**, when the scene is said: `pin_wrong` (but not a pin that hits nothing with a name), `shed_empty`, `house_whole`, `house_yellow`, `line_hold_1..6`. A place that says one of these does not call `slip()` as well. `school_shock` is no mistake: the first time it is the warning and costs nothing, the second time the story does `die("shock")` by itself.
- **Not a mistake:** a locked door tried, a thing looked at, a note read twice, T, R, going away and coming back, waiting.
- **Her own death:** `night.die("shock"|"fall"|"water"|"river")`, "water" for a room that fills to the ceiling, "river" for a current under the open sky. The warning before it is no `slip()`. The host does the rest: black at once, the sound `common/died_<how>`, and after 3.6 s she is at the desk and hears `self_<how>`. The place is thrown away and built again, out of the save that was made when she got into the truck, or after the ninth minute when somebody was lost on this trip. It has to be seen coming: a hum, a loose board, water at the chin.
- **`func ninth()`** in the place: called while it is black. Take whoever waited there away, leave what they would leave (a blanket still warm, a chair pushed back, the bottle rolling), put out the lamp that burned for them, and let no step ask for anything any more. After it `<place>_done` and `<place>_lost` are both true, also after a load: then build it like that from the start.
- `night.clack(n)` in a place: after a mistake the story gives fewer minutes than asked for, so that what is right never becomes the ninth by itself. Do not count clacks yourself.
- `night.state.lost`: the ids of those who are gone. They are never in `state.guests` or `state.aboard`. Their row of `state.sheet` has `"lost": true`. The hub writes "me" in its last column, leaves the cot empty and folded, and hangs their cord up all the same.
- `night.full()`: somebody is in the truck, or lost and not on the sheet yet. While it is true the ride keeps every other place shut and its goal is the way home. Sol gets in without Ora, too.
- `night.warning()` is the second line of the goal, with the name of whoever pays for the next one, the host sets it. `night.at_stake()` is the place whose minutes run now, "" when nothing can be lost.
- `state.deaths` goes up with every death. Neither the way back nor "Go back to the last call" in the pause menu gives one back. The third starts the list "lost" and the ending "lost".
- The gray rooms have a box "A mistake" and a box "Something deadly". `whole.py lost`, `--lose PLACE,...`, `--die PLACE,...` play it; `wrong.gd` photographs it.

### What goes wrong where (lead, evening of 23 December)
Each builder may take a better mistake than the one named here, if the place has one. It has to be something a tired person really does, and the place, a paper or he has said beforehand that it is wrong. A thing that kills has warned her once, in this visit, with something to be heard or seen, and the second time it does it. No new lines are needed: what has a scene already says it, everything else is a sound, and he adds the minute by himself.

| Place | Mistakes, each `night.slip()` | What kills her | `ninth()`: what she finds when the light comes back |
| --- | --- | --- | --- |
| school | Hammering at Owen's little door after Kit has said where the name is to be found. A wrong card under his door, if there is one | The live water a second time (by itself, the first time is the warning and costs nothing). The gray switch pushed up again while she stands in the water: `die("shock")` | The third little door stands open, inside only the blanket and his flashlight, still lit. His drawing lies in the water with the words up. The switch is down, no hum |
| house | The whole white pill, the yellow one (both count by themselves). Going back up the stair once she has set out down it | Nothing | Her door is open. The bed is made and smooth, the bolt lies drawn, her slippers stand side by side with the toes to the door. The kitchen receiver lies on its hook |
| motel | A bottle that rings (`shed_empty`, by itself). A wrong key in the door of six. The new valve opened before the old one is shut | The gap: the first time he stops her (`catwalk_gap`), the second time `die("fall")` | The chain hangs down. Bed made, folded blanket, two cups on it upside down. The mask lies on the floor and hisses. Sol still waits in the lane |
| cells | Each wrong key in the gate. Pulling at the gate with the water at the third step | Down the steps again after the cells have rolled open: the first time the water takes the light off her hand and she is back on the steps, the second time `die("water")` | All three doors stand open. On his bunk a folded gray blanket, his boots before it. Nobody. The iron still sticks in the wall |
| kit | Each wrong flowerpot. The gas left open without a flame | Past the landing, where the car stands: the first time the current pulls and she is back on the lane, the second time `die("river")`. The third mistake is `die("kit")` by itself | Nobody waits here |
| exchange | A man who is told something else (`line_hold_1..6`, by themselves), the right words to one who is not next (`line_ahead_*`, the place counts it). The brass key turned a second time while a line is held. The loose cord 0009 is none: he has asked for it | The third mistake is `die("valley")` by itself | Nobody waits here |
| ride | None | Nothing. The river road may be driven badly without any harm | While `night.full()` is true and nobody is aboard, the seat beside her is wet and its belt is done up. Every way but the station's is shut |
| poles | None | Nothing | Those who are lost answer from the water beside the road, a few steps off, never from the front |
| hub | None | Nothing | The row of a lost one has "me" in its last column, in his hand. The cot stays folded, its cord hangs with the others. In the morning only `state.guests` sleep there |

After it, with the real place: `python3 tools/town/qa/whole.py shut --lose PLACE`, and `--die PLACE` where something kills. The bot needs to know the way: `solve.gd` gets `func wrong(place, night) -> Array` (the same lines as `solve`, for one mistake) and `func deadly(place, night) -> Array`.

