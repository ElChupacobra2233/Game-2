extends "res://town/blank/stand_in.gd"
## Stands in for the sheriff's cells until it is built. Replace this file.

func tasks() -> Array:
	return [
		{"called":"cells_called","done":"cells_done","person":"dell","steps":[
			{"id":"gate","name":"Gate","goal":"Open the gate to the cells.","say":"cells_there","hints":["cells_gate_1","cells_gate_2","cells_gate_3"]},
			{"id":"dell","name":"Cell two","goal":"Get Dell out of cell two.","say":"cells_lock","hints":["cells_release_1","cells_release_2","cells_release_3"]},
			{"id":"iron","name":"Iron at the front door","goal":"Find a handle for the release.","hints":["cells_release_1","cells_release_2","cells_release_3"]},
			{"id":"release","name":"Emergency release","goal":"Open the cells.","say":"cells_three","hints":["cells_release_1","cells_release_2","cells_release_3"]},
			{"id":"three","name":"Cell three","goal":"Look into cell three.","say":"vega_three"},
			{"id":"cable","name":"Reel of cable","goal":"Take the end of the cable.","say":"cells_cable"}]}
	]

func ways_out() -> Dictionary:
	return {
		"cells>ride":"The truck"
	}

func shut() -> String: return "The office is locked."
