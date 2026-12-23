extends "res://town/blank/stand_in.gd"
## Stands in for the last house on West Bench until it is built. Replace this file.

func tasks() -> Array:
	return [
		{"called":"house_called","done":"house_done","person":"alice","steps":[
			{"id":"screen","name":"Screen door","goal":"Get into the house.","hints":["house_there_1","house_there_2","house_there_3"]},
			{"id":"landing","name":"Her door","goal":"Go up to Alice.","say":"house_knob","hints":["house_there_1","house_there_2","house_there_3"]},
			{"id":"chart","name":"Chart on the icebox","goal":"Find out what she takes at ten.","say":"house_prove","hints":["house_prove_1","house_prove_2","house_prove_3"]},
			{"id":"pill","name":"Half a white one","goal":"Bring Alice what she takes at ten.","say":"house_half","hints":["house_prove_1","house_prove_2","house_prove_3"]},
			{"id":"curtain","name":"Left curtain","goal":"Look behind the curtain in the parlor.","say":"house_boots","hints":["house_curtain_1","house_curtain_2","house_curtain_3"]},
			{"id":"alice","name":"Alice","goal":"Bring her down.","say":"house_open"}]}
	]

func ways_out() -> Dictionary:
	return {
		"house>ride":"The truck"
	}

func shut() -> String: return "Nobody comes to the door."
