# Wishes of the cells to files that belong to others

1. `game/dispatcher.gd`: slower in deep water. `var wade := 0.` (0 dry, 1 to the knees), set by the place in `frame()`, and in `_physics_process` `var pace := (HURRY if hurrying and stride==1. else SPEED)*lerpf(1.,.62,wade)`.
2. The ride: somebody who is in `state.aboard` sits beside the player. Dell is not seen getting in: he waits at his pickup until the player leaves by `cells>ride`.
