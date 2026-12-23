extends "res://town/blank/stand_in.gd"
## Stands in for the walk home along the telephone poles until it is built. Replace this file.

func tasks() -> Array:
	return [
		{"called":"exchange_done","done":"poles_done","steps":[
			{"id":"names","name":"The radio","goal":"Walk home.","say":"walk_names","clack":0},
			{"id":"here","name":"Say here","goal":"Answer him.","say":"walk_here","clack":0}]}
	]

func ways_out() -> Dictionary:
	return {
		"poles>yard":"The station"
	}
