extends Node3D
## The building of the old exchange: ground, steps, walls, doors, coats, clock.

const GROUND := -.72
const HOOK := -.75	# z of the first of twelve hooks, 36 cm apart.
const RAINCOAT := Vector3(-.90,1.27,-.42)
const CLOCK := Vector3(10.1,1.75,-2.6)
const LAMP := Vector3(6.24,2.05,-4.45)
const ROOF := 3.5
const TRUCK := Vector3(3.488,-1.03,11.31)	# The ground under it, it has sunk in.
const People := preload("res://town/people/people.gd")
const Front := preload("res://town/exchange/front.gd")
const OpenAir := preload("res://town/open_air.gd")

var place
var air
var road
var leaf: Node3D		# The door that opens, seen from the hall.
var _outer: Node3D		# And from the lot.
var front: Node3D
var _bar: StaticBody3D
var _swing := 0.
const HEM := Vector3(-.846,.735,-.538)
var _coat: Node3D
var _drop: MeshInstance3D
var _hang := 0.		# Seconds that the drop has been there.
var _water: Node3D
var _hands: Array = []
var _rest: Array[Basis] = []

func build(owner_) -> void:
	place = owner_
	_ground()
	_walls()
	_doors()
	_coats()
	_clock()

func _stop(low: Vector3, high: Vector3) -> void: place._hit(self,(low+high)*.5,high-low)

func _ground() -> void:
	_outdoors()
	for edge: Array in [[Vector3(-7.8,0.,-.2),Vector3(-7.6,2.,14.)],[Vector3(11.2,0.,-.2),Vector3(11.4,2.,14.)],
			[Vector3(-7.8,0.,14.),Vector3(11.4,2.,14.2)],[Vector3(-7.8,0.,-.4),Vector3(-1.23,2.,-.2)],[Vector3(10.4,0.,-.4),Vector3(11.4,2.,-.2)]]:
		place._hit(self,(edge[0]+edge[1])*.5+Vector3(0.,-.4,0.),edge[1]-edge[0]+Vector3(0.,2.,0.))
	# Feet go up a slope over the edges of the treads.
	place.surface(place._hit(self,Vector3(0.,-.37,.18),Vector3(2.,.7,.36)),"tile")
	place._ramp(self,Vector3(0.,GROUND,1.53),Vector3(0.,-.02,.36),2.,"tile")
	# A pipe for the hand on the side where the landing drops off.
	place._hit(self,Vector3(1.03,.4,.45),Vector3(.05,1.,.9))

## The lot, the county road past it, the river that has come up over both.
func _outdoors() -> void:
	air = OpenAir.new()
	add_child(air)
	air.build(place)
	road = air.road([Vector3(44.,GROUND,15.),Vector3(12.,GROUND,13.4),Vector3(-14.,GROUND,13.4),Vector3(-52.,GROUND,17.)],{"left":"flat","right":"flat","lines":1,"faded":.6,"timber":false})
	road.turnout(24.,60.,road.RIGHT,14.,"gravel")
	place.surface(place._hit(self,Vector3(2.,GROUND-.2,7.),Vector3(19.,.4,14.4)),"water")
	_water = air.pond(Rect2(-70.,-4.,140.,36.),0.,Vector2(-.35,.12),{"murk":2.6})
	air.roof(Vector3(4.6,3.5,-3.2),Vector2(12.4,7.2))
	air.haze(1.,.35,GROUND,1.6)
	air.clearing(Vector3(0.,0.,10.),Vector2(80.,30.),0.)
	var poles := []
	for at: Vector3 in [Vector3(30.,GROUND,8.6),Vector3(-6.4,GROUND,9.4),Vector3(-36.,GROUND,11.4)]: poles.append(air.pole(at,0.,2 if at.x==-36. else -1))
	air.wires(poles)
	# Round the bends as well, or the world ends there against the sky.
	air.timber([Vector3(56.,GROUND,-5.),Vector3(60.,GROUND,24.),Vector3(-56.,GROUND,26.),Vector3(-52.,GROUND,-5.)],14.)
	# Where the wood beside the building begins nobody may see that its dark is a straight wall.
	air.timber([Vector3(13.5,GROUND,-19.),Vector3(8.,GROUND,-19.)],3.,.6)
	# What grows beside the building closes the gap to the slope behind it.
	for side: Array in [[-60.,-2.2],[10.6,70.]]:
		var line := [Vector3(side[0],GROUND,-4.4),Vector3(side[1],GROUND,-4.4)]
		air.brush(line,3.)
		air.timber(line,12.)
	# One good headlight, as he said. It looks at the doors until the water has it.
	# One of the two has drowned. The other is a head lamp, not a bulb in a shade: soft at its edges.
	_truck()
	var lamp := TRUCK+Vector3(-.708,.93,-2.36)
	place.lamp(0,lamp,air.LOW_BEAM*1.1,Vector3(-.16,.13,-1.),Vector2.ZERO,.5,0,.075,2.)
	air._halo(0,lamp,1.)

