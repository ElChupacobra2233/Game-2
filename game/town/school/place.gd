extends "res://town/place.gd"
## Bellwether Elementary, 1951. A flooded corridor, a boy in the third cupboard.
##
## In order: hear that the water is alive, follow the pipe, pull the switch, walk
## after the voices, find the name of the rabbit, push it under his door, carry
## him out. Each step moves the clock by one minute; the sounds are those of his
## call on the red phone, in the same order.

const Plan := preload("res://town/school/plan.gd")
const IDLE := 60.			# after so long something small happens
var live := true			# the water
var hummed := false
var rolled := false			# the roll has been called to its end
var seen := false			# the drawing was turned over
var talk := 0				# 0 nobody knocked, 1 he asked who it is, 2 he asked for the rabbit
var card := false			# in the hand
var passed := false			# under his door
var carried := false
var last := false			# "Is that everybody?"
var done := false
var _called := false
var _still := 0.
var _calm := 0.				# after a shock, before the next one
var _rolling := false
var _bar: Node				# keeps the player out of the live water
var _shut: Node				# the kitchen door outside its hour
var _tag: Node3D
var _paper: Node3D
var _leaf: Node3D
var _lever: Node3D
var _boy: Node
var _hum := -1
var _lights := {}
var _gray := {}

func build() -> void:
	for table in [Plan.FLOORS,Plan.WALLS,Plan.CEILINGS]:
		for title in table:
			var tone := .42 if table==Plan.FLOORS else .6
			var ground := "" if table!=Plan.FLOORS else "asphalt" if title in ["yard","side"] else "tile" if title in ["landing","closet"] else "water"
			_shape(Plan.centre(table[title]),Plan.size(table[title]),tone)
			if title.begins_with("step"): continue	# A slope lies over the steps, so that nobody stumbles.
			# A centimetre over each edge, so that no ray falls between two floors.
			var body := _hit(self,Plan.centre(table[title]),Plan.size(table[title])+(Vector3(.02,0.,.02) if ground else Vector3.ZERO))
			if ground: surface(body,ground)
	_ramp(self,Vector3(12.1,Plan.FLOOR,0.),Vector3(13.,0.,0.),2.6,"water")
	_ramp(self,Vector3(-11.8,Plan.FLOOR,6.4),Vector3(-11.8,Plan.NURSERY,7.05),2.4,"water")
	for title in Plan.FENCES:
		_hit(self,Plan.centre(Plan.FENCES[title]),Plan.size(Plan.FENCES[title]))
	_pond([-13.,13.,-1.3,1.3]); _pond([-13.,-10.6,1.3,7.4]); _pond([-15.2,-8.2,7.4,13.4])
	_pond([-2.,1.,1.3,5.3]); _pond([4.,9.,1.3,5.3])
	room(Vector3(1.55,.9,1.2),Vector3(29.4,3.3,8.6),.8)
	room(Vector3(-11.7,.9,9.5),Vector3(7.4,3.3,8.2),.35)
	# Outside: the truck, the chained doors, the flag, the book bag in the kitchen door.
	_block(Plan.TRUCK+Vector3(0,.9,1.6),Vector3(5.2,1.8,2.),.3)
	exit(self,Plan.TRUCK+Vector3(0,1.,.45),Vector3(1.6,1.6,.5),"school>ride")
	_soft(self,Vector3(-.5,1.1,5.5),Vector3(1.6,1.6,.2),"front"); named("front","Chained doors")
	_block(Vector3(3.5,3.5,12.),Vector3(.09,7.,.09),.7)
	_block(Vector3(16.95,.12,.95),Vector3(.3,.24,.22),.25)
	_leaf = _shape(Vector3(16.72,1.05,.78),Vector3(.9,2.05,.045),.35)
	named("kitchen","Kitchen door")
	# The pipe: out of the water in the corridor, along the wall, into the closet.
	_shape(Vector3(1.,.8,-1.24),Vector3(.05,1.9,.05),.8)
	_shape(Vector3(7.9,1.75,-1.24),Vector3(13.8,.05,.05),.8)
	_shape(Vector3(14.75,1.75,-2.1),Vector3(.05,.05,1.7),.8)
	_shape(Vector3(15.,1.75,-2.84),Vector3(.55,.05,.05),.8)
	_soft(self,Vector3(8.,1.75,-1.22),Vector3(9.,.22,.12),"pipe"); named("pipe","Humming pipe")
	_shape(Plan.SWITCH,Vector3(.3,.45,.12),.5)
	_lever = _shape(Plan.SWITCH+Vector3(.19,.1,.03),Vector3(.04,.2,.04),.2)
	_soft(self,Plan.SWITCH,Vector3(.5,.6,.24),"switch"); named("switch","Main switch")
	# Hooks at the height of a child, fish on strings.
	for i in 24:
		for side in [-1.,1.]: _shape(Vector3(-9.8+i*.3,.62,side*1.27),Vector3(.02,.05,.05),.3)
	for i in 14:
		_shape(Vector3(-12.6+fmod(i*.83,1.7),1.45+fmod(i*.37,.4),1.9+i*.36),Vector3(.18,.1,.004),.75)
	# The office.
	_block(Vector3(7.2,.0,1.8),Vector3(2.6,1.05,.55),.45)
	_shape(Plan.RECEIVER+Vector3(0,.04,0),Vector3(.2,.1,.2),.15)
	_shape(Plan.RECEIVER+Vector3(-.4,-.5,.26),Vector3(.05,.2,.05),.15)
	_soft(self,Plan.RECEIVER,Vector3(.5,.5,.5),"receiver"); named("receiver","Telephone")
	_paper = _shape(Plan.DRAWING+Vector3(0,.02,0),Vector3(.3,.004,.22),.95)
	_soft(self,Plan.DRAWING,Vector3(.36,.16,.3),"drawing"); named("drawing","Drawing")
	_hit(self,Vector3(-8.1,1.3,10.4),Vector3(.02,1.3,2.8))	# The panes.
	_hit(self,Vector3(7.2,1.02,1.4),Vector3(2.4,1.15,.02))
	# The kindergarten.
	_shape(Vector3(-11.8,2.1,7.36),Vector3(.44,.44,.02),.9)
	for i in 6: _block(Vector3(-12.6+(i%3)*1.1,.0,9.6+(i/3)*1.5),Vector3(.3,.36,.3),.5)
	_block(Vector3(-8.65,.18,10.4),Vector3(.75,.72,1.1),.5)
	_shape(Vector3(-8.65,.76,10.4),Vector3(.5,.42,.75),.7)
	_tag = _shape(Plan.CARD+Vector3(-.17,.1,0),Vector3(.006,.07,.14),.95)
	_soft(self,Plan.CARD+Vector3(-.1,.1,0),Vector3(.3,.5,.8),"card"); named("card","Name card: BISCUIT")
	_block(Vector3(-15.03,-.08,10.5),Vector3(.5,.2,3.7),.45)
	_block(Vector3(-15.03,1.06,10.5),Vector3(.5,.12,3.7),.45)
	for i in 3:
		var id := "door_%d"%(i+1)
		_shape(Plan.CUPBOARD[i]+Vector3(.2,.05,0),Vector3(.03,.86,.94),.55)
		var body := _hit(self,Plan.CUPBOARD[i],Vector3(.5,.95,1.1),id)
		named(id,"Little door")
		if i==2: _boy = body
	lamp(0,Vector3(-14.5,.0,11.7),Vector3(1.5,.92,.42),Vector3.RIGHT,Vector2(-.4,.3))
	lamp(1,Vector3(-12.6,1.7,0.),Vector3(1.1,.05,.03))
	lamp(2,Vector3(3.,5.,15.),Vector3(4.,3.1,1.9))
	loop("water",Vector3(0.,-.1,0.),22.,-8.)
	loop("rain",Vector3.INF,12.,-4.)
	_lights.boy = _bulb(self,Vector3(-14.5,.05,11.7),"ffc27a",1.2,5.)
	_lights.sign = _bulb(self,Vector3(-12.7,1.8,0.),"ff3a20",.5,7.)
	_lights.street = _bulb(self,Vector3(3.,5.,15.),"ffc890",3.,22.)
	_lights.fill = _bulb(self,Vector3(20.,4.,2.),"8fa5c0",.6,16.)
	_set_out()

