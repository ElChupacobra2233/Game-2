extends "res://town/story.gd"
## The night itself: the introduction, the calls, the way home and the door.
##
## Everything that happens one thing after the other is a list of steps in
## _steps(). Between the lists lies the open town, _free(): the player goes where
## he likes, and sitting down brings the next call. All that the night knows
## stands in state, so a save made at any moment begins the same step again.
##
## A step is an array. Its first word says what it is:
##   say    scene                                  spoken, then on
##   ring   set, scene, goal                       rings until it is lifted, then the scene.
##                                                 After the red one nobody speaks for a while
##   ask    scene, event, goal, hints, replies     spoken, then waits until the player has done it
##   offer  answers, replies, last, goal           answers on the screen and what comes back
##   clack  minutes                                the clocks jump
##   until  minute of the night, goal              the clocks jump until then
##   set    key, value     flag  name     note  text     cross  text
##   pad    text                                   stands on the pad, and nobody has heard a pencil
##   drop                                          the other end hangs up
##   queue  names of lists                         what the next sitting down brings
##   mark                                          a retry point
##   call   method                                 anything else, see below
##   skip   key, how many                          leaves out so many steps when the key is set
##   wait   1, 2, 3, 4, 5, 10, 12 or 20, goal      seconds in which nobody says a word
##   go     name of a list, "" is the open town
## An event may name several, "pin:School|there:ride". What a reply does not know
## goes to its "*".

## Where the pin has to go for each place, what the screen says at the map and on
## the road, what she writes on the pad, and what he says when she cannot find it.
const PLACES := {
	"school":{"area":"School","who":["owen"],"pin":"Put a pin in the school, Bellwether Elementary.","to":"to Bellwether Elementary for Owen","waits":"Owen",
		"note":"Owen Marr, 7. Past the fish, under the sun. The water hums.",
		"pins":["owen_pin_1","owen_pin_2","owen_pin_3"]},
	"house":{"area":"Bench","who":["alice"],"pin":"Put a pin for Alice Dunn.","to":"to West Bench for Alice","waits":"Alice Dunn",
		"note":"Alice Dunn, 81. Last house on West Bench. Somebody on her stairs.",
		"pins":["alice_pin_1","alice_pin_2","alice_pin_3"]},
	"motel":{"area":"Pine|Fire2","who":["ora","sol"],"pin":"Put a pin for Ora Bell.","to":"to Fire 2 for Ora","waits":"Ora Bell",
		"note":"Ora and Amos Bell. Pine Rest, room 6. Oxygen, a full one. Medics' shed in the yard.",
		"pins":["ora_pin_1","ora_pin_2","ora_pin_3"]},
	"cells":{"area":"Sheriff","who":["dell"],"pin":"Put a pin for Dell Haskins.","to":"to the sheriff's office for Dell","waits":"Dell Haskins",
		"note":"Dell Haskins, cell two. Water on the steps.",
		"pins":["dell_pin_1","dell_pin_2","dell_pin_3"]},
	"kit":{"area":"Kit","who":["lyle"],"pin":"Put a pin where Kit lives.","to":"to Kit's lane for the key","waits":"","each":"Kit's house",
		"note":"Kit's kitchen. Third pot. The key is in the cup.",
		"pins":["kit_pin_1","kit_pin_2","kit_pin_2"]},
	"exchange":{"area":"Exchange","who":[],"pin":"Put a pin on the old exchange.","to":"to the old exchange","waits":"",
		"note":"The old exchange. Six lines. Clear them in order.",
		"pins":["exchange_pin_1","exchange_pin_2","exchange_pin_2"]},
}

const PEOPLE := {
	"owen":{"name":"Owen Marr","from":"Bellwether Elementary","call":"Owen"},
	"alice":{"name":"Alice Dunn","from":"West Bench","call":"Alice"},
	"ora":{"name":"Ora Bell","from":"Pine Rest","call":"Ora"},
	"sol":{"name":"Sol Levin","from":"Apple packing sheds","call":"Sol"},
	"dell":{"name":"Dell Haskins","from":"Sheriff's office","call":"Dell"},
	"lyle":{"name":"Lyle Fitch","from":"Kit's lane","call":"Lyle"},
}

## What he says when this many names have been on the sheet and this many are added.
const COUNT := {"0+1":"desk_owen","1+1":"count_two","1+2":"count_two_three","2+1":"count_two_three","2+2":"count_three_four",
	"3+1":"count_four","4+1":"count_five","5+1":"sheet_full"}

## The minute of the night, from midnight, when so many names stand on the sheet.
const AT := {1:44, 2:62, 3:74, 4:88, 5:112, 6:136}

## Every rescue has nine minutes: one for the pin, two for the road, six for what there is to
## do. A mistake costs one as well. Two of them can be spared, the third is the ninth minute.
const NINE := 9
const SPARE := 2
## Whose minutes they are. At Kit's and in the old exchange they are her own.
const WAITING := {"school":"owen","house":"alice","motel":"ora","cells":"dell"}
const HERSELF := {"kit":"kit","exchange":"valley"}
## What is said when something was wrong. A place can say so without a word with slip(), and
## with die() when she does not come out of it.
const WRONG: Array[String] = ["pin_wrong","shed_empty","house_whole","house_yellow",
	"line_hold_1","line_hold_2","line_hold_3","line_hold_4","line_hold_5","line_hold_6"]
## The last thing that was heard on the red phone. In the ninth minute it is heard there.
const LAST_HEARD := {"school":"spark","house":"handle","motel":"chain","cells":"cells"}

# The lists. ------------------------------------------------------------------

func _steps(list: String) -> Array:
	return _without_yard(_whole(list)) if list=="handover" and first_part else _whole(list)

## The first part ends at the south door. Nothing rings out there, and she is not sent out
## in between. Whatever is changed above counts for both, only what has to do with the yard
## is left out here, and a silence goes with the step before it.
func _without_yard(steps: Array) -> Array:
	var left := []
	var out := false
	for step: Array in steps:
		if step[0]!="wait":
			# The light has just come back.
			if out and step[0]=="until": left.append(["wait",2])
			out = step[0]=="set" and step[1] in ["box","way","truck_key"] or step[0]=="skip" and step[1] in ["looked","pipe_fixed"] or \
				step[0]=="say" and step[1].begins_with("yard_") or step[0]=="ask" and step[2].get_slice(":",0) in ["there","place"]
		# He would tell her to come in.
		if step[0]=="ring" and step.size()>5 and "yard_keys_1" in step[5]: step = step.slice(0,5)
		if not out: left.append(step)
	return left

