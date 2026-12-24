extends SceneTree
## Every moment of the night at which nobody speaks and no clock jumps, and two
## questions to each of them.
##
##   direction   Does the player know what to do? There is a goal line, or an answer
##               on the screen, or it is one of the five places where silence is
##               meant. Key T brings a sentence, or at least the knock of the pipe,
##               and a sentence wherever the key stands under the goal line.
##               And what the goal asks for is possible: a phone that has to be
##               answered rings, a door that has to be gone through is open. The
##               places bring their own goals and hints, places.py asks those.
##   time        What does waiting cost? Nobody touches anything for ten minutes.
##               The clock does not move, nothing that was there is gone, nothing
##               waits for more than twenty seconds, and the night can still be
##               played to its end with six names on the sheet.
##
##   godot --headless --path game -s ../tools/town/qa/moments.gd -- direction|time [walks=8] [list=1]
##
## list=1 prints every moment with its goal and what T says. The last line is
## DIRECTION or TIME, then ok or NOT OK, and the exit code follows it.

const Desk := preload("desk.gd")
const LONG := 600.	# Seconds in which nobody does anything.
const MOST := 20.	# The longest that a step may wait for.
const FRAME := .25
const LISTS := ["handover","school","home","house","motel","kit_first","cells","kit","exchange","door","opened","shut","open","out"]
const WORKSHOPS := ["school","house","motel","cells","kit","exchange","ride"]	# These bring their own goals and hints.

var args := {"walks":8,"list":0}
var ask := "direction"
var moments := {}	# Name -> {save, goal, answers, way}
var bad := 0
var silent := PackedStringArray()
var written := {}	# Every step that waits for her or for a phone, as the lists have it ...
var stood := {}		# ... and those at which a walk has really stood.

func _initialize() -> void:
	for each in OS.get_cmdline_user_args():
		if "=" in each: args[each.get_slice("=",0)] = int(each.get_slice("=",1))
		else: ask = each
	var began := Time.get_ticks_msec()
	for number in args.walks: walk(number)
	_reached()
	var names := moments.keys()
	names.sort()
	for name in names:
		var desk := _stand(moments[name])
		if not desk.over():
			if ask=="time": waits(desk,name,moments[name])
			else: directs(desk,name,moments[name])
		desk.close()
	if ask=="direction": print("Silence is meant at: ",", ".join(silent))
	print("%s  %s  %d moments, %d steps that wait, %d wrong, %.0f s" % [ask.to_upper(),"NOT OK" if bad or names.is_empty() else "ok",names.size(),written.size(),bad,.001*(Time.get_ticks_msec()-began)])
	quit(1 if bad or names.is_empty() else 0)

func wrong(name: String, why: String) -> void:
	bad += 1
	if bad<=40: print("  ",name,": ",why)

## A player who makes no mistakes, but another choice each time.
func walk(number: int) -> void:
	var desk := Desk.new(9000+number)
	if number%3: desk.past.last = ["","shut","open"][number%3]
	desk.ends = ["shut","open","out"][(number+int(number/3.))%3]
	desk.open()
	var steps := 0
	while not desk.over() and steps<3000:
		steps += 1
		desk.settle()
		if desk.over(): break
		# While a bell takes its breath there is nothing to see yet.
		if desk.night.works.bells and desk.night.ringing=="": desk.wait(3.)
		var name := _name(desk)
		if not moments.has(name): moments[name] = desk.save()
		_stand_at(desk.night)
		if not desk.go_on(): desk.wait(11.)
	if not desk.over(): wrong("walk %d" % number,"has no end, "+desk.here())
	desk.close()

func _stand_at(night) -> void:
	var list: String = night.state.list
	if list=="": return
	var steps: Array = night._steps(list)
	for i in steps.size():
		if steps[i][0] in ["ask","ring","wait"]: written["%s, %s" % [list,steps[i].slice(0,3)]] = true
	stood["%s, %s" % [list,night._step().slice(0,3)]] = true
	stood[list] = true

## A moment at which no walk has stood has not been asked either.
func _reached() -> void:
	for list in LISTS:
		if not stood.has(list): wrong(list,"no walk has come here")
	for step in written:
		if not stood.has(step): wrong(step,"no walk has stood at this step")

func _name(desk: Desk) -> String:
	var night = desk.night
	var state: Dictionary = night.state
	var out := "%s/%s%s" % [state.list if state.list else "open",state.step if state.list else ",".join(night._open_calls()),"" if state.get("spoken",true) else "'"]
	out += " at "+(desk.place if desk.place else "station")
	if state.get("finale",""): out += ", "+state.finale
	if state.list=="":
		var pins: Array = night._unpinned()
		if pins: out += ", no pin for "+",".join(pins)
		if state.aboard: out += ", with "+",".join(state.aboard)
		if state.queue: out += ", next "+str(state.queue[0])
	return out

func _stand(data: Dictionary) -> Desk:
	var desk := Desk.new(1)
	desk._new()
	desk.load_from(data)
	desk.settle()
	if desk.night.works.bells and desk.night.ringing=="": desk.wait(3.)
	desk.settle()
	return desk

# Direction. -------------------------------------------------------------------

## Five places where silence is meant, and the breath that a step takes by itself.
func _meant(desk: Desk) -> bool:
	var state: Dictionary = desk.night.state
	if state.list!="" and desk.night._step()[0]=="wait": return true
	match state.list:
		"door": return desk.night._step()[1]=="_knock" if desk.night._step()[0]=="call" else false
		"shut","open","opened": return true
		"out": return desk.night._step()[0]=="ask"
		"home": return desk.night._looks_round()	# Four seconds for the room, then he speaks.
	return false

