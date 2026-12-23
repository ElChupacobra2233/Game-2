extends "res://town/blank/stand_in.gd"
## Stands in for the truck and the ring road until it is built. Replace this file.

func tasks() -> Array:
	return [
		{"called":"motel_done","done":"sol_done","steps":[
			{"id":"sol","name":"The man under the lamp","goal":"Stop for the man under the lamp.","say":"sol_lamp","clack":0,"person":"sol"}]}
	]

func ways_out() -> Dictionary:
	return {
		"ride>yard":"The station",
		"ride>school":"The school",
		"ride>house":"West Bench",
		"ride>motel":"The Pine Rest",
		"ride>cells":"The sheriff",
		"ride>kit":"Kit's lane",
		"ride>exchange":"The old exchange"
	}
