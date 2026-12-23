# Wishes of the motel builder

1. `game/town/place.gd`, line 12: `SURFACES` lacks the new steps of `out_there.gd` (`grating`, `planks`, `concrete`,
   `boards`, `stairs`, `deep`), so `surface(body,"grating")` reports an error. The motel sets the meta itself.
2. Triangles: the set of room six holds 115,570 of the 160,000 for the whole place (`still` alone 83,656). The motel
   draws it only within 13 m and leaves the court out behind the shut door, but at the open door both are there.
