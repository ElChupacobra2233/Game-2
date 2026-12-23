extends RefCounted
## The talking is done and nobody hangs up. The panel folds, the receiver stays
## at her ear and the other end goes about its business. Nothing on the screen
## says that she may stay.
##
## What happens over there takes real seconds, however fast the night goes by.
## Only the return, or the stamp, belongs to the clock on the wall.

const Stayed := preload("res://sim/stayed.gd")
const Tape := "bus_river"

## Real seconds before the panel folds. Whoever has just been told to go lays
## the receiver down behind his last word, whatever her hand is doing. Somebody
## she rang up again has time. With a question left on the panel it waits for
## longer, after a mere greeting longest, and any touch starts it again.
const FOLDS := .8
const ASKS := 3.5
const GREETS := 7.
## He can be asked for his list until the stamp. Everything else on the panel
## may still help somebody, and nobody lays a receiver down on that.
const LIST := "cal_list"
## A click on its way to the panel does not put the receiver down.
const GUARD := .6
## Whoever is back sooner than this is not worth folding the panel for.
const LEAST := 12.

## What is left of the night takes about this many real seconds. It is back in
## its own beat before the next thing happens, and for a breath after it.
const ABOUT := 38.
const AFTER := 4.
const OVER := 3.
const CLEAR := 8.
const EASE := 2.
const WORTH := 20.
const RATE := 15.
const LINGER := 4.

## Between two sounds that mean nothing.
const AIR := Vector2(9.,18.)
const SHOWN := 3.8
## The line is dead for this long before her own receiver goes down.
const DEAD := 2.
## Once in the night, not before she has listened for a while, something knocks
## at the desk's own window. The other end is a little later.
const OWN := {"id":"gutter", "wait":3., "from":25., "lasts":5.6, "says":[
	[.5,"[ The downspout knocks outside. ]"],[2.9,"[ It knocks on the line. ]"]]}
const OWN_LATER := .5
const OWN_ROOM := .46
const OWN_WIRE := .8
## Nobody has hung up, and nobody is there. The desk leaves her that long.
const EMPTY := 8.
## The road under Bus 7 is dry for as long as the bell can be heard. He needs
## both hands before it comes, whatever is still on the panel.
const DRY := 2.6
const EVE := 7.
const BELL := 3.43
const BELL_TEXT := "[ The crossing bell from the tape. No water under it. ]"
const CLIPPED := "[ He clips the telephone back. ]"
## In bus_clip the key comes up here, and the bus is gone.
const KEY_UP := .63
## What she lifts after the red phone, instead of a dial tone.
const FOUND := [.7,"[ No dial tone. The line is still open. ]"]

var id := ""
var stage := ""
var age := 0.
var _call := {}
var _list := []
var _moves := []
var _step := 0
## A call that is nothing like the others brings its own hand.
var _own:RefCounted
var _echo := INF
var _extras := 0
var _wait := 0.
var _air := -1
## Since the last word or touch, and since the last word alone.
var _quiet := 0.
var _silent := 0.
var _guard := 0.
var _greeted := true
var _asked := {}
## Nobody had a reason to go yet when this call began.
var _sent := false
## Connected to Bus 7 since before the stamp.
var _eve := false
var _captions := []
var _shown := 0.
var _text := ""
var _notice := ""
## The terminal wants her while he is still talking. It gets her afterwards.
var _tape := ""
var _goal := -1.
var _rate := 1.
var _coming := INF
var _lingers := 0.
var _rng := RandomNumberGenerator.new()

func reset() -> void:
	id = ""
	stage = ""
	age = 0.
	_call = {}
	_list = []
	_moves = []
	_step = 0
	_own = null
	_echo = INF
	_guard = 0.
	_wait = 0.
	_eve = false
	_captions = []
	_shown = 0.
	_notice = ""
	_tape = ""
	_goal = -1.
	_rate = 1.
	_coming = INF
	_lingers = 0.
	_fresh()

## Nobody has said anything on this call yet.
func _fresh() -> void:
	_quiet = 0.
	_silent = 0.
	_greeted = true
	_asked = {}
	_sent = false

