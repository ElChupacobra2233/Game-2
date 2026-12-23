Paths: `G/` = /home/user/Game-2/, `S/` = G/tools/station/, `T/` = G/tools/storm/, `W/` = G/game/world/, `O/` = G/game/storm/. Only read: no engine, no bake, no file changed. Nothing comes from memory notes. Times are the recorded ones. "(c)" = counted by me from the files.

## 1. How it works now

**An interior from nothing (model case: line room), in order**

1. Plan: `S/wing_plan.py:9-38` holds planes, lamps, close-up panels. Geometry and tracer import it.
2. `python tools/station/wing_prints.py`: atlas 2048×1024, `CELLS` :23. Before the model, which looks its cells up (`S/wing_set.py:24,33`).
3. `python tools/station/wing_set.py` (equipment: `S/wing_gear.py:1043`): NumPy shapes in `Fixture(name).add(stock, meshes)` (`S/hall_set.py:28`). `build()` :890 bakes near shelter into COLOR_0.rgb and edge wear into alpha, drops faces nobody sees (`in_sight` :813) and exports one node `fixture__stock` (`S/hall_set.py:1251-1273`). UVs hold atlas cells only. Steps 2+3: about 80 s on two shared cores (`S/README.md:112`).
4. `python tools/station/wing_finishes.py blocks tiles slab leaf`: tiles in metres (colour+roughness; slope+height+openness), laid by world position (`W/wing_finish.gdshaderinc:10-28`). Nothing is unwrapped.
5. `godot --headless --path game --import`, then `godot --headless --path game -s ../tools/station/wing_light.gd`: builds the room from its real scene script, writes triangles per finish to `build/station/wing.bin`.
6. `python tools/station/wing_light.py --draft`, then without: Mitsuba, one run per lamp group (`LAYERS` :47).
   - Out (:10-20): wall charts at 7.8 mm, panels at 3.9 mm, a volume of 5 cm cells, a reflection picture, `W/wing_scale.gdshaderinc`, `W/wing_leaves.gd` (light leaving the doorway).
   - Full 33 min on four shared cores (13/10/6/3 per group), draft 7. `--layers`, `--only`, `--charts`, `--pack` repeat parts (`S/README.md:126`).
   - Hall 51 min, dispatch room 4.5 h (`G/NEXT_SESSION.md:49`).
7. `python tools/station/wing_finishes.py wear`: dirt and cracks, placed by the charts of step 6 (:427-433). Import again.
8. Scene: `W/line_room.gd:32-65` on `W/fixtures.gd`: `_fixture` :335, `_finish` :91, box colliders by hand :305. Plain parts merge into one mesh (:501-556): COLOR paint × shelter, UV mottle and stuff, UV2 roughness and metal. `W/wing.gd:36-78` binds maps, levels, doorway light. `W/station.gd:906-924` loads it on first need.
9. Pictures: `G/tools/look/line_room.gd` (command `G/tools/look/README.md:48`). Tests: `python3 tools/qa/samplers.py`, `tools/qa/verify.sh`.

Commits for this one room run from 22 Dec 10:41 (d5888db) over the merge at 23:37 (0ce279b) to 02:57 (00bcff2). I found no recorded time for the outdoor bakes.

**Size**: 157,132 triangles, 160 nodes, 20 sheets ≈ 33 MiB of video memory (c), 37 MB of files (`G/KNOWN_ISSUES.md:36`). One frame: 654 draws, 1.85 M triangles over all passes, 1,235 MiB against 1,170 in the chair (`G/docs/qa/performance.md:57-61`), 12–34 texture reads per pixel (:27). Outdoor models: south yard 29,759 triangles, truck 33,438, lot 42,529 (c).

**The look**: one scale of light, white paper under the desk lamp ≈ 1 (`O/night.gdshaderinc:1-3`).
- Finishes hand over complete linear radiance (`ROOM_SURFACE`, `W/wing_light.gdshaderinc:446`). Flashlight and `live` lamps add through `light()` :454-477.
- `W/atmosphere.gd:9-48`: AgX, contrast 1.38, exposure 1.03 × brightness, fog density .015, glow.
- `G/game/ui/lens.gdshader`: blur .13–.36 px, corners −31 %, grain .021 at 24/s.
- Film and lens cover whatever the main camera sees (`G/game/main.gd:217-243`), so every new place gets them free.

