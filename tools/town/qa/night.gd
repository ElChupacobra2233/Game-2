extends SceneTree
## The whole night by clumsy players, a hundred or as many as wanted, through the real story.gd and
## night.gd, without a picture: they hang up in the middle of a word, dial wrong
## numbers, put pins anywhere, try the door too early, press T and R, wait, save,
## load and retry at any moment. Everyone plays two nights, in any order of the
## places and to any ending. Two of three make mistakes at their work as well: they lose
## people, die out there and come back, or lose the whole night.
## Then the careful ones: they save and load at every step.
##
##   godot --headless --path game -s ../tools/town/qa/night.gd -- [players=100] [first=0] [careful=6] [tell=NUMBER]
##
## tell=17 prints everything that happens to player 17. The last line is
## NIGHT  ok  or  NIGHT  NOT OK, and the exit code follows it.

const Desk := preload("desk.gd")
const NUMBERS := ["6211","2174","0009","4170","1234","3103","0000","9999"]
const AREAS := ["Quarry","School","Ridge","Cider","Pine","Bench","Kit","Sheriff","Exchange","Fire2","other"]
const THINGS := ["door","bolt","map","window","clock","coat","chair","lamp","sheet","notes","tape","flashlight","handset","cord","speaker","red","beige","photo","directory"]
const DOES := ["sit","stand","walk","turn","torch","torch_off","turn_away","step_out"]
const STEPS := 4000

var args := {"players":100,"first":0,"careful":6,"tell":-1}
var bad := 0
var ends := {}
var orders := {}
var lost := {}	# How many nights have lost so many people.
var said := {}
var sum := {"saves":0,"loads":0,"hangups":0,"steps":0,"most":0,"nights":0,"deaths":0}

func _initialize() -> void:
	for each in OS.get_cmdline_user_args():
		if "=" in each: args[each.get_slice("=",0)] = int(each.get_slice("=",1))
	var began := Time.get_ticks_msec()
	if args.tell>=0: play(args.tell,true)
	else:
		for number in args.players: play(args.first+number,false)
		for number in args.careful: careful(number)
	var wrong := bad>0
	for end in ["shut","open","out","lost"]:
		if args.tell<0 and not ends.has(end):
			wrong = true
			print("nobody came to the ending ",end)
	print("orders of the places: ",orders)
	print("people lost in a night: ",lost,", deaths: ",sum.deaths)
	var line := "%d nights, %d stuck or wrong, endings %s, %d orders, %d saves, %d loads, %d calls hung up, most steps %d, %.0f s" % [
		sum.nights,bad,str(ends),orders.size(),sum.saves,sum.loads,sum.hangups,sum.most,.001*(Time.get_ticks_msec()-began)]
	_write_said()
	print("NIGHT  ","NOT OK" if wrong else "ok","  ",line)
	quit(1 if wrong else 0)

## The scenes that somebody has heard, for story.py.
func _write_said() -> void:
	var at := ProjectSettings.globalize_path("res://../build/qa/town")
	DirAccess.make_dir_recursive_absolute(at)
	var file := FileAccess.open(at.path_join("heard.json"),FileAccess.WRITE)
	if file: file.store_string(JSON.stringify(said,"\t",true))

func play(number: int, loud: bool) -> void:
	var desk := Desk.new(number)
	var clumsy: float = [.4,.12,.03][number%3]
	desk.mistakes = [0.,.12,.3][number/3%3]
	for turn in 2:
		desk.told.clear()
		desk.said = {}
		var last := str(desk.past.get("last",""))
		desk.open()
		var why := _through(desk,clumsy)
		if why=="" and last!="" and not desk.said.has("again_"+last): why = "the second night does not know the answer "+last
		_count(desk)
		if loud: print("\n".join(desk.told))
		if why!="": _wrong("player %d, night %d" % [number,turn+1],why,desk,loud)
	desk.close()

func _wrong(who: String, why: String, desk: Desk, loud := false) -> void:
	bad += 1
	if bad>4: return
	print(who,": ",why)
	if not loud: print("\n".join(desk.told.slice(-30)))

func _count(desk: Desk) -> void:
	sum.nights += 1
	sum.saves += desk.saves
	sum.loads += desk.loads
	sum.hangups += desk.hangups
	sum.deaths += desk.deaths
	desk.deaths = 0
	desk.saves = 0
	desk.loads = 0
	desk.hangups = 0
	ends[desk.night.ending_id] = int(ends.get(desk.night.ending_id,0))+1
	var gone: int = desk.night.state.lost.size()
	lost[gone] = int(lost.get(gone,0))+1
	if gone==0 and desk.night.ending_id!="lost":
		var order := " ".join(desk.night.state.guests)
		orders[order] = int(orders.get(order,0))+1
	for scene in desk.said: said[scene] = int(said.get(scene,0))+int(desk.said[scene])

