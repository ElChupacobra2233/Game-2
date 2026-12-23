# Where the room kit stands

Done: the kit as `README.md` tells it, the folded blanket with the cup, and room six of the motel in both
states (`tools/town/motel/README.md`), traced with `--middle`.

## Next, in this order

1. **Light for keeps in room six.** `py tools/kit/light.py motel --state night`, then `--state gone`, both
   without `--middle`. Not run so far. `--middle` took one minute for each state on a quiet machine and five on
   a busy one; this dose costs about ten times as much. No noise can be seen in the pictures as they are.
2. **Picture memory of room six: 75 MB, and the budget is 60 for the whole place** (`py tools/kit/weigh.py motel --all`).
   Both states are loaded from the start, 16 MB each, so that the room can change within one frame. What can
   go next: the tiles of the bathroom wall (2.8), `bedlinen` on the mattress (2.8), a lower `density` (`set.py`).
3. **Figures.** Amos, the woman and Ora only shade the traced light. If the people change their shape much:
   `py tools/town/motel/set.py`, then only `--state night`; `gone` stays valid.
4. **Baked light for Kit's kitchen** has no builder. Ask before you begin it.

## What gives room six away

- Seams of the coat, the curtains and the drape are only drawn by light, there are no stitches.
- The water glass and the spectacles bend nothing that stands behind them.
- The writing on the pad and the dial of the gauge can be read from about 60 cm, not from the door.
- The flashlight throws no light through the lamp shade of the sconce and the curtain.

## How to work beside others

Build, trace and photograph in a copy of your own and take model and light over together, with what lies in
`game/.godot/imported` for them. A light folder belongs to exactly one model. Both carry the
same sign (`MODEL` in `set.gd` and in `numbers.gd`), and `place_light.gd` warns when they differ.
