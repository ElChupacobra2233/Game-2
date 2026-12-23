# Bellwether Elementary

Plan in metres: `game/town/school/plan.gd`. Rules and state: `game/town/school/place.gd`.

    /tmp/venv/bin/python tools/town/school/prints.py    17 s, everything drawn, painted or printed
    /tmp/venv/bin/python tools/town/school/things.py     6 s, the models
    python3 tools/town/school/sounds.py                   5 s, the sounds
    godot --headless --path game --import
    tools/town/school/check.sh                            4 s, both walks, no pictures
    tools/town/school/sheet.sh shots | shots_owen        10 s, pictures on one sheet in build/town/school/

The Python needs numpy, scipy, pillow, scikit-image, trimesh, embreex and fast-simplification.

## Limits today
- Walls, floors, doors, counter, truck and the whole outside are gray boxes. Light is a stand-in: four engine lamps.
- Finishes of the models are stand-ins too, until the room kit is here.
- The water shivers but does not mirror the room yet.
- Nobody has listened to the sounds. The children's voices are not recorded.
- Saving and loading once moves the player .34 m aside (shared code, reported).
