extends "res://town/place.gd"
## Bellwether Elementary, 1951. A flooded corridor, a boy in the third cupboard.
##
## In order: hear that the water is alive, follow the pipe, pull the switch, walk
## after the voices, find the name of the rabbit, push it under his door, carry
## him out. Each step moves the clock by one minute; the sounds are those of his
## call on the red phone, in the same order.

const Plan := preload("res://town/school/plan.gd")
const Mirror := preload("res://town/school/mirror.gd")
const OpenAir := preload("res://town/open_air.gd")
const People := preload("res://town/people/people.gd")
const SPEAKER := Vector3(3.2,2.06,-1.15)
const TORCH := Vector3(3.4,2.25,1.05)	# his flashlight, along its beam
const IDLE := 60.			# after so long something small happens
const CASE := Vector3(-11.25,1.05,-1.3)	# The fire axe on the wall of the hall, before she turns off to him.
const WOUND := Vector3(-14.70,.50,11.68)	# where the edge goes into his door
## The axe as it lies: against the little cupboards where she let go of him, and against the crate at the kitchen door.
const LEANS := [
	Transform3D(Basis(Vector3(-0.83616,0.48776,-0.25085),Vector3(0.46719,0.87298,0.14016),Vector3(0.28735,0.00000,-0.95783)),Vector3(-14.363,0.004,10.841)),
	Transform3D(Basis(Vector3(-0.85254,0.47363,-0.22103),Vector3(0.45847,0.88072,0.11886),Vector3(0.25096,0.00000,-0.96800)),Vector3(17.171,0.179,2.290))]
const DEAR := .8			# after she has taken the axe
const STARE := 2.4		# after his door has come down there is only something to see
const WHO := {"dispatch":"It's dispatch.","somebody":"I've come to get you."}
var live := true			# the water
var greeted := false		# "They chain the front."
var hummed := false
var rolled := false			# the roll has been called to its end
var seen := false			# his drawing was turned over: the fish are up, not the words
var talk := 0				# 0 nobody knocked, 1 he asked who it is, 2 he asked for the rabbit
var card := false			# in the hand
var read := false			# she knows what it says, in her hand or not
var passed := false			# under his door
var opened := false		# his door
var carried := false
var back := false			# the hum came back, with the switch down
var last := false			# "Is that everybody?"
var done := false
var pressed := 0			# how often she knocked again when he had asked for the name
var gone := false			# the ninth minute: nobody waits here any more
# The fire axe, docs/town/HELD.md. Only for somebody whose hands can have it, or who has a night in which they had.
var pane := false			# broken
var axe := 0				# 0 in its case, 1 in her hand, 2 it lies somewhere
var lies := 0				# where: LEANS
var blows := 0				# at his door. After the first he makes no sound, the third opens it
var told := false			# "You won't need that."
var _brought := false		# axe.glb and what belongs to it
var _grip: Node				# what can be used of it: the case, or the axe where it lies
var _surf: StaticBody3D		# The water, for a blow and for nothing else.
var _splash := 0.
var _word := -1.			# until that is said
var _fallen := 1.			# his door, 0 in the frame, 1 on the water
var _burst := 9.			# since the pane broke
var _chips := 9.			# since the last blow at his door
var _hands := true			# on the screen, as the options have it
var _pieces: Array[Node3D] = []	# of the pane
var _slivers: Array[Node3D] = []
var _wary := false			# after a shock: the water only bites again when she has stepped back
var _pushes := false		# she has pushed the card while somebody spoke
var _called := false
var _still := 0.
var _calm := 0.				# after a shock, before the next one
var _rolling := false
var _bar: Node				# keeps the player out of the live water
var _shut: Node				# the kitchen door outside its hour
var _reach: Node			# what can be used of the boy
var _leaf: Node3D
var _swing := 1.			# his door, 0 shut, 1 open
var _made := {}				# models that move, by name
var _guard: Node			# his door, as long as it is shut
var _drawn: Area3D			# his drawing, as soon as it lies there
var _shelf := {}
var _stocks := {}
var _sheet: Texture2D
var _mirror: Mirror
var _mirrors := true
var _pools: ShaderMaterial
var _stirred := 0.
var _was := Vector3.ZERO
var _clock := 0.
var _afloat: Array[Node3D] = []
var _drift: Array[Node3D] = []	# Letter blocks in the kindergarten.
var _hum := -1
var air := OpenAir.new()
var _haze := -1.
var _strayed := ""			# a voice that is not in the loudspeaker just now
var _flare := 9.			# since the hum came back
var _beam := Quaternion.IDENTITY	# Where the light on her shoulder looks.
var _held := false
var _paper := 1.			# how far his drawing has come out under the door
var _down := 0.				# So long it still rests on the far end of the hall.
var _faces := {}

func build() -> void:
	add_child(air)
	air.build(self)
	air.roof(Vector3(1.55,3.2,1.2),Vector2(29.8,8.8)); air.roof(Vector3(-11.7,3.2,9.6),Vector2(7.6,8.2))
	for table in [Plan.FLOORS,Plan.WALLS,Plan.CEILINGS]:
		for title in table:
			var ground := "" if table!=Plan.FLOORS else "asphalt" if title in ["yard","side"] else "tile" if title in ["landing","closet"] else "water"
			if title.begins_with("step"): continue	# A slope lies over the steps, so that nobody stumbles.
			# A centimetre over each edge, so that no ray falls between two floors.
			var body := _hit(self,Plan.centre(table[title]),Plan.size(table[title])+(Vector3(.02,0.,.02) if ground else Vector3.ZERO))
			if ground: surface(body,ground)
	_ramp(self,Vector3(12.1,Plan.FLOOR,0.),Vector3(13.,0.,0.),2.6,"water")
	_ramp(self,Vector3(-11.8,Plan.FLOOR,6.4),Vector3(-11.8,Plan.NURSERY,7.05),2.4,"water")
	_pond([-13.,13.,-1.3,1.3]); _pond([-13.,-10.6,1.3,7.4]); _pond([-15.2,-8.2,7.4,13.4])
	_pond([-2.,1.,1.3,5.3]); _pond([4.,9.,1.3,5.3])
	_mirror = Mirror.new(); add_child(_mirror)
	_pools.set_shader_parameter("mirror",_mirror.get_texture())
	for title in Plan.FENCES:
		_hit(self,Plan.centre(Plan.FENCES[title]),Plan.size(Plan.FENCES[title]))
	room(Vector3(1.55,.9,1.2),Vector3(29.4,3.3,8.6),.8)
	room(Vector3(-11.7,.9,9.5),Vector3(7.4,3.3,8.2),.35)
	# Outside: the truck, the chained doors, the flag, the book bag in the kitchen door.
	_outside()
	exit(self,Plan.TRUCK+Vector3(0,1.,.45),Vector3(1.6,1.6,.5),"school>ride")
	_soft(self,Plan.TRUCK+Vector3(0.,1.,1.75),Vector3(5.3,2.,2.5),"school>ride")	# From every side.
	_soft(self,Vector3(-.5,1.1,5.5),Vector3(1.6,1.6,.2),"front"); named("front","Chained doors")
	named("school>ride","The truck"); named("kitchen","Kitchen door")
	_soft(self,Vector3(8.,1.75,-1.24),Vector3(13.,.22,.12),"pipe"); named("pipe","Humming pipe")
	_soft(self,Plan.SWITCH+Vector3(0,0,.03),Vector3(.5,.6,.24),"switch"); named("switch","Main switch")
	_equip()
	if knows_axe(): _bring()
	_leaf = _put("leaf",Vector3(16.72,1.05,.78))
	# bake.py knows where these are: his flashlight behind a shut door and an open one, sign, street.
	# It lies on its side: a beam along the floor of the cupboard, and a little past the glass.
	var torch := Vector3(-14.90,.055,12.03)
	lamp(0,torch,Vector3(1.9,1.2,.52),Vector3.RIGHT,Vector2(-3.,-2.),0.,0,.03)
	lamp(3,torch,TORCH,Vector3(.105,.19,-.976),Vector2(.50,.97),0.,1,.03)
	lamp(4,torch,TORCH*.10,Vector3.RIGHT,Vector2(-3.,-2.),0.,1,.03)
	lamp(1,Vector3(-12.88,1.95,0.),Vector3(.80,.062,.034),Vector3.RIGHT,Vector2(-.2,.3),0.,2,.09)
	air.lamp(2,Plan.LAMP,air.SODIUM*.9,Vector3.DOWN,Vector2(-.03,.40),1.8,1.,3)
	loop("water",Vector3(0.,-.1,0.),22.,-8.)
	_set_out()