**Outside**: finishes are unshaded, without engine fog, and end `ALBEDO = night_film_grain(night_air(…))` (`O/night.gdshaderinc:10`). Sky, five constant lamps, haze and glare are calculated (:55-59, :116-226), wetness and silt in `O/lot.gdshaderinc:28-70`. Best model: `T/box_south.py:769-811` bakes per texel the share of two lamps, bounce and sky (embree, 1024²); `O/box_south.gdshader:69-132` multiplies by the live lamps. Its paint has 96–230 px/m (`T/box_south.py:73-271`), line-room walls 853 (c): 4–10 mm a pixel against 1.2.

## 2. Reusable as it is

- `S/hall_shapes.py`: box, lathe, tube, rounded, sheet; no room numbers.
- `S/hall_set.py:28-156`: Fixture, screws, rivets, wear, louvres. `S/wing_set.py:287,305,776`: strap, conduit, `sheltered(walls)`.
- Finished tiles: the line room already lays the hall's oak, steel, brass and grit (`W/wing_stock.gd:30,50,68-70`). New ones: `Sheet`, `S/hall_finishes.py:69`.
- `S/hall_papers.py`, `S/wing_letters.py`: paper, ink, engraving. `S/room_papers.py:46` `pack(want)`: automatic atlas.
- `T/lot_kit.py` (Paint, Sheet, Mesh, write), `T/lot_paint.py` (rust, cedar, zinc, concrete), `T/car_shop.py:337,501` (Shadow, ship).
- `S/quiet.py` (denoise), `S/thin.py`, `S/settle.py` (thin and shelter a finished GLB).
- `W/wing_finish.gdshaderinc`, `W/torch.gdshaderinc`, `W/wing_print.gdshader`; any dispatch-room finish through `Wing.shader(path)` (`W/wing.gd:50`), which puts another room's light in front.
- `T/yard.gd`: photographs without waiting for the station; free camera, weather.
- `O/relay.gd:19-42`: spur, dam, Grange, tower, built on first need at x=480. Coarse shapes for one camera (`O/relay/site.gd:2`): layouts, not pictures.

## 3. In the way, and the smallest change

**No kit.** General functions share files with one room's numbers:
- a global `fixtures` (`S/hall_set.py:25`)
- `Sheet.save` writing `hall_` (`S/hall_finishes.py:241`)
- eye boxes of `in_sight` (`S/wing_set.py:803-810`)
- lamps inside the tracer (`S/wing_light.py:156-302`)
- walls inside `room_chart` (`W/wing_light.gdshaderinc:102-153`)
- a bottle and a hand lamp inside `W/wing_hardware.gdshader:19-22,134-149`

The hall shades by a third chain of its own (`S/README.md:101`); do not copy that one. Proposal: one builder pulls the kit out before the eight start and proves it by rebuilding the line room to the same pictures.

- `tools/kit/shapes.py`: hall_shapes, moved.
- `tools/kit/shop.py`: `Shop(place)` with fixture, fasteners, strap, conduit, cable, `sheltered(walls)`, `in_sight(walls, eyes, keep)`, `export(glb)`.
- `tools/kit/sheets.py`: `Sheet`, all stuffs, `save(place, name)`, which also records the mean colour for the tracer in place of the hand-kept `PAINT` (`S/wing_light.py:62-80`).
- `tools/kit/prints.py`: `atlas(want)` → PNG and cells; plate, tag, typed, pencil, hole, tape.
- `tools/kit/light.py`: `bake(plan, draft, layers, only)`. The plan lists box, openings, charts, eye point and lamps as (group, tube|bulb|disc|window, place, size, colour).
- `tools/kit/export.gd`, `tools/look/place.gd`, `tools/kit/test_place.gd` (walk in and out, floor under every step).
- `game/places/place.gd` (extends fixtures.gd): open, close, drive(levels), enable.
- `game/places/place_light.gdshaderinc`: the line-room include with walls, charts and lamps as uniforms, so all places share programs (Extended already builds 1,512 before the title, `performance.md:49`). One set of `place_*` globals beside `G/game/project.godot:60-87`, so builders need not touch shared files.

