# Station rebuild and inspection

Read [Art direction](../../ART_DIRECTION.md) for story and movement constraints. Run commands from the repository root. Runtime builds use the committed assets. Rebuilding requires Python with NumPy, Pillow, SciPy and DejaVu, plus Blender 4.3 for the meshes and Godot 4.7.2 for import. The [Caveat licence](../map/fonts/OFL.txt) covers the handwritten type.

## Source assets

Use `python tools/station/north.py` for a Python generator and `blender -b --factory-startup -t 1 --python tools/station/brewer.py` for a Blender script. Substitute the file from the table. Run the Python generators before the corresponding mesh exports. `visitor_plate.py`, `task_chair.py`, `visitor.py` and `brewer.py` are plain Python and need the `bpy` and `mitsuba` modules. `relief.py` and `lap.py` are plain Python too and need `embreex` and g++.

| Area | Python | Blender |
|---|---|---|
| Carpet, paint, metal and station prints | `make_finishes.py` | |
| North fir, plaster, sash, dial, pinned forms | `north.py`, `watch_papers.py` | |
| Forms, dossier, boxes, drawer plates | `paperwork.py`, `case_cards.py` | |
| Coffee counter and visitor chair | `breakroom.py` | `brewer.py`, `visitor.py` |
| Uniform, relief dispatcher, the slicker over her chair | `relief.py`, `lap.py` | |
| Operator chair | `seat_hide.py` | `task_chair.py` |
| Radio, gauges, fluorescents, battery and patch panel | `equipment.py`, `service_art.py` | |
| Tile, enamel, brass, road files and wet prints | `vestibule.py`, `threshold.py`, `boot.py` | |
| South door glass, its water and the storm | `pane_plate.py` | |
| Figure and hand behind that glass | | `visitor_plate.py` |
| Hanging slickers and their hooks | `coats.py` | |
| Time recorder and test contact | `timepiece.py`, `entry_contact.py` | |
| South hall: furniture, joinery and hardware | `hall_papers.py`, `hall_set.py` | |
| South hall: paint, boards, tile, steel, brass and door | `hall_finishes.py` | |
| South hall: water, drops, ripples and prints | `hall_water.py` | |
| Dispatch room: joinery, windows, blind and ceiling | `room_shell.py` | |
| Dispatch room: walls, enamel, ceiling boards and carpet | `room_finishes.py` | |
| Beam of the flashlight | `torch_beam.py` | |
| Dispatch room: furniture and equipment along the walls | `room_papers.py`, `room_set.py` | |

Reimport after changing textures or meshes. Preserve roughness in the alpha channel of the plaster, boards, metal and door. Keep mipmaps on printed matter. The relief dispatcher packs finishes into vertex colours and UVs. Her cardigan and trousers and the operator's lap share `figure_wool.png`, the slicker has `figure_slicker.png`.

### Water on the hall floor

A tile is dry, soaked or under water, and `hall_floor.gdshader` keeps the three apart with a ragged edge. `hall_water.png` says how far the water must come before it covers a place, so rain, flood and whoever walked in move that edge without another sheet. `hall_ripple.png` holds the waves, the frayed edge and the grime, `hall_prints.png` the soles. Run `python tools/station/hall_water.py prints floor` in one go, because the floor map takes the outline of the soles from the sheet of prints. The steps stand in `steps()` there and in `_trail()` of `station.gd`, and `game/epilogue/record.gdshader` repeats the first of them on paper. Change all three together. `hall_mirror.gd` draws the hall again from below the floor, between the lowest and the highest angle at which the visible part of the floor can see it. `hall_runs.gdshaderinc` says where rain runs down the kick plate, for the strip under the door and for the tiles that mirror it. A film as thin as this is clear for anybody who stands over it: `above` in `hall_floor.gdshader` takes the short waves out as the view gets steeper, and the pane comes from the picture below the floor, with whoever stands behind it. After a change look at the water from the chair, from the opening, and straight down at the door.

### Dispatch room furniture