func _whole(list: String) -> Array:
	match list:
		"handover": return [
			["ring","beige","intro_first","Answer the phone."],
			# He has not said who he is. The screen takes the name that she gave him.
			["set","voice_name","KIT"],
			["offer",{"yes":"Yes. My first.","before":"I've done this before.","nothing":"Say nothing."},
				{"yes":"intro_first_a","before":"intro_first_b","nothing":"intro_first_c"}],
			["ask","intro_speaker","use:speaker","Press SPEAKER on the beige phone.",["intro_speaker_1","intro_speaker_2","intro_speaker_2"]],
			["set","speaker",true],
			["say","intro_room"],
			["ask","intro_sheet","use:sheet","Write the date on the sheet under the lamp."],
			["set","sheet_date",true],
			["say","intro_lines"],
			["until",3],
			["say","intro_clock"],
			["mark"],
			["ring","red","bus_river","Pick up the red phone.","intro_red"],
			["flag","bus_heard"],
			["note","Bus 7. Rail bell. Fire siren, twice. Apple bins."],
			["say","intro_notyet"],
			["drop"],
			["ask","intro_wall","look:map|use:map","Look at the map on the wall to your right."],
			["say","intro_map"],
			["ask","intro_bridge","pin:Cider","Put a pin in the driver's bridge: rail bell, fire siren, apples.",
				["intro_bridge_1","intro_bridge_2","intro_bridge_3"],
				{"pin:Quarry":"intro_quarry","pin:*":"intro_nowhere"}],
			["clack",1],
			]+(_his_call() if state.let_me else _her_call())+[
			["cross","Bus 7. Rail bell. Fire siren, twice. Apple bins."],
			["ask","intro_let_me_done" if state.let_me else "intro_job","look:window|use:window|still:20","Look out of the window."],
			# First the clocks, then a second of rain. Bell, siren, crash and the lamps over there
			# take nine seconds, and for three more nobody says a word.
			["until",12,"Look out of the window."],
			["wait",1,"Look out of the window."],
			["call","_bridge_goes"],
			["wait",12,"Look out of the window."],
			["flag","bus_saved"],
			["say","bus_seen"],
			["say","intro_nobody"],
			["mark"],
			# Out there a phone rings, and nobody says a word about it.
			["set","box","ringing"],
			["wait",3],
			["ask","intro_stand","use:flashlight|use:handset","Get up. Take the flashlight and the radio off the wall by the hall.",["intro_stand_1","intro_stand_2","intro_stand_2"]],
			["set","torch",true],
			["set","radio",true],
			# She has a light in her hand, and then she needs it.
			["set","mains",false],
			["wait",4],
			["ask","intro_light","did:torch","Turn on your flashlight."],
			["say","intro_there"],
			["call","_again"],
			["set","way","station>yard"],
			# Nobody speaks, but the line is open, and the pipe knocks behind him.
			["set","open_line",true],
			["wait",3],
			["set","open_line",false],
			["say","yard_ring"],
			["ask","","there:yard","Go down the hall, turn the bolt and open the door.",["intro_hall","intro_hall_1","intro_hall_3"],
				{"look:coat":"intro_coat","use:coat":"intro_coat"}],
			["set","mains",true],
			["mark"],
			["ask","","place:box_lift","Wade over to the ringing phone booth and pick up.",["yard_ring_1","yard_ring_2","yard_ring_3"],{"place:pipe":"yard_pipe"}],
			# From here on the key counts, whenever she takes it.
			["set","box","lifted"],
			["wait",2],
			# Whoever has turned round before he speaks need not be told to.
			["say","yard_looks"] if state.turned else
				["ask","yard_lift","place:window_seen","Turn around. Look at your window.",[],{"place:pipe":"yard_pipe"}],
			["wait",4],
			["say","yard_seen"],
			["ask","yard_key","place:truck_key","Take the truck key out of the coin return.",[],{"place:pipe":"yard_pipe"}],
			["set","truck_key",true],
			# What she looks like from out here everybody hears, whoever was too quick for him now.
			["skip","looked",1],
			["say","yard_looks" if state.turned else "yard_lift"],
			["set","box",""],
			["skip","pipe_fixed",2],
			["ask","yard_ask","place:pipe","Push the loose drainpipe by the steps back into its clip.",["yard_ask_1","yard_ask_1","yard_ask_1"]],
			["say","yard_pipe"],
			["wait",5],
			["say","yard_keys"],
			["until",17],
			["ring","beige","cal_ten","Answer the phone.","",["yard_keys_1","yard_keys_2","yard_keys_3"]],
			["offer",{"go":"I'll find him.","wait":"Stay where you are."},{"go":"cal_ten_a","wait":"cal_ten_a"},"","Answer Cal."],
			["drop"],
			["go","school"],
		]
		"school": return [
			["wait",5],
			["ring","red","owen_red","Pick up the red phone."],
			["drop"],
			["flag","school_called"],
			["note",PLACES.school.note],
			["say","owen_go"],
			["offer",{"told":"Who told him to wait there?","way":"I'm on my way."},{"told":"owen_told","way":"owen_way"},"","Answer Kit."],
			["ask","owen_pin","pin:School|there:ride",PLACES.school.pin,PLACES.school.pins,{"pin:*":"pin_wrong"}],
			["clack",1],
			["flag","school_pinned"],
			["say",["owen_drive","owen_drive_one","owen_drive_none"][mini(slips("school"),SPARE)]],
			["mark"],
			["go",""],
		]
		"home": return _home()
		"house": return [
			["ring","red",_red("house"),"Pick up the red phone."],
			["drop"],
			["flag","house_called"],
			["note",PLACES.house.note],
			["say","alice_go"],
			["go","motel"],
		]
		"motel": return [
			["ring","beige","motel_alarm","Answer the phone."],
			["drop"],
			["ring","red","ora_red","Pick up the red phone."],
			["drop"],
			["flag","motel_called"],
			["note",PLACES.motel.note],
			["say","ora_go"],
			["say","two_waiting"],
			["mark"],
			["go",""],
		]
		"kit_first": return [
			["ring","beige","kit_first","Answer the phone."],
			["offer",{"you":"You have.","speaker":"You're on the speaker."},{"you":"kit_first_a","speaker":"kit_first_b"},"speaker"],
			["say","kit_first_c"],
			["drop"],
			["set","speaker_gone",true],
			["set","voice_name",""],
			["ask","voice_who","say:kit|say:nobody","",[],{},{"kit":"That was Kit.","nobody":"Nobody."}],
			["call","_who"],
			["say","voice_two_left"],
			["queue",["cells"]],
			["mark"],
			["go",""],
		]
		"cells": return [
			["say","vega_two"],
			["ring","red","dell_red","Pick up the red phone."],
			["drop"],
			["flag","cells_called"],
			["note",PLACES.cells.note],
			["say","dell_go"],
			["go","kit"],
		]
		"kit": return [
			["ring","beige","kit_second","Answer the phone."],
			["offer",{"where":"Where are you?","house":"Where do you live?"},{"where":"kit_second_a","house":"kit_second_c"},"house"],
			["say","kit_second_b"],
			["drop"],
			["ring","red","you_red","Pick up the red phone."],
			["drop"],
			["flag","kit_called"],
			["note",PLACES.kit.note],
			["say","you_go"],
			["mark"],
			["go",""],
		]
		"exchange": return [
			["say","june_call"],
			["ring","red","all_red","Pick up the red phone."],
			["drop"],
			["flag","exchange_called"],
			["note",PLACES.exchange.note],
			["say","exchange_go"],
			["mark"],
			["go",""],
		]
		"door": return [
			["until",185],
			# He bars it from the inside. Without him nobody does.
			["set","barred",not lost("dell")],
			["set","finale","names"],
			["ask","","there:yard","Follow the poles home."],
			["set","finale","outside"],
			["ask","","home" if lost("dell") else "place:south_door","Go in."],
			["set","print",true],
			]+([] if lost("dell") else [
			["ask","glass_dell","say:wire|say:drunk|say:deputy","",[],{},{"wire":"Copper wire.","drunk":"Drunk and disorderly.","deputy":"I can't remember."}],
			["call","_password"],
			["set","barred",false],
			])+[
			["ask","","home","Go in."],
			["set","way",""],
			["set","finale","inside"],
			["say","inside_lyle" if lost("dell") else "inside_dell"],
			["ring","red","self","Pick up the red phone."],
			["drop"],
			["set","finale","knock"],
			["ring","beige","kit_last","Answer the phone."],
			["ask","","look:glass|look:door|look:palm|still:20","Look at the door."],
			["offer",{"coat":"A raincoat. Yellow, I think."},{"coat":"kit_last_a"}],
			["drop"],
			["mark"],
			["call","_knock"],
		]
		"opened": return [
			["set","finale","opened"],
			["set","way","station>yard"],
			["call","_opened"],
		]
		"shut": return [
			["set","finale","shut"],
			["say","shut_voice"],
			["until",212],
			["set","finale","still"],
			["call","_in_the_wall"],
			["set","finale","dawn"],
			["call","_run_clock"],
			["say","shut_vega"],
			["set","finale","kit"],
			["call","_comes_up"],
			["ask","","use:door|use:bolt",""],
			["call","_draw_the_bolt"],
			["wait",3],
			["say","shut_kit"],
			["call","_end_shut"],
		]
		"open": return [
			["set","way",""],
			["set","finale","open"],
			["set","handed",true],
			["ask","","use:sheet|look:sheet|still:40","",[],{}],
			["ring","beige","open_late" if _cal_knows() else "open_new",""],
			["offer",{"came":"Somebody came for him."},{"came":"open_you"}],
			["say","open_late_cal" if _cal_knows() else "open_cal"],
			["call","_end_open"],
		]
		"out": return [
			["set","barred",true],
			["set","finale","out"],
			["set","box","ringing"],
			["ask","","place:box_lift",""],
			["say","out_ring"],
			["offer",{"hello":"Hello.","leave":"Get out of there.","who":"Who is this?"},{"hello":"out_you","leave":"out_you","who":"out_you"},"","Answer."],
			["say","out_you_2"],
			["say","out_door"],
			["offer",{"shut":"Leave it shut.","open":"Open it. That's what we're for."},{"shut":"out_door_a","open":"out_door_b"},"","Answer."],
			["call","_last_word"],
			["set","finale","black"],
			["say","out_kit_lost" if state.lost else "out_kit"],
			["call","_end_out"],
		]
		# The third mistake was one too many. Whoever waited there is gone.
		"ninth": return [
			["call","_rattle"],
			["wait",1],
			["call","_happens"],
			["wait",2],
			["say","lost_him" if state.late in ["school","cells"] else "lost_her"],
			["mark"],
			["go",""],
		]
		# The host makes it black and brings her back to the desk, see back_from().
		"dying": return [
			["call","_dies"],
		]
		# She has not left yet. The red phone rings, and it is she. The first time she has it
		# at her ear already.
		"dead": return [
			["ring","red","self_"+str(state.died),"Pick up the red phone."],
			["say","dead_%d" % state.deaths],
			["drop"],
			["say","dead_%d_more" % state.deaths],
			["mark"],
			["go",""],
		]
		# The last time. She is at the other end now.
		"lost": return [
			["call","_dies"],
			["set","finale","black"],
			["wait",1],
			["say","lost_ring"],
			["offer",{"out":"Don't go out there.","me":"It's me.","hear":"Can you hear me?"},{"out":"lost_out","me":"lost_me","hear":"lost_hear"},"","Say something."],
			["wait",2],
			["say","lost_desk"],
			["wait",4],
			["say","lost_you"],
			["wait",2],
			["call","_end_lost"],
		]
	push_error("night: there is no list called "+list)
	return []

