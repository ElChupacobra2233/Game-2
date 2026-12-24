extends RefCounted
## The game without a picture and without a sound: what main.gd, town/host.gd and
## town/town.gd do for the story, as far as the story can notice it. One spoken
## line takes a second here. The nine places are only their names, their ways and
## what they tell the story, taken from town/blank/plain.gd.
##
## A test plays on this with the hands of a player: use(), look(), lift(),
## put_down(), dial(), pin(), answer(), go(), ask_him(), wait(). go_on() does what
## the story waits for right now. HWH_NIGHT names another script than night.gd.

const NIGHT := "res://town/night.gd"
const PLAIN := "res://town/blank/plain.gd"
const LINE := 1.		# Seconds one spoken line takes.
const FRAME := .25
const WAY := ">"

var night
var past := {}			# remember() and recall(): what outlasts a night.
var place := ""
var receiver := ""
var seated := false
var rows: Array = []	# The first line is being spoken, the others wait.
var retry := {}			# The last retry point.
var told := PackedStringArray()		# What happened, for whoever has to find out why.
var faults := PackedStringArray()
var said := {}			# Scenes that were heard to their end.
var clacks := 0
var saves := 0
var loads := 0
var hangups := 0
var dice := RandomNumberGenerator.new()
var ends := ""	# "shut", "open" or "out": what she does at the last door. "" leaves it to the dice.
var mistakes := 0.	# How often her work goes wrong in a place,
var deadly := .2	# and how many of these times she does not come out of it.
var deaths := 0		# In all nights.
var _fate := ""		# What the night has said and the host has to do: "ninth" or "died".
var _plain: Dictionary
var _left := 0.
var _minute := 0
var _rung := 0			# Clacks since the clock was looked at last.
var _runs := false		# The hands run round by themselves, once, at the end.
var _since := -1.		# Seconds since the last word on the red phone, -1 when that is over.

static func script_path() -> String:
	var other := OS.get_environment("HWH_NIGHT")
	return other if other!="" else NIGHT

func _init(number := 0) -> void:
	dice.seed = number
	_plain = load(PLAIN).PLACES

# The night. -------------------------------------------------------------------

func open() -> void:
	_new()
	retry = {}
	night.act("begin")

## The story and this know each other. Without a word they would stay in memory for good.
func close() -> void:
	if night: night.host = null
	night = null

func _new() -> void:
	close()
	night = load(script_path()).new()
	night.host = self
	rows.clear()
	receiver = ""
	place = ""
	seated = false
	_runs = false
	_since = -1.
	_fate = ""
	night.line.connect(_line)
	night.effect.connect(_effect)
	night.checkpoint.connect(_checkpoint)
	night.dropped.connect(_dropped)
	night.travel.connect(go)
	if night.has_signal("hush"): night.hush.connect(_hush)
	night.state.place = ""
	night.state.seated = false
	_minute = int(night.time/60.)

func note(text: String) -> void: told.append(text)

func fault(text: String) -> void:
	note("!!! "+text)
	if faults.size()<20: faults.append(text)

func clock() -> String:
	var at := posmod(int(night.time/60.)+23*60+47,1440)
	return "%02d:%02d" % [at/60,at%60]

func over() -> bool: return night.ending!=""

func quiet() -> bool: return rows.is_empty() and not night.jumping() and not _runs

func _line(id: String, speaker: String, words: String) -> void:
	if _since>=0. and night.replaying=="": fault("%s is said %.2f seconds after the red call" % [id,_since])
	rows.append({"id":id,"speaker":speaker,"text":words})

func _effect(id: String) -> void:
	if id=="clack":
		clacks += 1
		_rung += 1
	if id in ["ninth","died"]: _fate = id
	note("   * "+id)

func _checkpoint() -> void: retry = save(true)

func _hush(scenes: Array) -> void:
	for scene in scenes:
		var takes: Array = night.takes(scene)
		rows = rows.filter(func(row): return row.id not in takes)

func _dropped() -> void:
	if receiver=="": return
	receiver = ""
	note("   (the other end hangs up)")
	night.act("hangup")

# What the story asks its host. ------------------------------------------------

func speaking() -> bool: return not rows.is_empty()

func where() -> String: return place

func queued(scene: String) -> bool:
	var takes: Array = night.takes(scene)
	return rows.any(func(row): return row.id in takes)

func heard(scene: String) -> void: said[scene] = int(said.get(scene,0))+1

func mouth(_channel: String, _at: Vector3) -> void: pass