## The one state of the things, from the variables alone. Safe to call at any time.
func _set_out() -> void:
	_called = night.has("school_called")
	var open: bool = _called and (not done or gone)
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
	_made.lever.rotation.x = 0. if live else deg_to_rad(148.)
	_made.card.visible = not card and not passed
	_made.drawing.visible = (passed or gone and blows==0) and seen; _made.drawing_back.visible = (passed or gone and blows==0) and not seen
	_drawn.get_child(0).set_deferred("disabled",not (_made.drawing.visible or _made.drawing_back.visible))
	_made.owen.visible = opened and blows<3 and not (carried or done)
	_made.night_light.visible = not done or gone
	_made.blanket.visible = gone or blows>2 and (carried or done)
	_show_axe()
	if opened and not carried and not gone and not _reach and not _staring():
		_reach = _hit(self,Plan.BOY+Vector3(.1,.3,0.),Vector3(.5,.62,.5),"owen"); named("owen","Owen")
	elif _reach and (carried or gone):
		_reach.queue_free(); _reach = null
	if opened and _guard:
		_guard.queue_free(); _guard = null
	_hang(_swing)
	_pools.set_shader_parameter("live",1. if live else 0.)
	lamp_level(0,0. if done or opened else 1.)
	for index in [3,4]: lamp_level(index,1. if opened and blows==0 and (gone or not done) else 0.)
	# The other two have come open by a hand while she had him on her back. Nobody was in there.
	for i in 2: _made["door_%d"%(i+1)].rotation.y = -deg_to_rad([17.,11.][i]) if carried or done and not gone else 0.
	var sits := global_position+Plan.BOY if _made.owen.visible and blows==0 else Vector3.ZERO
	for stock: ShaderMaterial in _stocks.values(): stock.set_shader_parameter("sits",Vector4(sits.x,sits.y,sits.z,1. if sits else 0.))
	lamp_level(1,1.)
	if live and _hum<0: _hum = loop("hum",Vector3(7.,.2,0.),24.)
	elif not live and _hum>=0:
		stop(_hum); _hum = -1

func enter(way: String) -> Dictionary:
	# The truck is the only way here. Anybody else is on foot in the yard, before the front.
	var truck := way=="ride>school"
	if town.sound: town.sound.rain("rain_open","rain_in_school")
	mouth("loudspeaker",SPEAKER); mouth("door",Plan.CUPBOARD[2]+Vector3(.3,0.,0.))
	if night.has("school_lost"): ninth()
	return {"at":Plan.TRUCK+(Vector3(0,.02,-1.6) if truck else Vector3(0,.02,-2.2)),"yaw":0.,"pitch":0.}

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
			if not passed and (not gone or blows>0): return true
			seen = not seen
			play("paper",Plan.DRAWING); _set_out()
			return true
		"card":
			if passed or card: return true
			play("card",Plan.CARD); _take_card()
			_set_out(); return true
		"door_1","door_2":
			play("knock",Plan.CUPBOARD[id.right(1).to_int()-1]); return true
		"door_3":
			if blows>0 and not _can_strike() and (axe==1 or not knows_axe()):
				if _chips>.6: _strike_door()	# No hands on the screen: it is a key like any other.
			else: _knock()
			return true
		"axe": _use_axe(); return true
		"owen": _lift(); return true
		"say:dispatch":
			night.say("owen_who_a"); return true
		"say:somebody":
			night.say("owen_who_b"); return true
	return false

## Her eyes have rested on something. Across the room the card is only a white spot.
func looked(what: String) -> void:
	if what=="card" and _called and not done and to_local(player.camera.global_position).distance_to(Plan.CARD)<2.5: read = true

func _power_off() -> void:
	live = false
	play("spark",Vector3(1.,0.,-1.2)); play("switch",Plan.SWITCH)
	night.flag("school_power"); night.tell("switch"); night.clack(1)
	_set_out()

func _take_card() -> void:
	card = true; read = true; night.note("Rabbit: Biscuit."); night.tell("card"); night.clack(1)

func _knock() -> void:
	if passed or carried or done: return
	if blows>0:
		play("knock",Plan.CUPBOARD[2]); return
	if night.busy():
		# With the card she need not wait until Kit has told her to push it under the door.
		_pushes = talk==2 and (card or read)
		if not _pushes: play("knock",Plan.CUPBOARD[2])
		return
	_pushes = false
	if not (talk>1 and not read and pressed>1): play("knock",Plan.CUPBOARD[2])
	if talk==0:
		talk = 1; night.say("owen_who")
	elif talk==1:
		night.offer(WHO)
	elif not (card or read):
		# Once he asks again, once Kit says where the name is. After that it is somebody who
		# hammers at a child's door.
		pressed += 1
		if pressed<3: night.say(["owen_ask","owen_ask_2"][pressed-1])
		else:
			play("hammer",Plan.CUPBOARD[2]); play("child_shift",Plan.CUPBOARD[2]); night.slip()
	else:
		# Whoever has read the card has it with her, taken or not: nobody pays for a key not
		# pressed. His answer comes out the same way, before he opens.
		if not card: _take_card()
		card = false; passed = true; _paper = 0.
		play("card_under",Plan.CUPBOARD[2]); play("paper",Plan.DRAWING); night.clack(1)
		night.tell("drawing"); night.flag("school_drawing"); night.say("owen_yes")
		_set_out()

func heard(scene: String) -> void:
	if _strayed: _strayed = ""; mouth("loudspeaker",SPEAKER)
	match scene:
		"school_roll":
			_rolling = false; rolled = true; night.tell("roll_done"); night.clack(1)
		"owen_who":
			if blows==0: night.offer(WHO)
		"owen_who_a","owen_who_b":
			talk = 2
			if blows==0: night.say("owen_ask")
		"owen_yes": _open_up()

