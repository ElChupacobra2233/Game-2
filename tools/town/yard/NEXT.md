# Next in the yard

1. `sitter.gd`: `People.cardigan(self, at, turn, {"on":"desk"})` as soon as she has her cloth.
2. Twelve more pictures at 1600 x 900, a second pair of eyes that has not seen any of it, budgets into README.md.
3. Somebody has to listen: rain, box, pipe against his voice, bell, siren and crash.
4. The open shed door cannot be shut again (`place.gd _leaves()` takes its collider away).
5. The lower south step is a slab without a shadow under it, seen from the west.
6. The bottle out in the dark is nearly invisible without the flashlight.

## Checked

`tools/qa/verify.sh` with `HWH_OLD_NIGHTS=1` on af2308f: 230 of 231 stages pass. `rehearsal` fails because
the shaders of the town are not drawn before the title; `game/town/warm.gd` is to answer that. Nothing in
`game/storm` failed. Later changes there (the shed's own door, the glare of the flashlight, the rim of the
water at the legs) have only been through `test_storm.gd` and the walks, so run it once more at the end.
