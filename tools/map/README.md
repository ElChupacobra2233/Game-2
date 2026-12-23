# Bellwether print shop

The fifteen 3000 × 2000 paper assets, four 1536 × 1024 photographs, two portrait timecards, the duty carbon, three repair claim textures and folded terrain survey in `game/art/` are final textures for offline play. The generators need Python 3.12, Pillow, NumPy and Debian's fonts-liberation and fonts-urw-base35. Nimbus Sans Narrow and Liberation faces are rasterized using the system installation. Kit’s hand is [Caveat](https://github.com/google/fonts/tree/main/ofl/caveat) by the Caveat Project Authors, bundled under the [SIL OFL 1.1](fonts/OFL.txt). From the repository root, run

```sh
python tools/map/roads.py
python tools/map/survey.py
python tools/map/crossings.py
python tools/map/documents.py
python tools/map/binder.py
python tools/map/evidence.py
python tools/map/clockroom.py
godot --headless --path game --import
godot --headless --path game --script ../tools/map/verify.gd
godot --headless --path game --script ../tools/map/inspect.gd
godot --headless --fixed-fps 60 --path game --script ../tools/map/aim.gd
godot --headless --path game --script ../tools/map/road_test.gd
godot --headless --path game --script ../tools/map/desk_test.gd
godot --headless --path game --script ../tools/map/town_pins.gd
```

All seven generators accept `--proof` for a quick plain-stock pass. For roads and documents it replaces the corresponding PNG, so run again without the flag before committing. For the survey and crossing card, use `--output build/proofs --proof` to leave the game textures in place. Binder, evidence and timecard proofs go to the ignored `build/proofs` directory and leave the production assets untouched. The county seal, streets, typography, notes, forms and weathering are constructed in code. All four photographs were generated for this game with OpenAI ImageGen. The two 1965 exchange photographs depict invented people and a fictional building. The two motel snapshots show a still life of a school bag, pails and an ice dispenser, without people. Preserve these four offline assets in the Steam content disclosure inventory.

`printshop.Sheet` hands its lettering to `hands.py` and its paper to `stock.py`. `struck`, `typed` and `carbon` are a typewriter with plain zeros, a worn ribbon and jumping letters. Its typebars are kept as strokes and struck anew each time. `rowe`, `tess`, `crew` and `orders` are drawn the same way, each hand with its own slope, pen and pressure. Only `kit` starts from a font, the one on her other notes. Keep each with the person `STORY_BIBLE.md` gives the note to. `LIVES` in `stock.py` lists the wear of every sheet: age, creases, nicks, cups, thumbs and what it was punched with. No two share a mark. Brown stock belongs to 1965. Tonight's forms go through `Sheet.photocopy()`, and whatever is written on them afterwards goes on with `Sheet.at()`, since the copy lies half a degree askew. Punched holes are transparent.

The viewer holds each sheet by the table `HELD` in `game/ui/documents.gd`. Positions on a sheet stay where they are printed. `seen()` and `pointed()` convert between the flat sheet and the view, and `held.gdshaderinc` has the same two functions.

Kit’s lane is on no plate. `roads.py` prints the map, and `lane()` then draws the track from the old exchange to the river, the small house and the word “me” over the finished sheet, with the ballpoint that wrote “you are here”. The strokes take the nearest colours of the print, so no dot beside them changes. Drawn before the ageing they would change the palette and with it 53,000 dots all over the sheet. The folded desk survey is another print. `lane()` in `survey.py` goes over it with the same strokes, only the word is larger. That print has no blue of its own, so the pen brings its tones along, and here too no dot beside the strokes changes.

The survey grid has 700 image pixels per mile and columns A–H from the west, rows 1–4 from the north. The in-game directory uses the grid cells of the circular map pins. Keep numbers and radio channels aligned with `game/sim/shift.gd`. Preserve the distinction between Cider Bridge and the foot-only pipe crossing. Texture mipmaps support inspection on the wall as well as up close.

`game/art/transcripts.json` carries the large-print text for each prop, including the original and revised versions of each photograph. Keep the map cells and distances synchronized with the printed map. The verification script checks resource dimensions, mipmaps and key text. The interaction script opens all 22 documents using the game's viewer, tests full-size transcripts, the zoom pivot and margins, and checks seven map locations through multiple zoom levels. It also samples eight landmarks on both exchange prints. The apple tree, doors and steps indicate the orchard approach. The meter and windows indicate the truck side. The sign and remaining telephonist should leave both routes unselected. The script calls the viewer directly. See `tools/qa/player` for full scene input tests.