## It was too late. His door stands open, his blanket and his flashlight are in there, and
## the drawing lies before it with the words up. Also after a load, and more than once.
func ninth() -> void:
	gone = true; done = true; opened = true; carried = false; live = false; seen = false
	_swing = 1.; _paper = 1.; _rolling = false; _fallen = 1.
	if axe==1: axe = 2; lies = 1
	_set_out()

func _open_up() -> void:
	if opened: return
	opened = true; _swing = 0.
	play("little_door",Plan.CUPBOARD[2])
	_set_out()

func _lift() -> void:
	if carried: return
	carried = true
	play("lift",Plan.CUPBOARD[2])
	if axe==1:
		axe = 2; lies = 0; play("axe_down",Vector3(-14.4,Plan.WATER,10.9))
	night.tell("owen_out")
	# Nobody sees him get up.
	town.blink(1.5,_set_out)

func frame(dt: float) -> void:
	var at := here()
	var within := at.x<16.1 and at.x>-15.3 and at.z<5.3 or at.x<-8.2
	_calm = maxf(0.,_calm-dt)
	_move(dt,at)
	if night.has("school_called")!=_called: _set_out()
	if town.sound: town.sound.wade(maxf(0.,Plan.WATER-at.y) if within and at.x<13.1 else 0.)
	# What the clouds give does not come in.
	var thick := lerpf(_haze,.12 if within else 1.,1.-exp(-dt*2.2)) if _haze>=0. else 1.
	if absf(thick-_haze)>.002:
		_haze = thick; air.haze(thick)
	_mind_axe(dt)
	if not _called or done: return
	# He still waits for an answer when she went away with his question and comes back to his door.
	if talk==1 and blows==0 and night.offered.is_empty() and not night.busy() and at.distance_to(Plan.CUPBOARD[2])<2.4: night.offer(WHO)
	if _pushes and not night.busy(): _knock()
	# The night counts her as here only once the screen is light.
	if not greeted and _clock>.8 and not within:
		greeted = true; night.say("school_there")
	if within and not hummed:
		hummed = true; night.clack(1)
	if at.x>Plan.SHOCK_X+.35: _wary = false
	if live and within and at.x<Plan.SHOCK_X+.05 and _calm<=0. and not _wary:
		_calm = 7.; _wary = true
		play("shock",Vector3(12.6,Plan.WATER,at.z)); night.tell("school_shock"); night.say("school_shock")
	if not live and not rolled and not _rolling and blows==0 and at.x<9.5 and within and not night.busy():
		_rolling = true; night.say("school_roll")
	if carried and not last and at.x>2. and at.z<1.5 and within:
		last = true; _down = 30.; night.tell("everybody"); night.clack(1); night.say("school_everybody_axe" if blows>0 else "school_everybody")
	# On the dry landing, the switch still down. Nobody says a word about it.
	if carried and last and not back and at.x>13.1 and within:
		back = true; play("hum_back",Vector3(2.,.6,0.)); _flare = 0.
	if _flare<9.:
		_flare += dt
		lamp_level(1,.12+.5*absf(sin(_flare*47.)) if _flare>4.55 and _flare<4.95 and not air.calm() else 1.)
	# Whoever runs is outside before the last word is said.
	if carried and last and (at.x>16.6 or at.z>6. and not within) and not night.busy(): _farewell()
	_still += dt
	if _still>IDLE:
		_still = 0.; _nudge()

## It never comes out of this building. It waits at the kitchen door, for whoever comes back for it.
func leave() -> void:
	var kept: Variant = town._kept.get(id)
	if kept is Dictionary: kept.erase("yard")	# He sits in the truck now.
	if not knows_axe(): return
	town.held.restore({})
	if axe==1 and kept is Dictionary: kept.axe = 2; kept.lies = 1

func _farewell() -> void:
	done = true
	_yard = true
	night.flag("school_done"); night.board("owen")
	_set_out()

## Somebody who only stands there hears where it goes on.
func _nudge() -> void:
	if live: play("hum_swell",Vector3(12.,1.7,-1.2) if hummed else Plan.KITCHEN)
	elif not rolled: play("speaker_tick",Vector3(4.,2.2,0.))
	elif not carried and blows>0: pass	# Nobody in there makes a sound.
	elif not carried: play("child_shift",Plan.CUPBOARD[2])
	else: play("flag_rope",Vector3(3.5,3.,12.))

## Owen lies in both her arms until he sits in the truck.
func arms_full() -> bool: return carried and (not done or _yard)

var _yard := false		# From the kitchen door to the truck. The school is done with by then, he is not in his seat yet.

func goal() -> String:
	if not night.has("school_called"): return "The school is locked. Get back in the truck."
	if done: return "Get back in the truck."
	if not hummed: return "Find a way into the school."
	if live: return "Turn off the power. The water is live."
	if carried: return "Carry Owen to the truck."
	if blows>0: return "Get Owen out."
	if not rolled or talk==0: return "Find Owen."
	if talk<2: return "Tell Owen who you are."
	if passed: return "Pick Owen up."
	return "Push the card under Owen's door." if card or read else "Find out what his rabbit is called."

func hints() -> Array:
	if not night.has("school_called") or done or passed or blows>0: return []
	if not hummed: return ["school_there","school_there_1","school_there_2","school_there_3"]
	if live: return ["school_hum_1","school_hum_2","school_hum_3"]
	if not rolled: return ["school_find_2","school_find_3"]	# Nobody has answered yet.
	if talk==0: return ["school_find_1","school_find_2","school_find_3"]
	# Before his door he asks again himself.
	if talk==1: return ["owen_who"] if here().distance_to(Plan.CUPBOARD[2])<2.4 else ["school_find_3"]
	if card or read: return ["owen_ask_3"]
	return ["owen_ask_1","owen_ask_2","owen_ask_3"]

func dump() -> Dictionary:
	var all := {"back":back,"card":card,"carried":carried,"done":done,"gone":gone,"greeted":greeted,"hummed":hummed,"last":last,"live":live,"opened":opened,"passed":passed,"pressed":pressed,"read":read,"rolled":rolled,"seen":seen,"talk":talk}
	# Whoever never touched the axe has the same night in the file as before.
	if pane: all.pane = pane
	if axe>0: all.axe = axe
	if axe==2: all.lies = lies
	if blows>0: all.blows = blows
	if told: all.told = told
	if _yard: all.yard = true
	return all

func restore(data: Dictionary) -> void:
	pane = false; axe = 0; blows = 0; told = false; _yard = false
	for key in dump(): if data.has(key): set(key,data[key])
	_yard = data.get("yard",false)
	pane = data.get("pane",false); axe = int(data.get("axe",0)); lies = int(data.get("lies",0)); blows = int(data.get("blows",0)); told = data.get("told",false)
	_fallen = 1.; _burst = 9.; _chips = 9.; _word = DEAR if axe==1 and not told else -1.
	read = data.get("read",card)	# Nights saved before 24 December do not know it.
	# Saved in the water that has let her go once: it does not bite before she has stepped back.
	_pushes = false
	_wary = live and night.has("shocked")
	# Saved while he was still answering: his door stands open.
	if passed: opened = true
	_paper = 1.
	_swing = 1.
	_rolling = false
	_set_out()

# The things. ----------------------------------------------------------------

