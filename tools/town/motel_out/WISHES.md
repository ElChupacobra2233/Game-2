# Wishes of the motel builder

1. `game/town/place.gd`, line 12: `SURFACES` lacks the new steps of `out_there.gd` (`grating`, `planks`, `concrete`,
   `boards`, `stairs`, `deep`), so `surface(body,"grating")` reports an error. The motel sets the meta itself.
2. Triangles: the set of room six holds 115,570 of the 160,000 for the whole place (`still` alone 83,656). The motel
   draws it only within 13 m and leaves the court out behind the shut door, but at the open door both are there.
3. `set.glb` and `people.gd`: a fresh reader of the pictures put the people first among ten faults. The seated woman and
   the man in bed look like clay (polygons on the round of the head, no hair, no ears, no creases). Ora's outline has a
   ball for a head: ears, a collar and an uneven stance would do.
4. `light_night/`, group 3: Ora's shadow on the wall right of the door has a hard edge and reads as a hole in the wall.
5. Flashlight at the open sky: a gray oval on the clouds, like a projector. It should end in the rain.
6. `air/meet.gdshaderinc`: a ray that finds nothing copies the sky from the screen, the flashlight's oval with it. The
   motel's river goes round that (`walkway.gd`, `_river()`); other water has it still.
