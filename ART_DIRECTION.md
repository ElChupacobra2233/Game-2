# Art direction

A night dispatcher should be able to identify the phones, clock and doorway in a single glance. Keep the handset profiles distinct against the desk. Light practical work surfaces and let the room beyond them recede. Leave enough light to recognize an empty chair, a familiar coat or the absence of a person. Keep the player in control of when to turn around.

Cold rain beyond the firs sets off warm paper, olive plaster, dark stained wood, scratched steel and worn vinyl. Reserve saturated red for the future line, emergency controls and escape signage. A failed tube in each fluorescent bank, a ring on a form or a chipped drawer pull should show how people use the room. Keep story clues readable at 720p, on backup power and with reflections disabled.

## The standard

Any frame should pass for a photograph for half a second. The south door at night sets that bar for every room, page and screen, and it is also the measure for how the place should feel: nothing in it is a threat, and still nobody would want to walk up to it.

- Real things are never clean, straight, new or evenly lit. Ask of every object who has used it for thirty-six years and where their hands went.
- A photograph has large quiet areas. Put fine detail where light grazes a surface and leave the rest soft. Detail of the same strength everywhere is what gives a rendering away.
- An edge catches light because it is round. Give every bevel at least the width of a pixel from where it is usually seen, or it breaks up into bright beads.
- Nothing glows that has no lamp in it. A card, a sign or a page in the dark is dark.
- Compare with the picture side by side, at the same size and the same brightness, and measure before arguing.

## Dispatch

Godot uses metres with +Y up. Dispatch faces −Z. The office measures 7.4 × 5.7 m under a 2.85 m drop ceiling. A four-metre corridor leads south to the exit. The campaign opens the east side of the corridor into the battery and line room.

- **North wall.** Three windows span X −2.105 to 1.185 at Z −1.70. Keep the left shade clear of the ridge signal. The shades are old linen on spring rollers, with a slat in the hem and a ring to pull them by. Use `station.pane_at_x(x)` to centre the inspection view on clear glass. The red aircraft lights sit above the two white test lamps. Parking-lot depth follows the simulated flood in both directions.
- **Time.** The main clock at `station.CLOCK_CENTER` and the entry recorder read the shift clock. Keep hands and glass separate from the ink. The warm reflection beneath the main dial belongs to the desk lamp. Day shift left a signal check, gauge sheet, call index, directory and Kit’s note about room six.
- **East wall.** The 2.37 × 1.58 m map and its inspection view use the same normalized pin coordinates. The breaker and map flank a six-tab field manual. At the switchboard, duplicate every colour with a number and label. Lifting a lead previews a change. Only the simulator commits it. TEST runs on battery, with a steady indicator under reduced flashes.
- **West wall.** The receiver follows desk frequency. RX and LOG follow radio traffic, TEL and LOG follow present calls. The red line leaves no trace here. The reserve voltmeter and sump gauge move independently. A 42.7 cm rise in the lot registers 16.81 inches on the 18-inch dial.
- **Records.** The green cabinet holds current work and personal effects. The brown one holds the dead files. After the register, aim at the dossier to reread it or at the pull to close the tray. Limit extension to the available room. Old saves infer `tray` from the register.
- **Coffee counter.** Leave the spares empty beside the used filter. The hot-plate reflection disappears on power loss. The visitor chair’s spindle stays fixed. A single unseen turn within its 37 cm radius holds for the rest of the shift.

## Light

Everything indoors is lit by light that was traced through the furnished rooms, one layer for each source. The desk lamp, tubes, exit sign, monitors, lantern and storm can fail, dim or flash on their own, and what they leave behind is still right. Light nothing by hand. If a corner is too dark to read, move a source or a pale object into it and trace again. Let black stay black where nobody has to read anything.

A flashlight is the one lamp the player aims. It hangs a hand's width below and beside the eye, trails a turn of the head by a fraction of a second and throws the uneven disc of a reflector and a bulb. It answers in every wet, painted and varnished surface. Switched off, it leaves no residue.

When the mains stay off in an ending, the camera opens for longer and no lamp is added. The window is the only light, and the edge of the desk, the back of the chair and the carpet carry it. A mean of 20 to 27 out of 255 is dark enough to be uneasy and light enough to see that the chair is empty.

## Lens and film

Everything in front of the eye passes one lens at the very end, `ui/lens.gdshader`. It takes the hardness out of single pixels, a little more towards the corners, lets the corners fall off and lays a grain over the picture that changes 24 times a second. Grain sits in the middle tones and leaves black alone. Type stays readable through it. "High contrast prompts" takes the softness away, and "Film grain" takes the grain.

Contrast sits in the film curve alone. Nothing is subtracted from the shadows, so a dark wall still shows its boards. With every lamp out the eyes get used to the dark within seven seconds. The windows light the walls then and red falls behind.

## The threshold

