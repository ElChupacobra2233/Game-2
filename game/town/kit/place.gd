extends "res://town/blank/stand_in.gd"
## Stands in for Kit's lane and kitchen until it is built. Replace this file.

func tasks() -> Array:
	return [
		{"called":"kit_called","done":"kit_done","person":"lyle","steps":[
			{"id":"car","name":"The car in the river","goal":"Look at the car.","say":"car_near"},
			{"id":"pot3","name":"Third flowerpot","goal":"Find the key to the house.","hints":["kitchen_1","kitchen_2","kitchen_3"]},
			{"id":"stove","name":"Gas stove","goal":"Make some light.","hints":["kitchen_1","kitchen_2","kitchen_3"]},
			{"id":"pad","name":"Pad on the table","goal":"Read the pad.","hints":["kitchen_1","kitchen_2","kitchen_3"]},
			{"id":"cup","name":"Cup","goal":"Find the key to the exchange.","say":"kitchen_out","hints":["kitchen_1","kitchen_2","kitchen_3"],"flag":"exchange_key"},
			{"id":"lyle","name":"The man at the mailbox","goal":"Take the man at the mailbox along.","say":"lyle_lane"}]}
	]

func ways_out() -> Dictionary:
	return {
		"kit>ride":"The truck"
	}

func shut() -> String: return "The gate is chained."
