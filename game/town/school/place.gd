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
	_made.drawing.visible = (passed or gone) and seen; _made.drawing_back.visible = (passed or gone) and not seen
	_made.owen.visible = opened and not (carried or done)
	_made.night_light.visible = not done or gone
	_made.blanket.visible = gone
	if opened and not carried and not gone and not _reach:
		_reach = _hit(self,Plan.BOY+Vector3(.1,.3,0.),Vector3(.5,.62,.5),"owen"); named("owen","Owen")
	elif _reach and (carried or gone):
		_reach.queue_free(); _reach = null
	if opened and _guard:
		_guard.queue_free(); _guard = null
	_hang(_swing)
	_pools.set_shader_parameter("live",1. if live else 0.)
	lamp_level(0,0. if done or opened else 1.)
	for index in [3,4]: lamp_level(index,1. if opened and (gone or not done) else 0.)
	# The other two have come open by a hand while she had him on her back. Nobody was in there.
	for i in 2: _made["door_%d"%(i+1)].rotation.y = -deg_to_rad([17.,11.][i]) if carried or done and not gone else 0.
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
			if not passed and not gone: return true
			seen = not seen
			play("paper",Plan.DRAWING); _set_out()
			return true
		"card":
			if passed or card: return true
			play("card",Plan.CARD); _take_card()
			_set_out(); return true
		"door_1","door_2":
			play("knock",Plan.CUPBOARD[id.right(1).to_int()-1]); return true
		"door_3": _knock(); return true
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
			night.offer(WHO)
		"owen_who_a","owen_who_b":
			talk = 2; night.say("owen_ask")
		"owen_yes": _open_up()

## It was too late. His door stands open, his blanket and his flashlight are in there, and
## the drawing lies before it with the words up. Also after a load, and more than once.
func ninth() -> void:
	gone = true; done = true; opened = true; carried = false; live = false; seen = false
	_swing = 1.; _paper = 1.; _rolling = false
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
	if not _called or done: return
	# He still waits for an answer when she went away with his question and comes back to his door.
	if talk==1 and night.offered.is_empty() and not night.busy() and at.distance_to(Plan.CUPBOARD[2])<2.4: night.offer(WHO)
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
	if not live and not rolled and not _rolling and at.x<9.5 and within and not night.busy():
		_rolling = true; night.say("school_roll")
	if carried and not last and at.x>2. and at.z<1.5 and within:
		last = true; _down = 30.; night.tell("everybody"); night.clack(1); night.say("school_everybody")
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

## Owen lies in both her arms until he sits in the truck.
func arms_full() -> bool: return carried and not done

func goal() -> String:
	if not night.has("school_called"): return "The school is locked. Get back in the truck."
	if done: return "Get back in the truck."
	if not hummed: return "Find a way into the school."
	if live: return "Turn off the power. The water is live."
	if carried: return "Carry Owen to the truck."
	if not rolled or talk==0: return "Find Owen."
	if talk<2: return "Tell Owen who you are."
	if passed: return "Pick Owen up."
	return "Push the card under Owen's door." if card or read else "Find out what his rabbit is called."

func hints() -> Array:
	if not night.has("school_called") or done or passed: return []
	if not hummed: return ["school_there","school_there_1","school_there_2","school_there_3"]
	if live: return ["school_hum_1","school_hum_2","school_hum_3"]
	if not rolled: return ["school_find_2","school_find_3"]	# Nobody has answered yet.
	if talk==0: return ["school_find_1","school_find_2","school_find_3"]
	# Before his door he asks again himself.
	if talk==1: return ["owen_who"] if here().distance_to(Plan.CUPBOARD[2])<2.4 else ["school_find_3"]
	if card or read: return ["owen_ask_3"]
	return ["owen_ask_1","owen_ask_2","owen_ask_3"]

func dump() -> Dictionary:
	return {"back":back,"card":card,"carried":carried,"done":done,"gone":gone,"greeted":greeted,"hummed":hummed,"last":last,"live":live,"opened":opened,"passed":passed,"pressed":pressed,"read":read,"rolled":rolled,"seen":seen,"talk":talk}

func restore(data: Dictionary) -> void:
	for key in dump(): if data.has(key): set(key,data[key])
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
	if not carried or done:
		if _held: _held = false; set("light_at",null)
		return
	var camera: Transform3D = global_transform.affine_inverse()*player.camera.global_transform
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

func _hang(share: float) -> void:
	_made.door_3.rotation.y = -deg_to_rad(104.)*smoothstep(0.,1.,share) if opened else 0.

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

const ROUGH := {"metal":.36,"iron":.5,"plastic":.38,"rubber":.72,"glass":.08,"pane":.06,"porcelain":.13,"opal":.2,"stone":.82}
const STUFF := {"wood":"oak","wood_level":"oak","wood_cross":"oak","coat":"cupboard","paint":"enamel","iron":"enamel","fleece":"fleece","denim":"denim"}
const WIDE := {"wood":Vector3(1.,1.,1.),"wood_level":Vector3(1.9,.62,.62),"wood_cross":Vector3(.62,.62,1.5),"fleece":Vector3.ONE*.12,"denim":Vector3.ONE*.12}

## The finish of a stock. Baked is for still.glb, whose corners know the lamps.
func _stock(kind: String, baked: bool) -> ShaderMaterial:
	var key := kind+(" still" if baked else "")
	if _stocks.has(key): return _stocks[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://town/school/%s.gdshader" % ("print" if kind in ["print","exit","scrap","name"] else "stuff"))
	m.set_shader_parameter("baked",baked)
	if kind in ["print","exit","scrap","name"]:
		m.set_shader_parameter("sheet",load("res://town/school/class.png") if kind=="scrap" else load("res://town/school/name.png") if kind=="name" else _sheet)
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
	_soft(self,Plan.DRAWING+Vector3(0,.03,0),Vector3(.34,.08,.34),"drawing"); named("drawing","Drawing")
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
	_made.owen = People.crouched(self,"owen",Plan.BOY,-PI/2,{"mirror":true,"solid":false,"light":"air","sky":0.,"seen":Vector4(0.,1.,0.,0.)})	# His back to whoever opens. The second group is his flashlight.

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