## What moves without being asked: fish on their strings, water, his door.
func _move(dt: float, at: Vector3) -> void:
	_clock += dt
	for i in 14:
		var draught := .5+.5*sin(_clock*.21+i*.4)
		var piece: Node3D = _made["fish_%d"%i]
		piece.rotation = Vector3(.025*sin(_clock*1.3+i*2.1)*draught,piece.get_meta("yaw")+.55*sin(_clock*.33+i*1.7)*draught,.02*sin(_clock*1.1+i))
	for i in _afloat.size():
		# They drift in small circles, and move aside for whoever wades past.
		var piece := _afloat[i]
		var home: Vector3 = piece.get_meta("home")
		var goal_ := home+Vector3(.07*sin(_clock*.11+i*2.),0.,.05*sin(_clock*.09+i))
		var off := Vector2(goal_.x-at.x,goal_.z-at.z)
		if off.length()<.6 and at.y<Plan.WATER:
			off = off.normalized()*.6 if off.length()>.01 else Vector2(0.,.6)
			goal_.x = at.x+off.x; goal_.z = clampf(at.z+off.y,-1.1,1.1) if absf(home.z)<1.2 else at.z+off.y
		piece.position = piece.position.lerp(goal_,1.-exp(-dt*1.4))
		piece.position.y = Plan.WATER+(.0 if i>2 else [.045,.03,.03][i])+.003*sin(_clock*1.1+i)
		var tilt := 0. if i>2 else .10
		piece.rotation = Vector3(tilt*sin(_clock*.9+i),piece.get_meta("yaw")+.3*sin(_clock*.07+i*3.),tilt*.8*sin(_clock*.7+i*2.))
	for i in _drift.size():
		var home: Vector3 = _drift[i].get_meta("home")
		_drift[i].position = home+Vector3(.09*sin(_clock*.10+i*2.),.006+.002*sin(_clock*1.2+i),.09*cos(_clock*.08+i))
		_drift[i].rotation = Vector3(.10*sin(_clock*.8+i),_clock*.03+i*1.3,.08*sin(_clock*.6+i*2.))
	if passed or gone:
		_paper = minf(1.,_paper+dt/2.6)
		var out := 1.-pow(1.-_paper,2.4)
		var lies := Plan.DRAWING+Vector3(-.52*(1.-out)+.012*sin(_clock*.21),.0012*sin(_clock*1.1),.018*cos(_clock*.17))
		for title in ["drawing","drawing_back"]:
			_made[title].position = lies; _made[title].rotation.y = PI/2+.1-.22*(1.-out)+.03*sin(_clock*.13)
	_made.receiver.rotation.x = .045*sin(_clock*2.9)*(.4+.6*sin(_clock*.17)**2)
	if opened and _swing<1.:
		_swing = minf(1.,_swing+dt/1.3); _hang(_swing)
	_carry_light(dt)
	var speed := Vector2(at.x-_was.x,at.z-_was.z).length()/maxf(dt,.001)
	_was = at
	# Only somebody in the building, or at its door, sees the water.
	var wet := at.x<19. and (at.z<6. or at.x<-8.2)
	# "Window reflections" off: the place is not drawn a second time, the water is only brown.
	var mirrors: bool = town.get("mirrors")!=false
	if mirrors!=_mirrors: _mirrors = mirrors; _pools.set_shader_parameter("mirrored",1. if mirrors else 0.)
	wet = wet and mirrors
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if wet else SubViewport.UPDATE_DISABLED
	if wet: _mirror.follow(player.camera,global_position.y+Plan.WATER,player.camera.cull_mask)
	_stirred = move_toward(_stirred,clampf(speed/1.9,0.,1.) if at.y<Plan.WATER else 0.,dt*1.6)
	_pools.set_shader_parameter("wader",Vector4(at.x,at.z,_stirred,0.))

## He sits on her back and holds the flashlight over her left shoulder. He looks
## where she looks, a little late. Once he looks somewhere else.
func _carry_light(dt: float) -> void:
	if not arms_full():
		if _held: _held = false; set("light_at",null)
		return
	var camera: Transform3D = global_transform.affine_inverse()*player.camera.global_transform
	if blows>0:
		# Nobody holds it for her. It hangs on her belt and lights the water before her feet.
		var ahead := Vector3(-camera.basis.z.x,0.,-camera.basis.z.z)
		if ahead.length()<.05: ahead = Vector3(camera.basis.y.x,0.,camera.basis.y.z)
		ahead = ahead.normalized()
		var side := ahead.cross(Vector3.UP)
		var gait := clampf(Vector2(here().x-_was.x,here().z-_was.z).length()/maxf(dt,.001)/1.9,0.,1.)
		_sway += dt*(1.1+4.6*gait)
		var down := (ahead*(BELT.x+.05*gait*sin(_sway))+side*(.07*sin(_sway*.5)*(.25+gait))+Vector3.DOWN).normalized()
		_held = true
		set("light_at",Transform3D(Basis.looking_at(down,ahead),camera.origin+side*.17+ahead*.16+Vector3.DOWN*BELT.y))
		return
	var from := camera*Vector3(-.17,-.03,.10)
	var want := (camera.basis*Basis.looking_at(Vector3(.17,-.12,-3.6))).get_rotation_quaternion()
	if _down>0.:
		_down -= dt
		want = Basis.looking_at(Vector3(-12.8,.35,0.)-from).get_rotation_quaternion()
	if not _held: _held = true; _beam = want
	_beam = _beam.slerp(want,1.-exp(-dt*(1.7 if _down>-1.5 and last else 5.)))
	if _down<=0. and last: _down = maxf(-9.,_down-dt)
	var breath := Basis.from_euler(Vector3(.009*sin(_clock*1.9),.007*sin(_clock*1.3+1.),0.))
	set("light_at",Transform3D(Basis(_beam)*breath,from))

const BELT := Vector2(1.05,.60)	# How far ahead its beam goes for each metre down, and how far under the eyes it hangs.
var _sway := 0.

func _hang(share: float) -> void:
	var leaf: Node3D = _made.get("split_%d"%blows,_made.door_3)
	if blows>2: return
	leaf.rotation.y = -deg_to_rad(104.)*smoothstep(0.,1.,share) if opened else 0.

# The fire axe. --------------------------------------------------------------

## Whether she can ever have it in her hand. Without that the school is as it always was.
func knows_axe() -> bool: return town!=null and town.get("held")!=null and town.held.knows("axe")

## Her hands are on the screen, so a click is a blow and a key is not.
func _can_strike() -> bool:
	if not knows_axe() or not town.held.on: return false
	return town.held.main!=null and town.held.main.prefs.hands