func on() -> bool:
	return id!=""

func guarded() -> bool:
	return _guard>0.

## A hand that is on its way to the panel keeps it open.
func touch(event:InputEvent,dead_zone:float) -> void:
	if event is InputEventMouseMotion and event.relative.length_squared()<=4.: return
	if event is InputEventJoypadMotion and absf(event.axis_value)<=dead_zone: return
	_quiet = 0.

func asked(option:String) -> void:
	_asked[option] = true
	_greeted = false
	_quiet = 0.

## A notice of the desk lets the line finish what it has to say. One that comes
## with the stamp has the whole of it still ahead, even with the panel up.
func holds(shift,text:String) -> bool:
	if not on() and shift.open_line()=="cal" and shift.time<shift.back_at("cal"):
		_tape = text
		return true
	if not on() and not _eve or _clear(shift): return false
	_notice = text
	return true

func _clear(shift) -> bool:
	if _shown>0. or not _captions.is_empty(): return false
	if stage=="own": return true
	if stage=="gone": return age>=EMPTY
	return stage in ["","open"] and shift.time<shift.back_at(id if on() else "cal")-SHOWN

func frame(game,dt:float) -> void:
	_guard = maxf(0.,_guard-dt)
	if game.items.receiver!="beige" or game.items.number.is_empty():
		_fresh()
		if on(): put_down(game)
		return
	# A red phone that has been ringing all the while leaves the bell from the
	# tape alone, whichever road he is on and whatever is still on the panel.
	var eve:float = game.shift.back_at("cal")-game.shift.time
	if game.shift.state.contact==Stayed.CAL.number and eve>0. and eve<DRY: game.sound.far.alone = eve+BELL
	if not on():
		_panel(game,dt)
		return
	age += dt
	_subtitles(game,dt)
	_carry(game,dt)
	match stage:
		"open": _listen(game,dt)
		"own": _own.frame(game,self,dt)
		"ends": _ends(game)
		"tape":
			if not game.dialogue.busy(): _turn("gone")
		"dead":
			if age>=DEAD: game.line_dead()
		"gone": pass
		_: _cider(game)

func _panel(game,dt:float) -> void:
	var shift = game.shift
	var held := Stayed.live(shift.state)
	if held!="":
		_resume(game,held)
		return
	_quiet = 0. if game.dialogue.busy() else _quiet+dt
	_silent = 0. if game.dialogue.busy() or game.modal!="call" else _silent+dt
	# The stamp does not wait for a panel, or for the end of a question.
	if shift.state.contact==Stayed.CAL.number:
		if shift.came_back("cal")=="": _eve = true
		elif _eve:
			_fold(game,"cal",false)
			_stamp(game,shift.came_back(id))
			return
	var key:String = shift.open_line()
	if key=="": _sent = true
	else: game.sound.far.expect(key,shift.far_end(key))
	if key=="" or game.modal!="call" or game.dialogue.busy(): return
	var left:float = shift.back_at(key)-shift.time
	if shift.far_end(key).has("own"):
		# She has said so. There is nothing to wait for on the panel.
		_fold(game,key,true)
		return
	if key=="cal":
		if left<EVE:
			_fold(game,key,true)
			return
	elif left<shift.far_end(key).get("least",LEAST): return
	var asks:Array = shift.options("call").keys().filter(func(option): return not _asked.has(option))
	if _sent and asks in [[],[LIST]]:
		if _silent>=FOLDS: _fold(game,key,true)
	elif _quiet>=(GREETS if _greeted else (FOLDS if asks.is_empty() else ASKS)): _fold(game,key,true)

func _fold(game,key:String,laid:bool) -> void:
	var state:Dictionary = game.shift.state
	id = key
	_call = game.shift.far_end(key)
	var before := Stayed.told(state,key,"laid")
	Stayed.begin(state,key,game.shift.time)
	_turn("open")
	_guard = GUARD
	if game.modal=="call":
		game.modal = ""
		game.console.exit()
		game._mouse()
	_wait = 0.
	if game.shift.came_back(key)!="lost": game.sound.far.open(_call.place)
	if laid:
		var first:Dictionary = _call.again if before and _call.has("again") else _call.laid
		_say(game,first)
		_wait = first.lasts
		Stayed.tell(state,key,"again" if before else "laid")
	_plan(game.shift)

