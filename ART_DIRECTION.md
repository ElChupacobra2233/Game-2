# Art direction

The windows frame the flooded valley. Cold blue rain sits beyond a strip of dark fir, olive plaster, yellowed paper, green enamel and ageing office fluorescents. Selective red belongs to the rescue line, controls and escape signage. Keep the telephone silhouette and the wall clock legible without a flashlight. In the corridor the peephole is the visual destination.

## Physical station

The room is 7.4 × 5.7 m with a 2.85 m suspended ceiling. A four-metre corridor leads to a locked exit. Godot uses metres, +Y up. Dispatch faces −Z. The map is 2.37 × 1.58 m on the east wall. Its pushpins read normalized coordinates from the same image the player examines. The clock takes elapsed shift seconds. The boot trail follows the storm director. Once the visitor chair turns it holds that direction for the rest of the shift. Twelve boot prints lead inward from the threshold drain. The damaged outer tread stays on the right boot, and the water only catches the wall sconce while it has power. Run `python tools/station/boot.py` to rebuild both pairs of impressions and their wet edges.

## Authoring

- Keep original geometry and finishes reproducible. Run `python tools/station/make_finishes.py` with NumPy, SciPy, Pillow and DejaVu installed to rebuild station prints, carpet, paint and metal finishes. Run `python tools/station/north.py` for the fir boards, olive plaster, steel sash and cream dial. The first three textures carry roughness in their alpha channels.
- Run `godot --headless --path game --script ../tools/station/validate.gd` after changing interactions or sight lines. For render inspection, run `godot --path game --script ../tools/station/inspect.gd` on a graphical display. It writes room and detail views into `build/station/`. Add `-- --bare --only north rear files entry` to isolate the room and compare the same camera positions without weather or desk equipment. Run `godot --headless --path game --script ../tools/station/geometry.gd` for mesh counts, chamfer topology and paint coverage.
- Avoid baking time, subtitles, chapter-specific directions or route choices into decorative geometry. Keep clues legible on low-end graphics settings and preserve overhead emergency illumination on a mains failure.

## Watch wall

The three north lights extend from −2.105 to 1.185 m along the wall at −1.70 m. Use `station.pane_at_x(x)` to snap to a clear bay. Keep the short shade on the left clear of the ridge signal. The clock centre is `station.CLOCK_CENTER`. The day watch pinned a signal check, gauge sheet, call index and local directory to the return by the clock. Run `python tools/station/watch_papers.py` to rebuild those forms and Kit’s note about room six. Its glass and hands are separate from the printed face. Switching off the task lamp removes the warm reflection below the clock.

Run `godot --headless --path game --script ../tools/station/watch.gd` to check the clock, access paths and lamp circuits with the actual desk. Use `godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --path game --resolution 1672x941 -s ../tools/qa/duty.gd -- seat standing wide reverse` for a matched capture. For details use `godot --disable-render-loop --path game -s ../tools/station/inspect.gd -- --force --bare --only face roll watch trail mat trail_dark`.

## Lighting and contact shading

One shadow-casting overhead spotlight and localized fluorescent, emergency and archive work lights illuminate the room. The opaque materials sample a shared 96-layer volume. Its channels hold contact shading and two directional fields for a staffed room and battery operation. The field includes the vestibule, line room, desktop supports and surveillance trolley. The operator chair and its caster shadows travel together outside this bake. The dynamic key light remains independent of the baked visibility. After moving permanent fixtures, run `godot --headless --path game --script ../tools/station/trace.gd`, then `python tools/station/bake.py` and reimport the project. Run `python tools/station/check_lighting.py` for six-axis occlusion and atlas checks. Keep the volume texture linear without mipmaps. Mipmaps remain enabled for printed matter and tiled materials.

## Restricted sightlines

The relief dispatcher belongs only to an impossible camera view. The 1990s headset, raincoat, collar and hands on the chart and log identify her before she turns. The shape of the chair stays fixed. She touches the earpiece at 2.05 seconds, turns between 2.15 and 3.38, then leans from 4.10 to 4.52. Save the elapsed viewing time if a feed can be restored. Closing the feed must hide the actor.

Regenerate the original rig in Blender 4.3 with `blender -b --factory-startup -t 1 --python tools/station/relief.py`, then reimport. The hands use a voxel remesh, the collar follows the knit garment and the slicker folds over the chair. Each moving part packs its finishes into vertex colours and UVs. The eyes retain dark irises and two points of light above the tired lower lids. A shader flexes the throat above the collar. The fingers settle on the earpiece, freeze during the turn and trace two more quiet taps on the field copy during the tilt. The headset cord follows its jack to the console. Check the carbon pad and folded paper clearance with `godot --headless --path game -s ../tools/station/reach.gd`. Inspect with `cue.gd -- --force wrists 0 1.49 2.05 4.18` under `--disable-render-loop`.