## The case, what the pane and the door become, the boy who holds his ears. Once.
func _bring() -> void:
	if _brought: return
	_brought = true
	var source: Node = load("res://town/school/axe.glb").instantiate()
	for node in source.find_children("*","MeshInstance3D",true,false):
		var words_ := str(node.name).split("__")
		if not _shelf.has(words_[0]): _shelf[words_[0]] = []
		_shelf[words_[0]].append({"mesh":node.mesh,"stock":words_[1]})
	source.free()
	for n in [1,2,3]:
		var leaf := _put("split_%d"%n,_made.door_3.position); _made["split_%d"%n] = leaf
		for part: MeshInstance3D in leaf.get_children():
			if part.material_override==_stocks.get("coat"): part.material_override = _coat(3)
	_made.torn = _put("torn",_made.door_3.position)
	for i in 6:
		var piece := _put("sliver_%d"%i,Vector3([-14.33,-14.05,-14.52,-13.82,-14.21,-13.95][i],Plan.WATER+.003,[11.45,11.86,12.42,11.32,12.26,12.55][i]))
		piece.set_meta("home",piece.position); piece.set_meta("yaw",i*2.3+.4)
		_slivers.append(piece)
	_made.owen_ears = _seat_him()
	# Half under the blanket. He drew it before she came.
	var sheet := MeshInstance3D.new(); var flat_ := PlaneMesh.new(); flat_.size = Vector2(.30,.22)
	var m := ShaderMaterial.new(); m.shader = load("res://town/school/print.gdshader")
	m.set_shader_parameter("baked",false); m.set_shader_parameter("sheet",load("res://town/papers/drawing_axe.png"))
	sheet.mesh = flat_; sheet.material_override = m; sheet.name = "DrawingAxe"
	add_child(sheet); dress(sheet)
	sheet.position = Plan.BOY+Vector3(.02,.006,.385); sheet.rotation.y = PI+.16	# The man on top, his feet under the wool.
	_made.drawing_axe = sheet
	if not knows_axe(): return
	for title in ["axe_case","axe_hammer","pane","teeth","crumbs"]:
		_made[title] = _put(title,CASE+(Vector3(.105,-.508,.105) if title=="axe_hammer" else Vector3.ZERO))
		_dim(_made[title])
	for i in 9:
		var piece := _put("shard_%d"%i,CASE); _dim(piece); _pieces.append(piece)
	_made.axe = town.held.thing("axe")
	_made.axe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_made.axe); _made.axe.layers = LAYER
	named("axe","Fire axe")
	# A blow stops at the water. Nothing else ever does.
	_surf = StaticBody3D.new(); _surf.collision_layer = 0; _surf.collision_mask = 0; _surf.name = "Surface"
	for b: Array in [[-13.,12.6,-1.3,1.3],[-13.,-10.6,1.3,7.4],[-15.2,-8.2,7.4,13.4],[-2.,1.,1.3,5.3],[4.,9.,1.3,5.3]]:
		var box := CollisionShape3D.new(); var shape := BoxShape3D.new()
		shape.size = Vector3(b[1]-b[0],.02,b[3]-b[2]); box.shape = shape
		box.position = Vector3((b[0]+b[1])*.5,Plan.WATER-.01,(b[2]+b[3])*.5); _surf.add_child(box)
	add_child(_surf)

func _coat(n: int) -> ShaderMaterial:
	var m: ShaderMaterial = _stocks.coat.duplicate(); m.set_shader_parameter("coat",n); return m

## What hangs in the hall has no light from his cupboard, only from the sign and the street.
func _dim(piece: Node3D) -> void:
	for part: MeshInstance3D in piece.get_children():
		part.material_override = part.material_override.duplicate()
		part.material_override.set_shader_parameter("lent",Vector4(0.,0.,1.,0.))

## Behind the door that was broken. Neither of the two is mirrored: the renderer turns the shadows of a mirrored figure
## inside out, and he would be a black hole in the light that she holds.
func _seat_him() -> Node3D:
	var values := {"light":"air","sky":0.,"seen":Vector4(0.,1.,0.,0.)}
	var it: Node3D = People.Figure.new()
	it.name = "OwenEars"; it.pace = 21.
	it.transform = Transform3D(Basis(Vector3.UP,-PI/2),Plan.BOY+Vector3(0.,0.,.065))
	var shape: Node3D = load("res://town/school/owen_ears.glb").instantiate()
	it.add_child(shape)
	for node in shape.get_children():
		node.owner = null; node.reparent(it,false)
	shape.free()
	add_child(it,true)
	for node: MeshInstance3D in it.find_children("*","MeshInstance3D",true,false):
		node.layers = LAYER
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in node.mesh.get_surface_count():
			var stuff: String = node.mesh.surface_get_material(i).resource_name
			if stuff in People.BARE:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.set_surface_override_material(i,People._bare(stuff)); continue
			var material: ShaderMaterial = People._cloth("crouched_owen",stuff,["air",null],values)
			node.set_surface_override_material(i,material); it.materials.append(material)
	return it

## The state of all that, from the variables alone.
func _show_axe() -> void:
	if not _brought and blows>0: _bring()
	if not _brought: return
	_made.door_3.visible = blows==0
	for n in [1,2,3]: _made["split_%d"%n].visible = blows==n
	_made.torn.visible = blows>2
	for i in 6: _slivers[i].visible = blows>0 and i<[0,2,5,6][mini(blows,3)]
	_made.owen_ears.visible = blows>2 and not (carried or done)
	_made.drawing_axe.visible = blows>0 and (carried or done)
	if blows>2: _tip(_fallen)
	# Out through the gap that the second blow has left, on the water before his door.
	if blows==2: lamp(5,Vector3(-14.86,.40,11.70),Vector3(.34,.215,.095),Vector3(.62,-.78,.0),Vector2(.955,.995),0.,-1,.03)
	if blows>1: lamp_level(5,1. if blows==2 and not (opened or done) else 0.)
	if not knows_axe():
		if _grip: _grip.queue_free(); _grip = null
		return
	_made.pane.visible = not pane
	_made.teeth.visible = pane; _made.crumbs.visible = pane
	for piece in _pieces: piece.visible = pane and _burst<1.4
	_made.axe.visible = axe!=1
	_made.axe.transform = LEANS[lies] if axe==2 else Transform3D(Basis(Vector3(0.,-1.,0.),Vector3(0.,0.,-1.),Vector3(1.,0.,0.)),CASE+Vector3(0.,-.03,.052))
	if axe==1 and not done: town.held.take("axe")
	elif town.held.holds()=="axe": town.held.lay()
	# In the case, or where it lies as long as she could still want it. Not with him in both arms.
	var wanted := _with_hands() and not carried and not done and (axe==0 or not opened)
	if _grip: _grip.queue_free(); _grip = null
	if not wanted: return
	if axe==0: _grip = _soft(self,CASE+Vector3(0.,-.05,.09),Vector3(.40,1.26,.18),"axe")
	else: _grip = _soft(self,LEANS[lies].origin,Vector3(.6,.7,.6),"axe")

## With the hands switched off in the options nobody would see it, and a click is no blow. Whoever has
## not begun leaves it where it hangs.
func _with_hands() -> bool:
	_hands = town.held.main.prefs.hands
	return _hands or pane or axe>0 or blows>0

func _use_axe() -> void:
	if not knows_axe() or axe==1 or carried or done: return
	# Two quick keys, and the axe would be out while the glass still falls.
	if pane and _burst<.6: return
	if axe==0 and not pane:
		pane = true; _burst = 0.
		play("pane",CASE+Vector3(0.,-.1,.15))
	else:
		if axe==0: play("axe_out",CASE+Vector3(0.,0.,.1))
		else: play("axe_up",LEANS[lies].origin)
		axe = 1
		if not told: _word = DEAR
	_set_out()

## Whoever strikes again and again would have him in her arms with the fourth click, half a second
## after his door has come down, and would never have seen what is behind it.
func _staring() -> bool: return blows>2 and _chips<STARE