## She warns him herself, or after three wrong pins he does it, in her voice.
func _her_call() -> Array: return [
	["ask","intro_cider","dial:2174","Call Bus 7 on the beige phone. The number is in the green book.",["intro_cal_1","intro_cal_2","intro_cal_3"]],
	["say","bus_present"],
	["offer",{"which":"Which way are you going?","ridge":"Cider Bridge is going out. Take the Ridge.","quarry":"Take Quarry Bridge."},
		{"which":"bus_clue","quarry":"bus_wrong","ridge":"bus_warn"},"ridge","Warn him."],
	["drop"],
]

func _his_call() -> Array: return [
	["say","intro_let_me"],
	["say","intro_let_me_call"],
	["wait",2],
	["say","intro_let_me_a"],
]

## Back with somebody: the names go on the sheet, in the player's own hand. Those who were
## lost go on it as well.
func _home() -> Array:
	var before: int = state.before
	var come: Array = state.come
	var gone := come.filter(lost)
	var count: String = COUNT.get("%d+%d" % [before,come.size()],"")
	if gone: count = "lost_sheet" if gone.size()==state.lost.size() else "lost_sheet_again"
	var after := before+come.size()
	var calls := PackedStringArray()
	for who in come: calls.append(PEOPLE[who].call)
	var steps := []
	steps.append(["ask",count if after<6 or gone else "","use:sheet","Write %s down on the sheet." % " and ".join(calls)])
	steps.append(["call","_write"])
	steps.append(["until",AT[after]])
	if count=="lost_sheet": steps.append(["say","lost_after"])
	for who in come:
		if after<6 and not lost(who) and knows("desk_"+who) and "desk_"+who!=count:
			steps.append(["say","desk_"+who])
	match after:
		1 when gone:
			steps.append(["ring","beige","cal_lost","Answer the phone."])
			steps.append(["offer",{"fine":"He's fine.","late":"I was too late."},{"fine":"cal_thanks","late":"cal_late"},"","Answer Cal."])
			steps.append(["call","_told_cal"])
			steps.append(["drop"])
			steps.append(["say","desk_sit"])
			steps.append(["queue",["house"]])
		1:
			steps.append(["ask","desk_owen_2","say:voice|say:yes","",[],{},{"voice":"It was your voice.","yes":"Yes."}])
			steps.append(["call","_helped"])
			steps.append(["ring","beige","cal_thanks","Answer the phone."])
			steps.append(["drop"])
			steps.append(["say","desk_sit"])
			steps.append(["queue",["house"]])
		2 when "motel" in _open_calls():
			# Alice first. Ora has been on hold all that time.
			steps.append(["ring","beige","ora_waited","Answer the phone."])
			steps.append(["drop"])
		4: steps.append(["queue",["kit_first"]])
		6:
			steps.append(["say","sheet_full"])
			steps.append(["pad","Clear the six."])
			steps.append(["queue",["exchange"]])
	if "dell" in come and not lost("dell"):
		steps.append(["set","cable",true])
		steps.append(["ring","beige","desk_cable","Answer the phone."])
		steps.append(["drop"])
	steps.append(["mark"])
	steps.append(["go",""])
	return steps

# Running a list. -------------------------------------------------------------

func opening() -> void:
	state.merge({"list":"","step":0,"spoken":false,"early":"","queue":[],"way":"","box":"","speaker":false,
		"torch":false,"radio":false,"open_line":false,"truck_key":false,"turned":false,"looked":false,"helped":false,"overheard":false,"speaker_gone":false,"cable":false,"barred":false,
		"pipe_fixed":false,"print":false,"finale":"","sheet":[],"sheet_date":false,"handed":false,"aboard":[],"guests":[],"before":0,"come":[],"answer":"","knock":0,"cut":"","tape":-1,
		"slips":{},"spent":{},"late":"","lost":[],"deaths":0,"died":"","let_me":false,"cal_knows":false,"door_open":false})
	start("handover")

## Begun in the first part and gone on in the whole game. Only the introduction is another one
## there, and until it is over its steps have to be counted as they were. It never sent her out
## for the key of the truck, so she has it from here on.
func _whole_game() -> void:
	if host==null or not "first_part" in host or host.first_part: return
	first_part = false
	state.truck_key = true

func _wake() -> void:
	if state.list!="handover": _whole_game()
	super()

## Saved while the bridge goes: she hears and sees it go from the beginning.
func restore(data: Dictionary) -> void:
	super(data)
	# A night of an older version can stand still here, and in the save the five quiet seconds
	# that bring it on are over long ago. They count anew.
	if works.still>=5. and _stands_still(): works.still = 0.
	if state.list!="handover" or state.step<1: return
	var before: Array = _steps(state.list).slice(state.step-1,state.step)
	if before.is_empty() or before[0]!=["call","_bridge_goes"]: return
	state.step -= 1
	works.still = 0.	# Or the twelve seconds would go on from where they were.
	if "begin" not in works.due: works.due.push_front("begin")

