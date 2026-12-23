# Dispatch equipment

The imported meshes, textures and shader sources live in `game/desk`. Normal play and Godot export use those files directly. The scripts here rebuild the art offline.

## Rebuild the art

Run these commands from the repository root. The authoring environment used Python 3.12 with NumPy, SciPy and Pillow, Blender 4.3.2 on PATH, and the DejaVu and Liberation fonts under `/usr/share/fonts/truetype`. See `printshop.py` for the individual font paths.

```sh
python tools/desk/printshop.py
python tools/desk/pencil.py
python tools/desk/aging.py
python tools/desk/telephone.py
python tools/desk/stoneware.py
python tools/desk/touch.py
python tools/desk/crumple.py
python tools/desk/props.py
python tools/desk/caps.py
python tools/duty/board.py
python tools/duty/mill.py
python tools/desk/grip.py
python tools/desk/press.py
python tools/desk/tuning.py
python tools/desk/writer.py
python tools/desk/skin_model.py
python tools/desk/skin_build.py
python tools/desk/skin_paint.py
python tools/desk/skin_contact.py
python tools/desk/contact_profile.py
python tools/desk/skin_shade.py
python tools/desk/dub.py
godot --headless --path game --editor --import
```

| Script | Output |
| --- | --- |
| `pencil.py` | Original pencil strokes of the dispatcher's hand, five forms of every letter, for the notes, the log and the personnel file |
| `typeface.py` | Writes them as a TrueType file in which the forms take turns |
| `printshop.py` | Paper, legends, keycaps, terminal glyphs, walnut grain and the card of Kit's tape, written with a ballpoint |
| `aging.py` | Bakelite tint and wear |
| `telephone.py` | Scuffed enamel and the packed centreline and winding direction for both telephone leads |
| `touch.py` | Prints, wiped streaks, dust and hair lines shared by everything on the desk |
| `crumple.py` | Creases that hands leave in paper, for the survey, the log and the forms |
| `tube_view.gd` | What the glass of the terminal mirrors: the desk by lamp light, taken from the tube |
| `corner.py` | The photograph in its frame and the tin of pencils |
| `unseen.py` | Drops the faces that no eye can get to |
| `slim.py` | Collapses the free forms of `props.py` before they are written |
| `finishes.py` | Double-shot keys, button wells, convex wear, stamped vents and the CRT return |
| `stoneware.py` | Slipped rim, pulled handle, thumb wear and original cherry illustration |
| `props.py` | Desk, chrome hook switches, Kit's cassette, VHF plate, controls and hinged guides |
| `caps.py` | Flat light on the ear and mouth pieces in `console.glb`, which face the operator when a receiver is up |
| `grip.py`, `press.py`, `tuning.py` | Sleeves and wool for three of the models, with a stand-in for the hand |
| `tailor.py` | Uniform sleeves, cuff seams and loose stitches shared by both grips |
| `writer.py` | Worn red pencil, its sleeve and the grain of the cloth, with a stand-in for the hand |
| `skin_source.npz`, `skin_source.txt` | The right hand of the MakeHuman base mesh with its joints and weights, and the note on its makers and license (CC0) |
| `skin_model.py` | That hand laid straight, divided more finely and unwrapped: `build/skin/lean.npz` |
| `skin_hand.py`, `skin_lean.py` | The bones of the hand at rest, the lines of its tendons and veins, and the unwrap |
| `skin_poses.py`, `skin_poses.json` | What the hand holds, and the angles of its joints for each hold |
| `skin_build.py` | The six poses, written into `grip.glb`, `press.glb`, `tuning.glb`, `pencil/writing.glb` and `skin_*.glb` |
| `skin_paint.py` | `skin_tone.png` and `skin_relief.png`, shared by every pose |
| `dub.py` | C–2 case, removable two-track review head, mechanical counter and transcript stock |

`props.py`, `grip.py`, `press.py`, `tuning.py`, `writer.py` and `dub.py` use Blender's BVH for a short-range ambient occlusion pass. The baked vertex colors travel with each mesh. Geometry, normals, faces and the baker script identify each cache entry under `build/desk/occlusion`. Removing the cache forces fresh bakes.

