# Emergency database

**Puzzle spoilers.** Times use the station's 24-hour clock. The [map](game/art/map.png), [directory](game/art/directory.png) and [register](game/art/archive.png) carry the player's evidence.

| Red line | Stamp | Evidence | Intervention and consequence |
| --- | --- | --- | --- |
| 00:03 · Bus 7 | 00:12 | Rail bell, double fire siren, apple packing. Cider is the only matching crossing. Quarry is closed. | Call Cal at 2174 to warn him or direct him onto the Ridge. For an escort, pin Cider on the map and call Vega on 155.7 by 00:10. He needs two minutes. A safe bus blocks the one-lane cut. A Quarry diversion leaves him on the low road until corrected. |
| 00:09 · Medic 3 | 00:18 | Room 6 at the Pine Rest needs oxygen. The map shows a six-minute pipe catwalk from Fire 2. Lenora and Ora can confirm foot access. | Dispatch Fire 2 at 154.3 by 00:12. If the Ridge is free, Lenora at 3103 can drive it in five minutes if sent by 00:13. A later bus diversion can defeat that plan. At 00:12 the East Ridge clinic van arrives. If necessary, authorize Ora on 6211 to open the motel to the clinic by 00:16:30. This takes the last beds from the children. |
| 00:18:30 · Old exchange | 00:27:30 | A rising hum, a live switch and a shared feed. The directory and Tess explain the breaker. | Send a free deputy by 00:23:30 or a free fire crew by 00:22:30. Otherwise leave the breaker off through the switch. Local communications stay on battery. The valley transfers to board 0009. |
| 00:28 · Dispatch | 00:37 | The caller's voice, the bolt, the glass, the 1965 report and the old test circuit after 00:03. | Inspect the peephole. Hold, open or request a readback if both historical clues were found. |

The last map pin is the point sent to Vega. A misplaced pin elicits a correction and does not spend the cruiser. The optional payphone call to 0188 after diverting the bus preserves a voice from the overwritten emergency.

## Demo outcomes

| ID | Conditions |
| --- | --- |
| `relief` | Open the door. |
| `first_entry` | Obtain both clues, save everyone and request the first entry. |
| `roll_call` | Request the first entry after any death. |
| `low_water` | Hold after losing the bus. |
| `carbon` | Hold after saving the bus but losing Amos or Tess. |
| `no_carrier` | Hold after saving everyone while the valley was transferred. |
| `folding_chairs` | Hold after saving everyone with the clinic and keeping the tower online at transfer time. |
| `nine_minutes` | Hold after saving everyone with the tower online at transfer time and the motel still open to the children. |

## Authoring

Each scene in `game/sim/lines.json` is an ordered array of speaker and caption pairs with optional sound cues. The voice file key is the scene name followed by an underscore and its zero-based line index. A blank speaker indicates a sound caption. Preserve stable line indices for existing takes. Regenerate changed takes through `tools/audio/`.

When adding an incident, define its forecast and stamp in the shift model, add each crossed threshold to the event index, supply the initial and revised scenes, and expose choices through the appropriate equipment. Include an in-world source for every clue. Test a clean solution, a late response, a busy unit, a changed recording and a restore during the decision.

After editing, run `godot --headless --path game --script res://tests/shift_authoring.gd`. This visits choices and outgoing numbers from representative shift snapshots and checks the accessible paper clues. A scene without an observed route fails the check. Extend the test with a reachable play sequence before committing new dialogue. It checks scene emissions, while `tools/audio/test_audio.gd` checks the rendered audio and subtitle timing.
