# Dispatch equipment

The imported meshes, textures and shader sources live in `game/desk`. Normal play and Godot export use those files directly. The scripts here rebuild the art offline.

## Rebuild the art

Run these commands from the repository root. The authoring environment used Python 3.12 with NumPy, SciPy, Pillow, ContourPy and fontTools, Blender 4.3.2 on PATH, and the DejaVu and Liberation fonts under `/usr/share/fonts/truetype`. See `printshop.py` for the individual font paths.

```sh
python tools/desk/printshop.py
python tools/desk/pencil.py
python tools/desk/aging.py
python tools/desk/telephone.py
python tools/desk/stoneware.py
python tools/desk/props.py
python tools/desk/hydro.py
python tools/desk/grip.py
python tools/desk/dub.py
godot --headless --path game --editor --import
```

| Script | Output |
| --- | --- |
| `pencil.py` | Original pencil strokes and TrueType outlines for recent notes |
| `printshop.py` | Paper, legends, keycaps, terminal glyphs and walnut grain |
| `aging.py` | Bakelite tint and wear |
| `telephone.py` | Scuffed enamel and the packed centreline and winding direction for both telephone leads |
| `stoneware.py` | Dipped glaze and original cherry illustration |
| `props.py` | Desk and equipment, VHF plate, controls and hinged guides |
| `hydro.py` | Line room relief selector, route keys, annunciators and scales |
| `grip.py` | Receiver hand, gathered sleeves, nails, pores and knit texture |
| `dub.py` | C–2 case, removable two-track review head, mechanical counter and transcript stock |

`props.py`, `hydro.py`, `grip.py` and `dub.py` use Blender's BVH for a short-range ambient occlusion pass. The baked vertex colors travel with each mesh. Geometry, normals, faces and the baker script identify each cache entry under `build/desk/occlusion`. Removing the cache forces fresh bakes.

The lamp and microphone come from `game/fixtures`. `game/duty` supplies the stained oak veneer and paper log. The survey art and annotations live in `game/art`.

The modelling axes are metres, +Y up and +Z facing the operator. The hand authoring field uses millimetres internally. The two receiver leads share their authored path between the static geometry and a six-row, lossless texture sampled only during handling. Keep the data texture uncompressed and out of sRGB conversion. Preserve node and material names when changing a mesh. The runtime uses names to bind animated components, and the two reflected grips use the same right-hand source. Changing the receiver spine also requires updating the contact mould in `grip.py`, plug offset and wrist pose.

## Verify changes

```sh
python tools/desk/test_bake.py
python tools/desk/test_grip.py
python tools/desk/test_telephone.py
for script in test bell_test hand_test knock_test cup_test pad_test dial_test echo_test vhf_test telemetry_test dub_test
do
  godot --headless --path game --script "../tools/desk/$script.gd" || exit 1
done
godot --headless --path game --fixed-fps 60 --script ../tools/qa/equipment.gd
```

Use a graphical display for captures. The following scripts write to `build/desk`. Add `-- --bench` to isolate the equipment under a single work light. The hand framing sheet shows a crouched pickup at 50°, a standing pickup at 63° and the far reach at 88°.

```sh
godot --path game --audio-driver Dummy --script ../tools/desk/hand_capture.gd -- --bench --framing
godot --path game --fixed-fps 60 --audio-driver Dummy --disable-render-loop --script ../tools/desk/hand_capture.gd -- --knock
godot --path game --audio-driver Dummy --script ../tools/desk/hand_capture.gd -- --stress --only red20 red32 beige32 dial
godot --path game --fixed-fps 60 --audio-driver Dummy --disable-render-loop --script ../tools/desk/hand_capture.gd -- --bench --profile --only red32 dial
godot --path game --fixed-fps 60 --audio-driver Dummy --disable-render-loop --script ../tools/desk/inspect.gd -- "$PWD/build/desk" --red-grip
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

Check that the cuff slopes below the grip, the cord clears the front edge of the desk, the LCD and instructions stay legible, and the analog selector agrees with the illuminated route. The capture scenes omit the game's weather and HUD. Use the full game for final lighting, motion and interface review.

The hand profile prints rendering calls and primitives at 1280 × 720. Compare the same poses and options under the same rendering backend. The counts include the desk and shadow geometry. They do not measure frame rate.

The intercom close-up reuses the receiver mesh in a folded pose. On each private tap, the middle finger follows the station plate spring and returns before the next valid input at 250 ms. During the outside reply only the plate moves. Verify hand clearance and plate text in the three `--knock` frames.

The yellow pad shows the most recent eight wrapped lines of the journal. The preview shapes up to 512 code points per refresh and uses installed fonts for writing systems outside the original glyph set. The title immediately clears the writing and the offscreen ink texture.

Kit’s cup cools on the shift clock. The timestamp in `context.seen.double` moves it and starts its second cooling interval. Save games need no separate prop state. Check for clearance from the notes, fan base, operator’s grip and moving receiver leads in both positions.

With both lines idle, `echo_digits` shows up to four digits and `echo_press` depresses one numbered key on the beige set. A value of −1 releases the key. Clear both fields to restore the resting display. The host schedules the tones and controls the timing. These visual gestures never send a dial request.

C–2 uses three matched six-second windows. The `c3_dub_line1` through `c3_dub_line3` and `c3_dub_desk1` through `c3_dub_desk3` takes in the campaign script drive the printed excerpts and matching speech. Keep each take under six seconds. The in-memory counter is seconds, and the mechanical display shows tenths. The save retains the counter, track, reviewed passages and match. Restore always starts stopped.