Everything here is read from as near as 40 cm. `desk_light.gdshaderinc` adds to the traced room light what shows from there: the globe and the mouth of the shade in a gloss, hair lines round that highlight, prints, and dust under a low lamp. A shader reads the marks with `desk_handled()` and ends with `DESK_SURFACE()`. `lacquer`, `keytops`, `tube`, `fitting` (anything that came in as a plain material), `paper`, and `burnished`, `oak` and `bond` in their own folders all do. Define `DESK_SHEET` for a sheet that lies on the wood: it reads the air above it, not the map of the desk top.

The pool of the lamp ends at the voice logger. `room_pool()` in `game/world/room_light.gdshaderinc` is the one function of the place on the desk that says how much of it is left: x for the light of the bulb, y for what comes back from the walls. The wood, the red telephone, the cords, the papers and the tin all fall off by it, so a new shader for the desk must not weigh the lamp by hand.

What the varnish shows is worked out, not looked up. A shader that defines `DESK_TOP` before it includes `desk_light.gdshaderinc` sees the mug, the red telephone, the logger, the radio, the terminal, the microphone, the lamp and the tin of pencils as dark shapes in its gloss. They are the boxes in `DESK_THINGS`, and the last number of `turn` lets a sloped face fall back on the way up. The mug may move, so `cup.gd` sets `desk_cup`. After moving one of the others, change its box and its footprint in `tools/duty/mill.py`. `DESK_CUP` does the same for the coffee, which sees the far wall of the mug. `DESK_PANES` says how much of the window a gloss gives back, `DESK_VEIL` how much of the light that comes the long way, `DESK_HAZE` how far the varnish has gone dull, and `DESK_SATIN` how soft a moulding draws a lamp across the room. The panes light the room more than they show, so keep `DESK_PANES` low on anything wide, or it comes out brighter than the window that it mirrors. `DESK_WET` lets water lie on a surface: `desk_wet` takes prints and hair lines away from under it.

The prints on the grip of the red receiver are in `lacquer.gdshader`, in metres along the grip and round it. `wet` is 1 while they are fresh and .35 when only one is left. `director.grasp()` decides when.

After moving anything that the tube can see, run `godot --path game --disable-render-loop --resolution 1900x1060 -s ../tools/desk/tube_view.gd` on a graphical display and import the picture again.

Three things keep the triangle count down. None of them may show.

- `model.fine` is the largest error a rounding may have, in metres. `props.make()` sets it to 0.2 mm for the telephones, 0.27 mm for the equipment behind them, 0.5 mm for the desk itself and 1 mm for the fan, `lamp.py` to 0.24 mm, and every cylinder, bevel, cable and turned part then takes no more sides and rings than it needs. It is 0 by default, so other models come out as before.
- `slim.py` does the same for the free forms of `props.py`. It welds each part, collapses it in Blender for as long as its outline stays within 0.8 mm for every metre between the part and the nearest eye and within 6 % of its own width, and takes normals, contact and texture places back from the dense part. A step that turns the gloss or loses contact shade is thrown away. Leave the two coiled leads out of it, because they have to match the lifted leads ring by ring, and the key caps, which would lose their flat tops before anything else. `finishes.cap()` makes the caps at the back of the desk plain from the start.
- `unseen.py` drops the faces that no eye can get to: undersides, buried ends, the inside of housings. The eyes stand all round the desk, bend over it, and look down from the wall camera and in from the windows. The lamp is one of them, so no shadow is lost. Parts that move are only hidden by themselves. A coiled lead at rest loses what faces the wood and hides nothing, because it is gone as soon as its receiver is lifted. It keeps every point of its rings, which `bell_test.gd` counts against the lifted lead. When a new camera can look somewhere else, add its place to `EYES`.

The map is folded at run time by `game/art/desk_map.gd`. It keeps the full grid for picking and for the marks, and draws only the lines between which the sheet bends.

Results are cached under `build/desk`.

