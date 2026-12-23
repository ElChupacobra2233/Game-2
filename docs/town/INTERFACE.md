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
- (A) `town_head_at` = world point in the middle between the two head lamps of the car the player drives, and how bright (0 off, 110 is a county car). `town_head_way` = the way the car looks, and half of the distance between the lamps. `air.headlights(at, way, level)` writes both, every frame if you like. A car that stands still gets ordinary lamps instead, see next line.
- (A) `town_lamps` row 3, fourth number: 0 no lamp, 1 a lamp with a shade, **2 a head lamp on low beam** (aim = the way the car looks, the shade is not used). `place.gd`: a last argument `kind := 1.` of `lamp()` would be enough.
- (A) `town_wood_at` / `town_wood_way` = the clearing the player stands in: middle x and z, half its length and half its width; cosine and sine of the way its length runs, height of what stands round it, share of the sky that comes through it. Only wet and polished things ask, so that they do not mirror a horizon that nobody could see. `air.clearing(...)` writes it.
- (A) Finishes of places are lit materials (like the rooms), not unshaded ones, so the flashlight throws real shadows outdoors too. It must reach render layer 1024, and what stands in a place must keep `cast_shadow` on.
- (A) `OpenAir` is a Node3D the place adds itself: `air = OpenAir.new(); add_child(air); air.build(self)`. It needs no `frame()`.

## From the lead, 18:20 UTC. These are settled
- (L) `night.board("owen")` puts somebody into `state.aboard` (an Array of ids: owen, alice, ora, sol, dell, lyle). The story empties it when the player is back in the station and writes the names on the sheet.
- (L) Stages are plain flags: `<place>_called` (set by the story), `<place>_done` (set by the place when the person comes along), `<place>_home` (set by the story). No separate job table is needed; `job()` may stay for the pad.
- (L) Between introduction and exchange **two missions are open at once** and the player picks the order. The beat is `free` then.
- (L) `goal()` and `hints()` of the place come first. An empty answer lets the story's own stand.
- (L) At home the next call only comes when the player sits down ("It rings when you sit down"): event `did:sit`, and `use:chair` counts as the same.
- (L) Behind everything the trainer says there is one sound, very low, through the same telephone or radio filter: the loose downspout outside the station window (`sound.gd` `_shot("downspout",…)` is that sound). At the desk it knocks a tenth of a second after the real one. Away from the station it knocks by itself every few seconds while he speaks and half a second after he has stopped. `state.pipe_fixed` silences the real one, never the one behind him. Key of his voice is the speaker `Voice`.
- (L) Place ids are now: yard, ride, poles, school, house, motel, cells, kit, exchange. `street`, `bus`, `dam`, `quarry` are gone.