func start(list: String) -> void:
	# The lights are out for one errand. Whatever comes next finds them burning.
	lights(true)
	# While somebody wants something of her the bolt stays shut. The lists that lead out open it themselves.
	if list not in ["handover","school","door","opened","shut","open","out"]: state.way = ""
	if list!="handover": _whole_game()
	if list=="home":
		state.before = state.sheet.size()
		state.come = _unwritten()+state.aboard
		state.aboard = []
		for who in state.come:
			if who not in state.guests and not lost(who): state.guests.append(who)
	state.list = list
	state.step = 0
	# 'Back to the last call' leads here, and not behind a rescue that is already done. After a
	# loss the way back stays open until she has written it down.
	if list=="door" or list=="home" and not state.come.any(lost): checkpoint.emit()
	_begin()

func _step() -> Array:
	if state.list=="": return []
	var steps := _steps(state.list)
	return steps[state.step] if state.step<steps.size() else []

func _next() -> void:
	state.step += 1
	_begin()

## She has come home. For four seconds there is only the rain, and time to see what has changed
## in the room meanwhile. Whoever goes to the sheet at once need not wait for his words.
func _looks_round() -> bool:
	return state.list=="home" and state.step==0 and not state.spoken and works.saying.is_empty()

## Begins the current step. A save that is loaded comes through here as well.
func _begin() -> void:
	state.spoken = false
	state.early = ""
	offer({})
	if state.list=="":
		_open_town()
		return
	var step := _step()
	if step.is_empty():
		state.list = ""
		_open_town()
		return
	match step[0]:
		"say": say(step[1])
		"ring":
			if step.size()>4 and step[4]!="": say(step[4])
			ring(step[1],step[2])
		"ask":
			if _is_there(step[2]) or _is_pinned(step[2]) or _is_done(step[2]):
				_next()
				return
			if step[1]=="": state.spoken = true
			elif not _looks_round(): say(step[1])
			if step.size()>6: offer(step[6])
		"offer":
			state.answer = ""
			offer(step[1])
		"clack":
			clack(step[1])
			if not jumping(): _next()
		"until":
			until(step[1])
			if not jumping(): _next()
		"set":
			state[step[1]] = step[2]
			_next()
		"flag":
			flag(step[1])
			_next()
		"note":
			note(step[1])
			_next()
		"cross":
			cross(step[1])
			_next()
		"pad":
			state.pad.append({"text":step[1],"at":"","done":false})
			_next()
		"drop":
			hang_up()
			_next()
		"queue":
			for each in step[1]:
				if each not in state.queue: state.queue.append(each)
			_next()
		"mark":
			checkpoint.emit()
			_next()
		"skip":
			state.step += step[2] if state.get(step[1],false) else 0
			_next()
		"wait": pass
		"go": start(step[1])
		"call": call(step[1])
		_: push_error("night: what is a step called %s?" % step[0])

## The step waits for her in a place where she already is: she was quicker than the clocks.
func _is_there(wanted: String) -> bool: return _is("there:"+state.place if state.place else "home",wanted)

## The step waits for something in the yard that she has done already, while he was still talking.
## A second time she cannot.
func _is_done(wanted: String) -> bool:
	return wanted=="place:box_lift" and state.box=="lifted" or wanted=="place:truck_key" and state.truck_key

## The step waits for a pin that she has set already, while he was still talking.
func _is_pinned(wanted: String) -> bool:
	for each in wanted.split("|"):
		if each.begins_with("pin:") and pinned(each.trim_prefix("pin:")): return true
	return false

static func _is(event: String, wanted: String) -> bool:
	for each in wanted.split("|"):
		if event==each or (each.ends_with("*") and event.begins_with(each.trim_suffix("*"))): return true
	return false

## The line of the call that is going on: from its first ring, or from the number
## that was dialled, until the other end hangs up. "" when nobody is on the phone.
func _line() -> String:
	var steps := _steps(state.list) if state.list!="" else []
	for i in range(mini(state.step,steps.size()-1),-1,-1):
		var step: Array = steps[i]
		if step[0]=="drop" or (step[0]=="set" and step[1]=="speaker"): return ""
		if step[0]=="ring":
			if i==state.step: return step[1] if state.spoken else ""
			return "beige" if step[1]=="beige" else ""
		if step[0]=="ask" and step[2].begins_with("dial:"): return "dialled" if i<state.step else ""
	return ""

## Five seconds of silence where somebody should be speaking: the sentence was cut
## off by something nobody thought of. The step begins once more.
func _lost() -> bool:
	if not _stands_still(): return false
	var step := _step()
	if step and step[0] in ["clack","until"]: _next()
	else: _begin()
	return true

## Nothing is on its way, and she is not the one who is waited for.
func _stands_still() -> bool:
	if busy(): return false
	var step := _step()
	if step.is_empty(): return state.list!=""	# Behind the end of a list that has become shorter since.
	match step[0]:
		"clack","until": return not jumping()
		"ring": return state.spoken or _bell(step[1]).is_empty()
		"ask": return _is_done(step[2]) or not state.spoken or step.size()>6 and works.offer.is_empty()
		"offer": return state.answer!="" or works.offer.is_empty()
		# These wait for her, or for something that takes its time.
		"call": return step[1] not in ["_rattle","_happens","_dies","_knock","_opened","_run_clock","_comes_up","_in_the_wall"]
		"wait": return false
	# Nobody ever stands on one of the others but for a sentence. A saved night of an older version
	# can, when the list has become another one since. Then it goes on from there.
	return true

## Hung up too soon. Nothing is lost: it rings again and goes on where it stopped,
## and whoever was called has to be called again.
func _cut_off() -> void:
	var line := _line()
	if line=="": return
	offer({})
	if line=="dialled":
		while _step()[0]!="ask" or not _step()[2].begins_with("dial:"): state.step -= 1
		state.spoken = true
	elif _step()[0]=="ring": _begin()
	else:
		state.cut = line
		ring(line,"again")

## The step that asks for the key of the truck is still to come, or is the one she stands on.
## The yard writes down that she has it before it says so.
func _key_ahead() -> bool:
	return state.box=="lifted" and state.list=="handover" and \
		_steps(state.list).slice(state.step).any(func(step: Array) -> bool: return step[0]=="ask" and step[2]=="place:truck_key")

