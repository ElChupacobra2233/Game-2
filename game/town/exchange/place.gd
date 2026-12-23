extends "res://town/blank/stand_in.gd"
## Stands in for the old exchange until it is built. Replace this file.

func tasks() -> Array:
	return [
		{"called":"exchange_called","done":"exchange_done","steps":[
			{"id":"headset","name":"Headset","goal":"Put the headset on.","hints":["exchange_1","exchange_2","exchange_3"]},
			{"id":"line_1","name":"Line 1","goal":"Clear the six in the order received.","say":"line_tomas","hints":["exchange_1","exchange_2","exchange_3"],"clack":0},
			{"id":"line_2","name":"Line 2","goal":"Clear the six in the order received.","say":"line_pete","hints":["exchange_1","exchange_2","exchange_3"],"clack":0},
			{"id":"line_3","name":"Line 3","goal":"Clear the six in the order received.","say":"line_wesley","hints":["exchange_1","exchange_2","exchange_3"],"clack":0},
			{"id":"line_4","name":"Line 4","goal":"Clear the six in the order received.","say":"line_joe","hints":["exchange_1","exchange_2","exchange_3"],"clack":0},
			{"id":"line_5","name":"Line 5","goal":"Clear the six in the order received.","say":"line_manny","hints":["exchange_1","exchange_2","exchange_3"],"clack":0},
			{"id":"line_6","name":"Line 6","goal":"Clear the six in the order received.","say":"line_glen","hints":["exchange_1","exchange_2","exchange_3"],"clack":0},
			{"id":"seven","name":"Line 7","goal":"Answer the seventh.","say":"line_seven"},
			{"id":"sirens","name":"All valley","goal":"Turn the key.","say":"exchange_sirens"}]}
	]

func ways_out() -> Dictionary:
	return {
		"exchange>poles":"Walk home",
		"exchange>ride":"The truck"
	}

func shut() -> String: return "The doors are locked."
