# The sheriff's cells in metres

Local coordinates of the place: +x east, -z north, y up. Numbers here and in `game/town/cells/place.gd` agree. Change both together.

| Part | Where |
|---|---|
| Lot | gravel, top y -.16, x -6..8.7, z .3..9. East side strip and back yard x 3.3..8.7 and 1.9..8.7 down to z -14 |
| Front wall | outer face z .30, inner face z 0, x -3.3..3.3, y -.2..3.0, flat roof with parapet to 3.35 |
| Front door | opening x .95..1.95, y 0..2.12. Hinge at (1.95,0,.26), opens outwards |
| Slab before the door | x .5..2.4, z .3..1.6, top y 0 |
| Blue lamp | (1.45,2.62,.50) |
| Office | x -3..3, z -5..0, floor y 0, ceiling y 2.8 |
| Counter | x -3..0.9, z -2.03..-1.47, top 1.06. The public passes east of it |
| Desk | centre (-.3,-3.55), 1.5 by .75, top .76. The radio stands on it at (-.3,.76,-3.6) |
| Side table | centre (-2.68,-3.05), .6 by 1.1, top .9, burner plate and coffee at (-2.68,.9,-3.0) |
| Gun rack | on the east wall, x 2.74..2.98, y .7..2.0, z -4.0..-2.8. Empty |
| Key board | on the north wall, centre (.75,1.45,-4.97), .86 by .50. Six hooks at x .42+.133 i, y 1.50, z -4.92 |
| Gate opening | in the north wall, x -1.9..-.95, y 0..2.1, wall from z -5 to -5.25 |
| Gate | hinge (-1.87,0,-5.12), closed it reaches .92 towards +x, opens north against the west wall |
| Landing and stair | x -2.1..-.7. Landing to z -5.65, then five treads of 28 cm, each 16 cm lower, down to y -.96 |
| Corridor | x -2.1..-.7, z -7.05..-14.55, floor y -.96, ceiling y 1.45 |
| Ceiling over the stair | y 2.4 to z -6.5, there a drop to 1.45 |
| Cells | middles z -8.35 -10.8 -13.25, each 2.30 wide between walls of 15 cm, x -.7..1.6 |
| Bars | plane x -.7. Standing part z+.42 with a width of 1.56, door opening .86 wide at z -.75 |
| Cell doors | plane x -.62, hang on a rail above, roll .86 towards +z |
| Bunks | along the east wall, centre (1.22, top -.47, z), .74 by 1.95 |
| Pipe | x -2.04, y .72, radius .03, z -7.1..-14.5 |
| Talking box | west wall, centre (-2.06,.32,-8.2), .22 by .30 |
| Release | end wall, square stub 18 mm at (-1.4,.36,-14.47), plate EMERGENCY RELEASE, ALL CELLS 30 cm above it |
| Lamp of the corridor | caged bulkhead lamp under the ceiling (-1.4,1.32,-9.6), warm, on battery |
| River | y -.935 -.785 -.625 -.465 -.385 |
| Pickup | origin (4.7,-.16,-8.6) on the ground, nose to the north, bed to the south: bed x +-.95, z +.6..+2.6 |

## Models

Python with `build/venv/bin/python`. Shapes come from `tools/station/hall_shapes.py`, fasteners from `tools/station/hall_set.py` (`Fixture(name).add(stock, meshes...)`, `screw`, `rivet`, `fix`, `knuckle`, `louvres`). Everything still is modelled where it stands. A part that moves is modelled round its own origin, the point given above. Each file writes one GLB of nodes `fixture__stock` with `hall_set.export()`. COLOR_0 holds shelter in rgb and exposure of edges in alpha. Textures come from finishes laid in metres, so UVs are only for prints.

Stocks, and nothing else: `block` painted block wall, `concrete` floor and stair, `slab` ceiling, `bars` painted cell steel, `iron` bare black iron, `zinc`, `steel` worn bright steel, `brass`, `enamel` gray equipment paint, `oak`, `pine`, `lino`, `plaster`, `brick`, `gravel`, `tar`, `canvas`, `wool`, `ticking`, `rubber`, `porcelain`, `glass`, `glow`, `prints`, `chalk`, `copper`, `lead`, `carpaint`, `chrome`, `cloth`, `skin`.