## A click on these is a blow, E still takes hold of them.
func strikes(what: String) -> bool:
	if _staring(): return false
	if not (what in ["","door_1","door_2","pipe","front"] or what=="switch" and not live or what=="door_3" and not passed and not opened): return false
	_splash = 1.
	if _surf: _surf.collision_layer = 1<<19
	return true

func struck(_what: String, at: Vector3, body: Object) -> bool:
	var p := to_local(at)
	if body==_guard and not passed and not opened:
		_strike_door(); return true
	var sound := _sounds_of(p,body)
	if sound=="": return false
	play(sound,p)
	if body==_surf: _stirred = 1.
	return true

## What the edge meets there. "" where nothing is to be seen.
func _sounds_of(p: Vector3, body: Object) -> String:
	var either := randi()%2
	if body==_surf: return "blow_water%d"%either
	for title in Plan.FENCES:
		var b: Array = Plan.FENCES[title]
		if AABB(Vector3(b[0],b[2],b[4]),Vector3(b[1]-b[0],b[3]-b[2],b[5]-b[4])).grow(.03).has_point(p): return ""
	var of := str(body.get_meta("action","")) if body else ""
	if of.begins_with("door_"): return "blow_wood%d"%either
	if of=="kitchen": return "blow_steel%d"%either
	if (p-Plan.TRUCK-Vector3(0.,.9,1.75)).abs()<Vector3(2.6,1.,1.2) and p.z>20.: return "blow_steel%d"%either
	if p.z<-1.2 and p.z>-1.4 and p.y>1.6 and p.x>1.4 and p.x<14.6: return "blow_steel%d"%either	# The pipe.
	if (p-CASE).abs().x<.2 and p.z<-1.1 and absf(p.y-CASE.y)<.52 or (p-Plan.SWITCH).length()<.32: return "blow_steel%d"%either
	for row: Array in Plan.STILL:
		if row[0]!="classroom": continue
		var off: float = absf(p.x-row[1]) if row[4]!=90. else absf(p.z-row[3])
		var near: float = absf(p.z-row[3]) if row[4]!=90. else absf(p.x-row[1])
		if near<.12 and off<.50 and p.y<1.62: return "blow_glass" if off<.27 and p.y>.62 and p.y<1.40 else "blow_wood%d"%either
	if p.z>5.2 and p.z<5.6 and p.x>-1.5 and p.x<.5 and p.y<2.3: return "blow_glass" if p.y>1. and p.y<2. else "blow_wood%d"%either
	if p.z>7.62 and p.z<13.38 and p.x>-15.18 and p.x<-8.22 and p.y>-.16: return "blow_steel%d"%either if p.x>-9. and p.y>.5 else "blow_wood%d"%either
	if absf(p.z-1.8)<.3 and p.x>5.8 and p.x<8.6 and p.y<.6: return "blow_wood%d"%either
	return "blow_wall%d"%either

## Three open it. From the first on nobody in there makes a sound, and nothing is asked any more.
func _strike_door() -> void:
	if passed or opened or done: return
	blows += 1; _chips = 0.
	if blows==1:
		night.flag("owen_axe")
		_pushes = false; _word = -1.
		night.quiet(); night.offer({})
		if not rolled and not _rolling:
			rolled = true; night.tell("roll_done"); night.clack(1)
	play(["split_1","split_2","door_falls"][blows-1],WOUND)
	if blows>2: opened = true; _swing = 1.; _fallen = 0.; _stirred = 1.
	_set_out()

## His door, from its frame down onto the water. It swims, with its lower edge on the plinth.
func _tip(share: float) -> void:
	var leaf: Node3D = _made.split_3
	var turn := deg_to_rad(92.2)*pow(share,2.3)
	leaf.rotation = Vector3(.008*sin(_clock*.9)*floorf(share),-.05*share,-turn)
	leaf.position = _made.door_3.position+Vector3(.03,.030+.002*sin(_clock*1.2)*floorf(share),-.02)*Vector3(share,share,share)

func _mind_axe(dt: float) -> void:
	if not _brought: return
	if _splash>0.:
		_splash -= dt
		if _splash<=0. and _surf: _surf.collision_layer = 0
	if _word>0.:
		# He says it once, and only into silence. The roll call of half a minute may just be running, and
		# he does not come in right behind the last child.
		if done or carried or blows>0: _word = -1.
		elif night.busy() or night.get("offered"): _word = DEAR
		else:
			_word -= dt
			if _word<=0.: told = true; _word = -1.; night.say("school_axe")
	if _fallen<1.: _fallen = minf(1.,_fallen+dt/.74)
	if blows>2: _tip(_fallen)
	if knows_axe() and _hands!=town.held.main.prefs.hands: _set_out()
	var stared := _staring()
	_chips += dt
	if stared and not _staring(): _set_out()
	for i in 6:
		var piece := _slivers[i]
		if not piece.visible: continue
		var home: Vector3 = piece.get_meta("home")
		var fresh: bool = blows>0 and i>=[0,0,2,5][mini(blows,3)]
		var way := clampf(_chips/(.42+.05*i),0.,1.) if fresh else 1.
		piece.position = WOUND.lerp(home,way)+Vector3(.03*sin(_clock*.09+i)*way,.35*way*(1.-way)*4.*.5+.001*sin(_clock*1.3+i),.03*cos(_clock*.11+i)*way)
		piece.rotation = Vector3((1.-way)*(9.+i),piece.get_meta("yaw")+.2*sin(_clock*.07+i),(1.-way)*(5.-i))
	if not _made.has("axe_hammer"): return
	# The little hammer swings on its chain and comes to rest.
	_made.axe_hammer.rotation = Vector3(-.10*absf(sin(_burst*4.1)),0.,.5*sin(_burst*5.2))*exp(-_burst*.9) if pane else Vector3.ZERO
	if _burst<9.:
		_burst += dt
		for i in _pieces.size():
			var from := CASE+Vector3(-.10+.10*(i%3),.18-.16*(i/3),.135)
			var fall_ := maxf(0.,_burst-.02*i)
			_pieces[i].position = from+Vector3((-.2+.05*i)*fall_*.4,-4.9*fall_*fall_,(.28+.07*(i%4))*fall_)
			_pieces[i].rotation = Vector3(fall_*(3.+i),fall_*(i-4.),fall_*(4.-i*.7))
			_pieces[i].visible = _burst<1.4 and _pieces[i].position.y>Plan.WATER

## A sound out of a scene that somebody in the building makes.
func cue(sound_id: String) -> bool:
	var from := {"chair_far":Vector3(-9.,.2,-3.6),"chair_right":Vector3(3.,.2,-3.6),"chair_up":Vector3(-1.,3.4,0.),
		"here_left":Plan.BOY+Vector3(0.,.4,0.),"here_last":Vector3(-12.6,.7,-.9)}
	if sound_id=="here_last": _down = 3.9	# The recording has 3.4 s. Then he takes the light back.
	if sound_id not in from: return false
	if not ResourceLoader.exists("res://sound/town/school/%s.ogg"%sound_id):
		# It is among the recordings, and comes from there and not out of the box on the wall.
		mouth("loudspeaker",from[sound_id]); _strayed = sound_id
		return false
	play(sound_id,from[sound_id]); return true

