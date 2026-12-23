# The walk home

190 metres of flooded road from the old exchange to the station. Code in `game/town/poles/`, sounds in `game/sound/town/poles/`.

At every pole he reads one scene of `night.roll()`. When it has been answered the lamp on that pole goes out and the wires hum less. With fewer than six people the first poles are dark from the start, so that "And you?" always comes at the last pole. Then the answer `here` is on the screen and plays `walk_here`; after it the wires are silent. Whoever walks on without an answer is not held up.

    tools/town/walk.sh "exchange>poles" --script=$PWD/tools/town/poles/walk.txt	# with save and load, about 40 s
    python tools/town/poles/sounds.py

Cost, measured with `cost`: 49,000 triangles of 160,000, 25 to 90 draws, 186 MB of video memory with everything of the tool.

## Limits

- Run on a software renderer only. Nobody has listened to the sounds.
- The tool has no `night.roll()` and always reads all six names. Shorter lists and the real story were not tried.
- Station and exchange are outlines made here, not the models of the yard and of the exchange.
- `wade_1..4` are no longer used, the shared steps in water took their place.
