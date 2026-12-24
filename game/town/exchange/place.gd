extends "res://town/place.gd"
## The telephone exchange of 1965, the building in the photograph on the desk.
## Plan and measures: tools/town/exchange/PLAN.md. The rules of the task are in
## here, everything that stands in the rooms is made by the parts below.
##
##	      valley windows
##	  ┌──────┬───────────────────┐ z -6.2
##	  │      │  behind the board │
##	  │ coats│ ▓▓▓▓ cord board ▓ │ z -4.95
##	  │     door   lamp          │
##	  │      │            clock ─┤
##	  └[door]┴─ window ─ window ─┘ z 0
##	   steps       lot, water

const PlaceLight := preload("res://town/place_light.gd")
const Shell := preload("res://town/exchange/shell.gd")
const Board := preload("res://town/exchange/board.gd")
const Valley := preload("res://town/exchange/valley.gd")

## In the order in which they called, which is the order of the old sheet.
const MEN := ["tomas","pete","wesley","joe","manny","glen"]
## Who is behind which lamp of the board, from left to right.
const CALLERS := ["wesley","glen","tomas","manny","pete","joe"]
const CHILD := 6	# The lamp of 14 West Bench.
const COMING := {"coming":"Somebody's coming.","out":"Get out of there.","nobody":"Nobody came."}
const LAST := {"coming":"Somebody's coming."}	# There is nothing else to say to a child.
const DARK := 7.	# Seconds in which the board is dark before the last lamp.
const SILENCE := 16.	# After the child has said "Okay." The longest of the night.

var shell		# Walls, doors, coats, clock, lamp.
var board		# Cords, lamps, sheet, key.
var valley		# Black wet glass, sirens, six small lights.
var light		# What the pendant lamp does in both rooms, traced.
var set_: Node3D

var cleared := 0	# Men who have been told and unplugged, in order.
var plugged := -1	# The jack the cord is in, or -1.
var told := false	# Whoever is on the cord has been told.
var headset := false
var held := ""		# The paper in front of the eyes.
var opened := false
var aside := false	# The sheet no longer covers the photograph.
var turned := false
var sung := false	# The sirens have been heard to the end.
var ringing := false	# The last lamp has come on.
var _dark := 0.
var pencilled := 0	# A bit for each lamp whose man has given his name.
var torn := false	# The cord marked 0009 has come off in the hand.
var tried := false	# She has turned the key while a line was held, and the plate has said why not.
var freed := false	# The brass key has clicked. Until then nothing sounds, asks or helps.
var _quiet := -1.	# Seconds since the child has said its last word.
var _still := 0.
var _bright := -1.	# Of the pendant.
var _wide := -1.	# How far her eyes have got used to the dark.
var _waiting := ""	# The scene that has to end before anything else can happen.

func build() -> void:
	_palette()
	light = PlaceLight.new(self,"res://town/exchange")
	set_ = (load("res://town/exchange/set.glb") as PackedScene).instantiate()
	add_child(set_)
	light.prints = "res://town/exchange/papers/prints.png"
	light.dress(set_)
	shell = Shell.new()
	shell.name = "Shell"
	add_child(shell)
	shell.build(self)
	board = Board.new()
	board.name = "Board"
	add_child(board)
	board.build(self)
	valley = Valley.new()
	valley.name = "Valley"
	add_child(valley)
	valley.build(self)
	room(Vector3(.485,1.4,-2.7),Vector3(3.03,3.4,5.),.55)
	room(Vector3(6.2,1.4,-3.2),Vector3(8.4,3.8,6.),.7)
	exit(self,Vector3(-7.2,.3,8.),Vector3(.8,3.,10.),"exchange>poles")
	exit(self,Vector3(3.,.3,13.6),Vector3(20.,3.,.8),"exchange>ride")
	named("exchange>poles","Home, along the poles")
	named("exchange>ride","The truck")
	for word in [["entry","Door"],["headset","Headset"],["sheet","Sheet of 1965"],["photo65","Photograph"],
			["valley_key","Brass key"],["cut_cord","0009"],["plate","ALL VALLEY"],["raincoat","Raincoat"],["master_clock","Master clock"],["coats","Coats"]]:
		named(word[0],word[1])
	_sounds()
	dress(self)
	_show()

# Sounds. ----------------------------------------------------------------------

const WINDOW := Vector3(6.24,2.1,-6.2)
var _holding: Array[int] = []	# One faint open line for each man, in their order.
var _room := []		# Loops that are always there: number, loudness, and when six are gone.
var _dripping := -1
var _awake := -1

