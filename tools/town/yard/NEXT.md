# Next in the yard

1. The woman in the window (`sitter.gd`, `world/relief.gd`) stays: she wears the headset, and her hand goes up to it. `People.cardigan` "desk" can do neither.
2. Twelve more pictures at 1600 x 900, a second pair of eyes that has not seen any of it, budgets into README.md.
3. Somebody has to listen: rain, box, pipe against his voice, bell, siren and crash.
4. Drops on the glass of the booth are all of one kind, and the panes on the left read as wood from the door.
5. The shed is the tidiest room of the night. The body of the truck shows no beads and no runs.

## Checked

Merged with d60fb1d. `tools/qa/verify.sh` with `HWH_OLD_NIGHTS=1`: 231 of 231 stages pass. `tools/town/qa/run.py`: 9 of
10, `engine` asks `town/story.gd` for `_step`, which only `town/night.gd` has. Whole new night with the real yard and gray
rooms (`bot.sh`): shut, open and out play to the title without a fault.
A whole night with a save and a load at every step (`SAVES=1 ENDING=out`) passes too. After that came: the chair in the window
(`sitter.gd` SHOWN, LIFT), the pipe that follows the common one, `storm.tonight()`. They have been through the walks, `whole.gd`
(20 checks), `test_storm` and `test_far_side`, not through `verify.sh`.

After the new order of the opening (911171c): the county truck stands in the west lot in this night (`storm/car_truck.gd` LOT,
`storm.gd _park`), with her parking lights on, in sight of the south steps. The old night keeps her where she was. The chair in the
window has its back to the glass until he says so, and comes round while she looks (`sitter.gd turned`, ROUND). The lamps of the yard
sink by two fifths as long as she has the receiver (`hush`). Painted way and kerb show through the water (`night_water.gdshader
footway`). The key hangs out of the coin return. Checked: the walks, `whole.gd` (23 checks), `test_storm`, `test_far_side`, one whole
night with the ending out. Not through `verify.sh`.

Merged with 6ca24b1: the yard has no bell of its own any more, it only says where the booth is (`mouth("booth",at)`). `box_ring` and
`box_ring_near` are left over in `game/sound/town/yard`. The key can be taken as soon as the receiver is lifted. Checked:
`tools/town/qa/run.py` 9 of 10 (`notes`: two `.uid` files missing in game/desk), the walks, `whole.gd` (25 checks), and the bot with
the ending out, which ran before the change to the key.

Second round, after 0593503. A pair of eyes that had never seen the yard looked at 39 pictures of it. Changed after that: whoever comes
out looks west, at the truck and her lamp, and no longer at the locked gate (`place.gd enter`). The chair in the window is nearer to the
glass and darker than the map (`sitter.gd` SHOWN, LIFT). The loose pipe hangs askew (`station.gd` LEANS). The key glints without the
flashlight. The shade of the station on the water has a soft edge, and the lamps of the booth no longer end at a line
(`night_water.gdshader behind_station`, `yonder`). The sides of landing and steps have some light (`box_south.gdshader cheek`).
New: wet soles on the landing that go in and do not come out (`prints.gd`), from the lifted receiver until the call of the school.
