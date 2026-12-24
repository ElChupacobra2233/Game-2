extends SceneTree
## The small keys stand under the goal line and never on it: while the line comes
## forward, while it goes back into its corner, with one line and with two, with
## the keyboard and with a controller. Beside an open map all of it has to fit into
## the strip that is free there. Needs no station: godot --headless -s this.
const GOALS := ["Answer the phone.","Call Bus 7. The number is in the green book.",
	"Put a pin for each: Alice Dunn, Ora Bell and Dell Haskins. Take a full oxygen bottle from the medics' shed, and then drive to West Bench.",
	"Call him on the radio.",
	"Drive to the sheriff's office for Dell, or to Kit's lane for the key.\nThe next mistake is Dell's last.",
	"Put a pin for each: Alice Dunn, Ora Bell and Dell Haskins. Then drive to West Bench.\nAlice can spare one more mistake."]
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
	var deepest := 0.
	for pad in [false,true]:
		hud.use_pad = pad
		for listed in [false,true]:
			for goal in GOALS:
				for i in 90:
					hud.night_frame(1./60.,{"id":"","word":"","fresh":false,"receiver":"","ringing":"","goal":goal,"keys":["replay","help"],
						"guide":true,"stay":true,"asked":0.,"free":false,"modal":"map","answers":{},"picked":-1,"listed":listed,
						"first":["walk","look","use"],"speaking":false,"shape":null,"dark":0.})
				await process_frame
				var words: Label = hud.pin_words
				var ends := [hud.lines_end(hud.front_goal),hud.key_row.position.y,hud.key_row.position.y+hud._row_high,words.position.y,hud.lines_end(words)]
				deepest = maxf(deepest,ends.back())
				for k in 4:
					if ends[k+1]<ends[k]: _fault("in the strip one thing lies on the next: %s" % [ends])
				if hud.front_goal.modulate.a<.9 or hud.quiet_goal.modulate.a>0.: _fault("beside the map the goal is not to be seen")
				if hud.front_goal.text!=goal: _fault("the goal beside the map is another one")
				for each: Label in [hud.front_goal,words]:
					if each.size.x>hud.STRIP.size.x+.5: _fault("'%s' is %.0f points wide" % [each.text.left(30),each.size.x])
				if hud.first_row.visible: _fault("the first keys stand over the map")
	if deepest>650.: _fault("the strip is %.0f points deep" % deepest)
	print("beside the map: ends at %.0f of 657 points, %d faults" % [deepest,wrong])
	hud.use_pad = false
	hud.night_frame(1./60.,{"id":"","word":"","fresh":false,"receiver":"beige","ringing":"","goal":"","keys":[],"guide":true,"stay":true,
		"asked":0.,"free":true,"modal":"","answers":{},"picked":-1,"first":["walk","look","use"],"speaking":true,"shape":null,"dark":0.})
	var right: float = hud.hook.position.x+hud.hook.size.x-hud.MONO.get_string_size(hud.hook.text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	var row: Control = hud.first_row
	var last: Control = row.get_child(row.get_child_count()-1)
	if not row.visible or row.position.x+last.position.x+last.size.x>right-10.: _fault("the first keys reach into '%s'" % hud.hook.text)
	hud.free()
	quit(1 if wrong else 0)
func _fault(what: String):
	wrong += 1
	if wrong<9: print("FAIL  ",what)