`python tools/station/room_papers.py` prints the sheet of labels, notices and board and the lens of the ceiling lights (`CLEAN` there says how much light a clean sheet gives back, so raise it for a card that cannot be read from the desk), `python tools/station/room_set.py` builds every fixture along the walls in about a minute. Each fixture becomes two nodes in `room_set.glb`, `name__works` for hard stock and `name__prints` for paper, and all of them share the finishes in `room_set.gd`. The vertex carries shelter, exposure of the arrises, stock, and grease or, below zero, how far rust has got; which places of which front rusted stands in `BITTEN`. Shelter counts what stands within a hand's breadth in the way of the lamps in `SOURCES`, so a pull throws its short shadow, and nothing else on a front is dark: large soft tones on flat paint look like an airbrush. `thin.py` takes out vertices that nobody would miss, `settle.py` does the same for the chairs and the brewer and leaves their shelter in vertex alpha. Faces that cannot be seen from anywhere in the room are left out as well. Name a part that moves in `MOVING`, so that what it uncovers stays. A new stock needs its place in `STOCK`, a colour in `room_set.gdshader` and one in `office_light.py` for the light it throws back. Import after the generators have finished, never while they write.

### Slickers

`python tools/station/coats.py` builds the models and the sheet of the three coats on the vestibule rail in three to four minutes. It needs Mitsuba and g++. The coats are cut, sewn and dropped onto their hooks by a cloth solver in `coat/`, and the three falls that hang in the game are stored in `coat/falls`, because cloth never falls the same way twice when anything about it changes. `coats.py drape` computes new falls into `build/coats`, which then come first and take about half an hour. `look` shows them in clay and `keep` stores them. Run `models` alone when a coat, the desk lamp, the glass or the lantern moves. When the amber coat falls anew, the print on its sleeve (`lettering` in `station.gd`) and the receipt pinned to its pocket (`PIN_AT` in `timeclock.gd`) have to follow.

All panels share one sheet: `coat_cloth.png` holds colour and roughness, `coat_relief.png` slope, cavity and standing water, `coat_rain.png` a tile of beads. `coat_stencil.png` holds both prints for the upper arm. Vertex colour is how much a point sees of the room, the desk lamp, the glass and the lantern. UV2 holds the light on the lining, and values above 1.5 mark a hanging drop. `STEEP` in `coat/paint.py` and in `hall_coat.gdshader` must agree. Import the data sheets without `fix_alpha_border`, or Godot paints over whatever lies under alpha 0.

### Clothes on people

`tools/storm/figure` cuts coats, a cardigan and trousers as flat panels, sews them round a body and lets them hang. Everybody wears clothes from there: `python tools/storm/figures.py watcher mari waiting` builds the people in the lot, `relief.py`, `lap.py` and `tools/look/raincape.py` those in the room. A drape takes one to three minutes and is kept in `build/figures`. Later runs only model and paint, and `--again` hangs the cloth anew. The same poses always give the same folds.

### Dispatch room shell

`python tools/station/room_finishes.py` draws the sheets, seeded, in about two minutes, and `python tools/station/room_shell.py` builds `world/room_shell.glb`, one mesh for each stock. Name sheets to make only those: `frame tiles leaks carpet wear paint marks blind`. The walls and the boards take the hall's sheets, and `room_paint.png` says what happened to each wall in here. The spring blinds over the north window are cloth: `world/roller.gd` hangs them, and their sheet is laid from the hem up, so a blind that is let down further shows more of the same cloth. `world/room_shell.gd` lays the finishes and keeps next to each the mean colour that the light is traced with, so change both together. `world/room_tide.gdshaderinc` is the mark that the river of 1967 left at `TIDE` on everything that stood here then. A finish of a wall-hung or standing piece includes it, and a stock that came later has 0 in `STOOD` in `room_set.gdshader`.

### CAM 03

The monitor uses `python tools/look/watch.py` for its body and lettering. Rebuild the service markings with `python tools/look/service.py`. The rear connector legends register to the existing sockets at two pixels per millimetre. Preserve mipmaps and alpha on `service.png`. The rail holes are 45 mm apart. Each edge of the cart and chair catches the two windows without another reflection pass.

Rebuild the ceiling assembly with `python tools/look/overhead.py` after adjusting `MOUNT` or `AIM` in `game/watch/monitor.gd`. The local origin is the entrance pupil. The coax and ceiling clamp follow the room grid. The assembly uses the cart material and layer with shadow casting off. Rebuild the listener with `python tools/look/raincape.py`. The slicker over the chair and the relief use `tools/station/relief.py`.

```sh
godot --headless --path game --fixed-fps 60 -s ../tools/station/cam03.gd
godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --path game --resolution 1280x720 -s ../tools/station/cam03.gd -- watch large quiet line ceiling bracket emergency outage restored
python tools/station/check_cam03.py
godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --path game --resolution 1280x720 -s ../tools/station/signal.gd
```