## It brought her here and goes nowhere any more: in the water up to its one good lamp.
## tools/town/exchange/drowned_truck.py cut it out of storm/car_truck.glb.
func _truck() -> void:
	var it: Node3D = preload("res://town/exchange/truck.glb").instantiate()
	it.transform = Transform3D(Basis(Vector3.UP,PI),TRUCK)
	add_child(it)
	for body: MeshInstance3D in it.find_children("*","MeshInstance3D",true,false):
		body.layers = place.LAYER
		for i in body.mesh.get_surface_count(): body.set_surface_override_material(i,People._solid_of("res://storm/car_truck",{"rain":1.}))
	place._hit(self,TRUCK+Vector3(0.,.80,0.),Vector3(1.96,1.2,4.86))
	place._hit(self,TRUCK+Vector3(0.,1.62,.35),Vector3(1.6,.7,2.6))

func _walls() -> void:
	# Floors.
	place.surface(place._hit(self,Vector3(4.485,-.1,-3.2),Vector3(11.43,.2,6.4)),"wood")
	# Front, with doors and four windows.
	_stop(Vector3(-1.23,-.72,-.2),Vector3(-.78,ROOF,0.))
	_stop(Vector3(-.78,2.07,-.2),Vector3(.78,ROOF,0.))
	_stop(Vector3(.78,-.72,-.2),Vector3(2.35,ROOF,0.))
	for i in 4:
		var x := 2.35+1.45*i
		_stop(Vector3(x,-.72,-.2),Vector3(x+1.,.92,0.))
		_stop(Vector3(x,1.97,-.2),Vector3(x+1.,ROOF,0.))
		place._hit(self,Vector3(x+.5,1.45,-.1),Vector3(1.,1.1,.04))
		_stop(Vector3(x+1.,-.72,-.2),Vector3(x+1.45 if i<3 else 10.4,ROOF,0.))
	# Sides and back. Three windows look down the valley.
	_stop(Vector3(-1.23,-.72,-6.4),Vector3(-1.03,ROOF,-.2))
	_stop(Vector3(10.2,-.72,-6.4),Vector3(10.4,ROOF,-.2))
	_stop(Vector3(-1.03,-.72,-5.4),Vector3(2.,ROOF,-5.2))
	_stop(Vector3(2.,-.72,-6.4),Vector3(2.79,ROOF,-6.2))
	for i in 3:
		var x := 2.79+2.4*i
		_stop(Vector3(x,-.72,-6.4),Vector3(x+2.1,1.25,-6.2))
		_stop(Vector3(x,2.9,-6.4),Vector3(x+2.1,ROOF,-6.2))
		place._hit(self,Vector3(x+1.05,2.1,-6.3),Vector3(2.1,1.7,.04))
		_stop(Vector3(x+2.1,-.72,-6.4),Vector3(x+2.4 if i<2 else 10.2,ROOF,-6.2))
	# The partition: a borrowed light shows the lamp to whoever comes in.
	_stop(Vector3(2.,0.,-.9),Vector3(2.2,ROOF,-.2))
	_stop(Vector3(2.,0.,-2.7),Vector3(2.2,1.,-.9))
	_stop(Vector3(2.,2.1,-2.7),Vector3(2.2,ROOF,-.9))
	place._hit(self,Vector3(2.1,1.55,-1.8),Vector3(.04,1.1,1.8))
	_stop(Vector3(2.,0.,-3.3),Vector3(2.2,ROOF,-2.7))
	_stop(Vector3(2.,2.07,-4.25),Vector3(2.2,ROOF,-3.3))
	_stop(Vector3(2.,0.,-6.2),Vector3(2.2,ROOF,-4.25))
	front = Front.build(air)
	add_child(front)
	_outer = front.get_node("leaf_front")

