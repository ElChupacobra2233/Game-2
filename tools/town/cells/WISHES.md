# Wishes of the cells to files that belong to others

1. `game/world/fixtures.gd` `_hit()` (and `_soft()`, `_ramp()`, `_solid()` in `game/town/place.gd`): set `body.position` **before** `parent.add_child(body)`. Now a new box stands at the origin of its parent for one physics frame. A save loaded within the size of the ground box round the middle of a place lifts the player by half its thickness. Shown by `walk.sh ride>cells "at 4.4,-.15,3" "wait 1" save load`: saved at y -.16, back at y .16. `game/town/cells/place.gd` has its own `_hit` until then. `_ramp` turns its body after adding it and needs the same care.
2. `tools/town/walk.gd`, class `Stub`: `func board(who: String) -> void: state.get_or_add("aboard",[]).append(who)`. Until then the cells ask `has_method`.
3. `game/dispatcher.gd`: slower in deep water. `var wade := 0.` (0 dry, 1 to the knees), set by the place in `frame()`, and in `_physics_process` `var pace := (HURRY if hurrying and stride==1. else SPEED)*lerpf(1.,.62,wade)`.
4. The ride: somebody who is in `state.aboard` sits beside the player. Dell is not seen getting in: he waits at his pickup until the player leaves by `cells>ride`.