func on(event: String) -> void:
	_because = event
	# He asks for it later on. It can be done before.
	if event=="place:pipe": state.pipe_fixed = true
	if event=="place:truck_key" and _key_ahead():
		while _step()[0]!="ask" or _step()[2]!=event: state.step += 1
		_next()
		return
	if event=="begin":
		state.cut = ""
		_begin()
		return
	if event=="hangup":
		_cut_off()
		return
	if event in ["use:door","use:bolt"] and state.way=="" and state.speaker and state.finale=="":
		var word := _not_yet()
		if busy() or word=="": return
		# He was about to say just that.
		if _step()[0]=="wait" and word in _steps(state.list)[state.step+1]: _next()
		else: say(word)
		return
	if state.cut!="":
		if event=="use:"+state.cut:
			state.cut = ""
			_begin()
		return
	if state.box=="lifted" and not state.truck_key and (state.place!="yard" or event=="there:yard"):
		# The booth is out there. What he says into it waits until she is back.
		if state.place=="yard" and _step()[0]!="wait" and not state.spoken: _begin()
		return
	if event in ["heard:yard_lift","heard:yard_looks"]: state.looked = true
	if event=="heard:pin_let_me": _he_pins()
	if event=="still:5" and _lost():
		return
	if event=="still:10" and state.list=="out" and waits_for()=="place:box_lift": state.overheard = true
	if state.list=="":
		_free(event)
		return
	var step := _step()
	match step[0]:
		"say":
			if event=="heard:"+step[1]: _next()
		"clack","until":
			if event=="clacked": _next()
		"wait":
			if event=="still:%d" % step[1]: _next()
			elif event=="place:window_seen": state.turned = state.turned or _asked_next(event)
			elif not event.begins_with("look:") and _asked_next(event):
				# She does it before he has said a word.
				state.step += 1
				state.answer = event.get_slice(":",1)
				_next()
		"ring":
			if event=="use:"+step[1]:
				state.spoken = true
				say(step[2])
			elif event=="heard:"+step[2]: _next()
		"ask":
			if event=="still:4" and _looks_round(): say(step[1])
			elif step[1]!="" and event=="heard:"+step[1]:
				state.spoken = true
				if state.early!="": _next()
			elif _is(event,step[2]):
				# A thing that was used counts at once. A look counts when he has asked for it.
				if event.begins_with("look:") and not state.spoken: state.early = event
				else:
					state.answer = event.get_slice(":",1)
					_next()
			elif event.begins_with("dial:"): _number(event.trim_prefix("dial:"))
			elif step.size()>5: _reply(step[5],event)
			elif state.finale=="kit" and event=="still:20": _knocks()
		"offer":
			if event.begins_with("say:"):
				var answer := event.trim_prefix("say:")
				if not step[1].has(answer): return
				state.answer = answer
				offer({})
				say(step[2][answer])
			elif event.begins_with("heard:") and event.trim_prefix("heard:")==step[2].get(state.get("answer",""),"?"):
				if step.size()>3 and step[3]!="" and state.answer!=step[3]:
					var rest: Dictionary = step[1].duplicate()
					rest.erase(state.answer)
					offer(rest)
				else: _next()
			elif state.answer=="" and _ahead(event):
				offer({})
				_next()
				on(event)
		"call": _during(step[1],event)

## She pins, dials or goes out while he still waits for an answer. That is one. The
## answers stay where she was asked: whoever has gone does not see them any more.
func _ahead(event: String) -> bool:
	var what := event.get_slice(":",0)
	if what in ["there","home"]: return works.offer!={} and works.offer.place!=state.place
	return what in ["pin","dial"] and _asked_next(event)

## Is this what the next step will ask for?
func _asked_next(event: String) -> bool:
	var steps := _steps(state.list)
	var after: Array = steps[state.step+1] if state.step+1<steps.size() else []
	return not after.is_empty() and after[0]=="ask" and _is(event,after[2])

## Has he an answer to this just now?
func replies(event: String) -> bool:
	var step := _step()
	return step.size()>5 and step[0]=="ask" and step[5].has(event)

func wants_pin() -> bool: return super() or not _unpinned().is_empty()

## After some of them it takes him longer.
const SILENCES := {"bus_river":5.,"owen_red":4.5,"you_red":5.,"all_red":5.}
func silence(scene: String) -> float: return SILENCES.get(scene,super(scene))

## The note that stands behind the call. The step itself finds it written then.
func jotted(_scene: String) -> String:
	for step in _steps(state.list).slice(state.step+1):
		if step[0]=="note": return step[1]
		if step[0] not in ["drop","flag","set"]: break
	return ""

func _reply(words: Dictionary, event: String) -> void:
	for each in words:
		if _is(event,each):
			var free := false
			if busy():
				# A pin counts at once, whoever is still speaking. She would take a wrong one for right.
				if not event.begins_with("pin:"): return
				# But when he is still answering the last one, this one only gets its word and costs
				# nothing. Three quick clicks are not three mistakes.
				free = state.spoken
				if free and _warns(): return
				_cut(_anyone)
				if free: _because = "pin:other"
			if state.list=="handover" and event.begins_with("pin:"):
				if not free: state.slips.intro = slips("intro")+1
				if slips("intro")>SPARE:
					state.let_me = true
					_next()
					return
				if event!="pin:other" and not free: clack()
			say("pin_let_me" if words[each]=="pin_wrong" and _takes_it() else words[each])
			return

## The bolt is shut. He says why, and only when it is true.
func _not_yet() -> String:
	var step := _step()
	if state.cut!="" or (not step.is_empty() and step[0]=="ring"): return "door_later"
	if state.list=="handover":
		if not has("bus_saved"): return "door_early"
		if not state.torch: return "intro_stand_2"
		return "" if state.mains or state.open_line else "intro_light"
	if state.list=="school" and waits_for()!="": return "owen_pin"
	return "desk_sheet_1" if state.list=="home" else ""

## Numbers from the green book. Everybody else is across the river, and between
## here and there the line is dead.
func _number(number: String) -> void:
	match number:
		"6211":
			# Nobody can answer her yet. She has said what there is to say and hangs up.
			say("line_dead" if has("motel_called") else "motel_early")
			if not has("motel_called"): hang_up()
		"2174": say("bus_confirm" if has("bus_saved") else "bus_present")
		"0009": say("dial_0009" if state.speaker_gone else "line_dead")
		"3103","5036","6550","4419","4170","4820","0037","1406","0188": say("line_dead")
		_: say("wrong")

# The open town. --------------------------------------------------------------

func _open_calls() -> Array:
	var out := []
	for place in PLACES:
		if has(place+"_called") and not has(place+"_done"): out.append(place)
	return out

## Where the south door leads. Through the yard on foot the first time, for the bottle,
## and whenever she has no truck. Otherwise straight into the cab.
func _way() -> String:
	if has("motel_called") and not has("bottle_full") and not has("motel_done"): return "station>yard"
	return "station>ride" if _knows_the_way() else "station>yard"

## She has been in the truck.
func _knows_the_way() -> bool: return has("driven") or has("school_there")

func _open_town() -> void:
	state.way = _way()
	for place in _unpinned():
		if pinned(PLACES[place].area): flag(place+"_pinned")
	if state.place=="": _come_home()

## Whoever has been fetched somewhere is here now, also when the place or the road has
## forgotten to say so. Without six names the night has no end.
func _come_home() -> void:
	for place in PLACES:
		if has(place+"_done"):
			for who in PLACES[place].who: board(who)
	if state.aboard or _unwritten(): start("home")

## One at a time: with somebody in the truck, or with a name that is not on the sheet yet,
## there is only the way home.
func full() -> bool: return not state.aboard.is_empty() or not _unwritten().is_empty()

## Ways that are there and lead nowhere now: the truck is locked until she has its key, and
## in the end it stands under water at the exchange. Nobody walks home before the six lines
## are clear, and nobody drives there before the call: no way leads back.
func refuses(way: String) -> bool:
	if _unwritten() and way.begins_with("ride>") and way.get_slice(":",0)!="ride>station": return true
	match way.get_slice(":",0):
		"ride>exchange": return not has("exchange_called")
		"exchange>ride": return has("truck_lost")
		# Nobody drives off before the first call. Until then everything she has to do is here.
		"yard>ride": return has("truck_lost") or not state.truck_key or not has("school_called")
		"exchange>poles": return not has("exchange_done")
	return false

func _next_call() -> void: start(state.queue.pop_front())