The reader uses spare height on 4:3 and 16:10 displays before shrinking a document to make room for speech. The 32-point strip above the page carries status messages. The interaction script tests controller focus, the upper strip and the lower caption margin at 1024 × 768, 1280 × 800 and 1280 × 720. To measure every line in the installed dialogue banks at the default and largest caption sizes, run

```sh
godot --headless --fixed-fps 60 --path game -s ../tools/map/inspect.gd -- --captions
```

`aim.gd` moves the stick over the county index and the revised exchange photograph, zooms in and tries to click through the covered areas. At maximum stick dead zone it checks for drift and deliberate motion on both sticks, the transcript, shift log and both CRT layouts. For a visual pass, omit `--headless` and append `-- --capture="$PWD/build/qa/aim"`. The graphical test samples the actual red centre pixel after drawing the paper, route overlay and subtitles.

## Campaign file

`binder.py` constructs the physical page and corresponding plain text in one pass. It accepts page names, for example `python tools/map/binder.py --proof gates pairs`. Keep the item IDs aligned with the paper viewer. All names below refer to fictional game equipment.

| Page | Use |
| --- | --- |
| `roster` | Find five additional contacts by occupation and survey grid. The west payphone remains unlisted. |
| `routes` | Compare the Grange plan, lever shapes, camp trail and unit response times. |
| `gates` | Read the reservoir level thresholds and identify where each release goes. |
| `pairs` | Trace the two lamp patterns to the appropriate source jack. The crossed leads have distinct line styles and text descriptions. |
| `inquest` | Read Jean Parr’s testimony against the 1965 duty register. |
| `relief` | Apply a time format to the first entry on `archive`, then isolate duplicate traffic. The example uses an unrelated time. |

The import test checks 165 observations across the page transcripts. The player still needs the original register to complete the relief test. Review the landscape pages at 938 × 625 and the timecards at 417 × 625 before committing changes to a puzzle. The interaction test checks the aspect ratio and initial position of each page.

`python tools/map/check_binder.py` traces the actual lettering calls, compares 57 clues with the large-print text, checks each new contact against the original survey grid, and follows the phone and VHF inputs for calls, dispatch decisions and callback variants. It checks that the unlisted payphone can be located through Lyle’s dialogue. Add `--pixels` to rebuild the six sheets in temporary storage and compare them pixel for pixel with the shipped PNGs. Exact reproduction depends on the rasterizer and font versions.

## Evidence copies

`evidence.py` draws the forms and stores the corresponding plain text, including both descriptions of the motel photograph. Use `python tools/map/evidence.py --proof booth sol sol_late` to check the layout at the in-game reading size. Earlier copies and new evidence must be distinguishable in the text reader.

| Material | Details to preserve |
| --- | --- |
| `carbon` and `carbon_named` | Jean Parr received the six Fir Bend names at 00:46, after the South release and before the switchboard fire. Keep the unaccented and corrected versions of Tomás Ríos in the same order as the recovered exhibit. |
| `wren` and `wren_late` | The bag has one loose rabbit ear. The later photo gains a full second ice pail and a reversed name tag. |
| `booth` | The west lot line ticket includes Lyle’s contact. Its damaged number field keeps the clue at the window or in Lyle’s answer. Mari’s clipping is an original fictional newspaper page. |
| `sol` and `sol_late` | The foreman’s flood assignment moves from the lower apron to the upstairs phone if the player relays Bea’s message. The contact slip is a duplicate. Sol keeps the original in his shoe. |

## Dispatch office

The 1600 × 2400 timecards occupy a 112 × 168 mm rack with a bottom lip. Both stamps belong in the IN column. The card is assigned to the night dispatcher, with no public name.

Glover’s uniform repair claim is a separate item for Kit’s slicker. The physical No. 582 claim check uses a 2:3 hanging card with an eyelet at (0.5, 0.065) and a perforation at 25% from the top. The movable receipt is 1100 × 640 with a blank lower section for two live stamps. Its companion stub is 1100 × 210. The game applies the cutouts, return time and wet state to the clean faces.

The shift log is a sewn book on the blotter, modelled and path traced by `python tools/ui/book.py` into `game/ui/book_lamp.png` and `book_room.png`. Its writing stays live. The personnel file on the title screen is a book of the same make and uses the same two pictures. The faint writing that shows through the leaves was traced before the pencil font had five forms of each letter. `open_of()` lays it over the leaves and stands in three places that must agree: `game/ui/book.gdshaderinc`, `documents.gd` and `book.py`. The rulings begin 70 pixels below the upper edge of the book and are 28 pixels apart. It needs the `bpy` module and takes about twenty minutes on two threads. Pass `--quick` for a small trial.

The closing report is typed while the game runs, on the machine that filled in the forms. `python tools/duty/typebars.py` presses its bars once each into `game/art/typebars.png`, from the strokes in `hands.py`. The order of the letters and the size of a cell stand in `game/ui/report.gd` as well.