This is the picture the game is remembered by. Hold every other view to it. Stand at the end of a dark corridor with one red lamp. Cold light comes through a square of wired glass and breaks on the wet floor. Somebody stands behind the glass with a palm against it. Boot prints lead from the sill towards the viewer, and the door is bolted from the inside. See [The hand at the glass](docs/THRESHOLD_DIRECTION.md) for framing, timing and the playtest.

Frame the glass between the steel filing cabinet with its wire tray and three hanging slickers, two almost black and one amber. The door is the only bright thing. Chipped olive paint hangs above dark fir boards, brass has gone brown except where hands pass, and nothing is square, clean or new. Weight falls from the collar loop of each coat. The amber one has turned on its loop: one shoulder stands out from the wall, the collar is snapped shut over the hook like an empty hood, one fold of it over the other, the front is closed, and both sleeves drop straight, with a soft place where an elbow was. In the dark it should make somebody look twice. The dark ones hang in long folds, and only the wet along those folds tells them from the shadow. The sleeves leave the stencil clear. Once the third incident has begun and the dispatcher has read the register, Road Crew can change to Exchange 02 while the coat is out of view. Save that change in `director_memory.stencil`.

The floor is old wax over beige tile. Damp wax mirrors the room, standing water breaks the storm into glitter along the prints, and drops lie around both. The lantern draws one long broken streak. The film creeps from the sill as the night gets wetter and comes with the prints when they appear.

Twelve wet impressions lead **in** from the drain, toes towards the dispatcher. Leave the bars of the sole readable. The water between them catches blue light. The carpet takes up the water. The trail appears off camera on a quiet line from threat level two, or on hangup before the knock. Preserve `director_memory.tracks` across reloads. Legacy saves retain already visible prints.

- **Time card.** Only `director_memory.punched` reveals the second impression. A stroke emits `punch_impact` at 190 ms and releases at 520 ms. Restore silently. Keep Kit’s receipt clear of the drain. The desk cuts follow the receipt onto the tile and back to the coat. The tied stub keeps its four square corners. The second stamp on the receipt stays hidden until the dispatcher compares the copies.
- **West Bench 14.** The contact plate and striking hand share 6 mm of travel. The pilot uses backup power and respects reduced flashes. Preserve separate interaction rays for the plate, viewer and bolt.
- **Wired glass.** A pressure mark disturbs the moving water after the knock. Keep the body indistinct. The hand begins withdrawing at 10.4 seconds. Only a wet trace remains by 17 seconds. It fades by 31. The cold light on wet tile comes back 2.62 seconds after the body has cleared the glass. Sample `threshold_age` on restore without a new sound or camera turn.
- **Looking through.** The dispatcher's forehead rests on the glass. For a second the eye stays on the wet pane, where every drop holds the lamp upside down and the diamond mesh shines close to it. Then it looks through, and all of that spreads into soft discs. A sleeve has wiped a hole in the mist, with ribs at its edge. Breath settles and dries below the eye. It stops when the room out there is the dispatcher's own. Lightning turns the mist into one cold sheet with the mesh dark across it. Once, in the first night, a head and a shoulder take the light away at its left edge. No sound, caption, task or log entry mentions them.
- **Bolt.** A clockwise quarter turn withdraws the crossbar 81 mm, leaving a dark bore. Follow the saved `door_reply`. A new shift starts locked. Film shots can override `chair_yaw` and `bolt_turn` in radians.

## The yard

The flooded lot is a night photograph taken through a wet window. Five lamps light it: a sodium lamp far out over the cars, one at the booth, a mercury lamp by the drums, one at the gate and one above the panes. Each has a direction, a colour and haze of its own, and each goes out with its circuit. Trees, posts and cars stand as shapes against the glow of the town on low cloud. The water returns every lamp as a long broken path and rises through the night. Lightning shows the whole valley for a moment, then the dark is deeper than before.

Keep the window itself present. Drops, runs and a tired film lie on the glass, and the eye focuses on either the glass or the lot. A drop never glows by itself. It shows the yard upside down, and a point of amber or red only when a lamp stands behind it. Let anything out there be seen badly at first. Rising water, a missing lamp or a car that has moved has to be found by the player, with the clue still legible at 720p.

Vehicles are the county's own at life size, with cabs one can look into and lacquer that mirrors the sky and the lamps. Nobody ever sits in the reserve car. The headrest may be taken for a head, and that is as far as it goes. Everything that stands in the flood wears a soaked black band a hand high, and its image below is torn sideways. Signs are painted steel and have no light of their own.

Call box 0188 is dark but for the number over its door, which can be read from the west window at 720p. On the inside of the pane, as high as a mouth, lies a patch of breath. It has another size at each look, and it is gone once that telephone has been answered or dialled. No sound, caption, task or log entry mentions it.

## Papers

