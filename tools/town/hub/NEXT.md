# Where the hub stands and what comes next

Played: the whole night with tools/town/host/bot.gd, the hub's real things and gray boxes for the places
(HWH_PLAIN_PLACES=1), from the first ring to the ending "shut". Nothing was out of reach, no script error, and
all six next door can be asked with the crosshair. The bot complains that
nobody can read what some of them say: it looks four frames after the key, the caption stands there after about
thirteen (90 ms). Measured for Ora, Sol, Dell and Lyle, all of them are readable.

Seen in pictures: desk with the night sheet alone in the light, flashlight and hand radio from 1.5 m, tap plate
dim red, bolt, Owen's boots, light over the sill, map lamp low and up again, the old nights with their clipboard
and pad, rain on the south pane and on the title, print of the hand, the door standing open, gray morning, the emptied room, the pane from
outside (outside.gd), somebody in the chair seen from the booth,
the hooded people next door from two sides.

Not done or not seen:
1. The figure and its palm on top of the print at "knock" (threshold.gd, viewer order `age 6` showed nobody).
2. The steps of the endings were looked at one by one in stages.gd, not in one go with the real story and a picture.
3. hub.sitter(on) is built, nobody calls it yet: host.gd or the yard, while finale is "outside". It is the
   model "bed" (hair in a knot, collar); "desk" is a bald piece without colours. Seen only from the west, 4 m away.
   From before the north window one might see that there is no face: not looked at, keep the player away or the blind down.
4. The coat is yellow only in the light of her flashlight (south.gd COAT, threshold.gdshader); faint from three metres. Open: the pad "Clear the six.", the chair that is still turning inside.
5. At "dawn" and "kit" Owen and Ora (Sol, if Ora is missing) lie asleep on the cots, the others still sit, turned a little.
6. Sounds of its own: none. Four small ones from next door were written and taken out again unheard (e3e68c8f).
   The knocking gets its way through pipe.along, nobody has listened to it.
7. The seats next door and the colliders of the people were changed after the last run of bot.gd: play it again.
8. The sheet of 1965 for the exchange. Budgets, a test script, a second pair of eyes.

Left open at the stop, line room: at the right a fold of wool still hangs over the edge of the open door leaf (probably
Sol, PLACES in waiting.gd; not found out whose it is). "reload" in the viewer does not take over changes of
waiting.gd: start it again. Sol was moved and the kit's contact cards under the people are hidden, bot.gd has not
been played since, so whether Sol can still be reached with the crosshair is open.

Flashlight on the wall: it is to become the black knurled one from the hand. Node: Hub/HookBoard/Flashlight (hub.gd, where
`torch` is made). The board stands at (1.150,1.47,3.976), turned by PI round y; the flashlight in it at
(-.055,.134,.0465), turned (0,.22,.03) in radians. Its origin is the point where the ring hangs on the hook,
the lens points down (-y). So the new one goes in as a child of HookBoard with the name Flashlight, its lanyard at that origin and
its lens towards -y. hub.gd shows and hides it by that name, the touch body is a separate one and stays.

The seated people next door sit on pine crates ("seat" in things.py).
waiting.gd `_let_down` lets the hems of the seated down to the tiles, so that nobody seems to hang.

Second round: pictures from where the player stands, looked at by somebody who had never seen the place.
- Owen, Sol and Ora asleep are hung new (tools/town/people/make.py): hair, collar and shoulder show.
- tally.gdshader: a finger stroke on the south pane for every row of the night sheet; what belongs to a "lost" row runs down.
  Nobody says anything about it, and nobody should.
- The morning at the windows is fog with poles and trees (fog.gdshader). The one on the south door goes with the shut leaf.
- Rain behind the open door: short, slanted, cold drops, fog in the morning (step.gdshader).
- The light of the heater stands close to the bars, so that its image in the tiles touches the heater.
Said by that second pair of eyes and left: the pale strip of wool covers the C of COMMUNICATIONS at the gap; the flashlight
hardly changes the hall, because all its light is baked; the pane of the open leaf stays night-blue in the morning.

Losing: a row with "lost" says "me" (Caveat, sheet.gd) as soon as it stands there. A cot nobody of `guests` lies on stays folded
with its cup upside down, only `guests` leave a chair and a blanket behind. Stages without, without_all, without_dawn in stages.gd.
The hub draws no cords for single persons, so there is none to hang up for the lost either. The open south door has a touch
body "door" of its own while finale is "opened": the shut leaf that had it is hidden then.