## The one state of the things, from the variables alone. Safe to call at any time.
func _set_out() -> void:
	_called = night.has("school_called")
	var open: bool = _called and not done
	if open and _shut:
		_shut.queue_free(); _shut = null
	elif not open and not _shut:
		_shut = _hit(self,Vector3(16.22,1.05,0.),Vector3(.1,2.1,1.),"kitchen")
	_leaf.position = Vector3(16.72,1.05,.78) if open else Vector3(16.22,1.05,0.)
	_leaf.rotation.y = 0. if open else PI/2
	if live and not _bar:
		_bar = _hit(self,Vector3(Plan.SHOCK_X-.3,1.,0.),Vector3(.1,2.6,2.6))
	elif not live and _bar:
		_bar.queue_free(); _bar = null
	_lever.position.y = Plan.SWITCH.y+(.1 if live else -.12)
	_tag.visible = not card and not passed
	_paper.rotation.z = PI if seen else 0.
	lamp_level(0,0. if carried or done else 1.)
	lamp_level(1,1.)
	if live and _hum<0: _hum = loop("hum",Vector3(7.,.2,0.),24.)
	elif not live and _hum>=0:
		stop(_hum); _hum = -1
	for title in _lights: _lights[title].visible = title!="boy" or not (carried or done)

func enter(way: String) -> Dictionary:
	if way.begins_with("ride") and night.has("school_called") and not done and not night.has("school_there"):
		night.flag("school_there"); night.say("school_there")
	return {"at":Plan.TRUCK+Vector3(0,.02,-1.6),"yaw":0.,"pitch":0.}