Run `godot --path game --script ../tools/station/cue.gd -- suite` to inspect the turn, peephole zoom, seated ending and security view. The `near` and `profile` cameras isolate the rig without exterior scenery. These captures are visual checks, separate from playtesting. The geometry check covers finish boundaries. The station validation checks the earpiece reach, 240 sampled poses, reflected layers and a sequence of out-of-order restores.

## Beyond the glass

The flooded parking lot, conifers, generator yard, light shafts, rain and road markings use original procedural textures and Godot geometry. The county wagon is an original glTF model. Regenerate from the repository root using `tools/storm/weather_maps.py`, `tools/storm/rescue.py`, `tools/storm/lettering.py`, `tools/storm/rivulets.py`, `tools/storm/ridgeline.py`, `tools/storm/sheet.py` and `tools/storm/orchard.py`. From `game/`, run `godot --headless --script ../tools/storm/test_storm.gd` and `godot --audio-driver Dummy --script ../tools/storm/capture.gd -- ../build/storm` on a display for the pictures. Check both the storm and the dark intervals between lightning strikes. The three indoor additive halos render after the paper and contact decals so hiding the outdoor fog does not change their brightness on the compatibility renderer. Compare the moving rivulets and reflected office with `godot --audio-driver Dummy --fixed-fps 24 --script ../tools/storm/glass.gd -- /absolute/path` from `game/`. Append `off`, `bench` or `frustum` for a comparison. The red aircraft pair sits above the two white manual test lamps. For the north view at seated and standing heights, walk-up glass and reduced lighting, run `godot --audio-driver Dummy --disable-render-loop --fixed-fps 24 --path game --resolution 1152x648 -s ../tools/storm/glass.gd -- /tmp/lot force sighting` from the repository root. Other glass views include `reply` for the ridge and booth, `booth` for Mari’s rescue, `staff` for local road depth, `patrol` for Vega and `hold` for the Operator.

Check the four county cameras with `godot --headless --script ../tools/storm/test_relay.gd` from `game/`. Capture the feeds using `godot --audio-driver Dummy --fixed-fps 24 --script ../tools/storm/capture_relay.gd -- /absolute/path`. Append `raw` to bypass the CRT pass.

## Campaign line room

The door on the east side of the exit corridor is propped open for the campaign. Its backup battery rack, cable ladder and signal room use concrete block, green enamel and a wooden instrument surround. The dispatch map and breaker flank the six-tab field manual. At the switchboard, labels and source numbers duplicate cable colours. A raised lead previews the replacement. Only the simulation can commit a connection, and the board remains lit on battery power. During the optional carrier test an amber readout identifies the line, the window or the instruction to drop the carrier. Reduced flashes keeps the TEST indicator steady.

Regenerate these prints with `python tools/station/service_art.py`. Run `godot --headless --path game --script ../tools/station/test_patch.gd` for the passage, interaction rays, controls and all 36 connections against a local echo of the simulator. Run `godot --headless --path game --script ../tools/station/test_carrier.gd` for projected mouse input against the real campaign, both carrier routes and the overlapping window sight lines. Run `godot --path game --script ../tools/station/lead_views.gd` to check the test lamp, plug travel and settling lead at fixed times. Capture images on a display with `godot --path game --script ../tools/station/line_views.gd -- --desk` to check both power states.

## Service wear and sightlines

The coat on the west hall wall should resemble a person at a glance. It is a road crew slicker with an empty hood and rain on its surface. Generate its single draped mesh and packed fabric with `python tools/station/slicker.py` using Blender. Check `inspect.gd -- --only shell entry door latch rear dark` while editing. The receiver sightline, door and bolt must remain clear. The door sweep leaks a small amount of cool canopy light against the amber wall fixture. Use `python tools/station/vestibule.py` for the tile and old metalwork and `python tools/station/threshold.py` for the scratched green enamel, seepage and hand pressure maps.

Cinematic playback can set `chair_yaw` and `bolt_turn` in radians. Omit both fields when returning to the room so the ordinary props resume their simulation states.

After reading the register, the exit-hall stencil can change from Road Crew to Exchange 02 when the third incident has begun and the entire garment is off camera. The director stores the change under `stencil`. Run `godot --headless --path game --script ../tools/station/stencil_save.gd` to alternate real saves from either side of that change while facing the coat. For a paired visual, request `--only shell exchange` in `inspect.gd`.

## Records and paper