## The red phone called her away and nobody has hung up on the other side. True
## if that is what she lifts now. One press, and the next time there is a tone.
func still_there(game) -> bool:
	var shift = game.shift
	var key:String = shift.left_open()
	if key=="" or key!="cal" and shift.back_at(key)-shift.time<shift.far_end(key).get("least",LEAST): return false
	shift.take_up(key)
	Stayed.tell(shift.state,key,"found")
	game.items.number = shift.state.contact
	_resume(game,key)
	_guard = GUARD
	_say(game,{"says":[_call.get("found",FOUND)]})
	return true

## A saved line. The receiver is up on both ends and nothing happens twice.
func _resume(game,key:String) -> void:
	var shift = game.shift
	id = key
	_call = shift.far_end(key)
	if _call.is_empty() or _call.number!=shift.state.contact:
		Stayed.end(shift.state,key,Stayed.YOU,shift.time)
		reset()
		return
	var came:String = shift.came_back(key)
	game.sound.far.expect(key,_call)
	_turn("open")
	if key!="cal":
		if came!="": _turn("gone")
		if came=="saved": stage = "dead"
		for step in _call.get("ends",[]).size():
			if stage=="dead" and not Stayed.told(shift.state,key,"end%d" % step):
				_step = step-1
				stage = "ends"
	elif came=="lost" and Stayed.told(shift.state,key,"tape"): _turn("tape")
	elif came!="":
		for step in ["bell","word","clip"]:
			if Stayed.told(shift.state,key,step): stage = {"bell":"after","word":"word","clip":"dead"}[step]
	if stage not in ["tape","dead"]:
		game.sound.far.open(_call.place)
		_settled(game)
	_plan(shift)
	_wait += AIR.x*.5

## The room as it was left, without the way there.
func _settled(game) -> void:
	for event in [_call.get("laid",{})]+_call.get("events",[]):
		if event.has("moves") and Stayed.told(game.shift.state,id,event.get("id","laid")):
			for move in event.moves: game.sound.far.fade_to(move[2],.05,move[1])

func _plan(shift) -> void:
	if _call.has("own"):
		_own = _call.own.new()
		_turn("own")
		return
	var state:Dictionary = shift.state
	var fresh := func(event): return not Stayed.told(state,id,event.id)
	_list = _call.events.filter(fresh)
	if _list.is_empty() and ["again","found"].any(func(how): return Stayed.told(state,id,how)): _list = _call.get("later",[]).filter(fresh)
	_extras = 0
	_air = -1
	# The desk's own window takes the place of something that can be missed.
	if _call.has("gutter") and not shift._seen(OWN.id):
		_list = _list.filter(func(event): return event.id!=_call.gutter)
		_list.append(OWN)
	_wait = _until_next(_wait,.7)

## Real seconds before the next thing, which may ask for a longer listen first.
## As long as a bell keeps that waiting, what passes instead has no beat.
func _until_next(after:float,air:=1.,ringing:=false) -> float:
	if _list.is_empty() or ringing: return after+_rng.randf_range(AIR.x,AIR.y)*air
	return maxf(after+_list[0].wait,_list[0].get("from",0.)-age)

func _turn(next:String) -> void:
	stage = next
	age = 0.

## One thing that happens over there, with whatever it does to the room.
func _say(game,event:Dictionary) -> void:
	if event.has("sound"): game.sound.far.say(event.sound,event.get("gain",1.))
	for move in event.get("moves",[]): _moves.append(move.duplicate())
	for row in event.get("says",[]): _captions.append({"at":row[0],"says":row[1],"stays":row[2] if row.size()>2 else SHOWN})

