# Art direction

A night dispatcher should be able to identify the phones, clock and doorway in a single glance. Keep the handset profiles distinct against the desk. Light practical work surfaces and let the room beyond them recede. Leave enough light to recognize an empty chair, a familiar coat or the absence of a person. Keep the player in control of when to turn around.

Cold rain beyond the firs sets off warm paper, olive plaster, dark stained wood, scratched steel and worn vinyl. Reserve saturated red for the future line, emergency controls and escape signage. A failed tube in each fluorescent bank, a ring on a form or a chipped drawer pull should show how people use the room. Keep story clues readable at 720p, on backup power and with reflections disabled.

## Dispatch

Godot uses metres with +Y up. Dispatch faces −Z. The office measures 7.4 × 5.7 m under a 2.85 m drop ceiling. A four-metre corridor leads south to the exit. The campaign opens the east side of the corridor into the battery and line room.

- **North wall.** Three windows span X −2.105 to 1.185 at Z −1.70. Keep the left shade clear of the ridge signal. Use `station.pane_at_x(x)` to centre the inspection view on clear glass. The red aircraft lights sit above the two white test lamps. Parking-lot depth follows the simulated flood in both directions.
- **Time.** The main clock at `station.CLOCK_CENTER` and the entry recorder read the shift clock. Keep hands and glass separate from the ink. The warm reflection beneath the main dial belongs to the desk lamp. Day shift left a signal check, gauge sheet, call index, directory and Kit’s note about room six.
- **East wall.** The 2.37 × 1.58 m map and its inspection view use the same normalized pin coordinates. The breaker and map flank a six-tab field manual. At the switchboard, duplicate every colour with a number and label. Lifting a lead previews a change. Only the simulator commits it. TEST runs on battery, with a steady indicator under reduced flashes.
- **West wall.** The receiver follows desk frequency. RX and LOG follow radio traffic, TEL and LOG follow present calls. The red line leaves no trace here. The reserve voltmeter and sump gauge move independently. A 42.7 cm rise in the lot registers 16.81 inches on the 18-inch dial.
- **Records.** The green cabinet holds current work and personal effects. The brown one holds the dead files. After the register, aim at the dossier to reread it or at the pull to close the tray. Limit extension to the available room. Old saves infer `tray` from the register.
- **Coffee counter.** Leave the spares empty beside the used filter. The hot-plate reflection disappears on power loss. The visitor chair’s spindle stays fixed. A single unseen turn within its 37 cm radius holds for the rest of the shift.

## The threshold

See [The hand at the glass](docs/THRESHOLD_DIRECTION.md) for framing, timing and the playtest.

Frame the glass between the warm wire cage and two hanging slickers. Weight falls from the collar loop. The amber hood collapses over a shoulder. The empty sleeves leave the stencil clear. Once the third incident has begun and the dispatcher has read the register, Road Crew can change to Exchange 02 while the coat is out of view. Save that change in `director_memory.stencil`.

Twelve wet impressions lead **in** from the drain. Leave the outer lug missing on the right and the heel worn on the left. A shallow pool catches blue light under the road files. The carpet takes up the water. The trail appears off camera on a quiet line from threat level two, or on hangup before the knock. Preserve `director_memory.tracks` across reloads. Legacy saves retain already visible prints.

- **Time card.** Only `director_memory.punched` reveals the second impression. A stroke emits `punch_impact` at 190 ms and releases at 520 ms. Restore silently. Keep Kit’s receipt clear of the drain. The desk cuts follow the receipt onto the tile and back to the coat. The tied stub keeps its four square corners. The second stamp on the receipt stays hidden until the dispatcher compares the copies.
- **West Bench 14.** The contact plate and striking hand share 6 mm of travel. The pilot uses backup power and respects reduced flashes. Preserve separate interaction rays for the plate, viewer and bolt.
- **Wired glass.** A pressure mark disturbs the moving water after the knock. Keep the body indistinct. The hand begins withdrawing at 10.4 seconds. Only a wet trace remains by 17 seconds. It fades by 31. The blue glint on wet tile recovers 2.62 seconds after the body clears the glass. Sample `threshold_age` on restore without a new sound or camera turn.
- **Bolt.** A clockwise quarter turn withdraws the crossbar 81 mm, leaving a dark bore. Follow the saved `door_reply`. A new shift starts locked. Film shots can override `chair_yaw` and `bolt_turn` in radians.

## The empty chair

The operator’s five-caster chair settles 25 mm under weight. Let it roll clear and yield when brushed. Show the dispatcher’s knees and wool cardigan only in the seated hands view. A long glance brings the chair and hips around with the head.

The trolley and enlarged dispatch view share the pupil of the wired box camera above the aisle. The lower-right portion of the real room should still show the empty chair. On glass, keep the remembered movement legible before anything crosses behind the dispatcher. Leave a strip of open desk or floor beside the wet shoulder. Preserve the shadow inside the hood and reserve a direct look from the other dispatcher for the door.

Keep the other dispatcher confined to impossible views. Identify her by the headset, collar and chart before showing her eyes. In the silent pose she reaches the earpiece at 2.05 seconds and turns between 2.15 and 3.38. In the voiced encounter the mixer drives her shoulder, head and hand. The palm closes over the microphone between 1.116 and 1.592 seconds. Looking away leaves the real chair empty. Returning to the lens cannot restart the performance.

See the [station rebuild and inspection guide](tools/station/README.md) and [renderer measurements](docs/qa/performance.md).