A page is read under the lamp that is burning in the room. It is brightest at the upper right and falls off across the sheet. Every fold leans, the stock shows its fibres, corners are tired, a photograph shines where the lamp finds it, and the room behind stays out of focus. When the power fails the page goes dark with everything else and a flashlight follows the pointer. The clue has to be readable in all of these. "High contrast prompts" keeps every page flat and evenly lit, and "Read text" is never lit at all.

Anything the game has to tell the player outside the room is a paper too, or lies over the room. The message that waits after a night is the county's pink WHILE YOU WERE OUT form, ringed and ticked by whoever took it. Settings, credits and case files keep the hall behind them, out of focus and dim. Nothing lies on plain black.

The closing report is one of these pages: the desk's pink copy of a county form, folded in three, with the desk behind it as the night left it. Type and stamp are struck in game, so every report keeps its own words. The red stamp under RECEIVED is nine minutes older than the time under CLOSED. Leave that for the player to find. High contrast shows the same words white on black.

Tonight’s names lie on a slip of their own that sticks out from under the duty form, in the hand and the pencil of the notes above it. From the chair it is a quiet patch of paper beside the map. Leaning over it is enough to read it. The red pencil on it is dull wax: it skips over the tooth of the sheet, is heaviest where it went down, thins out where it left the paper and stops blunt where the hand only stopped. Desk, log and closing report draw a row through [entry.gd](game/duty/entry.gd), so a line is as long and as crooked on one as on the others. The second sheet of the report has the slip stapled to its left half and is ruled for remarks on the right.

The dispatcher's own shadow lies along the lower edge, because the ceiling light is behind the chair. Once a night, while the relief register is open after the first call has changed, a second head and shoulders come in beside it and stay until the page is put down. No sound, caption, task or log entry mentions them. `shoulder` in [director.gd](game/director.gd) decides when, `director_memory.shoulder` remembers it.

## People and hands

Whoever stands in the lot, in the booth, behind the glass or beside the chair wears clothes that were cut flat, sewn and hung on a body. Wet cloth gives them away before an outline does. Keep faces out of the light. The data behind the south door hold none.

The dispatcher has one pair of hands. They are the same on a receiver, a dial, the radio, a pencil and the contact plate of the south door, and they are lit by whatever is lit around them. No hand holds an open page. They have worked: knuckles, tendons, short nails, an old scar and the mark of a ring.

## The security set

A camera of 1988 and a tube that has been on ever since. Some 240 lines, burnt lamps that run along the line, noise wherever it is dark, soft sideways. The place and the time are part of the picture and have its lines. A desk lamp stops the lens of CAM 03 down, so whoever leans in before it is a black shape. CAM 01 looks at a motor pool with one lamp and stands wide open, because the gauge has to be read. Let a player who studies the picture find more than one who glances at it, and never less than the clue.

## The line room

The battery and line room of the extended shift belongs to the telephone company more than to the county. A hammered enamel board in an oak frame, paper labels under celluloid, eight ribbed cells of hard rubber sealed with pitch, with a green and white crust on their posts, terminals with laced cable, a spillway console with two needles. In an outage the lamp over the board burns on those batteries and the rest of the room is gone. Whoever worked here left a crossword on the stool, a tin and a jug. Its doorway lays a pale panel of light across the hall.

## The empty chair

The operator’s five-caster chair settles 25 mm under weight. Let it roll clear and yield when brushed. Show the dispatcher’s knees and wool cardigan only in the seated hands view. A long glance brings the chair and hips around with the head.

The trolley and enlarged dispatch view share the pupil of the wired box camera above the aisle. The lower-right portion of the real room should still show the empty chair. On glass, keep the remembered movement legible before anything crosses behind the dispatcher. Leave a strip of open desk or floor beside the wet shoulder. When no remembered movement plays, the dispatcher on the glass draws her chair up, takes the pencil and writes. She never turns to whoever leans in, who rests a bare wet hand on the back of her chair. Preserve the shadow inside the hood and reserve a direct look from the other dispatcher for the door. The picture is that of a cheap camera in a bad light: burnt white under the lamp, noise where it is dark, soft sideways, and nobody more than a shape. The enlarged return is the same signal and gains no detail by its size. The cameras outside have a little more to give: the numbers on the gauge stay readable.

Keep the other dispatcher confined to impossible views. Through the lens of the south door she sits a hand's width off the axis, turned a little to the terminal, so that the window post stands clear of her head. A soaked slicker thrown over the back of her chair is the darkest thing there. The lamp finds her only from behind. Identify her by the headset, collar and chart before showing her eyes. In the silent pose she reaches the earpiece at 2.05 seconds and turns between 2.15 and 3.38. In the voiced encounter the mixer drives her shoulder, head and hand. The palm closes over the microphone between 1.116 and 1.592 seconds. Looking away leaves the real chair empty. Returning to the lens cannot restart the performance.

See the [station rebuild and inspection guide](tools/station/README.md) and [renderer measurements](docs/qa/performance.md).