func use(id: String) -> bool:
	_still = 0.
	match id:
		"front":
			play("chain",Vector3(-.5,1.1,5.5)); return true
		"kitchen":
			play("door_shut",Plan.KITCHEN+Vector3.UP); return true
		"pipe":
			play("pipe_touch",here()+Vector3(0,1.4,0)) if live else play("pipe_dead",here()+Vector3(0,1.4,0)); return true
		"switch":
			if live: _power_off()
			else: play("switch_stuck",Plan.SWITCH)	# It does not go up again. The water is over the board.
			return true
		"receiver":
			play("receiver",Plan.RECEIVER); return true
		"drawing":
			if not seen:
				seen = true; night.tell("drawing"); night.flag("school_drawing")
			else: seen = false
			play("paper",Plan.DRAWING); _paper.rotation.z = PI if seen else 0.
			return true
		"card":
			if passed or card: return true
			card = true; play("card",Plan.CARD); night.note("Rabbit: Biscuit."); night.tell("card"); night.clack(1)
			_set_out(); return true
		"door_1","door_2":
			play("knock",Plan.CUPBOARD[id.right(1).to_int()-1]); return true
		"door_3": _knock(); return true
		"say:dispatch":
			night.say("owen_who_a"); return true
		"say:somebody":
			night.say("owen_who_b"); return true
	return false

func _power_off() -> void:
	live = false
	play("spark",Vector3(1.,0.,-1.2)); play("switch",Plan.SWITCH)
	night.flag("school_power"); night.tell("switch"); night.clack(1)
	_set_out()

func _knock() -> void:
	if passed or carried or night.busy(): return
	play("knock",Plan.CUPBOARD[2])
	if talk==0:
		talk = 1; night.say("owen_who")
	elif talk==1:
		night.offer({"dispatch":"It's dispatch.","somebody":"I've come to get you."})
	elif not card:
		night.say("owen_ask")
	else:
		card = false; passed = true
		play("card_under",Plan.CUPBOARD[2]); night.clack(1); night.say("owen_yes")
		_set_out()

func heard(scene: String) -> void:
	match scene:
		"school_roll":
			_rolling = false; rolled = true; night.tell("roll_done"); night.clack(1)
		"owen_who":
			night.offer({"dispatch":"It's dispatch.","somebody":"I've come to get you."})
		"owen_who_a","owen_who_b":
			talk = 2; night.say("owen_ask")
		"owen_yes": _lift()