## One fixture of things.glb, for what moves. What stands still is in still.glb.
func _put(title: String, at: Vector3, yaw := 0., label := "") -> Node3D:
	var holder := Node3D.new()
	holder.name = (label if label else title).to_pascal_case()
	add_child(holder); holder.position = at; holder.rotation.y = yaw
	if not _shelf.has(title): push_error("things.glb has no "+title)
	for part in _shelf.get(title,[]):
		var piece := MeshInstance3D.new()
		piece.mesh = part.mesh; piece.material_override = _stock(part.stock,false)
		holder.add_child(piece)
	dress(holder)
	return holder

const ROUGH := {"metal":.36,"iron":.5,"plastic":.38,"rubber":.72,"glass":.08,"back":.62,"pane":.06,"porcelain":.13,"opal":.2,"stone":.82}
const STUFF := {"wood":"oak","wood_level":"oak","wood_cross":"oak","split":"oak","coat":"cupboard","paint":"enamel","iron":"enamel","fleece":"fleece","denim":"denim"}
const WIDE := {"wood":Vector3(1.,1.,1.),"split":Vector3(.31,.31,1.1),"wood_level":Vector3(1.9,.62,.62),"wood_cross":Vector3(.62,.62,1.5),"fleece":Vector3.ONE*.12,"denim":Vector3.ONE*.12}

## The finish of a stock. Baked is for still.glb, whose corners know the lamps.
func _stock(kind: String, baked: bool) -> ShaderMaterial:
	var key := kind+(" still" if baked else "")
	if _stocks.has(key): return _stocks[key]
	var m := ShaderMaterial.new()
	if kind in ["clear","shard","rim"]:		# The pane of the case: whole, in pieces, and where it broke.
		m.shader = load("res://town/school/pane.gdshader")
		m.set_shader_parameter("runs",load("res://storm/pane_runs.png"))
		m.set_shader_parameter("baked",false)
		m.set_shader_parameter("dust",.045 if kind=="clear" else .11)
		m.set_shader_parameter("askew",0. if kind=="clear" else .09)
		m.set_shader_parameter("edge",kind=="rim")
		_stocks[key] = m
		return m
	m.shader = load("res://town/school/%s.gdshader" % ("print" if kind in ["print","exit","scrap","name","case"] else "stuff"))
	m.set_shader_parameter("baked",baked)
	if kind in ["print","exit","scrap","name","case"]:
		if kind=="case": m.set_shader_parameter("rough",.46); m.set_shader_parameter("thin",0.)
		m.set_shader_parameter("sheet",load("res://town/school/axe_case.webp") if kind=="case" else load("res://town/school/class.png") if kind=="scrap" else load("res://town/school/name.png") if kind=="name" else _sheet)
		if kind=="exit": m.set_shader_parameter("glow",Vector3.ONE*1.6)
	else:
		m.set_shader_parameter("rough",ROUGH.get(kind,.9))
		m.set_shader_parameter("metal",.85 if kind=="metal" else 0.)
		if STUFF.has(kind):
			m.set_shader_parameter("dressed",true)
			m.set_shader_parameter("metres",WIDE.get(kind,Vector3.ONE*.5))
			for part in ["tone","shape"]: m.set_shader_parameter(part,load("res://town/school/%s_%s.webp" % [STUFF[kind],part]))
		if kind=="wood_cross": m.set_shader_parameter("across",true)
		if kind=="coat": m.set_shader_parameter("coat",4 if baked else 1)
		if kind=="split": m.set_shader_parameter("dye",Vector3(1.55,1.6,1.7))
		if kind=="stone": m.set_shader_parameter("aged",true)
		# Wet cloth. By flashlight he is hardly more than a shape.
		if kind=="fleece": m.set_shader_parameter("dye",Vector3(.20,.055,.055))
		if kind=="denim": m.set_shader_parameter("dye",Vector3(.16,.16,.18))
		if kind=="glow":
			m.set_shader_parameter("glow",Vector3(2.6,1.65,.72)); m.set_shader_parameter("burns",0)
	_stocks[key] = m
	return m

## The building and what never moves in it, one mesh for each finish.
func _raise() -> void:
	var source: Node = load("res://town/school/still.glb").instantiate()
	for node in source.find_children("*","MeshInstance3D",true,false):
		var piece := MeshInstance3D.new()
		var kind := str(node.name)
		piece.name = "Still "+kind; piece.mesh = node.mesh
		piece.material_override = _faced(kind.trim_prefix("shell_")) if kind.begins_with("shell_") else _stock(kind,true)
		add_child(piece); dress(piece)
		if kind=="shell_floor": piece.layers = Mirror.UNDER
		if kind.begins_with("shell_"): piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	source.free()
	# Shadows come out of the middle of the walls. Their own faces are too close
	# to what the flashlight's shadow map can tell apart at ten metres.
	for table in [Plan.WALLS,Plan.CEILINGS]:
		for title in table:
			var span := Plan.size(table[title])
			var thin := span.min_axis_index()
			if span[thin]>.25: thin = -1
			if thin>=0: span[thin] = .06
			var piece := MeshInstance3D.new()
			var mesh := BoxMesh.new(); mesh.size = span
			piece.mesh = mesh; piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			add_child(piece); piece.position = Plan.centre(table[title]); dress(piece)