The first command samples five gestures at both glance limits, checks the safe image area, tests settings changes during pause and returns to a saved pose. The second checks the tube, its enlarged return, both work lamps off, loss at the breaker and recovery. Keep `watch`, `emergency` and `outage` at 16:9 for the pixel check. Use `idle ports ports_out vents` to see the powered and unpowered cabinet from the room. For the bare 4:3 return use `--resolution 640x480` and `-- empty ivory left right listen write turn reach lean after`. Both display scripts accept `--dir=/absolute/folder` after `--`. The signal test compares static fields on both displays. In reduced mode the phosphor stays still while the rain, tower signals and train remain live.

`game/ui/feed.gdshader` draws every enlarged return from a chip of 1988 with 236 lines. `desk` is set for CAM 03 alone, whose lens is stopped down by the lamp on the desk (`room_power`). While a return is open the world behind it is drawn with no more than 480 lines (`LINES` in `game/ui/surveillance.gd`, `limit` in `game/world/resolution.gd`): that pays for the five reads of the shader, and nobody can see the difference through such a camera.

Use `godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --path game --resolution 640x360 -s ../tools/station/sliver.gd` to crop one side of the tube with a narrow test lens. The source should advance once when the wet sleeve withdraws and once more when an empty room returns after an outage. The partial view must never count as a deliberate look or keep the camera drawing.

### Traced light

The hall and the dispatch room take their light from a path tracer. Each source has its own layer, so the game can fade, cut or flash any of them. Both bakes need Mitsuba 3. Trace again after moving, adding or repainting anything large.

```sh
godot --headless --path game -s ../tools/station/radiance.gd
python tools/station/radiance.py --draft
godot --headless --path game -s ../tools/station/office_light.gd
python tools/station/office_light.py --draft
godot --headless --path game --import
```

The first script of each pair writes the furnished room to `build/station`. The second traces it and packs the result into `game/world/finishes`. Leave out `--draft` for the final bake, which takes hours rather than minutes. `--source lantern` or `--layers lamp` repeats one source and keeps the others. What the hall gets from the dispatch room is a mixture of soft lights, listed with their shares under `SIDES` in `radiance.py`; after a change of shares alone, `--pack` writes the maps again without a trace. Run one bake at a time. `quiet.py` takes the grain out of the light of the dispatch room and keeps its sum. The mean colours of the finishes stand in `BOUNCE` in `radiance.py` and have to follow a repaint.

Shaders of the hall light a surface with `hall_lit` and end in `hall_encode`. Shaders of the room end in `ROOM_SURFACE`. Engine lights are switched off for both, except those in the group `live`: the flashlight, the desk lamp's shadow, a ringing phone and the light that the water throws back through the window.

`torch_check.gd` checks that the flashlight tells these shaders where its beam goes, follows the eyes a moment late, works without shadows and leaves nothing lit when it is switched off.

### Line room

The room of the extended shift has its own traced light and its own shell. Nothing of it is loaded in the demo edition.

| Source | What it makes |
|---|---|
| `wing_plan.py` | Where the planes, the lamps, the ladder and the mats are. The scripts below read their places from it |
| `wing_set.py`, `wing_prints.py` | `world/wing_set.glb`, the modelled shell, and the sheet with its plates, tags, pencil marks, screw holes, tape and cobwebs. About 80 seconds with Mitsuba on two shared cores, most of it for the faces that nobody sees. Run both after a change of the sheet's layout |
| `wing_gear.py` | What stands and hangs in the room, called by `wing_set.py`: racks, battery, meter cabinet, terminal frame, stool, spare cords and the tie-line board |
| `wing_board.py`, `wing_letters.py` | The sheet that lies flat over the whole tie-line board, and the letters of an engraving machine |
| `wing_console.py` | The spillway console, both its sheet and `desk/spillway.glb`. Add `sheet` or `model` to make only that |
| `wing_finishes.py` | Paint, tiles, slab, veneer and the wear that belongs to one place. Name sheets to make only those: `blocks tiles slab leaf wear` |
| `wing_light.gd`, `wing_light.py` | The light |

```sh
godot --headless --path game --import
godot --headless --path game -s ../tools/station/wing_light.gd
python tools/station/wing_light.py --draft
godot --headless --path game --import
```

The first script writes the furnished room to `build/station/wing.bin`, one group per finish. A finish that `PAINT` in `wing_light.py` does not know is reported and counts as dark grey, so name it there with its mean linear colour. The second traces the layers `tubes`, `strip`, `lens` and `hall`. The final bake, with the charts of the board, the console and the terminal frame, took 33 minutes on four cores shared with other work: 13 for the tubes, 10 for the strip, 6 for the lens and 3 for the hall. A draft took seven minutes before those charts were added. Neither has been timed on a quiet machine. Bake again after anything as large as a hand has moved. `--layers strip` traces only those layers and keeps the others from `build/station/wing_cache.npz`, `--only faces` or `--only cells` only that part of them, `--only faces --charts board,console` only the faces that are named, and `--pack` only packs the cache again, which is enough after a level in `world/wing.gd` has changed.