func _free(event: String) -> void:
	if event.begins_with("dial:"):
		_number(event.trim_prefix("dial:"))
		return
	match event:
		"home": _come_home()
		"did:sit","use:chair":
			if state.queue and state.place=="": _next_call()
		"still:10":
			# She never got up. Then this counts as sitting down.
			if state.queue and state.place=="" and state.get("seated",false): _next_call()
		"there:ride":
			flag("driven")
			# From here she sets out again when she does not come back.
			if not full(): checkpoint.emit()
		"still:3":
			# The way home with nobody in the seat beside her. Somebody is on his line.
			if state.place!="ride": return
			for who in _unwritten():
				if has("ride_lost_"+who): continue
				flag("ride_lost_"+who)
				say("ride_lost_"+who)
				return
		"there:exchange":
			if has("exchange_called"): flag("truck_lost")
		"there:poles":
			if has("exchange_done"):
				start("door")
				checkpoint.emit()
	if event.begins_with("there:"):
		var place := event.trim_prefix("there:")
		if place in _open_calls() and not has(place+"_there"):
			flag(place+"_there")
			clack(2)
	if event.begins_with("pin:"):
		var area := event.trim_prefix("pin:")
		for place in _open_calls():
			if area in PLACES[place].area.split("|"):
				if not has(place+"_pinned"):
					flag(place+"_pinned")
					clack(1,place)
				return
		if busy(): return
		if "kit" in _open_calls() and area=="Exchange": say("kit_pin_2")
		elif _open_calls(): say("pin_let_me" if _takes_it() else "pin_wrong")

func _unpinned() -> Array: return _open_calls().filter(func(place): return not has(place+"_pinned"))

func _free_goal() -> String:
	var waiting := _open_calls()
	if state.aboard:
		var calls := PackedStringArray()
		for who in state.aboard: calls.append(PEOPLE[who].call)
		return "Take %s to the station." % " and ".join(calls)
	if _unwritten(): return {"":"","yard":"Go in.","ride":"Drive back to the station."}.get(state.place,"Go back to the truck.")
	if waiting.is_empty() and has("exchange_done"): return "Follow the poles home."
	if waiting.is_empty(): return "Sit down when you are ready." if state.queue else ""
	if state.place in ["","yard"]:
		var pins := _unpinned() if state.place=="" else []
		if pins.size()>1: return "Put a pin for each: "+" and ".join(pins.map(func(place): return PLACES[place].get("each",PLACES[place].waits)))+"."
		if pins: return PLACES[pins[0]].pin
		if "motel" in waiting and not has("bottle_full"): return "Take a full oxygen bottle from the medics' shed."
		if waiting.size()==1 and PLACES[waiting[0]].waits!="" and _knows_the_way(): return PLACES[waiting[0]].waits+" is still waiting. Go out to the truck."
		return "Go out to the truck."
	return "Drive %s." % ", or ".join(waiting.map(func(place): return PLACES[place].to))

## The red call of every place, and how it sounds once nobody is waiting there any more.
const CALLS := {"school":["owen_red","tape_school"],"house":["alice_red","tape_house"],"motel":["ora_red","tape_motel"],
	"cells":["dell_red","tape_cells"],"kit":["you_red","you_red"],"exchange":["all_red","all_red"]}

## How somebody calls from there. With a knife to be taken out of it her drawer is heard as well.
func _red(place: String) -> String: return "alice_red_knife" if place=="house" and "knife" in carries else CALLS[place][0]

## Whoever broke his door with the axe does not hear another word from him tonight.
func mute(who: String) -> bool: return who=="owen" and has("owen_axe")

## The ninth minute counts its silences, and nobody counts as long as the pocket recorder runs.
func replay() -> bool: return state.list!="ninth" and super()

## Key R, the pocket recorder. In a place it is the call from there. While two are waiting
## it is one and then the other. When nobody waits it is the last call, as it is now.
func tape() -> String:
	if state.list=="handover": return "bus_river" if has("bus_heard") else ""
	if state.place in CALLS and has(state.place+"_called"): return _red(state.place)
	# The first time after she has brought somebody home it is that call, as it is now.
	var other := _changed_tape()
	if other!="":
		flag("heard_"+other)
		return other
	var waiting := _open_calls()
	if waiting:
		state.tape = (int(state.tape)+1)%waiting.size()
		return _red(waiting[state.tape])
	# With nobody saved there the call stays what it was.
	var written := _written()
	for i in range(written.size()-1,-1,-1):
		for place in PLACES:
			if written[i] in PLACES[place].who: return _red(place) if has(place+"_lost") else CALLS[place][1]
	return "bus_river"

## The call of somebody she has just brought home is another one now, and she has not heard it yet.
func _changed_tape() -> String:
	if state.place!="" or state.list!="": return ""
	for who in state.come:
		for place in CALLS:
			var now: String = CALLS[place][1]
			if who in PLACES[place].who and now.begins_with("tape_") and not has(place+"_lost") and not has("heard_"+now): return now
	return ""

## Everybody who stands on the sheet, from top to bottom.
func _written() -> Array: return state.sheet.map(func(row): return row.id)

## The roll on the way home, in the order of the player's own sheet. Those who were lost
## answer as well, and not out of the radio.
func roll() -> Array:
	return _written().map(func(who): return "walk_lost_"+who if lost(who) else "walk_"+who+("_axe" if mute(who) else ""))+["walk_you"]

## The pad in Kit's kitchen, in the player's own hand: what has been done, in the order
## in which it was done, and what is still to come.
const DID := {"owen":"Biscuit.","alice":"Half the white one.","ora":"The nine that is a six.","dell":"The iron from the door."}

func pad() -> Dictionary:
	var done := []
	for who in state.guests:
		# With the axe she never needed the word.
		if DID.has(who): done.append("Three blows." if mute(who) else DID[who])
	var coming := ["The exchange.","Clear the six.","Home.","Down the hall.","Turn the bolt and pull."]
	if "dell" not in state.guests and not lost("dell"): coming.push_front(DID.dell)
	return {"done":done,"coming":coming}

# What the player reads and asks. ----------------------------------------------

func goal() -> String:
	if state.cut!="": return _indoors("Pick up the red phone." if state.cut=="red" else "Answer the phone.")
	if state.list=="": return _free_goal()
	if _back_out(): return "Go down the hall and out into the yard again."
	var step := _step()
	if step.is_empty(): return ""
	match step[0]:
		"ring": return "Listen." if state.spoken else _indoors(step[3])
		"ask":
			if _looks_round(): return ""
			# The map hangs indoors. Whoever is out already may just as well drive.
			if state.list=="school" and state.place!="": return "Go out to the truck."
			if step.size()>6: return "Answer him."
			# She hears it ringing. After a while it is written there as it was the first time.
			if state.list=="out" and state.overheard: return "Wade over to the ringing phone booth and pick up."
			return step[3]
		"offer": return step[4] if step.size()>4 else "Answer him."
		"until","wait": return step[2] if step.size()>2 else ""
	return ""

## Both phones stand in the station, and it can be that she does not.
func _indoors(words: String) -> String:
	return words if state.place=="" or words=="" else "Go in and "+words[0].to_lower()+words.substr(1)

## What he asks for in the introduction is out in the yard, and she has gone in again.
func _back_out() -> bool:
	return state.list=="handover" and state.place=="" and (state.box=="lifted" or waits_for().begins_with("place:"))

## The event the story waits for now, "did:torch" or "pin:School|there:ride". "" while
## he speaks, a phone rings or a question is open.
func waits_for() -> String:
	var step := _step()
	return step[2] if step.size()>2 and step[0]=="ask" else ""

## The keys that stand small under the goal line: "help" (ask him), "replay" (the red
## call again). Later in the night she knows them.
func keys() -> Array:
	if _changed_tape()!="" and goal()!="" and not offered: return ["replay"]
	if state.speaker_gone or goal()=="" or offered: return []
	if state.list=="handover":
		if has("bus_saved"): return ["help"] if state.radio else []
		return ["replay","help"] if state.box=="" and state.list=="handover" and _heard_red() else []
	if state.sheet.size()>1: return []
	return ["help","replay"] if _open_calls() or state.list=="school" else []

