extends "held.gd"
## A line that stays open, with a player's own inputs. The last answer, hands
## off, a look round, a walk to the end of the cord, and the receiver down
## again. Then with the other button, and with a hand that is a little quick.
const Shift := preload("res://sim/shift.gd")
const OPENING := ["tape","radio:155.7","checkin","map","directory","dial:6211","heard:motel_1","hangup","file_count","file",
	960.,"red","hangup","dial:2174","bus_hazard","crossing:Cider"]

func default_controls() -> bool:
	return true

## The night up to the last question. That conversation has its own test.
func before() -> void:
	var night := Shift.new()
	for item in OPENING:
		if item is String: night.act(item)
		else: night.tick(item-night.time)
	var data: Dictionary = game._snapshot(false)
	data.shift = night.dump()
	data.items.receiver = "beige"
	data.items.number = "2174"
	data.modal = "call"
	game.begin(data)
	await frames(30)
	while game.dialogue.busy():
		if pad: await press(JOY_BUTTON_A)
		else: await tap(KEY_E)
		await frames(20)
	check(game.modal=="call" and game.items.receiver=="beige","Talking to Bus 7")

## Tells him about the Ridge and takes the hands off.
func warn() -> bool:
	if pad:
		for i in 12:
			if focus()=="act|bus_warn": break
			await press(JOY_BUTTON_DPAD_DOWN)
		if not await activate("act|bus_warn"): return false
	else: await choose("act|bus_warn")
	if not check(game.dialogue.busy(),"He answers"): return false
	var before_ := 0
	while game.dialogue.busy() and before_<900:
		await frames(1)
		before_ += 1
	var wait := 0
	while not game.stay.on() and wait<900:
		await frames(1)
		wait += 1
	return check(game.stay.on() and wait<240,"The panel folds %.1f s after his last word" % (wait/60.))

func exercise_scene() -> void:
	if pad: await press(JOY_BUTTON_A)
	else: await tap(KEY_ENTER)
	await frames(350)
	if not check(game.player.seated and game.mode=="play","Start in the chair"): return
	await before()
	if not await warn(): return
	check(game.modal=="" and game.items.receiver=="beige" and game.sound.far.place=="bus","The receiver is still at the ear")
	check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name()=="headless","The hands are free to look")
	await frames(60)
	expose("seated")
	await glance(Vector3(1.6,-.05,-1.))
	check(game.stay.on(),"A look at the window")
	expose("window")
	if pad: await press(JOY_BUTTON_DPAD_DOWN)
	else: await tap(KEY_C)
	await frames(50)
	check(not game.player.seated and game.stay.on(),"Up from the chair")
	await walk(.1,1.6)
	await glance(Vector3(0.,.05,1.))
	if pad: axis(JOY_AXIS_LEFT_Y,-1)
	else: key(KEY_W,true)
	await frames(110)
	if pad: axis(JOY_AXIS_LEFT_Y,0)
	else: key(KEY_W,false)
	await frames(20)
	var at := Vector2(game.player.position.x,game.player.position.z)
	check(at.length()>game.player.SHORT-.05 and at.length()<=game.player.SHORT+.001,"The cord ends at %.3f m" % at.length())
	check(game.stay.on() and game.modal=="","With her back to the desk")
	var held = game.desk.held
	var ivory: Node3D = game.desk._phones.beige.handset
	check(held.shown==1. and held.visible and held.local,"The ivory receiver rests at the cheek")
	check(not in_view(ivory),"The hand has left the view")
	expose("cord")
	await glance(Vector3(-at.x,-.2,-at.y))
	await frames(50)
	check(held.shown==0. and not held.visible and in_view(ivory),"Turning back hands it over again")
	expose("back")
	await glance(Vector3(0.,.05,1.))
	await frames(50)
	await dismiss()
	await frames(4)
	check(game.items.receiver=="" and game.modal=="" and game.sound.far.place=="","One press puts it down")
	check(game.mode=="play","And nothing else")
	check(game.shift.state.held.cal.by=="you","She put him down")
	# Once more from the panel, with a press that comes just as it folds.
	await before()
	if not await warn(): return
	await use()
	check(game.stay.on() and game.items.receiver=="beige","Too quick a hand puts nobody down")
	await frames(40)
	await use()
	await frames(4)
	check(game.items.receiver=="" and not game.stay.on(),"The next press does")
