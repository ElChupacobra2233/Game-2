# Things in the hand: where it stands and what comes next

23 December, 22:12 UTC. What it is for: docs/town/HELD.md. The owner has three pictures and has not answered yet,
so nothing of this is in the game. `game/town/held/.gdignore` keeps the engine out of the folder until the module is there.

## What is done

- Flashlight in the left hand, crooked iron in the right one: models, sheets, both grips (`model.py`, `grasp.py`,
  `hold.py`, `export.py`, the angles in `grasp.json`). The commands stand at the top of `hold.py`. About four minutes in all.
- `test_hold.py`: the fingers are as long as on the red receiver, no skin and no nail lies inside a thing, every
  finger and the thumb touch it. The palm bears on its heel and on the roots of the fingers, between them it is
  hollow by up to 8.2 mm (flashlight) and 7.6 mm (iron), where nobody can look.
- `scene/`: the south hall with the hands in it, for pictures of a grip. The settings in `work.gd` are the ones of the
  pictures: `hook` is the grip of picture c5 (back of the hand, thumb over the front), `bar` the other one.

## What is not

- `knife` and `axe` have grips in `grasp.py` that were never run and no models.
- The module itself, `game/town/held/held.gd`, with its light in room, hall, yard and places.
