# Next in the yard

1. The hub's builder takes over the figure in the chair (`People.cardigan`). Until then the stand-in in `sitter.gd` stays. The line for `storm.tonight()` goes to the host's builder.
2. Twelve more pictures at 1600 x 900, a second pair of eyes that has not seen any of it, budgets into README.md.
3. Somebody has to listen: rain, box, pipe against his voice, bell, siren and crash.
4. The lower south step is a slab without a shadow under it, seen from the west.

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