func voice(_scene: String, _at: Vector3, _channel: String) -> void: pass

func remember(key: String, value: Variant) -> void: past[key] = value

func recall(key: String, otherwise: Variant = null) -> Variant: return past.get(key,otherwise)

## As in town/host.gd: he is on the loudspeaker or in the receiver, out there on the radio.
func channel(id: String) -> String:
	var out: String = night.channel_of(id)
	if place!="": return "radio" if out=="speaker" else out
	if out=="": return "red" if receiver=="red" else "phone"
	if out in ["phone","speaker"]: return "speaker" if night.hands_free and receiver!="beige" else "phone"
	return out

# Time. ------------------------------------------------------------------------

func wait(seconds: float) -> void:
	var end := seconds
	while end>0. and not over():
		end -= FRAME
		night.tick(FRAME)
		_listen(FRAME)
		_speak(FRAME)
		if night.hands_free and receiver=="beige": receiver = ""
		_look_at_clock()
		_dark()

## What the host does while the screen is black. The ninth minute happens. Or she has died, and
## then she is back at the desk, at the time at which she got into the truck, with the red
## receiver at her ear. The third time she stays there.
func _dark() -> void:
	var what := _fate
	_fate = ""
	if what=="ninth": night.act("did:ninth")
	if what!="died": return
	deaths += 1
	if night.state.deaths>=3:
		night.act("did:died")
		return
	if retry.is_empty() or retry.place not in ["ride",""]: fault("the way back from death leads to '%s'" % retry.get("place","?"))
	var back := retry.duplicate(true)
	back.shift = night.back_from(back.shift)
	back.place = ""
	back.queue = []
	load_from(back)
	loads -= 1
	seated = true
	night.state.seated = true
	if night.ringing!="red": fault("the red phone does not ring after her death at "+here())
	else: lift("red")

func _speak(dt: float) -> void:
	if rows.is_empty(): return
	_left -= dt
	if _left<=0.: skip()

func skip() -> void:
	if rows.is_empty(): return
	var row: Dictionary = rows.pop_front()
	_left = LINE
	note("      %s%s" % [row.speaker+": " if row.speaker else "",row.text])
	night.finish_take(row.id)
	if receiver=="red" and rows.is_empty() and row.id==night.takes(night.state.last_red).back(): _since = 0.

## Three and a half seconds in which nobody speaks and nothing rings, unless she hangs up.
func _listen(dt: float) -> void:
	if _since<0.: return
	_since += dt
	if night.ringing!="": fault("the %s phone rings %.2f seconds after the red call" % [night.ringing,_since])
	if _since>=3.5-dt: _since = -1.

## Until nobody speaks any more and the clock stands.
func settle(limit := 120.) -> void:
	var most := limit
	while (rows or night.jumping()) and most>0. and not over():
		if rows: skip()
		night.tick(FRAME)
		_listen(FRAME)
		if night.hands_free and receiver=="beige": receiver = ""
		_look_at_clock()
		_dark()
		most -= FRAME
	if most<=0.: fault("nobody stops speaking, or the clock never stands: "+here())

## It moves only by clacks, a minute each, and never back. Once, at the very end,
## the hands run round to the morning.
func _look_at_clock() -> void:
	var now := int(night.time/60.)
	if now==_minute:
		_rung = 0
		return
	if now<_minute: fault("the clock went back from minute %d to %d" % [_minute,now])
	elif night.state.get("finale","") in ["dawn","kit"]: pass
	elif now-_minute>_rung: fault("the clock moved %d minutes with %d clacks" % [now-_minute,_rung])
	_minute = now
	_rung = 0

# Saves. -----------------------------------------------------------------------

func save(clean := false) -> Dictionary:
	saves += 1
	return bytes_to_var(var_to_bytes({"shift":night.dump(),"queue":[] if clean else rows,"place":place}))

func load_from(data: Dictionary) -> void:
	loads += 1
	note("   (loads a save, %s)" % data.place)
	_new()
	night.restore(data.shift)
	place = data.place
	night.state.place = place
	seated = false
	night.state.seated = false
	rows = night.restored_speech(data.queue,[])
	_minute = int(night.time/60.)
	night.act("begin")

# Hands. -----------------------------------------------------------------------

