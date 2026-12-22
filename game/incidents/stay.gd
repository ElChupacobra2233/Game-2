extends RefCounted
## The talking is done and nobody hangs up. The panel folds, the receiver stays
## at her ear and the other end goes about its business. Nothing on the screen
## says that she may stay.
##
## What happens over there takes real seconds, however fast the night goes by.
## Only the return, or the stamp, belongs to the clock on the wall.

const Stayed := preload("res://sim/stayed.gd")
const Tape := "bus_river"

## Real seconds without a word or a touch before the panel folds. A question
## that is still on it gets longer, and a call that has only just begun longest.
const FOLDS := .8
const ASKS := 3.5
const GREETS := 7.
## A click on its way to the panel does not put the receiver down.
const GUARD := .6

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

var id := ""
var stage := ""
var age := 0.
var _call := {}
var _list := []
var _spare := 0
var _wait := 0.
var _air := -1
var _quiet := 0.
var _guard := 0.
var _greeted := true
var _asked := {}
## Connected to Bus 7 since before the stamp.
var _eve := false
var _captions := []
var _shown := 0.
var _notice := ""
var _goal := -1.
var _rate := 0.
var _coming := INF
var _lingers := 0.
var _rng := RandomNumberGenerator.new()

func reset() -> void:
	id = ""
	stage = ""
	age = 0.
	_call = {}
	_list = []
	_quiet = 0.
	_guard = 0.
	_greeted = true
	_asked = {}
	_eve = false
	_captions = []
	_shown = 0.
	_notice = ""
	_goal = -1.
	_coming = INF
	_lingers = 0.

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
	if not on() and not _eve or _clear(shift): return false
	_notice = text
	return true

func _clear(shift) -> bool:
	if _shown>0. or not _captions.is_empty(): return false
	if stage=="gone": return age>=EMPTY
	return stage in ["","open"] and shift.time<shift.back_at(id if on() else "cal")-SHOWN

func frame(game,dt:float) -> void:
	_guard = maxf(0.,_guard-dt)
	if game.items.receiver!="beige" or game.items.number.is_empty():
		_quiet = 0.
		if on(): put_down(game)
		return
	if not on():
		_panel(game,dt)
		return
	age += dt
	_subtitles(game,dt)
	match stage:
		"open": _listen(game,dt)
		"tape":
			if not game.dialogue.busy(): _turn("gone")
		"dead":
			if age>=DEAD: game.line_dead()
		"gone": pass
		_: _cider(game)

func _panel(game,dt:float) -> void:
	var shift = game.shift
	var left := Stayed.live(shift.state)
	if left!="":
		_resume(game,left)
		return
	_quiet = 0. if game.dialogue.busy() else _quiet+dt
	# The stamp does not wait for a panel, or for the end of a question.
	if shift.state.contact==Stayed.CAL.number:
		if shift.came_back("cal")=="": _eve = true
		elif _eve:
			_fold(game,"cal",false)
			_stamp(game,shift.came_back(id))
			return
	var key:String = shift.open_line()
	if key=="" or game.modal!="call" or game.dialogue.busy(): return
	if key=="cal" and shift.back_at(key)-shift.time<EVE:
		_fold(game,key,true)
		return
	var asks:bool = shift.options("call").keys().any(func(option): return not _asked.has(option))
	if _quiet>=(GREETS if _greeted else (ASKS if asks else FOLDS)): _fold(game,key,true)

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
		game.sound.far.say(first.sound)
		_caption(first)
		_wait = first.lasts
		Stayed.tell(state,key,"again" if before else "laid")
	_plan(state)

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
	_turn("open")
	if came=="lost" and Stayed.told(shift.state,key,"tape"): _turn("tape")
	elif came!="":
		for step in ["bell","word","clip"]:
			if Stayed.told(shift.state,key,step): stage = {"bell":"after","word":"word","clip":"dead"}[step]
	if stage not in ["tape","dead"]: game.sound.far.open(_call.place)
	_plan(shift.state)
	_wait += AIR.x*.5

