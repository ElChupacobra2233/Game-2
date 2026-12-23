extends "res://town/place.gd"
## Kit's house, and the car in the river. The player does here what she has
## heard herself do on the red telephone: gate, gas, pencil, chair.
##
##	 z -7   landing on the river, 0.93 below the lane. The car lies beyond it
##	 z -3.6 six steps down               yard      porch     kitchen
##	 z 0.9  lane ──────────── gate x -2.4 ── path ── x -6.6 ── door x -8.4 ── x -12.65
##	 z 29   mailbox
##	 z 33   the truck, which brings the player and takes her away
##
## The numbers of the plan stand in tools/town/kit/README.md as well.

const DECK := .36			# The porch.
const FLOOR := .40			# The kitchen.
const LANDING := -.93
const RIVER := -1.14			# The water when it has come up least.
const RISES := .13			# How much higher it can stand on this ground.
const GATE := Vector3(-2.4,0.,.95)
const DOOR := Vector3(-8.4,FLOOR,.95)
const POTS: Array[float] = [-1.80,-1.33,-.86,-.39,.08]
const POT_X := -8.02
const TABLE := Vector3(-10.9,FLOOR,.55)
const TOP := FLOOR+.75
const STOVE := Vector3(-9.42,FLOOR,-1.36)
const SEAT := Vector3(-11.62,FLOOR,.55)	# The second chair at the table.
const CREEP := .036			# How far it goes while nobody looks,
const CREEPS := 6			# and how often,
const AWAY := .62			# and where it stands when somebody has got up.
const CAR := Vector3(.95,-1.62,-8.45)	# The middle of its windshield.

var _parts := {}		# Everything that moves or changes.
var _gate := 0.			# 0 shut, 1 open. What is seen follows what is so.
var _leaf := 0.
var _sticks := 0.		# The key and the bolt, before the door moves.
var _indoors := 0.
var _flame := 0.
var _tilts: Array[float] = [0.,0.,0.,0.,0.]
var _lift: Array[float] = [0.,0.,0.,0.,0.]
var _catching := -1.
var _pour := 0.
var _creep := 0
var _seen_chair := false
var _unseen := 0.
var _out := 0.
var _left := false
var _idle := 0.
var river
var _clock := 0.

func build() -> void:
	_palette()
	_ground()
	_things()
	_gray()
	river = load("res://town/kit/river.gd").new()
	add_child(river)
	river.build(CAR,RIVER)
	room(Vector3(-10.55,FLOOR+1.22,0.),Vector3(4.2,2.45,3.4),.22)
	_loops_on()
	dress(self)
	_show(true)

# Ground, walls and what can be used. ------------------------------------------

func _floor(centre: Vector3, size: Vector2, kind: String, thick := .5) -> void:
	surface(_hit(self,centre-Vector3.UP*thick*.5,Vector3(size.x,thick,size.y)),kind)

func _wall(from: Vector2, to: Vector2, high := 2.4, foot := 0., thick := .12) -> void:
	var size := Vector3(maxf(absf(to.x-from.x),thick),high,maxf(absf(to.y-from.y),thick))
	_hit(self,Vector3((from.x+to.x)*.5,foot+high*.5,(from.y+to.y)*.5),size)

