extends "res://town/place.gd"
## Alice Dunn's, the last house on West Bench. Metres, local. The road is south (+z).
## Whoever comes in makes every sound she has already heard through the telephone.
## Nobody says so.

const FLOOR := .36			# two porch steps above the grass
const UPPER := 2.94			# twelve risers of 21.5 cm above that
const RISE := .215
const TREAD := .24
const FOOT := -4.6			# z of the first riser. The stair climbs south
const STAIR_X := -2.41
const PAN := Vector3(-.55,FLOOR+.05,-7.35)	# under the leak in the kitchen roof
const SHUT := .8			# the screen door slaps behind you, this far past it
const WAY_DOWN: Array[Vector3] = [Vector3(-1.45,UPPER,-1.1), Vector3(-2.41,UPPER,-1.2),
	Vector3(-2.41,UPPER,-1.96), Vector3(-2.41,FLOOR,-4.62), Vector3(-2.3,FLOOR,-5.2),
	Vector3(-.9,FLOOR,-5.3), Vector3(.5,FLOOR,-6.6), Vector3(.92,FLOOR,-7.5), Vector3(.92,FLOOR,-8.7),
	Vector3(3.6,0.,-8.8), Vector3(3.6,0.,3.), Vector3(1.,0.,12.)]

# What has happened. Saved as it is.
var did := {}
var pill := ""				# "", "whole", "half", "yellow"
var water := false
var side := 0				# of the chart: 0 front, 1 her hand on the back
var along := 0.				# how far Alice has come down her way

var _screen: Node3D
var _platter: Node3D
var _shards: Node3D
var _knob: Node3D
var _chart: Node3D
var _chart_text: Label3D
var _drape: Node3D
var _boots: Node3D
var _wet: Node3D
var _bolted: StaticBody3D
var _door: Node3D
var _alice: Node3D
var _given: Node3D
var _receiver: Node3D
var _screen_box: StaticBody3D
var _ajar := 0.				# of the screen door, 0..1
var _swing := 0.
var _from := -1.				# the side it was opened from: -1 porch, 1 kitchen
var _roll := -1.			# seconds since the platter began to move
var _turn := 0.
var _back := -1.			# seconds since a pill was pushed out again
var _was_y := 0.
var _still := 0.
var _still_at := Vector3.ZERO
var _length := 0.
var _hers: OmniLight3D		# her bedside lamp, and what of it comes under the door
var _gap: OmniLight3D
var _pane: Node3D
var _talk := -1
var _other := 0.


func build() -> void:
	for i in WAY_DOWN.size()-1:
		_length += WAY_DOWN[i].distance_to(WAY_DOWN[i+1])
	_outside()
	_shell()
	_stairs()
	_kitchen()
	_parlor()
	_upstairs()
	_people()
	_names()
	room(Vector3(-.5,1.6,-3.9),Vector3(4.8,2.6,7.8),.3)
	room(Vector3(-2.4,3.6,-1.6),Vector3(1.1,2.6,3.4),.35)
	lamp(0,Vector3(.35,4.25,-.55),Vector3(1.0,.62,.30)*3.)		# her bedside lamp
	lamp(1,Vector3(1.2,1.75,-5.),Vector3(1.0,.66,.36)*.9)		# the night light over the table
	_hers = _bulb(self,Vector3(.35,4.25,-.55),"ffb060",1.6,6.)
	_bulb(self,Vector3(1.2,1.75,-5.),"ffc080",.7,5.)
	_gap = _bulb(self,Vector3(-2.2,3.3,-1.1),"ffb060",.25,2.2)		# what comes under her door
	loop("rain")
	loop("drip",PAN,7.)
	_talk = loop("murmur",Vector3(-1.2,UPPER+.9,-1.1),3.6)		# he is still on her telephone


# ---------------------------------------------------------------- gray boxes