func _plan(state:Dictionary) -> void:
	var fresh := func(event): return not Stayed.told(state,id,event.id)
	_list = _call.events.filter(fresh)
	if _list.is_empty() and Stayed.told(state,id,"again"): _list = _call.get("later",[]).filter(fresh)
	_spare = _call.get("spare",2)
	_air = -1
	_wait += _list[0].wait if not _list.is_empty() else _rng.randf_range(AIR.x,AIR.y)*.7

func _turn(next:String) -> void:
	stage = next
	age = 0.

func _caption(event:Dictionary) -> void:
	if event.has("says"): _captions.append({"says":event.says,"at":event.get("at",0.),"stays":event.get("stays",SHOWN)})

func _subtitles(game,dt:float) -> void:
	_shown = maxf(0.,_shown-dt)
	for row in _captions.duplicate():
		row.at -= dt
		if row.at>0.: continue
		_captions.erase(row)
		_shown = row.stays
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
	if id=="cal" and left<DRY: _dry(game,DRY*.8)
	_wait -= dt
	if _wait>0. or game.dialogue.busy(): return
	var event := {}
	# Nobody can follow both a bell in the room and a man who counts.
	if shift.ringing=="":
		while not _list.is_empty() and event.is_empty():
			var next:Dictionary = _list.pop_front()
			var grows:bool = next.get("grows",false)
			if next.has("says") and not grows:
				if _spare<=0: continue
				_spare -= 1
			event = next
	if event.is_empty(): event = {"sound":_passing(),"lasts":2.4}
	if left<event.lasts+DRY:
		_list = []
		return
	game.sound.far.say(event.sound)
	_caption(event)
	if event.has("id"): Stayed.tell(shift.state,id,event.id)
	_wait = event.lasts+(_list[0].wait if not _list.is_empty() else _rng.randf_range(AIR.x,AIR.y))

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
	if came=="saved":
		_turn("bell")
		_dry(game,.05)
		Stayed.tell(game.shift.state,id,"bell")
		game.sound.far.say("bus_bell")
		_caption({"says":BELL_TEXT,"at":.7})
		return
	_turn("tape")
	Stayed.tell(game.shift.state,id,"tape")
	game.sound.far.close()
	game.dialogue.clear()
	game.shift._clip(Tape)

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
			_caption({"says":CLIPPED,"at":.35,"stays":DEAD+KEY_UP})
			_turn("clip")
		"clip":
			if age<KEY_UP: return
			far.fade_to(0.,.03)
			_turn("dead")

func _way(shift) -> String:
	if stage=="dead": return Stayed.THEM
	if shift.came_back(id)=="lost": return Stayed.NOBODY
	return Stayed.RED if shift.ringing=="red" else Stayed.YOU

## Her own receiver goes down. The number is still on the line.
func put_down(game) -> void:
	var notice := _notice
	settle(game.shift.state,game.shift)
	game.sound.far.close()
	reset()
	if notice!="": game.hud.message(notice)

## A file for the moment before a call has every receiver on its hook.
func settle(state:Dictionary,shift) -> void:
	if on(): Stayed.end(state,id,_way(shift),shift.time,_call.who)

## Why the night may go faster while she listens. Nobody on the board may be
## waiting for her, and nothing in the room or on the line may need its time.
func haste(game,usual:float) -> Dictionary:
	var shift = game.shift
	if stage!="open" or not game.prefs.pace or not shift.at_rest() or shift.ringing!="" or game.dialogue.busy() or game.silence>0.: return {}
	if game.director.occupied() or game.sound.memory_playing() or game.storm.patrol_passing(): return {}
	var back:float = shift.back_at(id)
	var goal:float = minf(back,shift._next_incident())-CLEAR
	if goal!=_goal:
		_goal = goal
		_rate = clampf((goal-shift.time)/ABOUT,usual,RATE)
	if shift.time>=_coming: _lingers = age+LINGER
	_coming = minf(game.director.next_moment(shift),back)
	var clear := _coming-CLEAR
	var rate := clampf(minf(_rate,(clear-shift.time)/EASE),usual,RATE)
	if game.haste<=0. and (clear-shift.time<WORTH or age<_lingers): rate = usual
	return {"rate":rate,"after":AFTER,"over":OVER,"until":clear if rate>usual else INF}