func _ground() -> void:
	# The lane, from the road to the river, and the grass on both sides of it.
	_floor(Vector3(0.,0.,16.2),Vector2(4.8,39.6),"gravel")
	_floor(Vector3(-5.4,0.,0.),Vector2(6.,7.2),"mud")
	_wall(Vector2(-2.4,3.6),Vector2(-2.4,36.))
	_wall(Vector2(2.4,-3.6),Vector2(2.4,36.))
	_wall(Vector2(-2.4,36.),Vector2(2.4,36.))
	_hit(self,Vector3(.15,.95,33.6),Vector3(1.96,1.9,5.3))
	_hit(self,Vector3(1.85,.55,29.),Vector3(.14,1.1,.14))
	# The end of the lane. The stairs are the only gap.
	_wall(Vector2(-2.4,-3.62),Vector2(-.42,-3.62))
	_wall(Vector2(1.02,-3.62),Vector2(2.4,-3.62))
	surface(_ramp(self,Vector3(.3,LANDING,-5.42),Vector3(.3,0.,-3.55),1.2,"wood"),"wood")
	_wall(Vector2(-.36,-3.6),Vector2(-.36,-5.4),2.4,LANDING)
	_wall(Vector2(.96,-3.6),Vector2(.96,-5.4),2.4,LANDING)
	_floor(Vector3(.3,LANDING,-6.2),Vector2(2.6,1.7),"wood",.2)
	_wall(Vector2(-1.,-5.36),Vector2(-1.,-7.05),1.1,LANDING)
	_wall(Vector2(1.6,-5.36),Vector2(1.6,-7.05),1.1,LANDING)
	_wall(Vector2(-1.,-7.05),Vector2(1.6,-7.05),.62,LANDING,.06)
	_wall(Vector2(-1.,-5.36),Vector2(-.36,-5.36),1.1,LANDING)
	_wall(Vector2(.96,-5.36),Vector2(1.6,-5.36),1.1,LANDING)
	# The fence with its gate, and what closes the yard.
	_wall(Vector2(-2.4,-3.6),Vector2(-2.4,.45),1.05)
	_wall(Vector2(-2.4,1.45),Vector2(-2.4,3.6),1.05)
	_wall(Vector2(-8.4,-3.6),Vector2(-2.4,-3.6))
	_wall(Vector2(-8.4,3.6),Vector2(-2.4,3.6))
	_wall(Vector2(-7.4,2.2),Vector2(-7.4,3.6))
	_wall(Vector2(-7.4,-3.6),Vector2(-7.4,-2.2))
	# Porch and steps.
	_floor(Vector3(-7.5,DECK,0.),Vector2(1.8,4.4),"wood",.36)
	_ramp(self,Vector3(-5.86,0.,.95),Vector3(-6.62,DECK,.95),1.38,"wood")
	_wall(Vector2(-6.66,-2.2),Vector2(-6.66,.26),.9,DECK,.08)
	_wall(Vector2(-6.66,1.64),Vector2(-6.66,2.2),.9,DECK,.08)
	_wall(Vector2(-8.4,-2.2),Vector2(-6.6,-2.2),.9,DECK,.08)
	_wall(Vector2(-8.4,2.2),Vector2(-6.6,2.2),.9,DECK,.08)
	# The house.
	_floor(Vector3(-10.53,FLOOR,0.),Vector2(4.4,3.6),"lino",.3)
	_wall(Vector2(-8.4,-2.3),Vector2(-8.4,.50),2.6,DECK)
	_wall(Vector2(-8.4,1.40),Vector2(-8.4,2.3),2.6,DECK)
	_wall(Vector2(-12.71,-1.8),Vector2(-12.71,1.8),2.5,FLOOR)
	_wall(Vector2(-12.7,-1.76),Vector2(-8.4,-1.76),2.5,FLOOR)
	_wall(Vector2(-12.7,1.76),Vector2(-8.4,1.76),2.5,FLOOR)
	_hit(self,Vector3(-11.38,FLOOR+.45,-1.39),Vector3(2.5,.9,.62))
	_hit(self,Vector3(TABLE.x,FLOOR+.37,TABLE.z),Vector3(1.06,.74,.74))
	_hit(self,Vector3(-9.98,FLOOR+.44,.52),Vector3(.40,.88,.40))