## Before she goes out she should have asked him once.
func teaches() -> String: return "help" if state.list=="handover" and waits_for()=="there:yard" and not state.helped else ""

func help() -> bool:
	var answered := super()
	if answered: state.helped = true
	return answered

## The red phone has spoken in the introduction and the bridge is not found yet.
func _heard_red() -> bool:
	var step := _step()
	return not step.is_empty() and step[0]=="ask" and (step[2]=="pin:Cider" or step[2].begins_with("dial:"))

func hints() -> Array:
	if state.cut!="": return _at_the_phone(state.cut)
	if state.list=="" and _unwritten() and state.place!="": return ["ride_home_first","ride_home_first","ride_home_first"]
	if state.list=="":
		var pins := _unpinned() if state.place=="" else []
		if pins: return PLACES[pins[0]].pins
		if state.place in ["","yard"] and "motel" in _open_calls() and not has("bottle_full"): return ["shed_1","shed_2","shed_3"] if state.place!="" else ["ora_go","ora_go","ora_go"]
		if state.place=="" and _open_calls().size()>1: return ["two_waiting_1","two_waiting_2","two_waiting_2"]
		# In the first part she has never been outside.
		if state.place=="" and _open_calls() and first_part and not has("school_done"): return ["intro_hall","intro_hall_1","intro_hall_3"]
		if state.place in ["","yard"] and _open_calls(): return ["desk_truck_2","desk_truck_2","desk_truck_2"] if _knows_the_way() and state.place=="" else ["desk_truck_1","desk_truck_1","desk_truck_1"]
		if state.place=="" and state.queue: return ["desk_sit","desk_sit","desk_sit"]
		return []
	var step := _step()
	if step.is_empty(): return []
	if state.list=="school" and step[0]=="ask" and state.place!="": return ["desk_truck_1","desk_truck_1","desk_truck_1"]
	if _back_out(): return ["intro_hall_1","intro_hall_2","intro_hall_3"]
	if step[0]=="ask" and step.size()>4 and step[4]: return step[4]
	if step[0]=="ring": return step[5] if step.size()>5 else _at_the_phone(step[1])
	# She has been told where to look, and he is silent while it happens. Only the pipe answers.
	if step[0] in ["until","wait"] and step.size()>2: return [""]
	if step[0]=="ask" and step[2].begins_with("use:sheet") and state.list=="home": return ["desk_sheet_1","desk_sheet_1","desk_sheet_1"]
	# He says once more what he wants, and whoever has asked something asks again.
	if step[0]=="ask" and step[1]!="" and (state.list=="handover" or step.size()>6): return [step[1],step[1],step[1]]
	return []

## About a phone that rings. Nobody can ask him before he is on the loudspeaker, and in
## the end only the pipe answers.
func _at_the_phone(phone: String) -> Array:
	if not state.speaker: return []
	if phone=="red": return ["desk_red_1","desk_red_1","desk_red_1"]
	return [""] if state.finale!="" else ["door_later","door_later","door_later"]

# Steps that are more than a word. ---------------------------------------------

## Nine minutes after the call, the pin has cost the first, and far away what the red
## phone has already told.
func _bridge_goes() -> void:
	effect.emit("bridge")
	_next()

func _write() -> void:
	for who in state.come:
		enter(who,PEOPLE[who].name,PEOPLE[who].from,lost(who))
		for place in PLACES:
			if who not in PLACES[place].who or has(place+"_home"): continue
			flag(place+"_home")
			cross(PLACES[place].note)
	# From now on "Back to the last call" leads here, and not out there once more.
	state.step += 1
	checkpoint.emit()
	_begin()

func _helped() -> void: say("desk_owen_a" if state.answer=="voice" else "desk_owen_b")

## From the second night on he passes on what the player told the next one.
func _again() -> void:
	match str(recall("last")):
		"shut": say("again_shut")
		"open": say("again_open")
		_: _next()

func _who() -> void: say("voice_who_a" if state.answer=="kit" else "voice_who_b")

func _password() -> void: say("glass_right" if state.answer=="wire" else "glass_wrong")

func _told_cal() -> void:
	state.cal_knows = state.answer=="late"
	_next()

## She has told him that she came too late for Owen.
func _cal_knows() -> bool: return lost("owen") and state.cal_knows

## Kit has hung up. For four seconds there is only the rain, then three knocks. Nothing on the
## screen says what to do now.
func _knock() -> void: state.knock = 0

func _opened() -> void: effect.emit("bolt")

## The clock stands. Only the pipe on the wall knocks.
func _in_the_wall() -> void: state.knock = 0

## The hands run round to ten to seven, the rain stops, the windows turn gray. Then the
## clock ticks like any other.
func _run_clock() -> void:
	run_clock(true)

## Somebody is at the door in the morning, as soon as she has left the cord or has stood
## there for a while. He knocks again every twenty seconds.
func _comes_up() -> void: state.knock = 0

func _knocks() -> void:
	state.knock += 1
	effect.emit("knock")

## It stands open on the morning, and nobody is there.
func _draw_the_bolt() -> void:
	state.door_open = true
	effect.emit("bolt")
	_next()

func _end_shut() -> void: finish("shut")

func _end_open() -> void: finish("open")

## What she told the next one is what he will tell her.
func _last_word() -> void:
	remember("last",state.answer)
	_next()

func _end_out() -> void:
	finish("out")

func _end_lost() -> void: finish("lost")

# When something goes wrong. ---------------------------------------------------

func lost(who: String) -> bool: return who in state.lost

## Those who were lost and do not stand on the sheet yet.
func _unwritten() -> Array:
	var written := _written()
	return state.lost.filter(func(who): return who not in written)

## How many mistakes this rescue has seen.
func slips(place: String) -> int: return int(state.slips.get(place,0))

## The rescue that is at stake just now: the place she is in, and at the desk the one that
## has no pin yet. The shed in the yard belongs to the motel. In the first part nobody can
## be lost.
func at_stake() -> String:
	if first_part or state.finale!="": return ""
	var open := _open_calls()
	if state.place in open: return state.place
	if state.place=="yard" and "motel" in open: return "motel"
	if state.place=="":
		for place in _unpinned():
			if WAITING.has(place): return place
	return ""

## The clocks of a rescue. What a mistake has cost is saved on the way, or the last right
## step would be the ninth minute by itself.
func clack(minutes := 1, place := "") -> void:
	if place=="": place = at_stake()
	if place!="":
		var gone: int = state.spent.get(place,0)
		if slips(place)>0 and state.list!="ninth": minutes = clampi(NINE-1-gone,0,minutes)
		state.spent[place] = gone+minutes
	super(minutes)

## What the clocks make up for behind her back belongs to no rescue.
func until(minute: int) -> void: super.clack(minute+EVENING-int(time/60.)-works.jumps)

var _because := ""	# What the story has heard last.

## Whoever says that something was wrong has counted it. A pin beside every place that has a
## name was only a hand that slipped.
func say(scene: String) -> void:
	var new := not _speaks(works.saying,scene)
	super(scene)
	if not new or not _live: return
	if scene in WRONG:
		if _because!="pin:other": slip()
	elif scene=="school_shock":
		# The first one throws her back and costs nothing. She does not get up from the second.
		if has("shocked"): die("shock")
		else: flag("shocked")