The lamp and microphone come from `game/fixtures`. `game/duty` supplies the stained oak veneer and paper log. The survey art and annotations live in `game/art`.

The modelling axes are metres, +Y up and +Z facing the operator. The hand authoring field uses millimetres internally. Both receiver leads use a six-row, lossless path texture for the moving rubber and its soft desk contact. The resting meshes use the original spline directly. Keep the data texture uncompressed and out of sRGB conversion. Preserve node and material names when changing a mesh. The runtime uses names to bind animated components, and the two reflected grips use the same right-hand source. Changing the receiver spine also requires updating `mould()` in `skin_fit.py`, plug offset and wrist pose.

### The operator's hand

One hand serves every pose. An artist modelled it: it is the right hand of the MakeHuman base mesh, which its makers gave to everybody under CC0 1.0. The hands before it were built from formulas, and none of them looked human enough. Do not go back to that. `skin_model.py` lays the hand straight along the bones of `skin_hand.py`, `skin_poses.py` closes it on a handset, on a key of the radio or of the telephone, on the tuning collar and the pencil or into a fist, and `skin_build.py` bends the lean mesh, presses the pads flat where they touch and writes it into the models. The scripts from `grip.py` to `writer.py` still make sleeves, wool and pencil. Run `skin_build.py` after any of them, or their stand-in hands reach the game. Solve a hold again with `python tools/desk/skin_poses.py pencil again`. After a pose has changed, `skin_contact.py` prints `CONTACT` for `knock.gd` and `PADS` for `radio_reach.gd`, `contact_profile.py` writes the outline the survey solver uses, and `skin_shade.py` fits the shade the writing hand lays on the map. The cuff is fastened at `SLEEVE` in `skin_poses.py`. Keep `WRIST` in `hand.gd`, `press.gd` and `pencil/writing.gd` and `LOW_WRIST` and `LOW_ARM` in `radio_reach.gd` at the same place, and `ELBOW` in `skin_poses.py` where `LOW_ELBOW` puts it.

Every hold starts from where the operator sits. The forearm comes from the lower corner on its own side of the picture and runs away from the eye, so that it covers little of what the hand is there for. `ELBOW` in `hand.gd` and `dial.gd` and `LOW_ELBOW` in `radio_reach.gd` say where it bends. A hand that takes a handset off the hook shows its back and thumb and lays its fingers over the far side. At the ear it shows its palm: the operator holds the receiver to himself, so both caps look at him and the fingers come round from behind. Turned about, it is a hand that gives the receiver to somebody else. `HOLD_WAY`, `HOLD_FACE` and `HOLD_AT` in `desk.gd` place the receiver in the picture, `TAKE_ROLL` and `HOLD_ROLL` in `hand.gd` say how far the hand is turned about the handle at either end, and `bring()` leads from one to the other. There the forearm turns the thumb over the top while the elbow hardly moves, and the wrist never bends further than at the ends. Both receivers lie with the ear piece towards the middle of the desk, where the thumb of the hand comes down, so neither hand has to change its grip and the right one does what the left one does in a mirror. `turning.gd` limits how fast that may go, `cuff_test.gd` watches the wrist and `receiver_fit.gd` keeps the lamp and the lines of the terminal in view beside the held receivers, on 16:9 and 16:10 screens. `EYE` in `skin_poses.py` keeps the nails of the far fingers out of sight over the hook. `STRAIN` in `skin_build.py` pulls the cords of the back of the hand tight, for the dialling hand only. `tap_shade.gdshaderinc` still holds the thumb and the folded fingers where the older dialling pose had them. The hand at the tuning wheel lets go in sight, so its model also carries the shade without the wheel, in the alpha of its colour. Look at a new pose through the lens it will be seen with before anything else: a hold that touches everything it should can still be one no arm could reach.