func _things() -> void:
	var gate := _at(self,GATE+Vector3(0.,0.,-.5),0.,true)
	_hit(gate,Vector3(0.,.52,.5),Vector3(.07,1.04,1.),"gate")
	_parts.gate = gate
	for i in POTS.size():
		var pot := _at(self,Vector3(POT_X,DECK,POTS[i]),0.,true)
		_hit(pot,Vector3(0.,.15,0.),Vector3(.27,.30,.27),"pot_%d" % (i+1))
		named("pot_%d" % (i+1),"Flowerpot")
		_parts["pot_%d" % (i+1)] = pot
	_parts.house_key = _at(self,Vector3(POT_X+.03,DECK+.006,POTS[2]),0.,true)
	_parts.house_key_zone = _soft(self,Vector3(POT_X+.09,DECK+.06,POTS[2]),Vector3(.24,.14,.24),"house_key")
	var leaf := _at(self,DOOR+Vector3(0.,0.,.45),0.,true)
	_hit(leaf,Vector3(0.,1.02,-.45),Vector3(.05,2.04,.90),"kitchen_door")
	_parts.leaf = leaf
	_soft(self,Vector3(-8.52,FLOOR+1.22,.25),Vector3(.08,.16,.12),"light_switch")
	_hit(self,STOVE+Vector3(0.,.46,0.),Vector3(.76,.92,.64),"stove")
	_soft(self,TABLE+Vector3(.16,.775,.05),Vector3(.24,.05,.32),"pad")
	_parts.cup = _at(self,Vector3(TABLE.x+.31,TOP,TABLE.z-.16),0.,true)
	_parts.cup_zone = _soft(self,Vector3(TABLE.x+.31,TOP+.05,TABLE.z-.16),Vector3(.12,.11,.12),"cup")
	_parts.old_key = _at(self,Vector3(TABLE.x+.17,TOP+.006,TABLE.z-.07),0.,true)
	_parts.old_key_zone = _soft(self,Vector3(TABLE.x+.17,TOP+.04,TABLE.z-.07),Vector3(.13,.07,.11),"exchange_key")
	_soft(self,Vector3(-9.85,FLOOR+1.42,1.62),Vector3(.24,.36,.16),"wall_phone")
	_soft(self,Vector3(-12.56,FLOOR+1.42,-.42),Vector3(.18,.80,.50),"shirt")
	var chair := _at(self,SEAT,0.,true)
	_parts.chair_body = _hit(chair,Vector3(0.,.44,0.),Vector3(.40,.88,.42),"second_chair")
	_parts.chair = chair
	_soft(self,Vector3(.4,-1.05,-7.75),Vector3(2.2,.3,1.),"car")
	exit(self,Vector3(-.92,1.,32.4),Vector3(.24,1.5,1.3),"kit>ride",false)
	for each in [["gate","Gate"],["house_key","Key"],["kitchen_door","Kitchen door"],["light_switch","Light switch"],
			["stove","Gas stove"],["pad","Pad"],["cup","Cup"],["exchange_key","Key"],["wall_phone","Telephone"],
			["shirt","Uniform shirt"],["second_chair","Chair"],["car","Car"],["kit>ride","Get in the truck"]]:
		named(each[0],each[1])

# Plain boxes, until each of them has its own model. ---------------------------

