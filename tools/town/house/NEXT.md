# What comes next in Alice Dunn's house

1. Final light, once, before the last commit: `light.py house` and `light.py house --state b` without `--draft`.
2. Triangles are within 160,000 wherever `cost.txt` and the walks have asked: just under 160,000 at the open screen door, about 157,000 in the kitchen, 128,929 in the yard. The return visit has not been measured again.
3. Pictures in memory: the tool shows up to 377 MB with everything of its own. 60 are allowed. Measure what is ours, then halve `boards` and the light sheet.
4. `solve.gd` tells the bot how Alice is brought out. `whole.py open` passes with the real house on 6ca24b1, the other eight places gray. The endings shut and out and `--saves` have not been played with it.
5. Return visit: the river is in the house (`_rise()`), the sofa lifts, her window is dark. The oil lamp in the kitchen still burns. The door stays shut, all of it is seen through the screen.
6. Wall telephone and the steps and rain from `game/town/people/` and `game/sound/town/common/`. The hem is taken over, with a dye of our own.
7. Look: the clapboard by torch is plain and gray, the corner left of the left curtain is black without the torch.
8. Twenty pictures at 1600x900, a second pair of eyes, somebody who listens to the sounds.

## Open after the round of the four moments
- `hear.sh` hears the spoken lines, the rain and the echo, not the sounds that `place.gd` plays. Nobody has listened to those yet.
- `wrong.txt` leaves by the back door. Nobody can climb out of the window.
- The real night: `tools/town/house/real.sh` plays the house with `night.gd`, Alice before Ora and after, `walk.txt` and `wrong.txt` each, from the arrival to the truck and home to the sheet. All four pass. It has the place, the story and the saves, not `main.gd` with its menus and its sound.
- What `hear.sh` still finds is not from the house. The list for the sound builder: `tools/town/house/heard.txt`.

## Losing Alice
- A minute: the whole pill, the yellow one (both by the story), and going back up past the fifth step once she has set out. Asking again at her door is free (docs/town/HUNT.md, goals_a-6), and so is going up to look before she has set out.
- `ninth.txt` shows what is left (start with --flags=house_called,house_done,house_lost). `solve.gd` has `wrong()`. `whole.py shut --lose house` passes.
- Weak: the bot only knows the yellow pill; the stair is counted in the real night by `slips.txt` with `real.gd`. No bolt is to be seen on her door.

## Second look, 24 December
A reader who had never seen the house named the ten worst things from pictures. Repaired:
- The orange spot by the telephone, and streaks on the ceiling and over the icebox: burner and flame of the oil lamp stand millimetres from the light source, were lit 700 times too strongly, and one ray that met them by chance burnt a spot into a wall. They are the fixture `burner` now and throw nothing back in the trace.
- Clapboard: a board was missing under the side window, the laps did not show, the grain was smeared.
- The opening at the stair has a casing. Alice is a nightgown to the shin, bare ankles and slippers.
- The telephone comes from `tools/town/people/phone.py`: dial with holes, coiled cord. The receiver throws no traced shadow, so none stays behind.
- The parlor without the flashlight has a weak cold pane under its ceiling (`plan.py`).
- New: once the player has read who he is and gone back down, a kitchen chair stands beside her door, turned to it. Nobody ever says anything about it. Key `seat` in the save, false when it is missing.
Still weak:
- From the kitchen the wait for Alice shows mostly a wall. One has to step into the parlor to see where she comes down.
- Waiting at the foot of the stair she does not come; the goal names the parlor and her wood creaks after six seconds, then every fifteen.
- The gap of her door reads as a black stripe. The chart on the icebox burns out in the middle of the beam.
- The toes are small and dark without the flashlight.
- The light is still a draft trace.
- The numbers of triangles come from `cost.txt`. The open screen door is the tightest place: every new thing in the kitchen has to be paid for there.

## The knife, 24 December
Played by `knife.gd` with real clicks, by `whole.py` both ways, and looked at in 1920x1080. The house without it is the same to the pixel.
- Until `game/town/held/knife.res` is there the crooked iron stands in: twice as long, 48,284 triangles. With the drawer open the tightest view has 147,894 without it, so the knife that lies there may have 12,000.
- `drawer.json` keeps how everything fell into the drawer. After `knife.py --settle` the last printed line belongs into `IN_DRAWER` of `place.gd`.
- In the light of the oil lamp the pull is hardly to be seen; the flashlight finds it at once. The crumbs are small from standing height.
- After the cut the two halves lie on the board for not quite a second, about twelve pixels wide in 1920x1080. At the moment of the press the hook of the iron covers the tablet; to be looked at again with the real knife.
- `knife_look.gd` draws the pictures: open_torch, open, taken, on_board, landing_torch, press, cut and the others named at its top.
- Nobody has listened to the new sounds.
