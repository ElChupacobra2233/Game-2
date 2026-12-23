# The hub: what the new night brings into the station

`game/town/hub/hub.gd` is built by `game/town/host.gd`. `build(station)` once, `sync(state)` after every change
of the story, `frame(dt)`, `use(id)`. It shows what the state says and decides nothing.

| file | what |
|---|---|
| `hub.gd` | desk, hooks by the hall, corkboard, finishes and shadow cards |
| `sheet.gd` | the night sheet, written in the player's hand |
| `waiting.gd` | the line room: two cots, one more person after every trip, the wool in the gap |
| `ending.gd` | pipe, cord 0009, gray morning |
| `south.gd` | the south door standing open. The shut leaf is cut out of the station's meshes while it does |

Rebuild (one after the other, both need the whole machine):

	python3 tools/town/hub/papers.py
	python3 tools/town/hub/things.py
	godot --headless --path game --import

Pictures in the running game: `tools/town/hub/view.sh start`, wait for READY in `build/hub/view.log`, then orders
as listed in `view.gd`. `stages.gd` names the moments of the night. `night`, `do`, `act` and `until` play the real story.