func _gray() -> void:
	_b(self,Vector3(0.,-.25,16.2),Vector3(4.8,.5,39.6),"arch")
	_b(self,Vector3(-5.4,-.26,0.),Vector3(6.,.5,7.2),"khaki")
	for side: float in [-1.,1.]: _b(self,Vector3(side*2.6,.8,19.8),Vector3(.4,1.6,32.4),"khaki")
	_b(self,Vector3(.15,.95,33.6),Vector3(1.9,1.5,5.2),"enamel")
	_b(self,Vector3(1.85,.5,29.),Vector3(.1,1.,.1),"oak")
	_b(self,Vector3(1.85,1.1,29.),Vector3(.17,.22,.48),"enamel")
	for i in 6: _b(self,Vector3(.3,-.155*(i+1)-.02+.155,-3.76-.28*i),Vector3(1.2,.04,.28),"oak")
	_b(self,Vector3(.3,LANDING-.04,-6.2),Vector3(2.6,.08,1.7),"oak")
	for side: float in [-1.,1.6]: _b(self,Vector3(side,LANDING+.95,-6.2),Vector3(.07,.07,1.7),"oak")
	for i in 23:
		var z := -3.5+i*.33
		if absf(z-.95)>.52: _b(self,Vector3(-2.4,.5,z),Vector3(.02,1.,.09),"ivory")
	for i in 5: _b(_parts.gate,Vector3(0.,.52,.1+i*.2),Vector3(.02,.95,.09),"ivory")
	_b(self,Vector3(-7.5,DECK-.18,0.),Vector3(1.8,.36,4.4),"oak")
	_b(self,Vector3(-6.36,.09,.95),Vector3(.52,.18,1.38),"oak")
	for z: float in [-2.15,.22,1.68,2.15]: _b(self,Vector3(-6.66,DECK+1.15,z),Vector3(.09,2.3,.09),"ivory")
	_b(self,Vector3(-7.5,DECK+2.35,0.),Vector3(2.,.1,4.7),"iron")
	var pots := ["box","box","box","box","box"]
	for i in POTS.size():
		var pot: Node3D = _parts["pot_%d" % (i+1)]
		_c(pot,Vector3(0.,.12,0.),.12,.24,pots[i],false,.14)
	_b(_parts.house_key,Vector3.ZERO,Vector3(.05,.004,.02),"brass")
	# The house, with its two windows.
	for each in [[Vector3(-8.4,DECK+1.3,-1.65),Vector3(.12,2.6,1.3)],[Vector3(-8.4,DECK+.5,-.55),Vector3(.12,1.,.9)],
			[Vector3(-8.4,DECK+2.35,-.55),Vector3(.12,.5,.9)],[Vector3(-8.4,DECK+1.3,.20),Vector3(.12,2.6,.6)],
			[Vector3(-8.4,DECK+2.35,.95),Vector3(.12,.5,.9)],[Vector3(-8.4,DECK+1.3,1.85),Vector3(.12,2.6,.9)],
			[Vector3(-12.71,1.6,0.),Vector3(.12,2.6,3.6)],[Vector3(-10.55,1.6,-1.76),Vector3(4.3,2.6,.12)],
			[Vector3(-12.05,1.6,1.76),Vector3(1.3,2.6,.12)],[Vector3(-9.45,1.6,1.76),Vector3(2.1,2.6,.12)],
			[Vector3(-10.95,.85,1.76),Vector3(.9,1.1,.12)],[Vector3(-10.95,2.62,1.76),Vector3(.9,.5,.12)]]:
		_b(self,each[0],each[1],"wainscot")
	_b(self,Vector3(-10.53,FLOOR-.05,0.),Vector3(4.4,.1,3.6),"khaki")
	_b(self,Vector3(-10.53,FLOOR+2.5,0.),Vector3(4.4,.1,3.6),"ivory")
	_b(_parts.leaf,Vector3(0.,1.02,-.45),Vector3(.045,2.04,.88),"oak")
	_b(self,Vector3(-11.38,FLOOR+.45,-1.39),Vector3(2.5,.9,.62),"wainscot")
	_b(self,STOVE+Vector3(0.,.46,0.),Vector3(.76,.92,.64),"ivory")
	_parts.flame = _c(self,STOVE+Vector3(.17,.95,.12),.075,.03,"tube")
	_parts.pilot = _c(self,STOVE+Vector3(.17,.93,.12),.02,.02,"tube")
	_b(self,TABLE+Vector3(0.,.72,0.),Vector3(1.04,.06,.72),"oak")
	for x: float in [-.46,.46]:
		for z: float in [-.3,.3]: _b(self,TABLE+Vector3(x,.35,z),Vector3(.05,.7,.05),"oak")
	for node: Array in [[_at(self,Vector3(-9.98,FLOOR,.52)),1.],[_parts.chair,-1.]]:
		_b(node[0],Vector3(0.,.44,0.),Vector3(.40,.04,.40),"oak")
		_b(node[0],Vector3(node[1]*.19,.68,0.),Vector3(.03,.45,.38),"oak")
		for x: float in [-.17,.17]:
			for z: float in [-.17,.17]: _b(node[0],Vector3(x,.21,z),Vector3(.03,.42,.03),"oak")
	_b(_parts.chair,Vector3(0.,.50,0.),Vector3(.34,.08,.34),"iron")
	_c(_parts.chair,Vector3(0.,.585,0.),.04,.09,"ivory")
	_b(self,TABLE+Vector3(.16,.756,.05),Vector3(.21,.012,.30),"ivory")
	_c(_parts.cup,Vector3(0.,.045,0.),.04,.09,"ivory")
	_b(_parts.old_key,Vector3.ZERO,Vector3(.07,.005,.025),"brass")
	_b(self,Vector3(-9.85,FLOOR+1.42,1.66),Vector3(.20,.24,.10),"ivory")
	_b(self,Vector3(-12.6,FLOOR+1.42,-.42),Vector3(.06,.74,.46),"khaki")
	_parts.burner = _bulb(self,STOVE+Vector3(.17,1.10,.12),"7fa8ff",0.,7.,true)
	_bulb(self,Vector3(-.4,.95,30.6),"ffe2b4",1.5,45.)
	_bulb(self,Vector3(-3.,6.,2.),"6f86a4",.35,30.)

