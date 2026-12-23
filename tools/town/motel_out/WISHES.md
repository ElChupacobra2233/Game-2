# Wishes of the motel builder

1. `game/town/place.gd`, line 12: `SURFACES` lacks the new steps of `out_there.gd` (`grating`, `planks`, `concrete`,
   `boards`, `stairs`, `deep`), so `surface(body,"grating")` reports an error. The motel sets the meta itself.
2. Room six, state "gone": the cover, the tray and the front of the made bed are black although the wall lamp hangs
   right over them. In the flashlight they are there and good. The traced light seems to miss them (`light_gone/`).
3. Room six, optional: `lamp(level)` for the wall lamp alone. The motel turns down the whole of group 0 when the door
   opens, and the pilot flame and the window go down with it.