func use(id: String) -> void:
	if place!="":
		note("> uses "+id)
		_in_place(id)
		return
	if receiver!="" and id not in ["speaker","red","beige"]: put_down()
	note("> uses "+id)
	match id:
		"door","bolt":
			var way := str(night.state.get("way",""))
			if night.state.get("finale","")=="opened": go("station>yard")
			elif way!="": go(way)
			else: night.act(id)
		"speaker":
			if night.ringing=="beige": lift("beige")
			else: night.act("speaker")
		"red","beige": lift(id)
		"chair": sit()
		"tape": night.replay()
		_: night.act(id)

func lift(line: String) -> void:
	var rings: bool = night.ringing==line
	var cut := rows.duplicate()
	rows.clear()
	receiver = line
	_since = -1.
	note("> lifts "+line)
	for row in cut: night.finish_take(row.id)
	if rings or line=="red": night.act(line)

func put_down() -> void:
	if receiver=="": return
	hangups += 1
	note("> hangs up")
	rows = rows.filter(func(row): return channel(row.id) not in ["phone","red"])
	receiver = ""
	_since = -1.
	night.act("hangup")

func dial(number: String) -> void:
	if place!="": return
	if receiver!="beige": lift("beige")
	note("> dials "+number)
	night.act("dial:"+number)

func pin(area: String) -> void:
	if place!="": return
	note("> pin "+area)
	night.act("pin:"+area)

func look(id: String) -> void:
	note("> looks at "+id)
	night.act("look:"+id)

func answer(id: String) -> void:
	if not night.offered.has(id): return
	note("> says: "+str(night.offered[id]))
	night.act("say:"+id)

func does(what: String) -> void:
	note("> "+what)
	if what=="stand": seated = false
	night.state.seated = seated
	night.act("did:"+what)

func sit() -> void:
	if place!="": return
	seated = true
	does("sit")

## Key T. Out there it takes the radio.
func ask_him() -> bool:
	if place!="" and not night.state.get("radio",false): return false
	note("> T")
	night.help()
	return true

# Ways. ------------------------------------------------------------------------

func go(way: String) -> void:
	if receiver!="": put_down()
	seated = false
	night.state.seated = false
	var to := way.get_slice(WAY,1).get_slice(":",0)
	place = "" if to=="station" else to
	note("> goes %s, %s" % [way,clock()])
	night.state.place = place
	night.act("there:"+place if place!="" else "home")
	if place=="yard" and night.state.get("finale","")=="opened": night.act("did:step_out")

## The ways that are open from here, as the places keep them.
func ways() -> Array:
	if place=="": return [night.state.way] if night.state.get("way","")!="" else []
	var out := []
	for way: String in _plain[place].ways:
		var to := way.get_slice(WAY,1)
		if to=="station" and night.state.get("barred",false): continue
		if place=="yard" and to=="ride" and (not night.state.get("truck_key",false) or _no_bottle() or night.state.get("finale","")!=""): continue
		if place=="ride" and to!="station":
			if night.full(): continue	# One rescue at a time.
			if to=="exchange" and not night.has("exchange_called"): continue
		if way=="exchange>poles" and not night.has("exchange_done"): continue
		out.append(way)
	return out

func _no_bottle() -> bool: return night.has("motel_called") and not night.has("motel_done") and not night.has("bottle_full")

func to(there: String) -> bool:
	for way: String in ways():
		if way.get_slice(WAY,1).get_slice(":",0)==there:
			go(way)
			return true
	return false

# Places. ----------------------------------------------------------------------

## A thing in a place, or the next step of the work there ("work").
func _in_place(id: String) -> void:
	if place=="yard":
		if id=="pipe": night.state.pipe_fixed = true
		if id=="bottle_full":
			if not night.has("motel_called"): return
			night.flag("bottle_full")
		night.tell(id)
	elif id=="work": _work()

## Everything that has to be done there is a row of steps that cost a minute or two.
func _work() -> void:
	var about: Dictionary = _plain[place]
	if not about.has("steps") or not night.has(place+"_called") or night.has(place+"_done"): return
	if dice.randf()<mistakes:
		if dice.randf()<deadly:
			note("> dies in "+place)
			night.die({"motel":"fall","cells":"water","kit":"river","exchange":"valley"}.get(place,"shock"))
		else:
			note("> does something wrong")
			night.slip()
		return
	var count: int = int(night.state.get("work_"+place,0))+1
	night.state["work_"+place] = count
	night.clack(dice.randi_range(0,2))
	if place=="kit" and count==about.steps-1: night.flag("exchange_key")
	if count<about.steps: return
	for who: String in about.who: night.board(who)
	night.flag(place+"_done")

# What the story waits for. ----------------------------------------------------

