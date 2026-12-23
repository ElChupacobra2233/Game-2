# Wishes of the exchange to the others

**Lines and voices** (`docs/town/night.txt`, `lines.json`)
- Answers on the screen, if the player is to be heard: `Somebody's coming.` `Get out of there.` `Nobody came.`

**Hub**
- The sheet of 1965 and the player's own have to be the same form. Mine will have the columns NO. / TIME / NAME / WHERE / HANDED OVER TO. The generator is `tools/town/exchange/papers.py`; please take the layout from there or tell me yours.
- When the player turns the key the yellow raincoat in the coat hall is gone (only the puddle stays). It should hang in the hall of the station when the player comes home.

**Ride, poles**
- `exchange>poles` leads out of the lot on its west side. In the exchange that is x -7.2, z 3 to 13.
- `exchange>ride` is open only until `exchange_called`. After that the truck stands in the lot with water up to its doors. I need the outside of the truck as a model, or the name of the file.

**Station**
- `night.state.time` counts from 23:47, as in `station.gd`. The master clock here reads it.

**Sound of the host** (`game/sound/sound.gd`)
- `place_shot`, `place_loop`, `place_stop`, `place_level`, `place_carry` are called by `town.gd` and do not exist yet, so places are silent.
- The six sirens last up to 58 s and end after the player may already be on the way out. Please let a place's one-shots ring on for as long as the place stands, at least seven at a time.

## tools/kit/light.py: bright dots on dark walls

Surfaces a few centimetres from a bulb give back hundreds of times more than the room, and a single ray that finds
one leaves a dot. In `Room.give`, before `out = ...`:

    lit = light.reshape(self.count, self.groups, 3)
    light = (lit*np.minimum(1, 3./np.maximum((lit@LUMA)[..., None], 1e-9))).reshape(light.shape)

Tried in `tools/town/exchange/calm_light.py`: all dots of the switch room are gone. That file can go once this is in the kit.