func _doors() -> void:
	# The west leaf has not moved since the tree grew across it.
	place._hit(self,Vector3(-.39,1.035,-.11),Vector3(.78,2.07,.06))
	leaf = place.part("leaf")
	_bar = place._hit(self,Vector3(.39,1.035,-.11),Vector3(.78,2.07,.08),"entry")
	place._hit(self,Vector3(-1.75,.6,.75),Vector3(.34,2.6,.34))
	place._hit(self,Vector3(-.95,1.3,.45),Vector3(1.5,.5,.4))

func _coats() -> void:
	place._soft(self,Vector3(-.88,1.2,-2.73),Vector3(.3,1.2,4.3),"coats")
	_coat = place.part("raincoat")
	# The only thing here that is wet: every few seconds a drop lets go of the hem.
	_drop = MeshInstance3D.new()
	var bead := SphereMesh.new()
	bead.radius = .0032
	bead.height = .0085
	bead.radial_segments = 3
	bead.rings = 1
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(.55,.50,.38)
	water.roughness = .05
	water.metallic_specular = .9
	bead.material = water
	_drop.mesh = bead
	_drop.layers = place.LAYER
	_drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drop)
	place._soft(self,RAINCOAT,Vector3(.28,1.08,.32),"raincoat")

func _clock() -> void:
	place._hit(self,CLOCK+Vector3(0.,-.25,0.),Vector3(.24,1.5,.5),"master_clock")
	_hands = [place.part("hand_hour"),place.part("hand_minute")]
	for hand in _hands: _rest.append(hand.basis)

func frame(dt: float) -> void:
	_drop.visible = _coat.visible
	if _coat.visible:
		_hang = fmod(_hang+dt,2.7)
		# It grows for two seconds, and then it is quick.
		var fall := maxf(0.,_hang-2.2)
		_drop.position = HEM-Vector3(0.,4.9*fall*fall,0.)
		_drop.scale = Vector3.ONE*(clampf(_hang/2.,.05,1.) if _drop.position.y>.004 else .001)
	var goal := 1.35 if place.opened else 0.
	if not is_equal_approx(_swing,goal):
		_swing = move_toward(_swing,goal,dt*1.1)
		_turn()
	# It hangs on the clock of the whole town and jumps when that jumps.
	var seconds := 85620.+float(place.night.state.get("time",0.))
	_hands[0].basis = _rest[0]*Basis(Vector3.BACK,-TAU*fposmod(seconds,43200.)/43200.)
	_hands[1].basis = _rest[1]*Basis(Vector3.BACK,-TAU*floorf(fposmod(seconds,3600.)/60.)/60.)

func _turn() -> void:
	leaf.rotation.y = -_swing
	_outer.rotation.y = -_swing

func show_state() -> void:
	var open: bool = place.opened
	_bar.collision_layer = 0 if open else 1
	if open: _bar.remove_meta("action")
	else: _bar.set_meta("action","entry")
	if open and _swing==0. and (place.cleared>0 or not is_inside_tree()):
		_swing = 1.35
		_turn()
	var risen: float = .3 if place.turned else .025*place.cleared
	_water.position.y = -.40+risen
	# The lamp of the pole on the way home, and the last of the truck.
	place.lamp_level(2,1. if place.turned else 0.)
	place.lamp_level(0,.0 if place.turned else 1.)
	# Somebody has taken it by the time the sirens go.
	_coat.visible = not place.turned