## Plays to the end. Returns what went wrong, or nothing.
func _through(desk: Desk, clumsy: float) -> String:
	var steps := 0
	var still := 0
	var before := ""
	while not desk.over():
		steps += 1
		if steps>STEPS: return "no end after %d steps, %s" % [STEPS,desk.here()]
		if desk.dice.randf()<clumsy:
			if desk.rows and desk.dice.randf()<.7: desk.wait(desk.dice.randf_range(.25,3.))
			if not desk.over(): _blunder(desk)
			continue
		if not desk.go_on():
			# A sentence that was cut off is said again after five quiet seconds.
			desk.wait(11.)
			if desk.quiet() and not desk.go_on(): still += 4
		var now := desk.here()+desk.clock()+str(desk.night.state.hash())
		still = still+1 if now==before else 0
		before = now
		if still>12: return "nothing goes on at %s, step %s, %s" % [desk.here(),str(desk.night._step()),desk.facts()]
	sum.steps += steps
	sum.most = maxi(sum.most,steps)
	return _judge(desk)

func _judge(desk: Desk) -> String:
	if desk.faults: return desk.faults[0]
	var night = desk.night
	if night.ending_id=="lost": return "" if night.state.deaths==3 else "the night is lost after %d deaths" % night.state.deaths
	if night.ending_id not in ["shut","open","out"]: return "an ending called "+str(night.ending_id)
	if night.state.deaths>2: return "she has died %d times and the night goes on" % night.state.deaths
	if night.state.sheet.size()!=6: return "%d names on the sheet" % night.state.sheet.size()
	# Whoever was lost stands there, too, and nobody is both.
	var names := {}
	for who in night.state.guests+night.state.lost: names[who] = true
	if names.size()!=6 or night.state.guests.size()+night.state.lost.size()!=6: return "the guests are %s, lost are %s" % [night.state.guests,night.state.lost]
	for row in night.state.sheet:
		if row.get("lost",false)!=(row.id in night.state.lost): return "the sheet is wrong about "+row.id
	for place in night.PLACES:
		if not night.has(place+"_done"): return "nobody has been to "+place
	return ""

## Whatever a player may do that nobody has asked for.
func _blunder(desk: Desk) -> void:
	var dice := desk.dice
	match dice.randi()%15:
		0,1: desk.put_down()
		2: desk.load_from(desk.save())
		3: if desk.retry: desk.load_from(desk.retry)
		4: desk.dial(NUMBERS[dice.randi()%NUMBERS.size()])
		5: desk.pin(AREAS[dice.randi()%AREAS.size()])
		6,7: if desk.place=="": desk.use(THINGS[dice.randi()%THINGS.size()])
		8: desk.look(["clock","map","window","glass","door","palm","coat","sheet","phone_red"][dice.randi()%9])
		9: desk.ask_him()
		10: desk.night.replay()
		11: desk.wait([3.,6.,11.,21.,41.,65.][dice.randi()%6])
		12:
			var ways := desk.ways()
			if ways: desk.go(ways[dice.randi()%ways.size()])
		13:
			var what: String = DOES[dice.randi()%DOES.size()]
			if what=="sit": desk.sit()
			elif what not in ["turn_away","step_out"] or desk.place=="": desk.does(what)
		14:
			if desk.place=="yard": desk.use(["pipe","box_lift","window_seen","truck_key","south_door"][dice.randi()%5])
			elif desk.place!="": desk.use("work")
			else: desk.night.act("say:nothing_like_it")

## Saves and loads at every step, and in the middle of what is said at every step.
## The loaded night has to stand where the saved one stood.
func careful(number: int) -> void:
	var desk := Desk.new(5000+number)
	desk.mistakes = [0.,.1,.25][number%3]
	desk.open()
	var steps := 0
	var why := ""
	var loaded := {}	# A call that was open rings from the start again, so every moment is loaded once.
	while why=="" and not desk.over() and steps<STEPS:
		steps += 1
		if desk.rows and number%2: desk.wait(desk.dice.randf_range(0.,2.))
		else: desk.settle()
		if desk.over(): break
		var before := _picture(desk)
		# A load ends every open call: it rings again, or she dials once more.
		var calm: bool = desk.quiet() and desk.receiver=="" and desk.night.state.cut=="" and desk.night.works.talk.is_empty()
		var moment := "%s %s %d" % [before,desk.receiver,desk.rows.size()]
		if moment not in loaded:
			loaded[moment] = true
			desk.load_from(desk.save())
		if calm:
			desk.settle()
			var after := _picture(desk)
			if after!=before and not desk.over(): why = "saved at %s, loaded at %s" % [before,after]
		if why=="" and not desk.over() and not desk.go_on():
			desk.wait(11.)
			if not desk.go_on() and desk.quiet(): why = "nothing to do after loading at "+desk.here()
	if steps>=STEPS: why = "no end after %d steps, %s" % [STEPS,desk.here()]
	if why=="": why = _judge(desk)
	_count(desk)
	if why!="": _wrong("careful player %d" % number,why,desk)
	desk.close()

func _picture(desk: Desk) -> String:
	return "%s, %s, goal \"%s\", rings %s, answers %s" % [desk.here(),desk.clock(),desk.night.goal(),desk.night.ringing,str(desk.night.offered.keys())]