## Something was done wrong. It costs a minute, and the third time the last one. Looking,
## asking, walking and standing about cost nothing. Nobody is lost before she has set out:
## at the desk and at the shed the third one does not count.
## And as long as he is still saying what the last one has cost, the next one costs nothing.
func slip() -> void:
	var place := at_stake()
	if place=="" or state.place in ["","yard"] and slips(place)>=SPARE or _warns(): return
	var gone: int = state.spent.get(place,0)
	state.slips[place] = slips(place)+1
	if slips(place)<=SPARE:
		clack(1,place)
		# With eight of them gone already it cannot cost another, and he does not say so.
		if place!="exchange" and slips(place)==1 and state.spent[place]==gone: say("slip_late")
		else: say(("dam_%d" if place=="exchange" else "slip_%d") % slips(place))
	elif HERSELF.has(place): die(HERSELF[place])
	else: lose(place)

func _warns() -> bool:
	return works.saying.any(func(entry: Dictionary) -> bool: return entry.scene.begins_with("slip_") or entry.scene.begins_with("dam_"))

## Two wrong pins, and now a third. He does not let her lose anybody over a map.
func _takes_it() -> bool:
	return state.place=="" and at_stake()!="" and slips(at_stake())>=SPARE and _because!="pin:other"

func _he_pins() -> void:
	var place := at_stake()
	if state.place!="" or place=="" or slips(place)<SPARE: return
	taken = PLACES[place].area.get_slice("|",0)
	effect.emit("pin")
	_stick(taken)

## Whoever waits there is gone. The place knows it at once, he says it when it has happened.
func lose(place: String) -> void:
	if not WAITING.has(place) or has(place+"_done"): return
	state.late = place
	if not lost(WAITING[place]): state.lost.append(WAITING[place])
	state.aboard.erase(WAITING[place])
	flag(place+"_lost")
	flag(place+"_done")
	# Its silences are counted, and nobody counts as long as the pocket recorder runs.
	if replaying: _stop_recorder()
	start("ninth")

func board(who: String) -> void:
	if not lost(who): super(who)

## The place she is in has nothing more to ask of her.
func over_here() -> bool: return has(state.place+"_lost")

## What stands under the goal after a mistake. Two can be waiting, so it says whose it is.
func warning() -> String:
	var place := at_stake()
	# Behind the broken door there is nothing more to be done wrong.
	if WAITING.has(place) and mute(WAITING[place]): return ""
	var who: String = PEOPLE[WAITING[place]].call if WAITING.has(place) else ""
	match slips(place) if place!="" else 0:
		1: return "%s can spare one more mistake." % (who if who!="" else "You")
		2: return "The next mistake is %s last." % (who+"'s" if who!="" else "your")
	return ""

## The sound that ended the call, for the moment in which it happens.
func last_heard() -> String: return "drawer" if state.late=="house" and "knife" in carries else LAST_HEARD.get(state.late,"")

## The rest of the nine minutes at once.
func _rattle() -> void:
	clack(NINE-int(state.spent.get(state.late,0)),state.late)
	if not jumping(): _next()

func _happens() -> void: effect.emit("ninth")

## She dies out there: "shock", "fall", "water", "river", "kit" or "valley", as the scene is called in
## which she hears it. Twice he can ring her nine minutes before.
func die(how: String) -> void:
	if state.finale!="" or state.list in ["dying","dead","lost"]: return
	if not knows("self_"+how):
		push_error("night: there is no scene self_"+how)
		return
	state.deaths += 1
	state.died = how
	if replaying: _stop_recorder()
	_cut(_anyone)
	start("lost" if state.deaths>=THRICE else "dying")

func _dies() -> void: effect.emit("died")

## From the moment in which she got into the truck, as it was saved, to the moment in which
## she is still at the desk and has the red phone in her hand. Nothing out there has happened
## yet. What it has cost her stays.
func back_from(saved: Dictionary) -> Dictionary:
	var data := saved.duplicate(true)
	data.state.merge({"list":"dead","step":0,"spoken":false,"early":"","answer":"","cut":"","queue":data.state.get("queue",[]),
		"place":"","way":"","seated":true,"contact":"","deaths":state.deaths,"died":state.died},true)
	data.works = WORKS.duplicate(true)
	data.works.stuck = saved.get("works",{}).get("stuck",0)
	data.works.rung = saved.get("works",{}).get("rung",0)
	return data

## Events while one of those is going on.
func _during(what: String, event: String) -> void:
	match what:
		"_who":
			if event.begins_with("heard:voice_who_"): _next()
		"_helped":
			if event.begins_with("heard:desk_owen_"): _next()
		"_again":
			if event.begins_with("heard:again_"): _next()
		"_password":
			if event=="heard:glass_right": _next()
			elif event=="heard:glass_wrong":
				state.step -= 1
				_begin()
		"_run_clock":
			if event=="clock:dawn" or event=="still:20": _next()
		"_comes_up":
			if event in ["did:walk","still:10","use:door","use:bolt"]:
				_knocks()
				_next()
		"_rattle":
			if event=="clacked": _next()
		"_happens":
			if event in ["did:ninth","still:10"]: _next()
		"_dies":
			if event=="did:died": _next()
			elif event=="still:5": effect.emit("died")
		"_knock": _at_the_door(event)
		"_opened":
			if event=="there:yard": start("out")
			elif event in ["did:turn_away","did:sit","still:40"]: start("open")
		"_in_the_wall":
			match event:
				"use:cord": _next()
				"use:door","use:bolt": start("opened")
				"still:20": effect.emit("pipe")
				"still:60":
					say("shut_lyle" if lost("dell") or state.knock%2==0 else "shut_dell")
					state.knock += 1

## The door. He says what he said on the first evening, in the same order: put it
## on, there you are, down the hall. The others talk in the dark with ten seconds of
## rain between them. The player decides with hands and feet: turn the bolt, or go away.
const DOOR := ["intro_light","intro_hall","door_ora","door_dell","door_alice","door_owen"]

## His sentences come from the desk behind her then, whatever they came out of on the
## first evening.
func channel_of(id: String) -> String:
	var channel := super(id)
	if channel=="radio" and (state.finale=="knock" or state.place=="" and id.begins_with("t_slip_") or state.place=="" and id.begins_with("t_lost_")): return "speaker"
	return channel

## Whoever told the next one to leave it shut has heard him say so tonight. Then he does
## not ask for the bolt. Those who were lost do not speak in here. They stand outside.
func _speakers() -> Array:
	var inside := DOOR.filter(func(scene): return (scene!="intro_hall" or str(recall("last"))!="shut") and not lost(scene.trim_prefix("door_")) and not mute(scene.trim_prefix("door_")))
	return inside+_written().filter(lost).map(func(who): return "door_lost_"+who)

## Her flashlight is on, or it has been since she came in.
func _lit() -> bool: return has("door_light") or host!=null and host.has_method("light") and host.light()

func _at_the_door(event: String) -> void:
	if not has("knocked"):
		if event.begins_with("still:") and int(event.trim_prefix("still:"))>=4:
			flag("knocked")
			effect.emit("knock")
		# Before that she only goes to the hook, or sits down again.
		elif event not in ["use:door","use:bolt"]: return
	match event:
		"look:door","look:glass","look:palm":
			# Her light falls on the glass.
			if has("door_light") and not has("door_seen") and not busy():
				flag("door_seen")
				say("intro_there")
		"did:torch": flag("door_light")
		"did:torch_off": flag("door_light",false)
		"use:door","use:bolt": start("opened")
		"did:turn_away","did:sit": start("shut")
		"still:10":
			if busy(): return
			# He does not ask for a light that is burning already.
			if state.knock==0 and _lit(): state.knock = 1
			if state.knock>=_speakers().size(): return
			say(_speakers()[state.knock])
			state.knock += 1
		"still:40":
			# She never left her chair. That is an answer as well.
			if state.knock>=_speakers().size(): start("shut")