A hand has 56,208 triangles with its nails, a sleeve 27,498. Vertex colour carries how much of the room a point sees, how loose its skin is, how thin the flesh behind it is, and what it sees with the fingers open. The third and fourth coordinates hold the share of the three joints of a digit and its number, so `skin_joints.gdshaderinc` can bend the fingers of `skin_joints.gd` in the vertex shader. Round the handsets the fifth and sixth undo the pressure before the fingers open. Everything finer than the mesh lies in the two sheets: `skin_relief.png` holds the slope of the skin and its roughness, `skin_tone.png` its colour and the depth of folds. Neither contains light. `skin.gdshaderinc` lights them. It takes the soft light with the smooth form and the gloss with the fine one, lets red travel further into the shade than green and blue, and shows a lamp through thin flesh.

`hand_shade.gdshaderinc` holds what the hand keeps from a surface near it. `Flesh.digits()` names the joints and the ends of the fingers in a pose, and the shader takes them for rods. `lacquer.gdshader` darkens the handle and the cast tuning wheel with it while `clasp` is above 0. `hand_shade.gdshader` lays it on the brass disc at the entry and on the dial of the radio. `test_hand_shade.py` holds the shade against counted rays and the rods against the ends of the digits. Whoever hides the hand sets `clasp` back to 0.

`skin_bend.gd` repeats the vertex shader for the checks of contact. Change both together. `skin_capture.gd` photographs any pose in the light of the furnished room in under a minute:

```sh
godot --path game --audio-driver Dummy --resolution 1200x900 --script ../tools/desk/skin_capture.gd -- --dir="$PWD/build/desk/skin" beige key pencil red+nolamp dial+torch
```

The red handset has 188 mm between ear cap centres. The beige handset is a uniformly smaller casting with 147.58 mm between centres. Its cabinet has a different vertical scale, compensated at the socket by `desk.gd`. Keep the same dimensions on the hook, during the lift and at the ear. `grip.gdshader` wraps one hand size around either mould. `receiver_fit.gd` checks the sockets and the pickup click at 24, 40, 60 and 120 Hz. Its sampled sleeve clearance follows the vertex bend in `pencil/writing.gdshader`, including the cuff and the lowest fold.

The red cord has 48 turns and the beige cord has 44. The red cord comes out of the boot on the right side of its set at (.110, .0145, -.008), swings round to the back and climbs to the mouthpiece on that side. `test_telephone.py` keeps all of it in the picture from the chair. Keep the socket aligned with `receiver_lead.gd`, and the loop at least 112 mm to the side of the middle of the set, where the guide below leaves it alone. The first texture coordinate of a resting cord is the way along it. With that `lacquer.gdshader` lifts whole turns when the red receiver rises by itself. Each turn has 16 cross sections. They turn with the winding only between the two marks in `LOOPS` of `receiver_lead.gd`, because an eight-sided cord that spins without a coil has a toothed outline. `SIDES` stands in both `telephone.py` and `receiver_lead.gd`. `WAKE` lets the coil rise out of the straight lead and die away again. `OPEN`, `CROSSED` and `HAIRPIN` in `telephone.py` say where a lead has been pulled open for good and where the rubber has turned over, so that it winds the other way. `wound()` in `lead_curve.gdshaderinc` repeats that law for the lifted lead. A turn may hang open, but none may lie wider than the even spring, or the clearances below no longer hold. The raised cord redistributes these along a 288-segment estimate of the supported path. A monotone cubic inverse with 96 intervals maps turn progress to a point along the guide. The first 11% stays at the jack. Once the flex has cleared the keyplate, the solver can retain more of the stationary turns up to the first movement. A change to the cup, bus or retained span invalidates that measurement. `winding_test.gd` verifies that starting the integration at the jack gives identical turns. The physical cable and soft contact share the exact guide in `lead_curve.gdshaderinc`. Rebuild `lead_paths.png` with `telephone.py` before running `props.py`. If the base dimensions change, update `_phone_hit` and the footprint used by `tools/duty/mill.py` to generate `grain.png`. Keep moving cords out of the baked oak shadows.

Where the way to a lifted red receiver leads through the set, the cord slides round the front right corner. Keep the guide in `receiver_lead.gd`, the shader and `cup_test.gd` together. On a graphical display, `godot --path game --disable-render-loop --script ../tools/desk/lead_render.gd` samples the shader at three heights over the cup and over that corner. Green means all six positions agree to 0.1 mm.