func _carry(game,dt:float) -> void:
	for move in _moves.duplicate():
		move[0] -= dt
		if move[0]>0.: continue
		_moves.erase(move)
		game.sound.far.fade_to(move[2],move[3],move[1])
	if _echo==INF: return
	_echo -= dt
	if _echo>0.: return
	_echo = INF
	game.sound.far.pick_up(game.sound.gutter(),OWN_WIRE)

## For a hand of its own. Whether something has been told, and telling it once.
func heard(game,what:String) -> bool:
	return Stayed.told(game.shift.state,id,what)

func once(game,what:String,text:String,at:=0.) -> void:
	if heard(game,what): return
	Stayed.tell(game.shift.state,id,what)
	_captions.append({"at":at,"says":text,"stays":SHOWN})

func _subtitles(game,dt:float) -> void:
	_shown = maxf(0.,_shown-dt)
	for row in _captions.duplicate():
		row.at -= dt
		if row.at>0.: continue
		_captions.erase(row)
		_shown = row.stays
		_text = row.says
		game.hud.message(row.says,row.stays)
	if _notice!="" and _clear(game.shift):
		game.hud.message(_notice)
		_notice = ""

func _listen(game,dt:float) -> void:
	var shift = game.shift
	var came:String = shift.came_back(id)
	if came!="":
		_stamp(game,came)
		return
	var left:float = shift.back_at(id)-shift.time
	# Asked again in every frame, and gone half a second before the bell.
	if id=="cal" and left<DRY: _dry(game,maxf(.05,left-DRY*.2))
	var back:Dictionary = _call.get("back",{"before":DRY})
	if back.size()>1 and left<=back.before and not Stayed.told(shift.state,id,"back"):
		Stayed.tell(shift.state,id,"back")
		_list = []
		_say(game,back)
		_wait = INF
	_wait -= dt
	if _wait>0. or left<=back.before or game.dialogue.busy(): return
	var event := {}
	# Nobody can follow both a bell in the room and a man who counts.
	if shift.ringing=="":
		while not _list.is_empty() and event.is_empty():
			var next:Dictionary = _list.pop_front()
			var grows:bool = next.get("grows",false)
			if next.has("says") and not grows:
				if _extras>=_room(shift): continue
				_extras += 1
			event = next
	if event.is_empty() and _call.has("air"): event = {"sound":_passing(),"lasts":2.4}
	if event.is_empty() or _left(left)<event.lasts+back.before:
		_list = []
		return
	_say(game,event)
	if event==OWN:
		game.shift._mark(OWN.id)
		game.sound.gutter(OWN_ROOM)
		_echo = OWN_LATER
	if event.has("id"): Stayed.tell(shift.state,id,event.id)
	_wait = _until_next(event.lasts,1.,shift.ringing!="")

## What a call may tell besides its beginning and its end. The phone for Medic 3
## cuts the first one with Bus 7 short, which has no end to leave room for.
func _room(shift) -> int:
	if _call.has("early") and shift.time<shift.MEDIC: return _call.early
	return _call.get("spare",2)

## Real seconds until somebody is back, if the night hurries from here on.
func _left(seconds:float) -> float:
	return minf(seconds,CLEAR)+maxf(0.,seconds-CLEAR)/_rate

## Rain, tyres and wipers go, as if there were a roof over the road.
func _dry(game,seconds:float) -> void:
	game.sound.far.fade_to(0.,seconds,"bus_road")
	game.sound.far.fade_to(.4,seconds,"bus_cab")

func _passing() -> String:
	var some:Array = _call.air
	_air = (_air+1+_rng.randi_range(0,maxi(0,some.size()-2)))%some.size()
	return some[_air]

## Midnight and twelve minutes. On the Ridge it is only the bell. On the low
## road it is what the red phone said nine minutes ago, and not a word more.
func _stamp(game,came:String) -> void:
	_captions = []
	_shown = 0.
	_echo = INF
	if id!="cal":
		# They come back to it, or nothing over there happens any more.
		_step = -1
		if came=="saved": _next(game)
		else: _turn("gone")
		return
	if came=="saved":
		_turn("bell")
		_dry(game,.05)
		Stayed.tell(game.shift.state,id,"bell")
		game.sound.far.say("bus_bell")
		_captions.append({"at":.7,"says":BELL_TEXT,"stays":SHOWN})
		return
	_turn("tape")
	Stayed.tell(game.shift.state,id,"tape")
	game.sound.far.close()
	game.sound.far.alone = BELL
	game.dialogue.clear()
	game.shift._clip(Tape)