func _mass(size: Vector3, colour: Color, at := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var finish := StandardMaterial3D.new()
	finish.albedo_color = colour
	finish.roughness = .9
	mesh.material = finish
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	(parent if parent else self).add_child(node)
	dress(node)
	return node


func _block(from: Vector3, to: Vector3, colour := Color(.42,.42,.40), action := "") -> StaticBody3D:
	var centre := (from+to)/2
	var size := (to-from).abs()
	_mass(size,colour,centre)
	return _hit(self,centre,size,action)


func _outside() -> void:
	surface(_block(Vector3(-11,-.3,-15),Vector3(11,0,18),Color(.10,.12,.09)),"mud")
	for x in [.6,3.6]: _mass(Vector3(1.1,.01,12. if x<1. else 18.),Color(.23,.21,.19),Vector3(x,.006,9. if x<1. else -.5))
	for wall in [[Vector3(-11,0,-15),Vector3(-10.8,1.4,18)],[Vector3(10.8,0,-15),Vector3(11,1.4,18)],
			[Vector3(-11,0,-15),Vector3(11,1.4,-14.8)],[Vector3(-11,0,17.8),Vector3(11,1.4,18)]]:
		_block(wall[0],wall[1],Color(.06,.08,.06))
	# Front porch, and the door nobody uses in the country.
	surface(_block(Vector3(-3.05,0,.15),Vector3(1.95,FLOOR,1.9),Color(.35,.36,.35)),"wood")
	surface(_block(Vector3(-.4,0,1.9),Vector3(1.4,FLOOR/2,2.25)),"wood")
	for x in [-2.95,-.6,1.85]: _block(Vector3(x-.06,FLOOR,1.72),Vector3(x+.06,2.7,1.84),Color(.6,.6,.56))
	_mass(Vector3(5.3,.1,2.),Color(.2,.2,.2),Vector3(-.55,2.76,1.))
	_block(Vector3(-2.85,FLOOR,.13),Vector3(-1.97,2.4,.19),Color(.25,.32,.28),"front")
	# Back porch.
	surface(_block(Vector3(-.4,0,-9.7),Vector3(1.95,FLOOR,-7.92),Color(.35,.36,.35)),"wood")
	surface(_block(Vector3(1.95,0,-9.3),Vector3(2.3,FLOOR/2,-8.2)),"wood")
	for p in [Vector2(-.3,-9.6),Vector2(1.85,-9.6)]: _block(Vector3(p.x-.05,FLOOR,p.y-.05),Vector3(p.x+.05,2.5,p.y+.05),Color(.6,.6,.56))
	_mass(Vector3(2.5,.08,1.9),Color(.2,.2,.2),Vector3(.78,2.6,-8.8))
	# The truck waits where the lane ends.
	_block(Vector3(-1.,0,15),Vector3(1.,1.6,17.6),Color(.30,.31,.24))
	exit(self,Vector3(0,.9,14.8),Vector3(2.,1.8,.5),"house>ride")


func _shell() -> void:
	var white := Color(.55,.56,.53)
	surface(_block(Vector3(-2.98,0,-7.92),Vector3(1.86,FLOOR,.12),Color(.30,.22,.15)),"lino")
	# Kitchen: north wall with the door, east wall, west wall with the way to the stair.
	_block(Vector3(-1.86,FLOOR,-7.92),Vector3(.48,2.74,-7.80),white)
	_block(Vector3(1.36,FLOOR,-7.92),Vector3(1.86,2.74,-7.80),white)
	_block(Vector3(.48,2.42,-7.92),Vector3(1.36,2.74,-7.80),white)
	_block(Vector3(1.70,FLOOR,-7.92),Vector3(1.86,2.74,-3.94),white)
	_block(Vector3(-1.92,FLOOR,-7.92),Vector3(-1.80,2.74,-5.62),white)
	_block(Vector3(-1.92,2.42,-5.62),Vector3(-1.80,2.74,-4.72),white)
	# Between kitchen and parlor, an opening 2.2 m wide.
	_block(Vector3(-1.86,FLOOR,-4.06),Vector3(-1.1,2.74,-3.94),white)
	_block(Vector3(1.1,FLOOR,-4.06),Vector3(1.86,2.74,-3.94),white)
	_block(Vector3(-1.1,2.45,-4.06),Vector3(1.1,2.74,-3.94),white)
	# Parlor and what stands on it.
	_block(Vector3(1.80,FLOOR,-4.06),Vector3(1.92,5.4,.12),white)
	_block(Vector3(-1.92,FLOOR,-4.72),Vector3(-1.80,UPPER,0),white)
	_block(Vector3(-2.98,FLOOR,0),Vector3(1.92,1.0,.12),white)
	_block(Vector3(-2.98,2.35,0),Vector3(1.92,3.75,.12),white)
	_block(Vector3(-2.98,4.75,0),Vector3(1.92,5.4,.12),white)
	for x in [[-2.98,-1.25],[-.45,.45],[1.25,1.92]]: _block(Vector3(x[0],1.0,0),Vector3(x[1],2.35,.12),white)
	for x in [[-2.98,-.05],[.75,1.92]]: _block(Vector3(x[0],3.75,0),Vector3(x[1],4.75,.12),white)
	for x in [-.85,.85]: _block(Vector3(x-.4,1.0,.05),Vector3(x+.4,2.35,.07),Color(.03,.04,.05))
	_pane = _mass(Vector3(.8,1.,.02),Color(.9,.6,.3),Vector3(.35,4.25,.06))
	_block(Vector3(-3.04,FLOOR,-5.74),Vector3(-2.92,5.4,.12),white)
	_block(Vector3(-2.98,FLOOR,-5.74),Vector3(-1.86,5.4,-5.62),white)
	_mass(Vector3(3.6,.12,4.),Color(.5,.5,.47),Vector3(0,2.80,-2.))
	_mass(Vector3(3.6,.12,3.9),Color(.5,.5,.47),Vector3(0,2.80,-5.9))
	_mass(Vector3(5.2,.1,6.1),Color(.16,.16,.17),Vector3(-.55,5.45,-2.85))
	_mass(Vector3(3.9,.1,4.2),Color(.16,.16,.17),Vector3(0,2.95,-5.95))


func _stairs() -> void:
	for i in range(1,13):
		var z := FOOT+(i-1)*TREAD
		var deep := TREAD if i<12 else 1.96
		_mass(Vector3(.98,RISE,deep),Color(.34,.25,.17) if i!=5 else Color(.38,.27,.17),Vector3(STAIR_X,FLOOR+(i-.5)*RISE,z+deep/2))
	# One slope over the treads. The landing carries by itself.
	var run := Vector3(0,12*RISE,12*TREAD)
	_ramp(self,Vector3(STAIR_X,FLOOR,FOOT-TREAD),Vector3(STAIR_X,UPPER,FOOT+11*TREAD),.98,"wood")
	surface(_hit(self,Vector3(STAIR_X,UPPER-.06,-.98),Vector3(1.0,.12,1.96),""),"wood")
	_mass(Vector3(.05,.05,3.6),Color(.3,.2,.12),Vector3(-2.88,2.5,-3.28)).rotation.x = -atan2(run.y,run.z)


func _kitchen() -> void:
	# The screen door. It opens out over the porch and a spring pulls it shut.
	_screen = Node3D.new()
	_screen.position = Vector3(1.34,FLOOR,-7.9)
	add_child(_screen)
	for bar in [[Vector3(-.42,.05,0),Vector3(.84,.1,.03)],[Vector3(-.42,2.,0),Vector3(.84,.08,.03)],
			[Vector3(-.03,1.02,0),Vector3(.06,2.04,.03)],[Vector3(-.81,1.02,0),Vector3(.06,2.04,.03)],[Vector3(-.42,.95,0),Vector3(.84,.07,.03)]]:
		_mass(bar[1],Color(.5,.5,.46),bar[0],_screen)
	_screen_box = _hit(self,Vector3(.92,1.4,-7.9),Vector3(.88,2.06,.05),"screen")
	# Icebox and what hangs on it.
	_block(Vector3(-1.78,FLOOR,-7.72),Vector3(-1.05,1.95,-7.05),Color(.7,.7,.66))
	_chart = Node3D.new()
	_chart.position = Vector3(-1.4,1.52,-7.03)
	add_child(_chart)
	_mass(Vector3(.216,.28,.002),Color(.85,.84,.78),Vector3.ZERO,_chart)
	_chart_text = Label3D.new()
	_chart_text.pixel_size = .0005
	_chart_text.font_size = 26
	_chart_text.outline_size = 0
	_chart_text.modulate = Color(.07,.08,.16)
	_chart_text.position.z = .003
	_chart.add_child(_chart_text)
	dress(_chart_text)
	_soft(self,Vector3(-1.4,1.52,-7.02),Vector3(.24,.3,.04),"chart")
	_mass(Vector3(.3,.1,.3),Color(.5,.5,.5),PAN)
	# Drainboard under the window, the platter on its edge against the wall.
	_block(Vector3(1.12,FLOOR,-7.5),Vector3(1.70,1.27,-5.75),Color(.6,.6,.57))
	_mass(Vector3(.4,.04,.5),Color(.2,.2,.2),Vector3(1.42,1.28,-6.9))
	_soft(self,Vector3(1.42,1.4,-6.9),Vector3(.5,.35,.5),"tap")
	_platter = Node3D.new()
	add_child(_platter)
	var plate := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = .18
	disc.bottom_radius = .11
	disc.height = .025
	plate.mesh = disc
	plate.rotation.x = PI/2
	_platter.add_child(plate)
	dress(plate)
	_shards = Node3D.new()
	_shards.position = Vector3(.86,FLOOR,-6.1)
	add_child(_shards)
	for i in 11:
		var a := i*2.4
		_mass(Vector3(.05+.012*(i%4),.008,.04+.01*(i%3)),Color(.8,.8,.77),Vector3(cos(a),0,sin(a))*(.07+.035*i)+Vector3(0,.005,0),_shards).rotation.y = a
	# Table with the pills.
	_block(Vector3(.72,FLOOR,-5.25),Vector3(1.66,1.10,-4.25),Color(.45,.40,.30))
	for i in 7: _mass(Vector3(.026,.02,.03),Color(.35,.45,.6),Vector3(.95+i*.03,1.11,-4.95))
	_soft(self,Vector3(1.04,1.13,-4.95),Vector3(.24,.08,.09),"pillbox")
	for bottle in [["white",Vector3(.86,1.14,-4.72),Color(.8,.8,.8)],["yellow",Vector3(.98,1.14,-4.62),Color(.8,.65,.15)]]:
		_mass(Vector3(.035,.075,.035),bottle[2],bottle[1])
		_soft(self,bottle[1],Vector3(.09,.12,.09),bottle[0])
	_mass(Vector3(.05,.03,.08),Color(.2,.35,.5),Vector3(1.16,1.115,-4.72))
	_soft(self,Vector3(1.16,1.13,-4.72),Vector3(.11,.09,.12),"cutter")
	for i in 3: _mass(Vector3(.06,.10,.06),Color(.5,.6,.62),Vector3(1.36,1.15,-4.9+i*.1))
	_soft(self,Vector3(1.36,1.16,-4.8),Vector3(.12,.14,.3),"glass")
	# The wall phone by the way to the stair. Its other end is upstairs.
	_mass(Vector3(.09,.22,.16),Color(.62,.60,.50),Vector3(-1.755,1.62,-6.15))
	_receiver = _mass(Vector3(.05,.21,.05),Color(.66,.64,.54),Vector3(-1.69,1.63,-6.19))
	_soft(self,Vector3(-1.73,1.62,-6.15),Vector3(.16,.3,.24),"extension")


func _parlor() -> void:
	_block(Vector3(-1.78,FLOOR,-3.1),Vector3(-.98,.80,-1.2),Color(.40,.36,.30))
	_mass(Vector3(.2,.45,1.9),Color(.40,.36,.30),Vector3(-1.68,1.0,-2.15))
	_block(Vector3(1.05,FLOOR,-2.6),Vector3(1.75,.85,-1.9),Color(.33,.30,.27))
	for i in 5: _mass(Vector3(.02,.2,.15),Color(.13,.10,.08),Vector3(1.78,1.75+.12*(i%2),-3.3+i*.42))
	# Two curtains to the floor. Behind the left one, as she would see it, the boots.
	_drape = _mass(Vector3(.95,2.05,.05),Color(.30,.17,.15),Vector3(.85,FLOOR+1.05,-.36))
	_soft(self,Vector3(.85,1.4,-.36),Vector3(.95,2.05,.08),"curtain")
	_mass(Vector3(.95,2.05,.05),Color(.30,.17,.15),Vector3(-.85,FLOOR+1.05,-.36))
	_soft(self,Vector3(-.85,1.4,-.36),Vector3(.95,2.05,.08),"curtain_right")
	_boots = Node3D.new()
	_boots.position = Vector3(.85,FLOOR,-.17)
	add_child(_boots)
	_wet = Node3D.new()
	_wet.position = _boots.position
	add_child(_wet)
	for x in [-.08,.08]:
		_mass(Vector3(.10,.32,.12),Color(.05,.06,.05),Vector3(x,.16,.04),_boots)
		_mass(Vector3(.10,.09,.28),Color(.05,.06,.05),Vector3(x,.045,-.04),_boots)
		_mass(Vector3(.09,.002,.27),Color(.10,.07,.05),Vector3(x,.002,-.04),_wet)


func _upstairs() -> void:
	var white := Color(.55,.56,.53)
	_block(Vector3(-1.92,UPPER,-5.74),Vector3(-1.80,5.4,-1.52),white)
	_block(Vector3(-1.92,UPPER,-.68),Vector3(-1.80,5.4,.12),white)
	_block(Vector3(-1.92,UPPER+2.02,-1.52),Vector3(-1.80,5.4,-.68),white)
	# Her door, 2 cm above the floor. It opens inwards.
	_door = Node3D.new()
	_door.position = Vector3(-1.86,UPPER,-1.51)
	add_child(_door)
	_mass(Vector3(.045,1.99,.82),Color(.60,.59,.54),Vector3(0,1.015,.41),_door)
	_knob = _mass(Vector3(.055,.055,.055),Color(.45,.35,.15),Vector3(-.055,.95,.74),_door)
	_bolted = _hit(self,Vector3(-1.86,UPPER+1.05,-1.1),Vector3(.06,1.9,.84),"knob")
	_soft(self,Vector3(-1.94,UPPER+.05,-1.1),Vector3(.16,.12,.8),"gap")
	_given = _mass(Vector3(.011,.004,.006),Color(.9,.9,.88),Vector3(-2.02,UPPER+.004,-1.1))
	# A straight chair at the end of the landing.
	_block(Vector3(-2.88,UPPER,-.44),Vector3(-2.46,UPPER+.45,-.04),Color(.35,.25,.16),"chair")
	_mass(Vector3(.42,.5,.03),Color(.35,.25,.16),Vector3(-2.67,UPPER+.7,-.05))
	# As much of her room as the open door shows.
	_mass(Vector3(3.6,.02,3.9),Color(.33,.25,.18),Vector3(0,UPPER,-1.95))
	_mass(Vector3(1.4,.5,1.95),Color(.55,.53,.47),Vector3(.95,UPPER+.27,-2.4))
	_mass(Vector3(3.6,2.4,.05),white,Vector3(0,UPPER+1.2,-3.9))


func _people() -> void:
	_alice = Node3D.new()
	add_child(_alice)
	var coat := MeshInstance3D.new()
	var shape := CapsuleMesh.new()
	shape.radius = .2
	shape.height = 1.2
	coat.mesh = shape
	coat.position.y = .72
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(.10,.10,.12)
	coat.material_override = dark
	_alice.add_child(coat)
	dress(coat)
	_mass(Vector3(.19,.22,.2),Color(.3,.3,.3),Vector3(0,1.38,-.03),_alice)
	_mass(Vector3(.36,.3,.3),Color(.6,.6,.58),Vector3(0,.2,0),_alice)


func _names() -> void:
	for pair in [["screen","Screen door"],["front","Front door"],["chart","Chart"],["tap","Tap"],["pillbox","Pillbox"],
			["white","White tablets"],["yellow","Yellow tablets"],["cutter","Tablet cutter"],["glass","Water glass"],
			["extension","Kitchen phone"],["curtain","Left curtain"],["curtain_right","Right curtain"],["knob","Alice's door"],
			["gap","Under the door"],["chair","Chair"]]:
		named(pair[0],pair[1])


# ---------------------------------------------------------------- coming and going

func enter(_way: String) -> Dictionary:
	_settle()
	return {"at":Vector3(0,0,13.6),"yaw":0.,"pitch":.03}


func leave() -> void:
	_hang_up()


## Every movable thing where `did` says it is.
func _settle() -> void:
	_screen.rotation.y = 0.
	_ajar = 0.
	_swing = 0.
	_roll = -1.
	_platter.visible = not did.get("platter",false)
	_platter.position = Vector3(1.58,1.45,-6.1)
	_platter.rotation = Vector3(0,PI/2,0)
	_shards.visible = did.get("platter",false)
	_drape.scale.x = .32 if did.get("curtain",false) else 1.
	_drape.position.x = 1.17 if did.get("curtain",false) else .85
	_wet.visible = true
	_boots.visible = not did.get("boots_gone",false)
	# Whoever comes back after she has gone finds her window dark, and the boots
	# on the back porch, toes to the door.
	var over: bool = did.get("left",false)
	lamp_level(0,0. if over else 1.)
	_hers.visible = not over
	_gap.visible = not over
	_pane.visible = not over
	if over:
		stop(_talk)
		_alice.visible = false
		_boots.visible = true
		_boots.position = Vector3(1.55,FLOOR,-8.2)
		_boots.rotation.y = PI
	_given.visible = false
	_door.rotation.y = -1.45 if did.get("open",false) else 0.
	_free(_bolted,did.get("open",false))
	_alice.visible = did.get("open",false) and not over
	_set_alice()
	if did.get("open",false): stop(_talk)
	_write_chart()
	_was_y = INF


func _free(body: StaticBody3D, yes: bool) -> void:
	for child in body.get_children():
		if child is CollisionShape3D:
			child.set_deferred("disabled",yes)


## The next sound of her call has come true.
func _true(step: String) -> bool:
	if did.get(step,false):
		return false
	did[step] = true
	night.clack(1)
	night.tell(step)
	return true


func _can() -> bool:
	return night.has("house_called") and not night.has("house_done")


# ---------------------------------------------------------------- hands

func use(what: String) -> bool:
	_still = 0.
	match what:
		"front":
			play("rattle",Vector3(-2.4,1.3,.2))
		"screen":
			if not _can() and here().z<-7.9:
				play("latch",_screen.position+Vector3(-.8,1.,0))
			elif _ajar<.1:
				_swing = 1.
				_from = signf(here().z+7.9)
				play("screen_open",_screen.position+Vector3(0,1.1,0))
		"chart":
			side = 1-side if did.get("chart",false) else 0
			did.chart = true
			if side==1 and not did.get("chart_back",false):
				did.chart_back = true
				night.tell("chart_back")
			elif side==0:
				night.note("At ten: HALF of the white one, with water.")
			play("paper",_chart.position)
			_write_chart()
		"tap":
			play("tap",Vector3(1.42,1.4,-6.9))
			if did.get("glass",false): _fill()
		"glass":
			did.glass = true
			play("glass",Vector3(1.36,1.15,-4.8))
		"pillbox":
			play("pillbox",Vector3(1.04,1.13,-4.95))
		"white","yellow":
			pill = "whole" if what=="white" else "yellow"
			play("pills",Vector3(.9,1.14,-4.7))
		"cutter":
			if pill=="whole":
				pill = "half"
				play("cut",Vector3(1.16,1.13,-4.72))
			else:
				play("click",Vector3(1.16,1.13,-4.72))
		"extension":
			if did.get("lifted",false): _hang_up()
			else: _lift()
		"curtain":
			if not did.get("curtain",false):
				did.curtain = true
				play("curtain",_drape.position)
				night.tell("curtain")
				if did.get("half",false): night.flag("house_boots_seen")
				var slide := create_tween().set_parallel()
				slide.tween_property(_drape,"scale:x",.32,.8)
				slide.tween_property(_drape,"position:x",1.17,.8)
		"curtain_right":
			play("curtain",Vector3(-.85,1.4,-.36))
		"chair":
			play("wood",Vector3(-2.67,UPPER+.4,-.2))
		"knob","gap":
			_at_her_door(what)
		"say:county":
			night.say("house_knob_a")
		"say:open":
			night.say("house_knob_b")
		"say:boots":
			night.say("house_boots")
		_:
			return false
	return true


func _fill() -> void:
	water = true
	play("fill",Vector3(1.42,1.3,-6.9))


func _at_her_door(what: String) -> void:
	if did.get("open",false) or not _can() or night.busy():
		return
	if not did.get("knob",false):
		_turn = 1.
		play("handle",_door.position+Vector3(0,.95,.7))
		_true("knob")
		night.say("house_knob")
	elif not did.get("prove",false):
		_answer()
	elif not did.get("half",false):
		if what=="knob" and pill=="":
			_turn = 1.
			play("handle",_door.position+Vector3(0,.95,.7))
			night.say("house_prove")
		elif pill!="":
			_push()
	elif did.get("curtain",false):
		night.offer({"boots":"It's only a pair of boots."})
	else:
		_turn = 1.
		play("handle",_door.position+Vector3(0,.95,.7))


func _answer() -> void:
	night.offer({"county":"County dispatch. I'm here to take you in.","open":"Alice, please open the door."})


func _push() -> void:
	play("slide",_given.position)
	night.tell("pill_"+pill)
	match pill:
		"yellow":
			night.say("house_yellow")
			_back = 0.
		"whole":
			night.say("house_whole")
			_back = 0.
		"half":
			if water:
				play("glass",Vector3(-2.67,UPPER+.45,-.2))
				water = false
				did.glass = false
				_true("half")
				night.say("house_half")
			else:
				# She says nothing. It comes back out, slowly: it is taken with water.
				did.dry = true
				_back = 0.
	pill = ""


func _lift() -> void:
	did.lifted = true
	night.tell("extension")
	_receiver.visible = false
	play("receiver_up",_receiver.position)
	night.say("house_extension")


func _hang_up() -> void:
	if not did.get("lifted",false): return
	did.lifted = false
	_receiver.visible = true
	play("receiver_down",_receiver.position)


func _write_chart() -> void:
	if side==0:
		_chart_text.text = "ALICE\n\nMorning, with breakfast\nYELLOW   one\n\nNoon\nnothing\n\nTen at night\nWHITE   HALF of one\nwith a glass of water\nNOT A WHOLE ONE"
	else:
		_chart_text.text = "Bolt the door.\nDon't open to\nanybody.\nWait there.\nSomebody's\ncoming."


# ---------------------------------------------------------------- her side of the door

func heard(scene: String) -> void:
	match scene:
		"house_knob":
			_answer()
		"house_knob_a","house_knob_b":
			did.prove = true
			if (night.has("motel_done") and not did.get("waited",false)):
				did.waited = true
				night.say("alice_waited")
			else:
				night.say("house_prove")
		"alice_waited":
			night.say("house_prove")
		"house_boots":
			did.told = true
			night.say("house_open")
		"house_open":
			_come_out()


## He is on the radio and on her telephone, with one voice.
func spoken(scene: String) -> void:
	if scene=="house_both" and did.get("lifted",false) and has_method("voice"):
		call("voice",scene,_receiver.position,"phone")


func _come_out() -> void:
	if did.get("open",false): return
	_true("open")
	play("bolt",_door.position+Vector3(0,1.2,.7))
	_free(_bolted,true)
	play("door",_door.position+Vector3(0,1.,.4))
	stop(_talk)
	create_tween().tween_property(_door,"rotation:y",-1.45,1.8).set_delay(.7)
	_alice.visible = true
	along = 0.
	_set_alice()
	night.tell("alice_out")


## She only walks while nobody looks. Whoever turns round sees her standing there.
func _follow(dt: float) -> void:
	var at := here()
	var best := INF
	var goal_along := 0.
	var sum := 0.
	for i in WAY_DOWN.size()-1:
		var a := WAY_DOWN[i]
		var b := WAY_DOWN[i+1]
		var near := Geometry3D.get_closest_point_to_segment(at,a,b)
		var d := near.distance_to(at)
		if d<best:
			best = d
			goal_along = sum+a.distance_to(near)
		sum += a.distance_to(b)
	var gap := goal_along-1.7-along
	if gap>0. and not _seen(_alice.position+Vector3(0,.9,0)):
		along = minf(along+minf(gap,dt*2.3),_length)
		_set_alice()


func _seen(point: Vector3) -> bool:
	var ahead: Vector3 = -player.camera.global_basis.z
	return ahead.dot((point-eye()).normalized())>.45


func _set_alice() -> void:
	var left := along
	for i in WAY_DOWN.size()-1:
		var a := WAY_DOWN[i]
		var b := WAY_DOWN[i+1]
		var part := a.distance_to(b)
		if left<=part or i==WAY_DOWN.size()-2:
			_alice.position = a.lerp(b,clampf(left/part,0,1))
			var way := b-a
			_alice.rotation.y = atan2(-way.x,-way.z)
			return
		left -= part


# ---------------------------------------------------------------- every frame

func frame(dt: float) -> void:
	var at := here()
	_screen_door(at,dt)
	_plate(at,dt)
	_fifth(at)
	_turn = move_toward(_turn,0.,dt*1.1)
	_knob.rotation.x = sin(_turn*PI)*.55
	if _back>=0.:
		_back += dt
		_given.visible = _back>1.5
		_given.position.x = lerpf(-1.9,-2.08,smoothstep(1.5,3.2,_back))
		if _back>9.: _back = -1.
	elif _given.visible: _given.visible = false
	if did.get("lifted",false) and at.distance_to(Vector3(-1.7,FLOOR,-6.15))>1.5:
		_hang_up()
	if did.get("half",false) and did.get("curtain",false) and not did.get("second_step",false) \
			and at.y<1. and at.z>-2.2 and not night.busy():
		_other += dt
		if _other>1.6:
			did.second_step = true
			play("stair",_tread(5))			# and nobody is on it
	if did.get("open",false):
		_down(at,dt)
	if at.distance_to(_still_at)>.4:
		_still_at = at
		_still = 0.
	_still += dt
	if _still>60.:
		_still = 0.
		_nudge()


func _screen_door(at: Vector3, dt: float) -> void:
	if _swing>0.:
		_ajar = move_toward(_ajar,1.,dt*2.4)
		_free(_screen_box,true)
		var through := (at.z+7.9)*_from<-SHUT
		var left := at.distance_to(Vector3(.92,FLOOR,-7.9))>2.6
		if _ajar>=1. and (through or left):
			_swing = 0.
	elif _ajar>0.:
		_ajar = move_toward(_ajar,0.,dt*(1.1+3.5*(1.-_ajar)))
		if _ajar<=0.:
			play("screen",_screen.position+Vector3(-.4,1.,0),3.)
			_free(_screen_box,false)
			if at.z>-7.9 and not did.get("screen",false):
				_true("screen")
				_roll = 0.
	_screen.rotation.y = -1.5*_ajar


## On its rim along the drainboard, over the edge, down in front of whoever came in.
func _plate(_at: Vector3, dt: float) -> void:
	if did.get("screen",false) and not did.get("platter",false) and _roll<0.: _roll = 0.
	if _roll<0. or did.get("platter",false): return
	var before := _roll
	_roll += dt
	if before<.5 and _roll>=.5: play("platter_roll",_platter.position)
	var run := smoothstep(.5,2.1,_roll)
	var fall := maxf(0.,_roll-2.0)
	_platter.position = Vector3(lerpf(1.58,1.02,run)-fall*.35,1.45-4.9*fall*fall,-6.1)
	_platter.rotation = Vector3(0,lerpf(PI/2,0.,minf(1.,run*1.5)),-run*3.1-fall*5.)
	if _platter.position.y<=FLOOR+.12:
		_platter.visible = false
		_shards.visible = true
		play("platter",_shards.position,3.)
		_true("platter")


func _tread(i: int) -> Vector3:
	return Vector3(STAIR_X,FLOOR+i*RISE,FOOT+(i-.5)*TREAD)


func _fifth(at: Vector3) -> void:
	var line := _tread(5).y-RISE*.4
	if at.x<-1.9 and _was_y<INF and (at.y-line)*(_was_y-line)<0.:
		play("stair",_tread(5),2.)
		if at.y>line and _can(): _true("stair5")
	_was_y = at.y


func _down(at: Vector3, dt: float) -> void:
	_follow(dt)
	if at.y<UPPER-.3 and not did.get("mind",false):
		did.mind = true
		night.say("house_down")
	if at.y<1.2 and not did.get("boots_gone",false):
		did.boots_gone = true
		_boots.visible = false
		night.tell("boots_gone")
	if did.get("boots_gone",false) and not night.has("house_done") and _alice.position.y<FLOOR+.1 and at.z<-4.9 and at.x>-1.7 and not night.busy():
		if night.has_method("board"): night.board("alice")
		night.flag("house_done")
		night.say("house_parlor")


## A minute without a step: something small at the next place.
func _nudge() -> void:
	if not _can(): return
	if not did.get("screen",false): play("latch",Vector3(.6,1.3,-7.9))
	elif not did.get("knob",false): play("wood",_tread(12))
	elif not did.get("half",false): play("paper",_chart.position)
	elif not did.get("curtain",false): play("curtain",_drape.position,-10.)


# ---------------------------------------------------------------- what the player is told

func goal() -> String:
	if not _can(): return "" if not night.has("house_done") else "Take Alice to the truck."
	if not did.get("screen",false): return "Find a way into the house."
	if not did.get("knob",false): return "Go up to Alice."
	if not did.get("half",false):
		if did.get("dry",false) and not water: return "Bring it with a glass of water."
		return "Show Alice you're no burglar." if did.get("prove",false) else "Get Alice to open the door."
	if not did.get("curtain",false): return "Look behind the left curtain in the parlor."
	if not did.get("open",false): return "Tell Alice what is behind the curtain."
	return "Take Alice down to the truck."


func hints() -> Array:
	if not _can(): return []
	if did.get("lifted",false): return ["house_both","house_both","house_both"]
	if not did.get("screen",false): return ["house_there_1","house_there_2","house_there_2"]
	if not did.get("half",false): return ["house_prove_1","house_prove_2","house_prove_3"] if did.get("prove",false) else []
	if not did.get("curtain",false): return ["house_curtain_1","house_curtain_2","house_curtain_2"]
	return []


func dump() -> Dictionary:
	# In the order in which a file gives it back.
	var kept := {}
	if town.travelling and night.has("house_done"): did.left = true	# with her in the truck
	var keys := did.keys().map(func(key) -> String: return str(key))
	keys.sort()
	for key in keys:
		if key!="lifted": kept[key] = did[key]		# the receiver is laid down
	return {"along":along,"did":kept,"pill":pill,"side":side,"water":water}


func restore(data: Dictionary) -> void:
	did = data.get("did",{}).duplicate()
	did.erase("lifted")
	pill = data.get("pill","")
	water = data.get("water",false)
	side = int(data.get("side",0))
	along = float(data.get("along",0.))
	_settle()
	if did.get("told",false) and not did.get("open",false): _come_out()