The folded route sheet supports the active cable. After edits to its mesh or placement, run `godot --headless --path game -s ../tools/desk/folds.gd` and import the changed texture. Its red and green channels carry a 16-bit rolling clearance and blue follows the sheet for soft shadows. Leave the data texture lossless. The movable diecast bus uses `desk_bus` in both the room and CAM 03. Check reproducibility with `godot --headless --path game -s ../tools/desk/folds.gd -- --check`.

The VHF guide seats between the VU meter and rear vents. Keep the diagram in `vhf_art.py`, the card in `props.py` and the printed-column targets in `vhf.gd` aligned. At 720p the stowed gooseneck should land between keys 1 and 2. Check mains, battery, keyboard and controller using `vhf_capture.gd`.

The 13-inch CRT swivels 0.59 radians to the operator. `game/ui/console.gd` aligns the native interaction targets with the phosphor perimeter. A change to the mounting angle or glass size needs matching geometry constants there and in the physics colliders. The keyboard and beige set are scaled at runtime. Bake their occlusion at the same proportions, stow the extension card and update the footprints in `tools/duty/mill.py`. The polished resin shader reads exposure from convex edges and the dirt held in recessed seams. Its four texture channels carry coating loss, tint, roughness and relief.

## Verify changes

```sh
python tools/desk/test_bake.py
python tools/desk/test_grip.py
python tools/desk/test_press.py
python tools/desk/test_tuning.py
python tools/desk/test_writer.py
python tools/desk/test_closed_skin.py
python tools/desk/test_hand_shade.py
python tools/desk/test_telephone.py
python tools/desk/test_finishes.py
for script in test bell_test kit_test hand_test cuff_test receiver_fit writing_test knock_test cup_test winding_test fold_test turning pad_test dial_test dial_reach echo_test vhf_test telemetry_test dub_test
do
  godot --headless --path game --script "../tools/desk/$script.gd" || exit 1
done
godot --headless --path game --fixed-fps 60 --script ../tools/qa/equipment.gd
godot --headless --path game --fixed-fps 60 --script ../tools/desk/kit_host.gd
godot --headless --path game --fixed-fps 60 --script ../tools/qa/player/motion.gd
godot --headless --path game --fixed-fps 60 --script ../tools/desk/drawer_test.gd
godot --headless --path game --fixed-fps 24 --script ../tools/desk/input_check.gd -- --pad --size=1920x1080
godot --headless --path game --fixed-fps 40 --script ../tools/desk/input_check.gd -- --pad --size=1280x800 --extended
```

The movement fixture sends keyboard and stick events to the dispatcher on a bare floor at 60 Hz. It measures the eye when a player starts to sit from the side and then walks away, reverses direction, crouches or turns. It also checks slow diagonal aim just outside the configured dead zone and changes of target between physics ticks. Follow it with `tools/qa/seat.gd` and `tools/station/seat_camera.gd` in the furnished office.

`input_check.gd` mixes mouse, keyboard and controller events in the production scene. It mutes the shift, reduces flashes, enlarges speech to 34 and the map transcript to 36. Only the jump to the Bus 7 call advances the incident clock directly. Both rates above are simulated. For camera tests, `mouse_look` receives screen pixels. For documents and instrument panels, `motion` receives canvas coordinates. A single mouse sample may traverse several 32-pixel radio detents. Keep the unused fraction of the turn and accept the final position on release.

Loading a shift rebuilds the receiver, its lead and the operator’s hand at the saved line. A return to title closes both hook switches immediately. The drawer uses the same change of director memory to reset its position.

The top steel drawer has 283 mm of travel. The handle and sides move as one collider. When the operator stands close, the travel limit follows the capsule around the near corner. Leave the handle slightly forward of the work surface even with the tray closed, so a ray can reach it from above. `drawer_test.gd` checks the side of the extended tray, interruption and knee clearance.

Use a graphical display for captures. The following scripts write to `build/desk`. Add `-- --bench` to isolate the equipment under a single work light. The hand framing sheet shows a crouched pickup at 50°, a standing pickup at 63° and the far reach at 88°.

