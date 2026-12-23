extends "res://town/blank/stand_in.gd"
## Stands in for Bellwether Elementary until it is built. Replace this file.

func tasks() -> Array:
	return [
		{"called":"school_called","done":"school_done","there":"school_there","person":"owen","steps":[
			{"id":"kitchen_door","name":"Kitchen door","goal":"Find a way in.","hints":["school_there_1","school_there_2","school_there_3"]},
			{"id":"switch","name":"Gray switch","goal":"Turn the power off.","say":"school_roll","hints":["school_hum_1","school_hum_2","school_hum_3"]},
			{"id":"cupboard","name":"Third cupboard","goal":"Find Owen.","say":"owen_who","hints":["school_find_1","school_find_2","school_find_3"]},
			{"id":"card","name":"Card on the cage","goal":"Find out what his rabbit is called.","say":"owen_ask","hints":["owen_ask_1","owen_ask_2","owen_ask_3"]},
			{"id":"gap","name":"Under his door","goal":"Push the card under his door.","say":"owen_yes","hints":["owen_ask_1","owen_ask_2","owen_ask_3"]},
			{"id":"carry","name":"Owen","goal":"Carry him out.","say":"school_everybody"}]}
	]

func ways_out() -> Dictionary:
	return {
		"school>ride":"The truck"
	}

func shut() -> String: return "The doors are chained."