func _sounds() -> void:
	_room = [[loop("hall_tone",Vector3(4.,1.5,-3.),14.,-8.),-8.,-26.],[loop("rain_window",WINDOW,9.,-6.),-6.,-20.],
		[loop("flood_lot",Vector3(2.,-.4,7.),16.,-4.),-4.,-18.],[loop("lamp_buzz",shell.LAMP,4.,-12.),-12.,-12.]]
	_dripping = loop("drip",shell.RAINCOAT,7.)
	for i in 6: _holding.append(loop("line_open_%d" % (i+1),Vector3(6.24,1.1,-4.9),3.5,-4.))

## Whoever has been cleared is no longer heard breathing.
func _hush() -> void:
	for i in mini(cleared,6):
		if _holding[i]>=0: stop(_holding[i])
		_holding[i] = -1
	var alone := cleared==6 and not turned
	for each: Array in _room: level(each[0],-70. if silent() else (each[2] if alone else each[1]))
	if _dripping>=0: level(_dripping,-70. if silent() else 0.)
	if turned and _dripping>=0:
		stop(_dripping)
		_dripping = -1
	if sung and _awake<0: _awake = loop("valley_awake",WINDOW,14.,-4.)

## The sirens were recorded from where the player stands, miles of air included.
## They only keep their direction.
func play(sound_id: String, at := Vector3.INF, gain := 0.) -> void:
	if sound_id.begins_with("siren_") and at!=Vector3.INF: at = WINDOW+(at-WINDOW).normalized()*6.
	if sound_id=="buzzer": gain -= 2.
	elif sound_id=="key_turn": gain += 2.
	super(sound_id,at,gain)

## From the last word of the child until the key clicks.
func silent() -> bool: return _quiet>=0. and not freed

func part(title: String) -> Node3D: return set_.find_child(title,true,false)

func called() -> bool: return night.has("exchange_called")
func done() -> bool: return night.has("exchange_done")

## "ride>exchange" is the only way in. She steps down beside the driver's door.
func enter(_door: String) -> Dictionary:
	return {"at":Vector3(1.4,shell.GROUND+.01,12.2),"yaw":0.12,"pitch":.02}

# The task. --------------------------------------------------------------------

func use(what: String) -> bool:
	_still = 0.
	if what.begins_with("say:"): return _answer(what.trim_prefix("say:"))
	if what.begins_with("jack_"): return _jack(what.trim_prefix("jack_").to_int()-1)
	match what:
		"exchange>ride":
			# The road is open until the hour strikes. After it the truck is under water.
			if not called(): return false
			play("truck_flooded",Vector3(3.,-.3,13.6))
			return true
		"exchange>poles":
			# The night keeps it shut, with its own sound, until the last siren goes. The lamp on
			# the pole over there comes on then.
			return not done() and not night.has_method("refuses")
		"entry":
			if not called():
				play("door_locked",Vector3(.4,1.1,0.))
				return true
			if not opened:
				opened = true
				play("door_open",Vector3(.4,1.1,0.))
				_show()
		"headset":
			if turned: return true
			headset = not headset
			play("headset_on" if headset else "headset_off")
			if headset and not night.has("exchange_headset"):
				night.flag("exchange_headset")
				night.tell("headset")
			if not headset: _unplug(false)
			_show()
		"sheet": _hold("sheet")
		"photo65":
			_hold("photo65")
			if held=="photo65" and not night.has("exchange_photo"):
				night.flag("exchange_photo")
				night.tell("photo65")
		"valley_key": _turn_key()
		"cut_cord":
			if torn: _hold("cord")
			elif _waiting or silent() or (ringing and not board.child_done): pass
			else:
				torn = true
				play("cut_cord",board.CUT)
				night.tell("cut_cord")
				held = "cord"
				night.say("exchange_cord")
				_show()
		"plate": pass
		"raincoat": play("wet_cloth",shell.RAINCOAT)
		"coats": play("dry_cloth",Vector3(-.9,1.3,here().z))
		"master_clock": play("clock_case",shell.CLOCK)
		_: return false
	return true

## A paper is lifted from the desk and laid back. The photograph lies under the
## sheet, so whoever has read the sheet finds it.
func _hold(what: String) -> void:
	play("paper_down" if held==what else "paper_up")
	held = "" if held==what else what
	if held=="sheet": aside = true
	_show()

## The flashlight would stand over the lower corner of whatever she holds up.
func arms_full() -> bool: return held!=""

## The photograph only has to be seen. It lies open once the sheet is gone.
func looked(what: String) -> void:
	if what=="photo65" and aside and not night.has("exchange_photo"):
		night.flag("exchange_photo")
		night.tell("photo65")