```sh
godot --path game --audio-driver Dummy --script ../tools/desk/hand_capture.gd -- --bench --framing
godot --path game --audio-driver Dummy --resolution 1920x1080 --fixed-fps 60 --disable-render-loop --script ../tools/desk/hold_capture.gd -- approach reach answer blackout dial callback knock recoil
godot --path game --fixed-fps 60 --audio-driver Dummy --disable-render-loop --script ../tools/desk/hand_capture.gd -- --knock
godot --path game --audio-driver Dummy --script ../tools/desk/hand_capture.gd -- --stress --only red20 red32 beige32 dial
godot --path game --fixed-fps 60 --audio-driver Dummy --disable-render-loop --script ../tools/desk/hand_capture.gd -- --bench --profile --only red32 dial
godot --path game --fixed-fps 60 --audio-driver Dummy --disable-render-loop --script ../tools/desk/inspect.gd -- "$PWD/build/desk" --red-grip
godot --path game --fixed-fps 60 --audio-driver Dummy --disable-render-loop --script ../tools/desk/inspect.gd -- "$PWD/build/desk" --transport
godot --path game --fixed-fps 60 --audio-driver Dummy --disable-render-loop --script ../tools/desk/inspect.gd -- "$PWD/build/desk" --float
godot --path game --fixed-fps 60 --audio-driver Dummy --disable-render-loop --script ../tools/desk/inspect.gd -- "$PWD/build/desk" --controls
godot --path game --fixed-fps 60 --audio-driver Dummy --disable-render-loop --script ../tools/desk/inspect.gd -- "$PWD/build/desk" --cup
godot --path game --fixed-fps 60 --audio-driver Dummy --disable-render-loop --script ../tools/desk/inspect.gd -- "$PWD/build/desk" --notes
godot --path game --audio-driver Dummy --disable-render-loop --script ../tools/desk/dub_capture.gd
godot --path game --audio-driver Dummy --script ../tools/desk/dial_capture.gd
godot --path game --audio-driver Dummy --disable-render-loop --script ../tools/desk/dial_capture.gd -- --echo
godot --path game --audio-driver Dummy --script ../tools/desk/vhf_capture.gd
godot --path game --audio-driver Dummy --script ../tools/desk/telemetry_capture.gd
```

Review the live scene in the same seated lens, then compare the extra viewing angles in `build/desk/equipment`. The capture uses an isolated shift. `clear` disables film grain for inspection. Remove that argument for the regular picture.

```sh
godot --path game --resolution 1920x1080 --audio-driver Dummy --disable-render-loop --fixed-fps 60 --script ../tools/desk/equipment_capture.gd -- seat standing red beige keyboard housing survey zoom crt radio dial dark clear
```

Check that the cuff slopes below the grip, the cord clears the front edge of the desk, the LCD and instructions stay legible, and the analog selector agrees with the illuminated route. The capture scenes omit the game's weather and HUD. Use the full game for final lighting, motion and interface review.

The hand profile prints rendering calls and primitives at 1280 × 720. Compare the same poses and options under the same rendering backend. The counts include the desk and shadow geometry. They do not measure frame rate.

The receiver poses share the operator’s knitted cuff and skin materials with the pencil hand. The plate uses a fist of the same hand. `hold_capture.gd` writes live 1080p samples to `build/desk/contact`. It also knows `key`, `switch`, `collar` and `pencil`. Add `--clean` to disable film grain and `--zoom` for a second picture of each hand through a long lens. The optional `blackout` frame temporarily switches off the mains in the isolated shift. Check the changing fingers on pickup, the hand shadow within the handle, and the absence of task light on the blackout frame.

The county pencil has its own right-hand pose: a tripod grip with the web of the thumb below the barrel and the heel of the hand on the paper. The fibres and the pencil barrel are original. Keep the nib at the asset origin. `desk.write(world_tip, down, active)` follows the physical survey, with 13 mm of clearance when hovering and instantaneous contact when drawing. `state.field_view` tucks a live telephone to the shoulder, moves the logged time to the bottom of the CRT and lets an interruption hide the grip. The host supplies both times. Save the resulting pin and bus position. Hand pose, pen pressure and contact shadows are transient.