func _next(game) -> void:
	_step += 1
	Stayed.tell(game.shift.state,id,"end%d" % _step)
	_turn("ends")
	_say(game,_call.ends[_step])

func _ends(game) -> void:
	var row:Dictionary = _call.ends[_step] if _step>=0 else {"lasts":.6}
	if row.has("hook"):
		if age<row.hook: return
		game.sound.far.fade_to(0.,.03)
		_turn("dead")
	elif age>=row.lasts: _next(game)

func _cider(game) -> void:
	var state:Dictionary = game.shift.state
	var far = game.sound.far
	match stage:
		"bell":
			if age<BELL or game.dialogue.busy(): return
			far.fade_to(1.,1.6)
			_turn("after")
		"after":
			if age<2.4: return
			far.say("bus_lifted")
			_turn("lifted")
		"lifted":
			if age<1.1: return
			Stayed.tell(state,id,"word")
			game.shift._clip("bus_confirm")
			_turn("word")
		"word":
			if game.dialogue.busy():
				age = 0.
				return
			if age<.5: return
			Stayed.tell(state,id,"clip")
			far.say("bus_clip")
			_captions.append({"at":.35,"says":CLIPPED,"stays":DEAD+KEY_UP})
			_turn("clip")
		"clip":
			if age<KEY_UP: return
			far.fade_to(0.,.03)
			_turn("dead")

## A red phone that goes on ringing gives him back to her only once. She may
## want the beige one for somebody else.
func _way(shift) -> String:
	if stage=="dead": return Stayed.THEM
	if shift.came_back(id)=="lost": return Stayed.NOBODY
	return Stayed.RED if shift.ringing=="red" and not Stayed.told(shift.state,id,"found") else Stayed.YOU

## Her own receiver goes down. The number is still on the line.
func put_down(game) -> void:
	var notice := _notice
	if notice=="" and _way(game.shift)==Stayed.YOU and game.shift.came_back("cal")=="": notice = _tape
	# What she was reading is gone with it, unless it says that they have hung up.
	if _shown>0. and stage!="dead" and game.hud.alert.text==_text: game.hud.alert_timer = 0.
	settle(game.shift.state,game.shift)
	game.sound.far.close()
	reset()
	if notice!="": game.hud.message(notice)

## A file for the moment before a call has every receiver on its hook.
func settle(state:Dictionary,shift) -> void:
	if on(): Stayed.end(state,id,_way(shift),shift.time,_call.get("bond",""))

## Why the night may go faster while she listens. Nobody on the board may be
## waiting for her, and nothing in the room or on the line may need its time.
func haste(game,usual:float) -> Dictionary:
	var shift = game.shift
	if stage!="open" or not game.prefs.pace or not shift.at_rest() or shift.ringing!="" or game.dialogue.busy() or game.silence>0.: return {}
	if game.director.occupied() or game.sound.memory_playing() or game.storm.patrol_passing(): return {}
	var back:float = shift.back_at(id)
	var rings:float = shift.next_for_listener()
	var goal:float = minf(back,rings)-CLEAR
	if goal!=_goal:
		_goal = goal
		_rate = clampf((goal-shift.time)/ABOUT,usual,RATE)
	if shift.time>=_coming: _lingers = age+LINGER
	_coming = minf(back,game.director.next_moment(shift) if id=="cal" else rings)
	var clear := _coming-CLEAR
	var rate := clampf(minf(_rate,(clear-shift.time)/EASE),usual,RATE)
	if game.haste<=0. and (clear-shift.time<WORTH or age<_lingers): rate = usual
	return {"rate":rate,"after":AFTER,"over":OVER,"until":clear if rate>usual else INF}
