# Outdoors, where to go on

What is there and how to call it stands in README.md. This is what is missing, the most visible first. Try new things in a copy of `game/` and look at it with `LOOK_GAME=copy/game tools/town/air/look.sh ...`: nine places run from the files here.

## Missing

1. **The ground at the feet** without a flashlight is nearly black.
2. **The lip of a cut.** Torn sod with roots hangs over it (`sod` in `trees.glb`), but from the road one hardly sees it. The face below is smooth mud: it wants stones that stick out, and a few roots.
3. **Trees from twelve metres on are plates** that turn to the eye. Their stems have bark now. A wide cedar or hemlock in the middle of the beam still shows that it is flat.
4. **Black dots in a crown** in the middle of the beam, one pixel each: the shadow of the flashlight is coarser than the needles it falls on.
5. **Water runs on alders** are painted, but only seen from close up.
6. **Fresh eyes.** The lead has looked at several rounds of pictures. Nobody who did not build it has written down the ten worst things of a set at 1600 x 900 yet.

## Measured

`sample_road`, 120 metres with everything in it, seen with the flashlight from five spots: 93 to 147 draws and 100,000 to 132,000 triangles. While all trees were plates it was 40 to 60 and 36,000 to 41,000. 30 MB on the graphics card beside what the game holds anyway (`tools/town/qa/video.gd`), 60 are allowed. Built in 1.9 to 4.5 s on a busy machine. The time of a frame was never measured: this machine draws without a graphics card.

## Written, never seen in a picture

`air.ground` with three sheets of its own, `air.roof`, `road.follow` (a road that is laid while the car drives), a road that meets a road, the walk through `sample_road` with `tools/town/walk.sh`. `tools/kit/shade.py` was only tried on a box, on a car of 160,000 triangles and on one sheet: `@` places, `--with` and several lamps in one group are untried, and no result has been looked at inside Godot.