The notebook’s **Duty form** opens an 1100 × 1390 canary duplicate of Kit’s handover. Rebuild the white original, yellow copy, transcription and clipboard with `python tools/duty/daybook.py`, or only the copy with `--canary`. The sheet was detached at relief. Only the white original on the desk receives the last eight lines of live player notes. Inspect the copy in the game at 494 × 625 and with the text reader.

The same grease-pencil impression appears on the framed Exchange print and in the inspection view. Generate it with `python tools/map/print_marker.py`. Its normalised centre and size come from `exchange_glass.gd` for both print versions. Keep the interior transparent. Placing a loop neither dispatches the crew nor alters the town map.


## Road approaches

`python3 tools/map/crossings.py` draws the three driver's-eye views, field observations, catwalk elevation and accessible text. `--output DIR --proof` writes a quick unweathered proof. The illustrated card uses survey grids to keep identifying each crossing a separate decision.

`game/art/road_card.gd` draws on the same 3,000 × 2,000 plate as `roads.py`. Keep the northern bends registered and the grade crossing south of the freight tunnel. Run `godot --headless --path game -s ../tools/map/road_test.gd` to verify destinations, bounds, zoom and mouse input. For graphical review run from a display without `--headless` and append `-- --capture="$PWD/build/qa/approaches"`.