func _jack(index: int) -> bool:
	if index<0 or index>CHILD: return false
	if index==CHILD and not ringing: return true
	if _waiting: return true
	if plugged==index:
		_pull()
		return true
	if not headset:
		# Nobody can be heard without it. The lamp blinks, and so does the headset.
		play("relay",board.jack(index))
		board.nudge("headset")
		return true
	if turned or _gone(index): return true
	if plugged>=0: _unplug(true)
	plugged = index
	told = false
	play("plug_in",board.jack(index))
	_say("line_seven" if index==CHILD else "line_"+CALLERS[index])
	_show()
	return true

func _gone(index: int) -> bool:
	if index==CHILD: return board.child_done
	return MEN.find(CALLERS[index])<cleared

func _say(scene: String) -> void:
	_waiting = scene
	night.offer({})
	night.say(scene)

func heard(scene: String) -> void:
	if scene!=_waiting: return
	_waiting = ""
	if plugged>=0 and plugged<CHILD and scene=="line_"+CALLERS[plugged]: pencilled |= 1<<plugged
	if scene=="line_seven_a": _quiet = maxf(_quiet,0.)
	if plugged<0: return
	if not told: night.offer(LAST if plugged==CHILD else COMING)
	_show()

func _answer(word: String) -> bool:
	if plugged<0 or told or _waiting: return false
	night.offer({})
	if plugged==CHILD:
		told = true
		_say("line_seven_a")
	elif word=="coming" and CALLERS[plugged]==MEN[cleared]:
		told = true
		_say("line_thanks_%d" % (cleared+1))
	elif word=="coming":
		# The right words to the wrong man. The board knows who called before him.
		play("buzzer",board.jack(plugged))
		board.nudge("sheet")
		_say("line_ahead_%d" % (MEN.find(CALLERS[plugged])+1))
		_slip()
	else: _say("line_hold_%d" % (MEN.find(CALLERS[plugged])+1))
	_show()
	return true

## The cord comes out. Whoever has been told is gone, whoever has not still holds.
func _pull() -> void:
	var index := plugged
	var was_told := told
	_unplug(true)
	if not was_told: return
	if index==CHILD:
		board.child_done = true
		_quiet = maxf(_quiet,0.)
		night.tell("seven")
	else:
		cleared += 1
		night.tell("line_%d" % cleared)
		night.clack(1)
	_show()

func _unplug(loud: bool) -> void:
	if plugged>=0:
		if loud: play("plug_out",board.jack(plugged))
		_hang_up()
	plugged = -1
	told = false
	_waiting = ""
	_show()

## Nobody is heard and nobody can be answered without a cord. The stand-in nights of the tools have no _cut().
func _hang_up() -> void:
	night.offer({})
	if night.has_method("_cut"): night._cut(func(each): return each.scene.begins_with("line_"))

## A minute of the valley. The third is the last. line_hold_1 to 6 and exchange_cord count by themselves.
func _slip() -> void:
	if night.has_method("slip"): night.slip()

func _turn_key() -> void:
	if turned or silent(): return
	if not board.child_done:
		play("key_stuck",board.KEY)
		board.nudge("plate")
		# The first time the plate beside it lights up and says why. After that she knows. With
		# the board dark she is asked to try it, and the child's lamp may have come on just then.
		if cleared<6 or plugged==CHILD:
			if tried: _slip()
			tried = true
		if cleared==6 and not ringing: _dark = maxf(_dark,DARK-1.6)
		return
	turned = true
	headset = false
	held = ""
	play("key_turn",board.KEY)
	night.tell("sirens")
	valley.wake()
	_show()

## The valley is awake. Called by valley.gd when the last siren has answered.
func awake() -> void:
	if sung: return
	sung = true
	night.say("exchange_sirens")
	night.flag("exchange_done")
	_show()

# What the player reads and hears about it. -------------------------------------

func goal() -> String:
	if not called(): return "It's locked. Go back to the truck."
	if done(): return "Go home along the poles."
	if turned: return "Listen."
	# Without a goal of the place the story would send her for a drive.
	# The cord may have come out with the headset. Then the lines below say what is missing.
	if silent() and (board.child_done or told): return "Listen." if board.child_done else "Pull the cord."
	if here().z>-.25 and not opened: return "Go into the old exchange."
	if not headset and cleared<6 and here().x<2.2: return "Find the light in the old exchange."
	if board.child_done: return "Turn the brass key."
	if not headset: return "Put on the headset."
	if plugged>=0 and told: return "Pull the cord."
	if cleared==6 and not ringing: return "The board is dark. Try the key."
	if cleared==6: return "Answer the last lamp."
	if plugged<0: return "Clear the six lines in the order they called."
	return "Tell him somebody's coming." if CALLERS[plugged]==MEN[cleared] else "He isn't next. Pull the cord, then look at the sheet."