func _lift() -> void:
	carried = true
	play("little_door",Plan.CUPBOARD[2]); play("lift",Plan.CUPBOARD[2])
	night.tell("owen_out")
	_set_out()

func frame(dt: float) -> void:
	var at := here()
	var within := at.x<16.1 and at.x>-15.3 and at.z<5.3 or at.x<-8.2
	_calm = maxf(0.,_calm-dt)
	if night.has("school_called")!=_called: _set_out()
	if not _called or done: return
	if within and not hummed:
		hummed = true; night.clack(1)
	if live and within and at.x<Plan.SHOCK_X+.05 and _calm<=0.:
		_calm = 7.
		play("shock",Vector3(12.6,Plan.WATER,at.z)); night.tell("school_shock"); night.say("school_shock")
	if not live and not rolled and not _rolling and at.x<9.5 and within and not night.busy():
		_rolling = true; night.say("school_roll")
	if carried and not last and at.x>2. and at.z<1.5 and within:
		last = true; night.tell("everybody"); night.clack(1); night.say("school_everybody")
	if carried and last and at.x>16.6 and not night.busy(): _farewell()
	_still += dt
	if _still>IDLE:
		_still = 0.; _nudge()

func _farewell() -> void:
	done = true
	night.flag("school_done"); night.board("owen")
	_set_out()

## Somebody who only stands there hears where it goes on.
func _nudge() -> void:
	if live: play("hum_swell",Vector3(12.,1.7,-1.2) if hummed else Plan.KITCHEN)
	elif not rolled: play("speaker_tick",Vector3(4.,2.2,0.))
	elif not carried: play("child_shift",Plan.CUPBOARD[2])
	else: play("flag_rope",Vector3(3.5,3.,12.))

func goal() -> String:
	if not night.has("school_called"): return "The school is locked. Get back in the truck."
	if done: return "Get back in the truck."
	if not hummed: return "Find a way into the school."
	if live: return "Turn off the power. The water is live."
	if carried: return "Carry Owen to the truck."
	if not rolled or talk==0: return "Find Owen."
	if talk<2: return "Tell Owen who you are."
	if not card: return "Find out what his rabbit is called."
	return "Push the card under Owen's door."

func hints() -> Array:
	if not night.has("school_called") or done or carried: return []
	if not hummed: return ["school_there","school_there_1","school_there_2"]
	if live: return ["school_hum_1","school_hum_2","school_hum_3"]
	if talk<2: return ["school_find_1","school_find_2","school_find_3"]
	return ["owen_ask_1","owen_ask_2","owen_ask_3"]

func dump() -> Dictionary:
	return {"card":card,"carried":carried,"done":done,"hummed":hummed,"last":last,"live":live,"passed":passed,"rolled":rolled,"seen":seen,"talk":talk}

func restore(data: Dictionary) -> void:
	for key in dump(): if data.has(key): set(key,data[key])
	# Saved between his answer and his arms: he is in your arms.
	if passed and not carried: _lift()
	_rolling = false
	_set_out()

## Gray boxes. They go when the real thing stands there.
func _paint(tone: float) -> StandardMaterial3D:
	if not _gray.has(tone):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(tone,tone,tone); m.roughness = .8
		_gray[tone] = m
	return _gray[tone]

func _shape(at: Vector3, span: Vector3, tone: float) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = span; mesh.material = _paint(tone)
	piece.mesh = mesh; add_child(piece); piece.position = at; dress(piece)
	return piece

func _block(at: Vector3, span: Vector3, tone: float, ground := "") -> void:
	_shape(at,span,tone)
	var body := _hit(self,at,span)
	if ground: surface(body,ground)

func _pond(b: Array) -> void:
	var piece := MeshInstance3D.new()
	var mesh := PlaneMesh.new(); mesh.size = Vector2(b[1]-b[0],b[3]-b[2])
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(.02,.03,.03,.82); m.roughness = .05; m.metallic_specular = .6
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = m; piece.mesh = mesh; add_child(piece); dress(piece)
	piece.position = Vector3((b[0]+b[1])*.5,Plan.WATER,(b[2]+b[3])*.5)