## What is always to be heard here. The river and the rain lie outside; indoors
## they come down through the roof.
func _loops_on() -> void:
	_parts.sound_river = loop("river",Vector3(2.,RIVER,-14.),46.,-9.)
	_parts.sound_rain = loop("rain_lane",Vector3(0.,2.,10.),60.,-12.)
	_parts.sound_roof = loop("rain_roof",Vector3(-7.5,DECK+2.3,0.),9.,-8.)
	_parts.sound_room = loop("kitchen",Vector3(-10.5,FLOOR+1.5,0.),6.,-8.)
	_parts.sound_drip = loop("drip",Vector3(-6.5,DECK,-2.2),8.,-6.)
	_parts.sound_wipers = loop("wipers",CAR,8.,-5.)
	_parts.sound_hum = loop("car_hum",CAR,7.,-8.)
	_parts.sound_flame = loop("burner",STOVE+Vector3(.17,.95,.12),5.,-60.)

# Coming, going, using. ---------------------------------------------------------

func enter(_door: String) -> Dictionary: return {"at":Vector3(-1.55,.01,31.2),"yaw":0.,"pitch":-.03}

## The hour has struck, and nobody has been here for it yet.
func _hour() -> bool: return night.has("kit_called") and not night.has("kit_done")

func _step(name_: String) -> bool:
	if night.has("kit_"+name_): return false
	night.flag("kit_"+name_)
	_idle = 0.
	return true

func use(what: String) -> bool:
	match what:
		"gate":
			if not night.has("kit_called"):
				play("gate_shut",GATE)
				return true
			if night.has("kit_gate"): return true
			_step("gate")
			play("gate",GATE+Vector3.UP*.8)
			night.clack(1)
		"pot_1","pot_2","pot_3","pot_4","pot_5":
			var i := int(what.right(1))-1
			_lift[i] = 0. if _lift[i]>0. else 1.
			play("pot_up" if _lift[i]>0. else "pot_down",Vector3(POT_X,DECK,POTS[i]))
			if i==2 and _step("pot"): night.tell("pot3")
		"house_key":
			if not _step("key"): return true
			play("key_up",Vector3(POT_X,DECK,POTS[2]))
			night.clack(1)
		"kitchen_door":
			if not night.has("kit_key"):
				play("door_locked",DOOR+Vector3.UP)
				return true
			if _step("door"):
				_sticks = .8
				play("door_open",DOOR+Vector3.UP)
		"light_switch": play("switch_dead",Vector3(-8.5,FLOOR+1.22,.25))
		"stove":
			if not _step("stove"): return true
			_catching = 0.
			play("gas",STOVE+Vector3.UP*.95)
			night.tell("stove")
		"pad":
			if not night.has("kit_stove"):
				# Too dark to read. The flashlight will do.
				if not player.torch.visible: return true
			if not _step("pad"): return true
			play("pencil",TABLE+Vector3(0.,.77,.15))
			night.clack(1)
			night.tell("pad")
		"cup":
			if not _step("cup"): return true
			_pour = .001
			play("pour",TABLE+Vector3(.25,.80,-.12))
			night.tell("cup")
		"exchange_key":
			if not _step("exchange_key"): return true
			play("key_up",TABLE+Vector3(.17,.76,-.07))
			night.flag("exchange_key")
			night.note("The key to the old exchange.")
			night.clack(1)
			if _step("pad"):
				# Nobody can have it without having had the pad before her eyes.
				play("pencil",TABLE+Vector3(0.,.77,.15))
				night.clack(1)
				night.tell("pad")
		"wall_phone": play("wall_phone",Vector3(-9.85,FLOOR+1.42,1.62))
		"shirt": play("shirt",Vector3(-12.56,FLOOR+1.5,-.42))
		"second_chair": pass
		"car": _near_the_car()
		_: return false
	_show()
	return true

