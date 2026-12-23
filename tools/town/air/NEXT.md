# Outdoors, where to go on

What is there and how to call it stands in README.md. This is what is missing, the most visible first. Try new things in a copy of `game/` and look at it with `LOOK_GAME=copy/game tools/town/air/look.sh ...`: nine places run from the files here.

## Missing

1. **Trees within reach of the player.** `air.tree` and `air.timber` stand on plates that turn to the eye. From twelve metres on they are a wood, at four metres in the flashlight a fir is a flat picture. Wanted: three firs or pines of different age, one or two bare alders, ferns and tufts of grass as models, on `air/needles.gdshader`, which is written and has never been seen. `tools/storm/land/` has the branches that the plates were baked from.
2. **Light in the air.** The beam of the flashlight is faint in thin haze. A parked car (`air.car_lamps`) has halos and lights the road, but no beams: `_beam()` in `open_air.gd` can draw them for a lamp of `town_lamps`, two more blended draws for each car.
3. **The ground at the feet** without a flashlight is nearly black, and a mud bank has too little shape.
4. **A mile marker** and a county car in `sample_road`.
5. **Fresh eyes.** Nobody who did not build it has written down the ten worst things of a set of pictures at 1600 x 900 yet.

## Measured

`sample_road`, 120 metres with everything in it: 57 to 60 draws, 36,000 to 41,000 triangles, built in 1.5 to 3 s on a busy machine. Textures 186 MB, of which 35 MB are ours (two ground stacks 22, signs and wood 11, noise 1.4). The rest are plates and sky of `game/storm/`, which come without VRAM compression: `land_timber`, `land_valley` and `land_sky` 22 MB each, `land_brush` 11. With BC7 they would be a quarter. They belong to the storm, and the window of the station uses them too, so nobody has changed that yet.

## Written, never seen in a picture

`glass`, `needles`, `air.ground` with three sheets of its own, `air.roof`, `road.follow` (a road that is laid while the car drives), a road that meets a road, the walk through `sample_road` with `tools/town/walk.sh`. `tools/kit/shade.py` was only tried on a box, on a car of 160,000 triangles and on one sheet: `@` places, `--with` and several lamps in one group are untried, and no result has been looked at inside Godot.
