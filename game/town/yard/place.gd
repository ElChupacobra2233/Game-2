extends "res://town/blank/stand_in.gd"
## Stands in for the ground round the station and the medics' shed until it is built. Replace this file.

func tasks() -> Array:
	return [
		{"called":"yard_called","done":"yard_done","there":"yard_ring","steps":[
			{"id":"booth","name":"Call box","goal":"Answer the call box.","say":"yard_lift","hints":["yard_ring_1","yard_ring_2","yard_ring_3"],"clack":0},
			{"id":"look_window","name":"Your window","goal":"Look at your window.","say":"yard_seen","clack":0},
			{"id":"coin","name":"Coin return","goal":"Try the coin return.","say":"yard_keys","hints":["yard_keys_1","yard_keys_2","yard_keys_3"],"clack":0,"flag":"truck_key"}]},
		{"called":"motel_called","done":"bottle_taken","steps":[
			{"id":"bottle_1","name":"Oxygen bottle","goal":"Take a full bottle from the shed.","say":"shed_empty","hints":["shed_1","shed_2","shed_3"],"clack":0},
			{"id":"bottle_2","name":"Oxygen bottle","goal":"Take a full bottle from the shed.","hints":["shed_1","shed_2","shed_3"],"clack":0}]}
	]

func ways_out() -> Dictionary:
	return {
		"yard>station":"Back to the station",
		"yard>ride":"The truck"
	}
