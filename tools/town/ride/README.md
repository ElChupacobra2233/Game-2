# The ride

The truck and the ring road. Code in `game/town/ride/`, sounds in `game/sound/town/ride/`.

| File | What it does |
| --- | --- |
| `road.py` | writes the ring after `game/art/map.png` |
| `drive.gd` | the truck on its line: pedal, crossings, halts, water, and `guide()`, the way to any place |
| `place.gd` | the place of the town: hints, people aboard, doors, sounds |
| `roadside.gd` | roads, crossings, signs, floods, houses, poles, lamps, on the open-air kit |
| `air.gd` | the kit with trees that keep off every road and no rain in the cab |
| `cab.gd`, `cab/` | the cab and its glass; the model comes from `cab.py` |

## Commands

    tools/town/ride/ride.sh "yard>ride" "to school" "shot there"	# commands: top of ride.gd
    SCREENS="60 61 62 63" WALK_SIZE=800x450 tools/town/ride/all.sh	# seven drives and the rules, needs those X displays
    python tools/town/ride/cab.py [draft]	# numpy, scipy, Pillow, embreex
    python tools/town/ride/sounds.py

`drive_test.gd` asks for the way from every road to every goal with every state of the closed roads, and drives a part of them.

## Cost

Measured with `cost`: 113,000 to 127,000 triangles, 32 to 89 draws, 253 MB of video memory with everything of the tool. A new piece of road is laid over several frames; before that the longest took 17 ms on this machine. The time after the change was not measured.

## Limits

- Everything was run on a software renderer. Nobody has driven it on a real graphics card or by hand.
- Nobody has listened to the sounds.
- The mirrors show a painted night, not what is behind.
- The cab follows `car_truck.glb` in seats, windows, racks and colour. Its roof is about 11 cm higher.
- The people come from `game/town/people/` and are plain shapes there for now. In the cab `cab/rider.gdshader` lights them, because the lamps of the town know nothing of the dials.
- The picking ladder stands one tree nearer on every trip from our lot, up to the sixth. On the first it is hardly to be seen. The tool moves it with `trip N`; six real trips in a row were not driven.
- The low beam leaves a white spot on the lowest board of a barricade right before the truck.

`real.sh` plays the real night.gd to the walk home and really drives every road: eleven
drives, a load in the middle of each, one on the walk. What happens inside the places is
only reported as done. About five minutes, `real.gd` says what it checks.
What was heard (hear.gd, two drives, 2:40): no silence, no click, voices at least 14.6 dB above engine and rain, his knock at least .20 s from every turn of the wipers. The "loops" hear.py names are multiples of half a stroke: the wipers.

The first drive: she rolls to the way out by herself, blinks where it goes and takes that
way unless the driver looks into another road. Holding the one key leads to the school.
Every later drive stops at a crossing until somebody looks. `first.txt` checks it.
June has called: the river takes the truck before the old exchange, `drown.txt`.