Run `python3 tools/map/check_maps.py` after revising the road index or card. It collects the pin positions and lettering used by the print generators, checks 31 sites against the large-print grid and verifies 28 captions in both versions of the illustrated card. It also holds the ten pin areas described under [physical dispatch marker](#physical-dispatch-marker) against the circles and lettering that are printed there, and the lane against all lettering. Use `--pixels` to rebuild the three surveys, paper fibres, transfer sheet and Bus 7 in a temporary directory. The check compares each pixel and the complete glTF binary. The full print pass requires the same fonts and rasterizer versions as the originals.

## Folded desk survey

Both 3000 × 2000 textures use the same terrain. The original field plate is 4500 × 3000 dots, with the road index at an offset of 1400 × 325 dots. Keep this registration in sync with `game/art/desk_map.gd` when redrawing the roads. The terrain is a synthetic relief with a forty-foot contour interval, heavier two-hundred-foot contours, floodplain, canopy, farmland and streets. The desk carries the older field print with a red 1965 high-water line. Its condensed titles in `survey.CAP_HEIGHT` keep the unforeshortened strokes tall enough for an oblique reading position. Preserve their clearances around the truss, rails and west end of the service walk. The wall has the lighter relief and the current emergency legend. The wall opens the emergency index. The folded print opens the physical survey or the emergency index when flat controls are selected. The large-print reader describes both.

The field print has its own water hatching, gravel bars and finer contour lines. The spillway gates on Ridge, the Cider truss beside the only active rail crossing and the low concrete span at Quarry give the three approaches distinct silhouettes. Keep the dated pencil notes on the eastern and southern slopes legible. The worn ink in `Survey.fold_wear` follows the four long creases in the mesh and paper shader.

`desk_test.gd` samples light and dark ink across 15 labels and checks clearance against the four preset wax marks on the mesh. Update `PLATE_LABELS` when changing the type. The rectangles use original index dots and include the lettering inside each pale outline. Freehand marks can cross any location. `verify.gd` samples lane colors, highway markings and open water downstream of each span.

`game/art/desk_map.gd` builds a pleated paper mesh over the front lip of the desk. Set the position and yaw in local desk coordinates, then call `configure(width_m, depth_m, front_overhang_m)` before attaching the node. The front overhang measures the excess of the unrotated sheet beyond the lip. Keep the two equipment footprints in `_position_at` aligned with the keyboard and clipboard. The surface on collision layer 2 exposes the `atlas` action. Call `sync` with the saved array of normalized coordinate pairs and the field dictionary. For an exact location, `point(uv)` takes normalized index coordinates and returns the triangle-interpolated local position. `sheet_point(uv)` works in normalized field coordinates. The fresh red wax rings represent tacks in the wall chart.

`desk_test.gd` checks short rays, dispatcher's reach, clearance and marker changes. It uses a neutral desk rig with the same camera and approximate collision boxes for its neighbours. From a graphical display, append `-- --capture="$PWD/build/qa/field-map"` to save seated, standing, marked and overhead views.

### Physical dispatch marker

Run `python3 tools/map/rag.py` for the tiled fibre and tooth texture. It provides matching wear on the stock and the wax. The 144 × 96 mesh carries the long creases, front curl and contact occlusion. Keep `COLUMNS`, `ROWS` and `STRIDE` consistent with the physical camera's triangle tests.

The field print separates the hill shading from the engraved contours before reapplying them at the same coordinates as the office copy. Each wax mark carries stroke coordinates in UV and survey coordinates in UV2. The nib follows the centre of the stroke. Both edges taper down over the folded sheet. `desk_test.gd` probes the mesh between vertices on the crossing approaches, creases and hanging edge. It also checks that the hand shades the active stroke and earlier marks.

Run `python3 tools/map/bus.py` to regenerate the original 76 mm school bus with the project's glTF geometry toolkit. The script also draws the district, emergency and route transfers in `fleet.png`. A five-surface casting shares custom enamel, glass and metal shading. The lamp switch affects reflected light on the miniature and its cast shadow on the desk survey. Its wheels rest on the folded paper. The desk test checks 379 positions including the steep pleat at the reservoir. Keep a positive gap under the chassis and all four wheels within 0.32 mm of the stock on the three crossing approaches. Its location records the player's route plan and does not move Cal's actual bus. The saved field data holds normalized `bus` and `cursor` pairs and the optical `zoom` factor. Only the pencil's moving tip and the lift of the bus are temporary. Drawing commits each wall marker on the first input so a phone call can interrupt the stroke safely.

Tap Bus 7 or point to its roof and press the interaction key to circle the road beneath the wheels. Drag to change the bus's position. The roof and hood have separate picking volumes in the casting's local coordinates. Keep these aligned with `bus.py` so a tap beside the hood can still select the paper. Move the pointer or push the pencil beyond a map edge to rest the hand off the sheet. An inward movement brings it back. The interaction key or A marks the current edge position.

The large-print reader and the sheriff use the same rectangles in `Documents.MAP_PIN_AREAS`. Include each structure and its lettering when the plate changes. A named Lift button removes the newest pin in that area. Lift last also works for an unnamed mark. The physical and paper views lift the nearest pin within reach, including after zooming out. Vega keeps the crossing chosen at dispatch.

The night that leaves the station knows ten places. `Documents.TOWN_AREAS`, `TOWN_SPOTS` and `TOWN_NAMES` hold their rectangles, the spots where a button puts the pin, and their names. `documents.areas` and `documents.spots` are the tables in use. They hold the four old places until the host sets `documents.open_town`, because the other nights expect `other` for a pin on the school. The ten rectangles may touch but not overlap. Quarry therefore begins a little further south and east than in the old table and leaves room for the exchange and the lane. The reader lists the ten in the order of the table, in two rows.

`town_pins.gd` presses each of the ten buttons with the mouse, the Enter key and the A button, walks between all controls with the arrow keys and the D-pad, and checks that an ordinary night still has its one row and its four answers. From a display, append `-- --capture="$PWD/build/qa/pins"` to save the reader and the sheet.

Run `godot --headless --path game -s ../tools/map/field_test.gd` for projection, controls and marker geometry at three magnifications. Run `godot --headless --fixed-fps 60 --path game -s ../tools/qa/player/field.gd` for a walk from the chair to the wall board and back through a manual save. Repeat with `-- --pad` and `-- --flat`. From a display, omit `--headless` and add `-- --art --size=1920x1080 --capture="$PWD/build/qa/survey"` to record a new-shift comparison of the paper, stroke and lifted hand.

The production layout is shared by the test rig and desk host through `DeskMap.layout()`. The 760 × 507 mm paper sits just clear of the duty clipboard and curls at the front of the desk. The grip follows the paper, raising the wrist over the largest crease and lifting the tip when the school bus crosses its path. The observer can interrupt the drawing by returning to the receiver.

Run `godot --headless --fixed-fps 60 --path game -s ../tools/map/reach_test.gd` to sample the underside of the imported grip over the sheet, miniature and clipboard. The test projects all four corners at five zoom positions, then simulates writing and releasing the pencil at 20, 60 and 144 fps. It checks contact with the wax, the shadow position, a 1.3–2.4 mm breathing arc above a completed stroke and clearance while moving over the parked miniature. Inspect the moving cuff, cast shadows and letter spacing on a graphical display.

Additional switches on `tools/qa/player/field.gd` exercise the same equipment through the production scene.

| Switch | Coverage |
| --- | --- |
| `--standing` | Rise, mark the chart and recover a standing save. |
| `--art --forecast` | Play the handover and first incident. Capture the two timestamps and Cider mark in the same shot. The test projects the real phosphor cells into the camera and checks both clock rows against the expanded and collapsed guides. |
| `--live` | Answer the red line, mark Cider, save and restore during Cal’s call, consult both readers, return to the call and hang up. |
| `--flat` | Open the large index directly. Can be combined with `--live`, `--standing` and `--pad`. |