func directs(desk: Desk, name: String, data: Dictionary) -> void:
	var night = desk.night
	var goal: String = night.goal()
	var answers: Dictionary = night.offered
	var here := name
	if _name(desk)!=name: here = "%s, after a load %s" % [name,_name(desk)]
	if goal=="" and answers.is_empty():
		if _meant(desk):
			if name not in silent: silent.append(name)
		elif desk.place in WORKSHOPS and night.state.list=="" and not night.has(desk.place+"_done"): pass
		else: wrong(here,"no goal, no answer, nobody speaks")
	else: _possible(desk,here,goal)
	# Three times T. The third one says it outright.
	var words := PackedStringArray()
	var keys: Array = night.keys() if night.has_method("keys") else []
	for i in 3:
		if desk.place in WORKSHOPS or desk.place!="" and not night.state.get("radio",false): break
		desk.settle()
		var told := desk.told.size()
		night.help()
		if desk.rows: words.append(" ".join(desk.rows.map(func(row): return row.text)))
		elif night.state.step!=data.shift.state.step or night.state.list!=data.shift.state.list:
			words.append("(goes on)")
			break
		elif "help" in keys:
			wrong(here,"key T stands under the goal and brings nothing")
			break
		else:
			var last := "\n".join(desk.told.slice(told))
			words.append("(the pipe)" if "* pipe" in last else "")
			if last!="" or night.state.list!=data.shift.state.list or night.state.step!=data.shift.state.step: break
			# Out of doors host.gd lets the radio crackle. Before he is on the loudspeaker
			# there is nobody to ask, and the key is not offered (that is asked above).
			if desk.place!="": words[-1] = "(the radio)"
			# With an answer on the screen it is her turn: the goal line comes forward again.
			elif night.state.get("speaker",false) and answers.is_empty(): wrong(here,"T brings nothing. Goal \"%s\"" % goal)
			break
	desk.settle()
	if args.list: print("%-58s goal \"%s\"%s   T: %s" % [name,goal,"  answers "+" / ".join(answers.values()) if answers else ""," | ".join(words)])

## What the line asks for can be done.
func _possible(desk: Desk, here: String, goal: String) -> void:
	var night = desk.night
	var at_home: bool = desk.place==""
	if "Answer the phone" in goal and night.ringing!="beige" and not night.busy(): wrong(here,"\"%s\" and the beige phone is silent" % goal)
	if "Pick up the red phone" in goal and night.ringing!="red" and not night.busy(): wrong(here,"\"%s\" and the red phone is silent" % goal)
	if ("Go out" in goal or "open the door" in goal) and at_home and night.state.way=="": wrong(here,"\"%s\" and the bolt is shut" % goal)
	if "Sit down" in goal and night.state.queue.is_empty(): wrong(here,"\"%s\" and no call is waiting" % goal)
	if "Drive" in goal and desk.place in ["","yard"]: wrong(here,"\"%s\" without a truck" % goal)
	if "Take" in goal and "to the station" in goal and at_home: wrong(here,"\"%s\" in the station" % goal)
	if "pin" in goal and not at_home: wrong(here,"\"%s\" away from the map" % goal)

# Time. ------------------------------------------------------------------------

func waits(desk: Desk, name: String, data: Dictionary) -> void:
	var night = desk.night
	var step: Array = night._step() if night.state.list!="" else []
	if step and step[0]=="wait" and step[1]>MOST: wrong(name,"waits for %d seconds" % step[1])
	var minute := int(night.time/60.)
	var before := _name(desk)
	var goal: String = night.goal()
	var rings: String = night.ringing
	var answers: Array = night.offered.keys()
	var spent := 0.
	var moved := ""
	var unasked := 0
	while spent<LONG and not desk.over():
		if desk.rows:
			unasked += 1
			while desk.rows: desk.skip()
		night.tick(FRAME)
		desk._look_at_clock()
		spent += FRAME
		if moved=="" and _name(desk)!=before: moved = "%.0f s, %s" % [spent,_name(desk)]
	var last: bool = night.state.get("finale","") not in ["","names","outside"]
	if args.list: print("%-58s %s" % [name,"goes on by itself after "+moved if moved else "stands still, he speaks %d times" % unasked])
	if desk.faults: wrong(name,desk.faults[0])
	if not last:
		# Only a step that says "wait" or "still", or a call that comes to whoever sits
		# already, may go on by itself. What the clock does then belongs to the story.
		if moved and not _by_itself(step,data): wrong(name,"goes on by itself after "+moved)
		elif moved=="" and int(night.time/60.)!=minute: wrong(name,"ten idle minutes cost %d minutes of the night" % (int(night.time/60.)-minute))
		if moved=="":
			if night.goal()!=goal: wrong(name,"the goal was \"%s\" and is \"%s\"" % [goal,night.goal()])
			if night.ringing!=rings: wrong(name,"\"%s\" rang and \"%s\" does" % [rings,night.ringing])
			if night.offered.keys()!=answers: wrong(name,"the answers have changed")
	var steps := 0
	while not desk.over() and steps<3000:
		steps += 1
		if not desk.go_on(): desk.wait(11.)
	if not desk.over(): wrong(name,"has no end after ten idle minutes, "+desk.here())
	elif night.state.sheet.size()!=6: wrong(name,"%d names on the sheet after ten idle minutes" % night.state.sheet.size())

func _by_itself(step: Array, data: Dictionary) -> bool:
	if step.is_empty(): return not data.shift.state.queue.is_empty()
	if step[0]=="wait": return true
	if data.shift.state.list=="home" and data.shift.state.step==0 and not data.shift.state.spoken: return true
	return step[0]=="ask" and "still:" in str(step[2])
