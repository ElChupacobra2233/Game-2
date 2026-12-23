extends "res://town/blank/stand_in.gd"
## Stands in for the walkway and the Pine Rest until it is built. Replace this file.

func tasks() -> Array:
	return [
		{"called":"motel_called","done":"motel_done","there":"catwalk_there","person":"ora","steps":[
			{"id":"plank","name":"Loose plank","goal":"Get the bottle over the gap.","hints":["catwalk_1","catwalk_2","catwalk_3"]},
			{"id":"key9","name":"Key with a nine","goal":"Find the key to room six.","hints":["court_1","court_2","court_3"]},
			{"id":"old_valve","name":"Old valve","goal":"Change the oxygen bottle.","hints":["six_1","six_2","six_3"]},
			{"id":"new_valve","name":"New valve","goal":"Open the new bottle.","hints":["six_1","six_2","six_3"]},
			{"id":"phone6","name":"Room telephone","goal":"Answer the telephone.","say":"six_phone"},
			{"id":"ladder","name":"Ladder","goal":"Hold the ladder for Ora.","say":"six_empty"}]}
	]

func ways_out() -> Dictionary:
	return {
		"motel>ride":"The truck"
	}

func shut() -> String: return "The walkway is chained off."