func _near_the_car() -> void:
	if not night.has("kit_called") or not _step("car"): return
	night.say("car_near")
	night.tell("car")

## The chair goes back, and the place is over.
func _got_up() -> void:
	_out = .001
	_step("done")
	play("chair",SEAT+Vector3.UP*.3)
	night.clack(1)
	night.say("kitchen_out")
	night.tell("chair")
	_show()

func goal() -> String:
	if not night.has("kit_called"): return "Nobody is home."
	if night.has("kit_done"): return "Take the key back to the truck."
	if night.has("kit_exchange_key"): return "Take the key and go."
	if night.has("kit_cup"): return "Take the key."
	if night.has("kit_stove"): return "Find the key to the old exchange."
	if night.has("kit_door"): return "Get a light going."
	if night.has("kit_key"): return "Unlock the kitchen door."
	if night.has("kit_gate"): return "Look under the third pot."
	return "Do what you heard yourself do. The gate first."

func hints() -> Array: return [] if night.has("kit_done") else ["kitchen_1","kitchen_2"]

# Every frame. -------------------------------------------------------------------

func frame(dt: float) -> void:
	_clock += dt
	_gate = move_toward(_gate,1. if night.has("kit_gate") else 0.,dt/1.5)
	_sticks = maxf(0.,_sticks-dt)
	if _sticks<=0.: _leaf = move_toward(_leaf,1. if night.has("kit_door") else 0.,dt/.9)
	for i in 5: _tilts[i] = move_toward(_tilts[i],_lift[i],dt/.45)
	if _pour>0.: _pour = minf(1.,_pour+dt/2.55)
	if _out>0.: _out = minf(1.,_out+dt/.9)
	if _catching>=0.:
		_catching += dt
		if _catching>1.47:
			_catching = -1.
			play("gas_catches",STOVE+Vector3.UP*.95)
			night.clack(1)
	river.run(dt)
	_hear(dt)
	_point(dt)
	_watch_the_chair(dt)
	var feet := here()
	if feet.z<-5.2 and _looks_at(CAR,.80): _near_the_car()
	# The chair is pushed back behind her, on her way to the door.
	if night.has("kit_exchange_key") and not night.has("kit_done") and feet.x>-9.55 and not _looks_at(SEAT+Vector3.UP*.5,.55): _got_up()
	_pose()

## Four walls between her and the rain.
func _hear(dt: float) -> void:
	var feet := here()
	var want := 0.
	if feet.x<-8.4: want = lerpf(1.,.62,clampf((feet.x+9.6)/1.2,0.,1.))
	_indoors = move_toward(_indoors,want,dt/.5)
	level(_parts.sound_rain,lerpf(-12.,-25.,_indoors))
	level(_parts.sound_river,lerpf(-9.,-26.,_indoors))
	level(_parts.sound_roof,lerpf(-8.,-20.,_indoors))
	level(_parts.sound_room,lerpf(-40.,-7.,_indoors))
	var awake: bool = not night.has("kit_home")
	level(_parts.sound_wipers,-5. if awake else -60.)
	level(_parts.sound_hum,-8. if awake else -60.)
	_flame = move_toward(_flame,1. if _burns() else 0.,dt/1.2)
	level(_parts.sound_flame,lerpf(-60.,-9.,sqrt(_flame)))