The light that goes out through the doorway stands in `wing_lamps.json`: for each source its colour, and for mains and battery the radiance of an even screen in the doorway that would send as much into the hall, and how that is spread between the sill and the lintel. `world/wing_leaves.gd` holds the short form for the game.

Walls, floor and ceiling have charts of their own in the face sheets, and so have the board, the face of the console and the terminal frame, which are looked at from close by. Everything else reads the volume of 5 cm cells. The places of the charts stand in `wing_plan.py`.

On the board and on the console a point takes its picture from the place where it lies on the face, so a key, a frame or a plate can be moved in the sheet and in the model by the same number. In `wing_board.py` and `wing_console.py` the names at the top hold those numbers, and `world/patch_board.gd` and `desk/telemetry.gd` hold the ones that the game needs: change both.

`COLOR_0` of the models holds how much of its surroundings each corner of a mesh sees. Use `sheltered()` in `wing_set.py` for it and not the one of the hall: it gives a corner that lies behind a handle or a hood the tone of its neighbours, so that the dark of a small part does not run over a whole panel.

The last step of `wing_set.py` is `in_sight()`. It leaves out the faces that no eye in the room or in the hall ever sees and no lamp falls on, about 17,500 of 152,000 triangles, and names every part that shows its back: such a part is not drawn and leaves a hole. A hollow outline does this, because `section()` in `hall_shapes.py` takes the outer side from the outline. Close it behind, or turn the piece with `outwards()`. `python tools/station/wing_set.py whole` keeps every face.

Shaders of this room include `wing_light.gdshaderinc` and end in `ROOM_SURFACE` like those of the dispatch room. A finish of the dispatch room can be used as it is: `Wing.shader(path)` in `world/wing.gd` compiles it with the light of this room. `line_views.gd` takes stills with the light and the grading of the game.

## Regression checks

Run `godot --headless --fixed-fps 60 --path game -s ../tools/station/validate.gd` and substitute the following scripts. These are automated checks. Use human playtests to assess whether people notice the clue or find it frightening.

| Script | What to check |
|---|---|
| `validate.gd`, `geometry.gd`, `reach.gd` | Sightlines, interaction rays, 240 poses, chamfers, arm reach, chart and cable clearance |
| `watch.gd`, `breakroom.gd`, `equipment_check.gd` | Clock and lamp circuits, carafe, receiver, needles and power states |
| `chair.gd`, `seat_camera.gd` | 48 approaches, swivel, lift and restore, lap visibility, steep turns, 15–144 Hz west approach |
| `archive_access.gd`, `stencil_save.gd`, `tracks.gd` | Paper and handle access, both sides of saved changes, protected calls and edge-of-view suppression |
| `payroll.gd`, `strike.gd` | Impressions, claim stages, rapid taps, lens and travel timing |
| `test_patch.gd`, `test_carrier.gd` | All 36 combinations against an echo, then both live campaign carrier routes with projected mouse input |
| `threshold_check.gd`, `threshold_host.gd` | Approach collisions in both modes, pressure and lighting, timing, skipped cue, both choices and typed restores |
| `approach.gd` | Capsule sweeps and framing from 12 console and aisle positions |

`walk.gd` tours the station by production input. `threshold_play.gd` advances the shift to stage the warning, then uses the same controls to answer, approach, look away, return and restore a held pressure mark. Append `-- --pad --size=1280x800` for the controller route. For pictures replace `--headless` with `--disable-render-loop --audio-driver Dummy` and include `--capture=/absolute/output` after `--`. Filter the walking tour with `--views=rack,meter,convector` and use `--flash` for a flashlight pass.

## Matched lenses

Use a graphical display. The hall fixture shots isolate the room with fixed weather and an indoor sky. Keep incident age, resolution, aperture and circuit state identical for comparisons. Save the images outside the game tree.

```sh
godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --path game --resolution 1672x941 -s ../tools/qa/duty.gd -- seat standing wide reverse
godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --path game --resolution 1920x1080 -s ../tools/station/hall.gd -- before knock dark trace bore withdrawn sill sill_dry landing landing_clean landing_dry stamp returned payroll outage
python tools/station/check_threshold.py
```