func hints() -> Array:
	if not called() or done(): return []
	# Not a word from him in this silence, unless she forgets the cord.
	if silent() and (board.child_done or _quiet<SILENCE): return [""]
	# The goal names the key, and he has nothing to say about it.
	if board.child_done or cleared==6 and not ringing: return [""]
	if plugged>=0 and told: return ["exchange_3"]
	if cleared==6: return ["exchange_1","exchange_3"]
	if plugged>=0 and CALLERS[plugged]!=MEN[cleared]: return ["exchange_2"]
	return ["exchange_1","exchange_2","exchange_3"]

func frame(dt: float) -> void:
	_still += dt
	# Six are gone. It gets very quiet, and then somebody else is there.
	if cleared==6 and not ringing:
		_dark += dt
		if _dark>=DARK:
			ringing = true
			play("lamp_on",board.jack(CHILD))
			_show()
	if silent():
		_quiet += dt
		_still = 0.
		if _quiet>=SILENCE and board.child_done:
			freed = true
			play("key_free",board.KEY)
			_show()
	_lamp(dt)
	shell.frame(dt)
	board.frame(dt)
	valley.frame(dt)
	# The cord of the headset is as long as an arm and a half.
	if headset and here().distance_to(Vector3(board.SEAT.x,here().y,board.SEAT.z))>2.4:
		headset = false
		play("headset_off",board.HEADSET)
		_unplug(false)
	if held and here().distance_to(Vector3(board.SEAT.x,here().y,board.SEAT.z))>2.:
		_hold(held)
	if _still>60. and called() and not turned:
		_still = 25.
		board.nudge(_next())

## The thing to look at next, for whoever stands still.
func _next() -> String:
	if board.child_done: return "key"
	if not headset: return "headset"
	if ringing: return "child"
	return "sheet"

## The pendant over the seventh position. In the coat hall the eye gets used to the dark, and what
## comes round the corner shows the way. Once the six are gone it sinks, so that the last lamp is the
## brightest thing in the building, and with the key it sinks again: then the valley has lights.
func _lamp(dt: float) -> void:
	var at := here() if player and player.is_inside_tree() else Vector3.BACK
	var wide := 1.-smoothstep(1.2,2.9,at.x) if at.z<-.1 and called() else 0.
	var goal := .36
	if called(): goal = (.22 if turned else .34 if cleared==6 else 1.)*lerpf(1.,4.,wide)
	if not is_equal_approx(goal,_bright):
		_bright = goal if _bright<0. else move_toward(_bright,goal,minf(dt,.1)*(.16 if cleared==6 and wide<=0. else 1.6))
		light.level(0,_bright)
	if not is_equal_approx(wide,_wide):
		_wide = wide if _wide<0. else move_toward(_wide,wide,minf(dt,.1)*.7)
		light.level(1,lerpf(1.,3.2,_wide))

func _show() -> void:
	_hush()
	_lamp(INF)
	for i in 7: named("jack_%d" % (i+1),"Pull the cord" if i==plugged else "DISPATCH" if i==CHILD else "Lamp")
	shell.show_state()
	board.show_state()
	valley.show_state()

func dump() -> Dictionary:
	return {"aside":aside,"child":board.child_done,"cleared":cleared,"freed":freed,"opened":opened,"pencilled":pencilled,"ringing":ringing,"sung":sung,"torn":torn,"tried":tried,"turned":turned}

func restore(data: Dictionary) -> void:
	cleared = clampi(int(data.get("cleared",0)),0,6)
	opened = bool(data.get("opened",false))
	aside = bool(data.get("aside",false))
	board.child_done = bool(data.get("child",false))
	pencilled = int(data.get("pencilled",0))
	torn = bool(data.get("torn",false))
	tried = bool(data.get("tried",false))
	ringing = bool(data.get("ringing",false))
	turned = bool(data.get("turned",false))
	freed = bool(data.get("freed",false))
	if board.child_done and not freed: _quiet = 0.
	sung = bool(data.get("sung",false)) or done()
	# Saved between the sirens, they begin again.
	if turned: valley.wake(sung)
	# Every cord is out after a load, whatever was being said.
	_hang_up()
	_bright = -1.	# The pendant stands at once where it belongs.
	_show()

func leave() -> void:
	if plugged>=0: night.offer({})
	light.close()