func _burns() -> bool: return night.has("kit_stove") and _catching<0. and not night.has("kit_home")

## Whoever stands still for a minute hears where the next thing is.
func _point(dt: float) -> void:
	if not _hour(): return
	_idle += dt
	if _idle<60.: return
	_idle = 15.
	if not night.has("kit_gate"): play("gate_shut",GATE+Vector3.UP*.7,-8.)
	elif not night.has("kit_key"): play("pot_down",Vector3(POT_X,DECK+.1,POTS[2]),-7.)
	elif not night.has("kit_exchange_key") and night.has("kit_stove"): play("key_up",TABLE+Vector3(.31,.8,-.16),-12.)

func _looks_at(p: Vector3, share: float) -> bool:
	var way: Vector3 = to_global(p)-player.camera.global_position
	return -player.camera.global_basis.z.dot(way.normalized())>share

## Whenever her back is turned it stands a little further from the table. It has
## to have been looked at before, and never moves against her.
func _watch_the_chair(dt: float) -> void:
	var feet := here()
	if not night.has("kit_door") or feet.x>-8.5 or night.has("kit_done"): return
	if _looks_at(SEAT+Vector3.UP*.5,.40):
		if _looks_at(SEAT+Vector3.UP*.5,.80): _seen_chair = true
		_unseen = 0.
		return
	_unseen += dt
	if _seen_chair and _unseen>.7 and _creep<CREEPS and Vector2(feet.x-SEAT.x,feet.z-SEAT.z).length()>.75:
		_creep += 1
		_seen_chair = false

func _chair_back() -> float: return lerpf(_creep*CREEP,AWAY,smoothstep(0.,1.,_out))

func _pose() -> void:
	_parts.gate.rotation.y = -smoothstep(0.,1.,_gate)*1.45
	_parts.leaf.rotation.y = smoothstep(0.,1.,_leaf)*1.62
	for i in 5:
		var pot: Node3D = _parts["pot_%d" % (i+1)]
		var t := smoothstep(0.,1.,_tilts[i])
		pot.position = Vector3(POT_X-.05*t,DECK+.05*t,POTS[i])
		pot.rotation.z = .95*t
	_parts.chair.position = SEAT-Vector3(_chair_back(),0.,0.)
	var t := smoothstep(0.,.35,_pour)-smoothstep(.72,1.,_pour)
	_parts.cup.position = Vector3(TABLE.x+.31-.05*t,TOP+.10*t,TABLE.z-.16+.02*t)
	_parts.cup.rotation.z = 1.75*t
	_parts.old_key.visible = _pour>.5 and not night.has("kit_exchange_key")
	_parts.old_key_zone.collision_layer = 1 if _parts.old_key.visible and _pour>.6 else 0
	river.tell(RIVER+RISES*clampf(night.water,0.,1.),0. if night.has("kit_home") else 1.)
	var burn := 1. if _burns() else 0.
	_parts.flame.visible = burn>0.
	_parts.burner.light_energy = 1.7*burn*(1.+.05*sin(_clock*11.)*sin(_clock*7.3)) if burn>0. else .10

## What the flags look like. Called after each step and after a load.
func _show(now := false) -> void:
	if now:
		_gate = 1. if night.has("kit_gate") else 0.
		_leaf = 1. if night.has("kit_door") else 0.
		_pour = 1. if night.has("kit_cup") else 0.
		_out = 1. if night.has("kit_done") else 0.
	_parts.house_key.visible = _lift[2]>0. and not night.has("kit_key")
	_parts.house_key_zone.collision_layer = 1 if _parts.house_key.visible else 0
	_parts.cup_zone.collision_layer = 0 if night.has("kit_cup") else 1
	_pose()

func dump() -> Dictionary: return {"creep":_creep,"pots":Array(_lift)}

func restore(data: Dictionary) -> void:
	_creep = int(data.get("creep",0))
	var pots: Array = data.get("pots",[])
	for i in pots.size(): _lift[i] = float(pots[i])
	_tilts = _lift.duplicate()
	_show(true)