Run `godot --headless --path game -s ../tools/map/field_test.gd` for the folded-paper geometry. The companion `tools/qa/player/field.gd` exercises the actual chart through player input.

The intercom close-up uses the fist in `skin_fist.glb` and borrows the sleeve of the receiver hand. On each private tap, the middle finger follows the station plate spring and returns before the next valid input at 250 ms. During the outside reply only the plate moves. Verify hand clearance and plate text in the three `--knock` frames.

The yellow pad shows the most recent eight wrapped lines of the journal. The preview shapes up to 512 code points per refresh and uses installed fonts for writing systems outside the original glyph set. The title immediately clears the writing and the offscreen ink texture.

Kit’s cup cools on the shift clock. The timestamp in `context.seen.double` moves it and starts its second cooling interval. Save games need no separate prop state. Check for clearance from the notes, fan base, operator’s grip and moving receiver leads in both positions.

With both lines idle, `echo_digits` shows up to four digits and `echo_press` depresses one numbered key on the beige set. A value of −1 releases the key. Clear both fields to restore the resting display. The host schedules the tones and controls the timing. These visual gestures never send a dial request.

The cassette lies 6 mm down in a bay. `cassette()` in `props.py` builds the bay, the shell, the wound packs and the hubs, `kit_bay.gdshaderinc` holds their measures for the shaders, and the smoked lid is a pane of its own, `KitDoor`, drawn by `kit_door.gdshader`. It is the one transparent surface on the logger. `outline()`, `between()` and `moulding()` cut a rounded opening into a face without a boolean, and `speaker()` uses them for its slots.

Kit’s handover transport follows `kit_playing` and `kit_cue`. The host sends `desk.kit_rewind()` when replaying the handover during playback. The Play key reaches full travel after 35 ms, and the reversing clutch releases after 463 ms. Caller interruption or the final line presses Stop and returns the keys under spring tension. A restored line selects its matching tape pack without playing another sound. Inspect the two witness marks and the indicator, then check for 8.6 mm of hook travel under the raised red receiver.

C–2 uses three matched six-second windows. The `c3_dub_line1` through `c3_dub_line3` and `c3_dub_desk1` through `c3_dub_desk3` takes in the campaign script drive the printed excerpts and matching speech. Keep each take under six seconds. The in-memory counter is seconds, and the mechanical display shows tenths. The save retains the counter, track, reviewed passages and match. Restore always starts stopped.

The telephones are dialled with `skin_tap.glb`: one finger stretched, the others folded behind it, the thumb along them. `dial.gd` turns it with `TURN` and waits for the next digit at `WAITING`, beside the keys and never over them, `ASIDE` clear of the legends. The radio keys have a separate pose in `press.glb`. Write both with `python tools/desk/skin_build.py tap point`. Run `python tools/desk/test_press.py` for skin, pad and cuticle measurements and `godot --headless --path game -s ../tools/desk/press_test.gd` for contact. The latter projects the hand at five display shapes and dials across four update rates. The actual contact frame follows the dish of the moving switch. Digit entry and the four-digit check never wait for the animation. Turning off hands or reducing movement to zero removes the pose. The unattended line uses the switch and LCD alone. Use `tools/qa/player/keypad.gd` to inspect the real four-digit route.

For the VHF use `python tools/desk/skin_build.py pinch`, then `python tools/desk/test_tuning.py`. The straight finger uses the same mesh as the beige line. The wheel has a separate grip: the hand on edge to the right of it, the thumb on top of the collar, the first two fingers underneath. The forearm comes in between the keyboard and the microphone. In `tools/desk/radio_reach_test.gd`, check both finger pads against the collar, the key faces against the spring travel and the arm against the folded microphone. Changing the microphone hinge angle alters all three sightlines. Use `tools/qa/player/detent.gd` to compare the preset strokes, a rolling detent and release through real game controls.