## Where the story stands.
func here() -> String:
	return "%s:%s%s at %s %s" % [night.state.list if night.state.list else "open",night.state.step,"" if night.state.get("spoken",true) else "'",
		place if place else "station",night.state.get("finale","")]

## What a report of a dead end has to tell.
func facts() -> String:
	var state: Dictionary = night.state
	return "way %s, rings %s, cut %s, answers %s, flags %s, aboard %s, calls to come %s, busy %s, works %s" % [state.way,night.ringing,
		state.get("cut",""),str(night.offered.keys()),str(state.flags.keys()),str(state.aboard),str(state.queue),night.busy(),str(night.works)]

## Does it. False when there is nothing that a player could do.
func go_on() -> bool:
	if over(): return false
	if not quiet():
		settle()
		return true
	var state: Dictionary = night.state
	if state.get("cut","")!="":
		if place!="": return _homewards()
		_answer_the(state.cut)
		return true
	if not night.offered.is_empty():
		var ids: Array = night.offered.keys()
		answer(ids[dice.randi()%ids.size()])
		return true
	if state.list=="": return _roam()
	if state.box=="lifted" and place=="": return _towards("yard")
	var step: Array = night._step()
	match step[0]:
		"ring":
			if place!="": return _homewards()
			if state.spoken: return false
			_answer_the(step[1])
		"ask": return _wish(step[2],state.spoken)
		"offer": return false
		"wait": wait(float(step[1])+1.)
		"call": return _scene(step[1])
		_: return false
	return true

## A phone rings a moment after the last call at the earliest.
func _answer_the(phone: String) -> void:
	put_down()
	if night.ringing!=phone: wait(3.)
	if night.ringing!=phone: fault("%s does not ring at %s" % [phone,here()])
	use(phone)

func _wish(event: String, spoken: bool) -> bool:
	var wishes := event.split("|")
	var wish: String = wishes[dice.randi()%wishes.size()]
	var what := wish.get_slice(":",1)
	match wish.get_slice(":",0):
		"use":
			if place!="": return _homewards()
			use(what)
		"look":
			if place!="": return _homewards()
			look(what)
			if not spoken: wait(1.)
		"still": wait(float(what)+1.)
		"dial":
			dial(what)
		"pin": pin(what)
		"did":
			does(what)
		"help": return ask_him()
		"there": return _towards(what)
		"home": return _homewards()
		"place":
			var at: String = "yard"
			if place!=at: return _towards(at)
			use(what)
		_: return false
	return true

func _homewards() -> bool: return _towards("station")

## One step on the way there.
func _towards(there: String) -> bool:
	if to(there): return true
	if place=="":
		if ways().is_empty(): return false
		go(ways()[0])
		return true
	if place=="ride": return to("station")
	return to("ride") or to("station") or to("yard")

## The open town.
func _roam() -> bool:
	var state: Dictionary = night.state
	if night.full(): return _homewards() if place!="" else false
	var waiting: Array = night._open_calls()
	if waiting.is_empty():
		if place=="exchange": return to("poles")
		if place!="": return _homewards()
		if state.queue.is_empty(): return false
		if seated: does("stand")
		sit()
		return true
	if place in waiting:
		use("work")
		return true
	var there: String = waiting[dice.randi()%waiting.size()]
	if place=="":
		var pins: Array = night._unpinned()
		if pins and dice.randf()<.75:
			pin(night.PLACES[pins[dice.randi()%pins.size()]].area.get_slice("|",0))
			return true
		return to("ride") or to("yard")
	if place=="yard":
		if _no_bottle():
			use("bottle_full")
			return true
		return to("ride")
	return _towards(there)

## Steps of the last hour that no single event ends.
func _scene(what: String) -> bool:
	match what:
		"_knock":
			for i in dice.randi()%8: wait(11.)
			var choice: int = dice.randi()%4
			if ends!="": choice = choice%3 if ends=="shut" else 3
			match choice:
				0: does("turn_away")
				1: sit()
				2: wait(130.)
				3: use("bolt")
		"_opened":
			var choice: int = dice.randi()%3
			if ends!="": choice = 2 if ends=="out" else choice%2
			match choice:
				0: does("turn_away")
				1: wait(45.)
				2: go("station>yard")
		"_in_the_wall":
			if dice.randf()<.4: wait(dice.randf_range(10.,140.))
			if dice.randf()<.8: use("cord")
			else: use("bolt")
		"_run_clock": wait(21.)
		"_happens","_dies": wait(1.)
		_: return false
	return true