The centre tray carries routine incidents. The brown cabinet carries the dead files. Campaign headers for Personal Effects and Supplemental Records use `python tools/station/case_cards.py`. Reading the register moves the dossier into view. The selected tray is carried in `tray` and older saves infer it from the register entry. Aim at the paper to reread it and at the handle to close the drawer. The extension is limited by the dispatcher's distance. Rebuild the carton panels, carbon copies, pie sale flyer and handwriting with `python tools/station/paperwork.py`. The bundled Caveat licence is in `tools/map/fonts/OFL.txt`. Run `godot --headless --path game --script ../tools/station/archive_access.gd` for the complete E-key and restore sequence. For images, use `inspect.gd -- --only files register labels bench worker`.

## Payroll recorder and coat claim

The green time clock hangs below the caged light, past the line room. Its hands follow the main office clock. The side rack holds the dispatcher's card. Only `director_memory.punched` supplies the second impression. A stroke sends one `punch_impact` at 190 ms and releases at 520 ms. A restored card appears silently. The campaign claim hangs beside the slicker, leaving a small stub when torn. The loose receipt lies on the wet tile beside the threshold drain, clear of the door. The cuts follow the desk copy onto the wet sheet and back to the coat pocket if the dispatcher returns it. The tied stub keeps four square corners. The second stamp stays hidden until the two copies are compared.

Use `python tools/station/timepiece.py` for the dial and plates. Run `godot --headless --path game --script ../tools/station/payroll.gd` to check timing, both impressions and claim stages. Inspect the corridor with `inspect.gd -- --only payroll transfer second pay_outage coatcheck claim notched stub pocket pinned soaked threshold`.

## Wired glass

The south door retains its viewer, bolt and electrical contact. After the knock, a hand displaces the water film. The body remains indistinct. The hand holds until 10.4 seconds and withdraws. Only the wet mark remains by 17 seconds, and by 31 seconds it has faded. The host supplies elapsed time through `threshold_age`. Restores sample the original motion without a new cue or a camera turn. The same gusts cross the north glass and the entry. The floor responds to the live water level in both directions.

Run `godot --headless --path game -s ../tools/station/threshold_check.gd` for the two routes, pressure, outages and approach rays. Run `threshold_host.gd` the same way for the shift clocks, live choices, skipped warning and typed saves in both modes. On a display use `godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --path game --resolution 1920x1080 -s ../tools/station/hall.gd -- before knock entry wire full trail` for matched station views. Repeat at `1280x720` and add `fingers lift trace dark bright extended` for the transitions. The fixture captures use an isolated station with a fixed weather sample and indoor sky.

Use `godot --headless --path game --fixed-fps 60 -s ../tools/station/threshold_play.gd` for a full warning and voluntary approach. Append `-- --pad --size=1280x800` to put the handset down early. The test advances the incident clock to stage the incoming call. It uses production controls for the rest of the route, including saving a held impression, looking away, returning and lowering the eye to frame the wet trail. On a display, replace `--headless` with `--audio-driver Dummy --disable-render-loop` and add `-- --capture=/absolute/output`.

## Entry contact

West Bench 14 sits on the hinge side of the exterior door. Its brass plate, grille, amber pilot and protected flex should look like working county equipment. The dark glass beside it catches the corridor sconce and a small reflection of the pilot. The contact and the striking hand use the same six-millimetre travel curve. The pilot works on backup power. Reduced flashes limits its response.

Regenerate the worn plates with `python tools/station/entry_contact.py`. Run `godot --headless --path game --script ../tools/station/strike.gd` for the approach on both shifts, interaction rays, lens framing, rapid taps and restore. Use `inspect.gd -- --bare --only door strike impact no_mains` for the fixture without the overlay or player's hand.

## Operator and visitor

The green vinyl operator chair has five trailing casters, a worn seat and a repaired back. The column drops 25 mm under load. Rising rolls it out of the path. A brush from the dispatcher sends it coasting and swiveling across the carpet. Its motion is visual so the player can always walk and reach equipment. Keep the visitor chair near the coffee counter separate. Only its first unseen turn emits `visitor_turned`.

Rebuild with `python tools/station/seat_hide.py` and `blender -b --factory-startup -t 1 --python tools/station/task_chair.py`. Check the swivel and restore via `godot --headless --path game -s ../tools/station/chair.gd`. Run `seat_camera.gd` the same way for standing, restoring and R turns at steep pitch. Replace `--headless` with `--disable-render-loop --audio-driver Dummy --fixed-fps 60` to capture the real camera.

The operator’s uniform is one mesh under the seated camera. Small glances move the head first, and a full turn brings the hips and chair around. The knees, pressed fabric and gathered cardigan use the same wool grain as the receiver sleeves. Hiding hands hides the lap too. Leave it outside the walking view, lifts, remote views and film shots. Rebuild with `blender -b --factory-startup -t 1 --python tools/station/lap.py`. The chair test includes 48 approaches toward the counter, desk and visitor’s chair. The camera test includes the lap, a steep turn, hand visibility, picking up a phone and restoring a seated save.
