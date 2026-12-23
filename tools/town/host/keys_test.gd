extends SceneTree
## The small keys stand under the goal line and never on it: while the line comes
## forward, while it goes back into its corner, with one line and with two, with
## the keyboard and with a controller. Needs no station: godot --headless -s this.
const GOALS := ["Answer the phone.","Call Bus 7. The number is in the green book.",
	"Put a pin for each: Alice Dunn, Ora Bell and Dell Haskins. Take a full oxygen bottle from the medics' shed, and then drive to West Bench.",
	"Call him on the radio."]
var wrong := 0
func _init(): run.call_deferred()
func run():
	var hud = load("res://ui/hud.gd").new()
	root.add_child(hud)
	await process_frame
	var nearest := INF
	for pad in [false,true]:
		hud.use_pad = pad
		for stays in [true,false]:
			for goal in GOALS+GOALS:
				for i in 400:
					hud.night_frame(1./60.,{"id":"","word":"","fresh":false,"receiver":"","ringing":"","goal":goal,"keys":["replay","help"],
						"guide":stays,"stay":true,"asked":1. if i>300 and i<340 else 0.,"free":true,"modal":"","answers":{},"picked":-1,
						"speaking":false,"shape":null,"dark":0.})
					if hud.key_row.modulate.a<=.02: continue
					for line in [hud.quiet_goal,hud.front_goal]:
						if line.modulate.a<=.02: continue
						var room: float = hud.key_row.position.y-hud.lines_end(line)
						nearest = minf(nearest,room)
						if room<2.:
							wrong += 1
							if wrong<6: print("FAIL  the keys lie %.0f points into the goal '%s'" % [2.-room,goal.left(40)])
				await process_frame
	print("keys under the goal: nearest %.0f points, %d faults" % [nearest,wrong])
	hud.free()
	quit(1 if wrong else 0)