**Fronts.** Outside, the flashlight does nothing and nothing can be walked on (no "torch", no StaticBody3D in game/storm). Proposal: build a front as a room without a ceiling, with the same kit.
- Groups: street lamp, porch lamp, light from inside, sky.
- World-laid tiles, wetness cut out of `lot_seen` (:36-70), haze of `night_air` with lamps as uniforms, then `ROOM_SURFACE`.
- Flashlight and shadows then work as indoors (its returned glow needs colliders, `W/torch.gd:103`). Night finishes stay for the distance.
- A cell takes 16 bytes: .12 MiB per m³ at 5 cm, .015 at 10 cm (c), so 10 cm outside.

**The yard assumes an eye at the window**: clearing `O/woods.gdshaderinc:7-19`, flood survey 36×42 m `O/flood.gdshaderinc:15`, valley a picture at 160 m `O/land.gd:8`, rain in seven boxes `O/night_rain.gdshader:22-26`. I found no outer walls of the station. Give each place its own coordinates, hide station and yard there (`O/storm.gd:664` draws the yard for any eye outside), pass `focus:false` (:409), let one rain box follow the camera.

**Lamp masks** are set once at start (`G/game/main.gd:170-179`); a lamp built later lights every layer. Make it a function for place.gd. I found no use of layer 1024.

**Air and eyes** belong to the dispatch room (`W/room.gd:88-93`): one owner at a time.

**Loading** blocks (`W/station.gd:913`); `G/game/campaign/desk_art.gd:17-41` shows the background way. Free a place on leaving: its maps are let go only then (`W/line_room.gd:67`).

## 4. Traps

- Mitsuba, embreex and bpy exist here only in `/tmp/claude-0/s/060405121853/scratchpad/venv`; I found no requirements file. Every builder's machine needs them.
- One bake at a time (`S/README.md:99`), two threads unless `--threads` (`S/wing_light.py:626`). The cache lies in ignored `build/`: no partial re-trace on another machine.
- The line-room format holds four lamp groups (RGBA); only two carry colours that vary over the room (`S/wing_light.py:11-14`).
- Samplers: 13 for a solid finish, 9 for a blended one (`G/tools/qa/samplers.py:13`); light and flashlight take 7.
- Copy the `.import` sidecars: volume `3d_texture`, slices 8×10, uncompressed; sheets BC7; GLB without LODs, shadow meshes, compression.
- Numbers kept twice: wear sheet (`S/wing_finishes.py:436`, `S/wing_light.py:108`), dado (`S/wing_light.gd:49`), lamp levels read by regex (`S/wing_light.py:588`). A finish missing from `PAINT` counts as dark grey.
- Whatever hangs within 11.5 cm of a wall reads that wall's light and turns black when moved (`G/NEXT_SESSION.md:49`). Keep moving parts out of the trace.
- An open outline shows its back as a hole (`S/README.md:136`).
- `G/game/tests/rehearsal_test.gd:78,90-92` fails from 160 steps on and for any spatial shader in `res://` not drawn before the title: add the folder to `W/rehearsal.gd:37`.
- `G/game/dispatcher.gd:331`: below y = −1 the player is put back at the chair. No cellar or river bank there.
- "Light nothing by hand" (`G/ART_DIRECTION.md:30`). 40 % of the battery-side picture lies below 8/255 (`G/KNOWN_ISSUES.md:25`): plan a lamp where the task is.
- No real card was measured (`performance.md:3`). On software one start takes 1–4 min and 4–7 GB (`G/tools/look/README.md:31`).
- Tests holding the line room: `S/geometry.gd:116`, `S/test_patch.gd`, `S/test_carrier.gd:93`, `G/tools/qa/player/campaign.gd:224`, `G/tools/qa/verify.sh:196`.
- 37 MB per place on a .git of 2.1 GB: commit final bakes only.