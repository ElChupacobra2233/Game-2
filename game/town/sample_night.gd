extends "res://town/story.gd"
## A small night that uses nearly everything the engine has once. It is no part of
## the story: tests play it, and whoever wants to know how a night is written can
## read it from top to bottom.
##
## It is made of beats. The name of the current one stands in state.beat, on() hears
## whatever happens in it, and go() enters the next one, which begins with "begin".
## Whatever has to survive a save stands in state: a flag, never a variable in here.

const BEATS := {
	# What to do now, and up to three scenes for whoever asks.
	"bell":["Answer the phone."],
	"map":["Look at the map on the wall.","sample_map_1","sample_map_2","sample_map_3"],
	"chair":["Sit down.","sample_chair_1"],
	"question":["Answer him."],
	"red":["Pick up the red phone.","sample_red_1"],
	"shed":["Put the light on in the shed.","sample_shed_1","sample_shed_2"],
	"back":["Wait."]
}
const TASK := "No light in the shed. A fuse."
const SCRIPT := {
	"sample_bell":["phone",["Voice","Evening. This is only a trial."],["Voice","There's a key marked SPEAKER. Press it."]],
	"sample_map":["speaker",["Voice","Now look at the map."]],
	"sample_map_1":["speaker",["Voice","What hangs on the wall to your right?"]],
	"sample_map_2":["speaker",["Voice","To the right of the desk."]],
	"sample_map_3":["speaker",["Voice","The big sheet of paper with the river on it."]],
	"sample_chair":["speaker",["Voice","That's it."],["Voice","You can sit down now."]],
	"sample_chair_1":["speaker",["Voice","The chair is behind you."]],
	"sample_question":["speaker",["Voice","Do you know the shed across the yard?"]],
	"sample_yes":["speaker",["Voice","Good."]],
	"sample_no":["speaker",["Voice","You will."],["Voice","It's right outside."]],
	"sample_red":["red",["","[A switch. Nothing happens.]"],["You","There's no light in here."]],
	"sample_red_1":["speaker",["Voice","That's the red one. Just listen."]],
	"sample_go":["speaker",["Voice","You heard it. The door is down the hall."]],
	"sample_shed_1":["radio",["Voice","What does a lamp need?"]],
	"sample_shed_2":["radio",["Voice","The fuse goes into the box on the wall."]],
	"sample_end":["speaker",["Voice","Three minutes, and nobody had to run."]],
	"blank_empty":["radio",["Voice","There's nothing in it."]],
	"blank_hint_1":["radio",["Voice","What does a lamp need?"]],
	"blank_hint_2":["radio",["Voice","Look on the crate by the door."]],
	"blank_hint_3":["radio",["Voice","The fuse goes into the box on the wall."]]
}

## Its own words. The real ones come out of docs/town/night.txt.
func lines() -> Dictionary:
	var book := {}
	for scene in SCRIPT:
		book[scene] = []
		for row in SCRIPT[scene].slice(1):
			book[scene].append({"id":"t_%s_%d" % [scene,book[scene].size()],"channel":SCRIPT[scene][0],"speaker":row[0],"text":row[1]})
	return book

func opening() -> void: state.beat = "bell"

func goal() -> String: return BEATS[state.beat][0]

func hints() -> Array: return BEATS[state.beat].slice(1)

func on(event: String) -> void:
	match state.beat:
		"bell":
			match event:
				# Whoever hangs up too soon is called again.
				"begin","hangup": ring("beige","sample_bell")
				"use:beige": say("sample_bell")
				# The receiver lies down by itself now, he stays on the loudspeaker.
				# contact is empty while nobody is on the phone.
				"use:speaker": if state.contact: go("map")
		"map":
			match event:
				"begin": say("sample_map")
				"look:map","use:map": go("chair")
		"chair":
			match event:
				"begin":
					if state.seated: go("question")
					else: say("sample_chair")
				"did:sit": go("question")
		"question":
			match event:
				"begin": say("sample_question")
				"heard:sample_question": offer({"yes":"Yes.","no":"Not yet."})
				"say:yes": say("sample_yes")
				"say:no": say("sample_no")
				"heard:sample_yes","heard:sample_no": go("red")
		"red":
			match event:
				"begin","hangup": if not has("blank_called"): ring("red","sample_red")
				"use:red": if not has("blank_called"): say("sample_red")
				"heard:sample_red":
					flag("blank_called")
					hang_up()
					note(TASK)
					lights(false)
					water = .5
					state.way = "station>blank"
					say("sample_go")
				"there:blank": go("shed")
		"shed":
			match event:
				# The place does the rest by itself. It has its own goal and hints.
				"place:fuse": clack()
				"place:done":
					lights(true)
					board("owen")
				"home": if has("blank_done"): go("back")
		"back":
			match event:
				"begin":
					state.way = ""
					state.aboard = []
					cross(TASK)
					enter("owen","Owen Marr","The shed")
					clack(3)
				"clacked": say("sample_end")
				"heard:sample_end":
					remember("sample",time)
					finish("sample","The light is on again.")