Repeat the second and third commands at 1280×720, with distinct output folders when retaining both resolutions. Use `--dir=/absolute/path` after `--` and pass that folder to `check_threshold.py`. The first four views test the sweep, reflection, wire cage, four fingers and withdrawal. The additional views test the keeper, wet zinc below the enamel, nine prints, the water boundary, the stencil and the time dial. The kick plate shares one clockwise mesh with the inner paint. Keep it 14 mm proud of the leaf and let the same flood value drive its damp sheen and the floor beneath it.

| Script | Arguments following `--` |
|---|---|
| `hall.gd` | `fingers lift entry wire full trail bright extended service regular morning` for movement, `shell shroud claim clasp reverse slot` for the rack, `cases pull plinth bolt unbolt strike cylinder papers forms sill ceiling` for hardware |
| `approach.gd` | `seat seat_zoom window_zoom gap` for a seated turn and a crouched sightline between equipment |
| `inspect.gd` | `--force --bare --only north rear files entry face roll watch trail mat trail_dark` to isolate fixtures. Replace view names with `pot blackout perch turn chair reverse_chair counter`, `register labels bench worker`, `shell exchange` or `door strike impact no_mains` |
| `inspect.gd` | `--force --bare --only payroll transfer second pay_outage coatcheck claim notched stub pocket pinned soaked threshold` for the two card stories |
| `inspect.gd` | `--force --bare --only meter meter_rx meter_tel meter_red meter_outage fluorescent fluorescent_outage heater heater_outage` then run `python tools/station/check_equipment.py` on the default 16:9 output at 720p or above |
| `cue.gd` | `--force wrists 0 1.49 2.05 4.18` for hand clearance. With the normal render loop use `suite` for the viewer, ending and security image, or `near` and `profile` to isolate the rig |

On a display with the normal render loop, run `godot --path game -s ../tools/station/lead_views.gd` to inspect plug travel and settling, and `godot --path game --disable-render-loop -s ../tools/station/line_views.gd` for the line room in both power states. Name views to take only those and add `+dark`, `+nolights` or `+torch` to any of them.

## Exterior and remote views

The original lot, mountain relief and orchard use `tools/storm/weather_maps.py`, `ridgeline.py`, `sheet.py`, `orchard.py` and `lot.py`. The reserve car, the radio truck, the patrol car on the road, the call box and the yard behind the south door use `car_sedan.py`, `car_truck.py`, `car_patrol.py`, `box_0188.py` and `box_south.py`, all with the shop in `car_shop.py`, and `car_rain.py` makes the drops on them. They need embreex and bpy as well, and bake the lamps of the lot for the place where each thing stands. Run these separately with Python. Check that hiding the fog leaves the three indoor halos stable on the compatibility renderer. Compare lightning and intervening darkness.

The valley beyond the lot is grown in `tools/storm/land`. `conifers.py` and `brush.py` grow single trees, `stand.py` keeps plates of them for the near bank, and `valley.py` stands some 27,000 on the hills and bakes what the station sees. `stratus.py` marches the cloud deck, `fork.py` draws the strokes and `mast.py` the relay. `window_water.py` and `window_grime.py` make the drops and the dirt on the office panes. Everything is seeded. They need NumPy, SciPy and Pillow, the plates and the valley also Mitsuba, the clouds a C compiler.

The flood and the rain use `tools/storm/flood.py` for the waves and what drifts on them, and `splash.py` for what a shutter sees of a drop. After anything that stands in the water has moved, survey the lot again and import:

```sh
godot --headless --path game -s ../tools/storm/survey.gd
godot --headless --path game --import
```

```sh
godot --headless --path game -s ../tools/storm/test_storm.gd
godot --headless --path game -s ../tools/storm/test_relay.gd
godot --audio-driver Dummy --path game -s ../tools/storm/capture.gd -- /tmp/lot
godot --audio-driver Dummy --disable-render-loop --fixed-fps 24 --path game --resolution 1152x648 -s ../tools/storm/glass.gd -- /tmp/lot force sighting
godot --audio-driver Dummy --fixed-fps 24 --path game -s ../tools/storm/capture_relay.gd -- /tmp/relay
```

For `glass.gd`, substitute `window`, `return`, `reply`, `booth`, `staff`, `patrol` or `hold` for `sighting`. With the render loop enabled, use `off`, `bench` or `frustum` without `force`. Use `force profile` with optional `deep` for synchronized measurements across reflection settings. For `capture_relay.gd`, append `raw` to bypass CRT processing or `ditch` for the Grange crest and recession.