func _equip() -> void:
	_sheet = load("res://town/school/prints.png")
	var source: Node = load("res://town/school/things.glb").instantiate()
	for node in source.find_children("*","MeshInstance3D",true,false):
		var words_ := str(node.name).split("__")
		if not _shelf.has(words_[0]): _shelf[words_[0]] = []
		_shelf[words_[0]].append({"mesh":node.mesh,"stock":words_[1]})
	source.free()
	_raise()
	_made.lever = _put("lever",Vector3(Plan.SWITCH.x+.142,Plan.SWITCH.y,-2.845))
	for i in 14:
		# Over the middle of the way they would hang before the sun.
		var x := -12.6+fmod(i*.83,1.7)
		if absf(x+11.8)<.42: x = -11.8+(.50 if x>-11.8 else -.50)
		var piece := _put("fish_%d"%i,Vector3(x,Plan.TOP,1.9+i*.33))
		piece.set_meta("yaw",.5*sin(i*2.7)+(PI if i%3==1 else 0.))
		_made["fish_%d"%i] = piece
	for i in 4:
		var piece := _put("block_%d"%i,Vector3([-13.9,-9.4,-12.3,-10.1][i],Plan.WATER,[8.4,12.6,10.4,8.3][i]))
		piece.set_meta("home",piece.position); piece.set_meta("yaw",i*1.3)
		_drift.append(piece)
	for i in 9:
		var title: String = ["lunch_0","ball","lunch_1","sheet_0","sheet_1","sheet_2","sheet_3","sheet_4","sheet_5"][i]
		var piece := _put(title,Vector3([-1.6,-8.9,-11.2,9.2,5.1,1.2,-3.8,-6.9,-12.2][i],Plan.WATER,[-.8,.75,3.9,.55,-.7,.25,-.35,.6,5.1][i]))
		piece.set_meta("home",piece.position); piece.set_meta("yaw",i*1.9)
		_afloat.append(piece)
	# The office.
	_hit(self,Vector3(7.2,0.,1.8),Vector3(2.6,1.05,.55))
	_made.receiver = _put("receiver",Plan.RECEIVER)
	_soft(self,Plan.RECEIVER+Vector3(0,-.3,.02),Vector3(.3,.66,.2),"receiver")
	_soft(self,Vector3(6.4,Plan.COUNTER+.06,1.86),Vector3(.26,.14,.26),"receiver"); named("receiver","Telephone")
	for title in ["drawing","drawing_back"]: _made[title] = _put(title,Plan.DRAWING,PI/2+.1)
	_drawn = _soft(self,Plan.DRAWING+Vector3(0,.03,0),Vector3(.34,.08,.34),"drawing"); named("drawing","Drawing")
	# The kindergarten.
	for i in 6:
		var at := Vector3(-13.1+(i%3)*1.35,Plan.NURSERY,9.55+(i/3)*1.75)
		if i==2: at.x = -10.72
		_hit(self,at+Vector3(0,.27,0),Vector3(.32,.54,.32))
	_hit(self,Vector3(-11.75,.06,12.55),Vector3(.9,.5,.9))
	_hit(self,Vector3(-8.62,.18,10.4),Vector3(.62,.72,.95))
	_hit(self,Vector3(-8.60,.74,10.4),Vector3(.44,.4,.72))
	_made.card = _put("card",Plan.CARD,-PI/2)
	_soft(self,Plan.CARD,Vector3(.10,.16,.26),"card"); named("card","Name card: BISCUIT")
	_hit(self,Plan.BENCH+Vector3(0.,-.07,0.),Vector3(.46,.14,3.7))
	_hit(self,Plan.BENCH+Vector3(-.2,.5,0.),Vector3(.06,1.,3.7))
	for i in 3:
		var id := "door_%d"%(i+1)
		_made[id] = _put(id,Plan.BENCH+Vector3(.231,0.,-1.2+1.2*i+.58))
		var body := _hit(self,Plan.CUPBOARD[i],Vector3(.5,.95,1.16),id)
		named(id,"Little door")
		for piece in _made[id].get_children():
			if piece is MeshInstance3D and piece.material_override==_stocks.get("coat"):
				piece.material_override = _stocks.coat.duplicate(); piece.material_override.set_shader_parameter("coat",i+1)
		if i==2: _guard = body
	_made.night_light = _put("night_light",Vector3(-14.918,.016,12.175))
	_made.night_light.basis = Basis(Vector3.UP,-.107)*Basis(Vector3.RIGHT,-PI/2)
	_made.blanket = _put("blanket",Plan.BOY+Vector3(.02,0.,.03),0.)
	# His back to whoever opens. The second group is his flashlight.
	_made.owen = People.crouched(self,"owen",Plan.BOY,-PI/2,{"solid":false,"light":"air","sky":0.,"seen":Vector4(0.,1.,0.,0.)})

## Tiles, paint and plaster for what the building is made of: wall, floor, top, brick.
func _faced(title: String) -> ShaderMaterial:
	if not _faces.has(title):
		var m := ShaderMaterial.new(); m.shader = load("res://town/school/walls.gdshader")
		m.set_shader_parameter("kind",{"wall":0,"brick":3,"floor":1,"top":2}[title])
		if title=="brick":
			m.set_shader_parameter("tone",load("res://town/finishes/brick.webp")); m.set_shader_parameter("shape",load("res://town/finishes/brick_relief.webp"))
		else: for part in ["tone","shape"]: m.set_shader_parameter(part,load("res://town/school/%s_%s.webp" % [title,part]))
		_faces[title] = m
	return _faces[title]

## The yard, the county truck, the road and the timber behind it.
func _outside() -> void:
	var tool := SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs := [Plan.YARD[0],-15.4,-8.,16.3,Plan.YARD[1]]
	var zs := [Plan.YARD[2],-3.1,5.5,13.6,Plan.YARD[3]]
	for i in 4:
		for j in 4:
			var a := Vector2(xs[i],zs[j]); var b := Vector2(xs[i+1],zs[j+1]); var mid := (a+b)*.5
			if Plan.HOUSE.any(func(h: Array) -> bool: return mid.x>h[0] and mid.x<h[1] and mid.y>h[2] and mid.y<h[3]): continue
			for c in [a,Vector2(b.x,a.y),b,a,b,Vector2(a.x,b.y)]:
				tool.set_normal(Vector3.UP); tool.set_uv(Vector2((c.x-Plan.YARD[0])/(Plan.YARD[1]-Plan.YARD[0]),(c.y-Plan.YARD[2])/(Plan.YARD[3]-Plan.YARD[2])))
				tool.add_vertex(Vector3(c.x,0.,c.y))
	tool.generate_tangents()
	air.ground(tool.commit(),"res://town/school/yard",{},"")
	var pole: Node3D = air.pole(Vector3(Plan.LAMP.x,0.,Plan.LAMP.z+1.9),PI)
	OpenAir.Things.arm(air,pole,6.8,1.9)
	var row := [air.pole(Vector3(-34.,0.,33.4),PI/2),air.pole(Vector3(2.,0.,33.4),PI/2),air.pole(Vector3(38.,0.,33.4),PI/2)]
	air.wires(row)
	air.sign("school",Vector3(-3.5,0.,22.9),PI/2)
	air.timber([Vector3(-38.,0.,-13.),Vector3(50.,0.,-13.)],8.,.066)
	air.timber([Vector3(52.,0.,37.),Vector3(-34.,0.,37.)],7.,.062)
	air.clearing(Vector3(10.,0.,14.),Vector2(100.,48.),0.)
	var van: Node3D = load("res://town/school/truck.glb").instantiate()
	add_child(van); van.position = Plan.TRUCK+Vector3(0.,0.,1.75); van.rotation.y = PI/2
	for piece: MeshInstance3D in van.find_children("*","MeshInstance3D",true,false):
		piece.material_override = air.finish("glass",{"runs":load("res://storm/pane_runs.png")}) if piece.name=="Glass" else air.solid("res://storm/car_truck",false,{"film_gain":0.})
	dress(van)
	_hit(self,Plan.TRUCK+Vector3(0.,.9,1.75),Vector3(5.,1.8,2.2))

## Gray boxes. They go when the real thing stands there.
func _shape(at: Vector3, span: Vector3, tone: float) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = span; mesh.material = air.plain(Color(tone,tone,tone),{"rough":.85})
	piece.mesh = mesh; add_child(piece); piece.position = at; dress(piece)
	return piece

func _block(at: Vector3, span: Vector3, tone: float, ground := "") -> void:
	_shape(at,span,tone)
	var body := _hit(self,at,span)
	if ground: surface(body,ground)

func _pond(b: Array) -> void:
	var piece := MeshInstance3D.new()
	var mesh := PlaneMesh.new(); mesh.size = Vector2(b[1]-b[0],b[3]-b[2])
	if not _pools:
		_pools = ShaderMaterial.new(); _pools.shader = load("res://town/school/water.gdshader"); _pools.set_shader_parameter("baked",false)
	mesh.material = _pools; piece.mesh = mesh; add_child(piece); dress(piece)
	piece.layers = Mirror.UNDER
	piece.position = Vector3((b[0]+b[1])*.5,Plan.WATER,(b[2]+b[3])*.5)
