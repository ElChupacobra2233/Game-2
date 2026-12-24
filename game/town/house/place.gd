extends "res://town/place.gd"
## Alice Dunn's, the last house on West Bench. Metres, local. The road is south (+z).
## Whoever comes in makes every sound she has already heard through the telephone.
## Nobody says so.

const OpenAir := preload("res://town/open_air.gd")
const PlaceLight := preload("res://town/place_light.gd")
const FLOOR := .36			# two porch steps above the grass
const UPPER := 2.94			# twelve risers of 21.5 cm above that
const RISE := .215
const TREAD := .24
const FOOT := -4.6			# z of the first riser. The stair climbs south
const STAIR_X := -2.41
const PAN := Vector3(-.55,FLOOR+.05,-7.35)	# under the leak in the kitchen roof
const PHONE := Vector3(-1.745,1.505,-6.15)	# where the cord leaves the set in the kitchen
const DANGLE := .725				# from there to the middle of the receiver
const MAT := Vector3(.10,FLOOR,-7.54)
const AJAR := .13				# her door, a hand's width
const SHUT := .8			# the screen door slaps behind you, this far past it
# The tread on which she stops, the one that cries. The low opening between parlor and stair shows
# whoever stands there up to the hem, and no further.
const HEM := 5
const PACE := .95			# seconds that she takes for a stair
# For whoever can hold a knife (_knows). tools/town/house/knife.py has the same measures.
const BOARD := Vector3(1.150,1.10,-4.662)
const BOARD_TOP := .019
const TABLET := BOARD+Vector3(-.035,BOARD_TOP+.0004,-.045)	# while she cuts it
const CUT := .46			# so long the knife is on its way down (PRESS in town/held/held.gd)
const FACE := 1.116			# where the front of the drawer stands
const OPEN := .285			# how far it comes out
const BODY := .31			# whoever stands before it takes a step back
# Hers as it lies: point at -x, edge at -z, flat on its side with the tip down.
const FLAT := Transform3D(Vector3(.99975,.0225,0.),Vector3(-.0225,.99975,0.),Vector3(0.,0.,1.),Vector3(0.,.0068,0.))
const IN_DRAWER := Transform3D(Vector3(-0.7427,-0.0415,0.6684),Vector3(0.0309,-0.9991,-0.0278),Vector3(0.6690,0.0000,0.7433),Vector3(0.1263,0.0202,0.0577))
const ON_LANDING := Vector3(-2.17,UPPER,-1.52)

# Stock of outside.glb: colour as on a screen, and what air/plain.gdshader knows.
const WEATHERED := {
	"siding":["bdbbae",{"rough":.62,"grain":.10}], "trim":["b4b2a5",{"rough":.55,"grain":.3}], "roof":["3b3a39",{"rough":.92}],
	"boards":["8f9188",{"rough":.75,"grain":.7,"rain":.1}], "deck":["6a6c69",{"rough":.6,"grain":.8}], "stone":["6e6c66",{"rough":.9}],
	"brick":["6b4a40",{"rough":.9}], "iron":["4a4d4c",{"rough":.5,"metal":.6}], "door":["3e4f47",{"rough":.4,"grain":.3,"rain":.2}],
	"void":["060708",{"rough":.9,"rain":0.}]}
const CHART := Vector3(-1.415,1.56,-7.02)
# Lamps of the rooms, as plan.py groups them.
const WINDOW := AABB(Vector3(.3,.7,-.4),Vector3(1.1,2.,.6))		# the left one of the parlor
const DOOR := AABB(Vector3(.45,.3,-8.),Vector3(.95,2.2,.2))
const CAR := AABB(Vector3(-1.2,0,15.1),Vector3(2.4,2.4,5.3))
const OPENING := AABB(Vector3(-1.15,.3,-4.1),Vector3(2.3,2.2,.2))	# from there to the kitchen
const People := preload("res://town/people/people.gd")
enum {OIL,HER_LAMP,HEADLIGHT,NIGHT}
const TRUCK := Vector3(0,0,17.72)
const LENS := Vector3(.72,.93,-2.47)		# the good one

# What has happened. Saved as it is.
var did := {}
var pill := ""				# "", "whole", "half", "yellow"
var stair := 12				# where Alice is. The landing is 12, she stops on HEM
var knife := ""				# "" in the drawer, "hand", "board", "landing"

var _screen: Node3D
var _platter: Node3D
var _shards: Node3D
var _knob: Node3D
var _drape: Node3D
var _drawn: Node3D
var _boots: Node3D
var _wet: Node3D
var _wet_mat: Node3D
var _door: Node3D
var _alice: Node3D
var _given: Node3D
var _hanging: Node3D		# on its cord, where she left it
var _swayed := 0.			# seconds since it was let go
var _met := false			# she has come near it
var _due := -1.				# until he answers her
var _screen_box: StaticBody3D
var _ajar := 0.				# of the screen door, 0..1
var _swing := 0.
var _hung := 0.
var _from := -1.				# the side it was opened from: -1 porch, 1 kitchen
var _roll := -1.			# seconds since the platter began to move
var _turn := 0.
var _held := 0.				# seconds at the foot of the stair, where she does not come
var _back := -1.			# seconds since a pill was pushed out again
var _was_y := 0.
var _still := 0.
var _still_at := Vector3.ZERO
var _pace := 0.
var _waits := 0.
var _opening := -1.			# seconds since she said that the player goes first
var _talk := -1				# he, behind her door
var _mutter := -1			# and in the kitchen
var _hum := -1
var air := OpenAir.new()
var _truck: Node3D
var _skin: Array[Node3D] = []		# Its clapboard
var _front: Array[Node3D] = []	# The front porch
var _sofa: Node3D
var _chair: Node3D		# on the landing
var _chair_box: StaticBody3D
var _walls := false	# of her room
var _flood: Array[Node3D] = []	# The river, when she has gone
var _far: Array[Node3D] = []		# What of the outside no window shows
var _set: Node3D
var light
var _other := 0.
var _extra: Node3D			# board and drawer. Null as long as nobody is to see the knife
var _drawer: Node3D
var _knife: MeshInstance3D
var _parts := {}			# what can be taken hold of there
var _halves: Array[Node3D] = []
var _slide := -1.			# seconds since the drawer was pulled
var _cut := -1.				# since the knife went down on the tablet
var _hush := 0.				# seconds in which nobody behind the door makes a sound
const HE_TOO := 1.5			# and the last of them in which he does
var _breath := 0.			# how long nobody has said anything
var _owes := false			# struck, and saved before he has said what it costs
var _heard := 0.			# and until she has understood that the knife lies there
var _errand := false		# taken up again to cut something
var _came_up := false		# with it, after she has asked
var _lays := false			# she has the key down already while Alice still speaks
const REST := .4			# So long the hand is on its way
var _rest := 0.				# from the board or to it.


func build() -> void:
	add_child(air)
	air.build(self)
	light = PlaceLight.new(self,"res://town/house")
	light.ready("b")		# or the picture stands still for a fifth of a second when the curtain opens
	_set = load("res://town/house/set.glb").instantiate()
	add_child(_set)
	light.dress(_set)
	_outside()
	_shell()
	_stairs()
	_kitchen()
	_parlor()
	_upstairs()
	# A hem and two slippers. There is no more of her.
	_alice = People.hem(self,Vector3(-2.16,FLOOR+HEM*RISE,FOOT+(HEM-.5)*TREAD-.02),PI,{"solid":false})
	# Washed thin and yellow, slept in, and slippers that were red once.
	_dye(_alice)
	_names()
	room(Vector3(-.5,1.6,-3.9),Vector3(4.8,2.6,7.8),.3)
	room(Vector3(-2.4,3.6,-1.6),Vector3(1.1,2.6,3.4),.35)
	# What comes out of the house: her window, and the oil lamp through the screen
	# door. The one good headlight of the truck looks at the front.
	air.lamp(0,Vector3(.35,4.2,.30),Vector3(1.0,.62,.30)*1.5,Vector3(0,-.25,1.),Vector2(.0,.55),1.1,.7)
	lamp(1,Vector3(.92,1.45,-8.02),Vector3(1.0,.60,.28)*.45,Vector3(0,-.25,-1.),Vector2(.0,.5),.3)
	lamp(2,TRUCK+LENS,air.LOW_BEAM*.55,Vector3(0,-.02,-1.),Vector2.ZERO,1.,-1,.075,2.)
	air._halo(2,TRUCK+LENS,1.4)
	loop("rain",Vector3.INF,12.,-18.)	# Out there rains by itself. This is only what falls on her hood.
	loop("drip",PAN,7.)
	_hum = loop("hum",PHONE+Vector3.DOWN*(DANGLE+.09),1.6,-60.)
	_talk = loop("murmur",Vector3(-1.2,UPPER+.9,-1.1),3.6)		# he is still on her telephone
	_mutter = loop("mutter",PHONE+Vector3.DOWN*(DANGLE+.09),4.2)


func _dye(who: Node3D) -> void:
	for stuff: ShaderMaterial in who.materials:
		if stuff.resource_name=="cotton":
			stuff.set_shader_parameter("folds",load("res://town/people/crease_relief.webp"))
			stuff.set_shader_parameter("steep",.30)
			stuff.set_shader_parameter("lay",Vector4(1.7,1.0,.2,.4))
			stuff.set_shader_parameter("dye",Vector3(.92,.88,.74))
		elif stuff.resource_name=="felt": stuff.set_shader_parameter("dye",Vector3(.42,.62,.66))


## Only the obstacle. What is seen there is modelled in tools/town/house/set.py.
func _bar(from: Vector3, to: Vector3, action := "") -> StaticBody3D:
	return _hit(self,(from+to)/2,(to-from).abs(),action)


func _outside() -> void:
	var plain := PlaneMesh.new()
	plain.size = Vector2(32,48)
	air.ground(plain,"res://town/house/yard",{},"")
	surface(_bar(Vector3(-16,-.3,-24),Vector3(16,0,24)),"mud")
	# Under the trees, as far as the eye gets.
	var floor_ := MeshInstance3D.new()
	floor_.mesh = BoxMesh.new()
	floor_.mesh.size = Vector3(150,.02,150)
	floor_.position.y = -.05
	add_child(floor_)
	dress(floor_)
	floor_.material_override = air.plain(Color("23251f"),{"rough":.95})
	surface(_soft_floor(Vector3(-2.6,0,9.),Vector3(2.6,.004,21.)),"gravel")
	for wall in [[Vector3(-11,0,-15),Vector3(-10.8,2.4,21)],[Vector3(10.8,0,-15),Vector3(11,2.4,21)],
			[Vector3(-11,0,-15),Vector3(11,2.4,-14.8)],[Vector3(-11,0,20.8),Vector3(11,2.4,21)]]:
		_bar(wall[0],wall[1])
	var glb: Node = load("res://town/house/outside.glb").instantiate()
	for part: MeshInstance3D in glb.find_children("*","MeshInstance3D",true,false):
		var kind := String(part.name).get_slice("__",1)
		var node := MeshInstance3D.new()
		node.name = part.name
		node.mesh = part.mesh
		match kind:
			"pane":
				node.material_override = air.finish("glass",{"runs":"res://storm/pane_runs.png","rain":.5,"dirt":.16},1)
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			"blind": node.material_override = air.finish("glow",{"sheet":"res://town/house/blind.png","light":Vector3(1,.86,.7)*.9,"lamp":0,"dead":Vector3.ONE*.03})
			_: node.material_override = air.plain(Color(WEATHERED[kind][0]),WEATHERED[kind][1])
		if String(part.name).begins_with("roof__roof"): air.rain_on(part.mesh)
		add_child(node)
		dress(node)
	glb.free()
	air.roof(Vector3(-.56,2.8,1.2),Vector2(5.4,2.0))
	air.roof(Vector3(0.,2.7,-7.8),Vector2(4.3,4.2))
	air.roof(Vector3(-.56,5.4,-2.8),Vector2(5.5,6.6))
	# Front porch, and the door nobody uses in the country.
	surface(_bar(Vector3(-3.05,0,.15),Vector3(1.95,FLOOR,1.9)),"wood")
	surface(_bar(Vector3(-.4,0,1.9),Vector3(1.4,FLOOR/2,2.25)),"wood")
	for x in [-2.95,-.6,1.85]: _bar(Vector3(x-.06,FLOOR,1.72),Vector3(x+.06,2.7,1.84))
	_bar(Vector3(-2.95,FLOOR,1.74),Vector3(-.6,1.3,1.82))
	for x in [-2.95,1.85]: _bar(Vector3(x-.04,FLOOR,.15),Vector3(x+.04,1.3,1.78))
	_bar(Vector3(-2.85,FLOOR,.13),Vector3(-1.97,2.4,.19),"front")
	# Back porch.
	surface(_bar(Vector3(-.4,0,-9.7),Vector3(1.95,FLOOR,-7.92)),"wood")
	surface(_bar(Vector3(1.95,0,-9.3),Vector3(2.3,FLOOR/2,-8.2)),"wood")
	for p in [Vector2(-.3,-9.6),Vector2(1.85,-9.6)]: _bar(Vector3(p.x-.05,FLOOR,p.y-.05),Vector3(p.x+.05,2.5,p.y+.05))
	_bar(Vector3(-.3,FLOOR,-9.64),Vector3(1.85,1.3,-9.56))
	_bar(Vector3(-.34,FLOOR,-9.6),Vector3(-.26,1.3,-7.92))
	for title in ["siding__*","trim__*","chimney__*","roof__roof","roof__trim"]:
		for each in find_children(title,"MeshInstance3D",false,false): _skin.append(each)
	for title in ["porch__*","front__*"]:
		for each in find_children(title,"MeshInstance3D",false,false): _front.append(each)
	var before := air.get_child_count()
	_round_about()
	for each in air.get_children().slice(before)+find_children("roof__[bi]*","MeshInstance3D",false,false):
		if each is Node3D: _far.append(each)
	# The truck waits where the lane ends, one headlight on the house.
	_truck = load("res://storm/car_truck.glb").instantiate()
	_truck.transform = Transform3D(Basis(Vector3.UP,PI),TRUCK)
	add_child(_truck)
	for part: MeshInstance3D in _truck.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var label: String = part.mesh.surface_get_material(i).resource_name
			part.set_surface_override_material(i,air.finish("glass",{"runs":"res://storm/pane_runs.png","dirt":.12},1) if label=="Glass" else air.solid("res://storm/car_truck"))
	var lens := SphereMesh.new()
	lens.radius = .075
	lens.height = .15
	lens.radial_segments = 20
	lens.rings = 5
	var lit := MeshInstance3D.new()
	lit.mesh = lens
	lit.material_override = air.finish("glow",{"light":Vector3(1.,.86,.62)*4.,"lamp":2})
	lit.transform = Transform3D(Basis.from_scale(Vector3(1.,1.,.18)),TRUCK+LENS+Vector3(0,0,.02))
	add_child(lit)
	dress(lit)
	dress(_truck)
	_bar(Vector3(-1.1,0,15.2),Vector3(1.1,2.4,20.2))
	exit(self,Vector3(0,.9,14.95),Vector3(2.,1.8,.5),"house>ride")


## What stands round the yard: fence, trees, the last pole of the line.
func _round_about() -> void:
	var post := []
	for i in 14: post.append(Vector3(-10.7,0,20.-i*2.6))
	air.fence(post)
	post = []
	for i in 14: post.append(Vector3(10.7,0,20.-i*2.6))
	air.fence(post)
	air.timber([Vector3(-13,0,26),Vector3(-13,0,-18)],16.,.10,.45)
	air.timber([Vector3(-14,0,-17),Vector3(14,0,-17)],16.,.12,.35)
	air.timber([Vector3(13,0,-18),Vector3(13,0,26)],16.,.10,.45)
	# The lane goes off to the left behind the truck, so that no gap is left in the trees.
	air.timber([Vector3(16,0,25),Vector3(2.8,0,25)],12.,.14,.4)
	air.timber([Vector3(-2.8,0,25),Vector3(-16,0,25)],12.,.14,.4)
	air.timber([Vector3(9,0,40),Vector3(-9,0,40)],14.,.16,.3)
	air.brush([Vector3(16,0,23.2),Vector3(2.7,0,23.2)],4.,.6,.5)
	air.brush([Vector3(-2.7,0,23.2),Vector3(-16,0,23.2)],4.,.6,.5)
	air.brush([Vector3(5,0,30),Vector3(-5,0,30)],5.,.8,.4)
	air.brush([Vector3(-11.2,0,22),Vector3(-11.2,0,-15)],4.,.6,.6)
	air.brush([Vector3(-11,0,-15.2),Vector3(11,0,-15.2)],4.,.6,.5)
	air.brush([Vector3(11.2,0,-15),Vector3(11.2,0,22)],4.,.6,.6)
	air.tree("willow",Vector3(-8.2,0,-9.5),.9)
	air.tree("alder",Vector3(8.6,0,-11.5),.8)
	var near = air.pole(Vector3(-5.2,0,12.5),-PI/2)
	var far = air.pole(Vector3(-5.2,0,34.),-PI/2)
	air.wires([near,far])
	air.wire(Vector3(-5.2,7.4,12.5),Vector3(-2.9,5.3,.35),.5)
	air.mailbox(Vector3(3.4,0,13.6),-PI/2,"DUNN  40")
	air.clearing(Vector3(0,0,2.),Vector2(40.,22.),PI/2.,14.,.3)
	air.haze(1.,.2,0.,1.2)


## A thin layer that only says how a step on it sounds.
func _soft_floor(from: Vector3, to: Vector3) -> StaticBody3D: return _bar(from,to)


func _shell() -> void:
	surface(_bar(Vector3(-2.98,0,-7.92),Vector3(1.86,FLOOR,-3.94)),"lino")
	surface(_bar(Vector3(-1.86,0,-3.94),Vector3(1.86,FLOOR,.12)),"wood")
	for wall in [
			# Kitchen: north wall with the door, east wall, west wall with the way to the stair.
			[-1.86,FLOOR,-7.92,.48,2.74,-7.80],[1.36,FLOOR,-7.92,1.86,2.74,-7.80],[.48,2.42,-7.92,1.36,2.74,-7.80],
			[1.70,FLOOR,-7.92,1.86,2.74,-3.94],[-1.92,FLOOR,-7.92,-1.80,2.74,-5.62],[-1.92,2.42,-5.62,-1.80,2.74,-4.72],
			# Between kitchen and parlor, an opening 2.2 m wide. Then the parlor.
			[-1.86,FLOOR,-4.06,-1.1,2.74,-3.94],[1.1,FLOOR,-4.06,1.86,2.74,-3.94],[-1.1,2.45,-4.06,1.1,2.74,-3.94],
			[1.80,FLOOR,-4.06,1.92,5.4,.12],[-1.92,FLOOR,-4.72,-1.80,UPPER,0.],[-2.98,FLOOR,0.,1.92,5.4,.12],
			# The stair, and what lies over it.
			[-3.04,FLOOR,-5.74,-2.92,5.4,.12],[-2.98,FLOOR,-5.74,-1.86,5.4,-5.62],
			[-1.92,UPPER,-5.74,-1.80,5.4,-1.52],[-1.92,UPPER,-.68,-1.80,5.4,.12],[-1.92,UPPER+2.02,-1.52,-1.80,5.4,-.68],
			[-1.80,2.74,-7.8,1.80,2.86,0.],[-2.98,5.34,-5.74,-1.80,5.4,.12]]:
		_bar(Vector3(wall[0],wall[1],wall[2]),Vector3(wall[3],wall[4],wall[5]))


func _stairs() -> void:
	# One slope over the treads. The landing carries by itself.
	_ramp(self,Vector3(STAIR_X,FLOOR,FOOT-TREAD),Vector3(STAIR_X,UPPER,FOOT+11*TREAD),.98,"wood")
	surface(_hit(self,Vector3(STAIR_X,UPPER-.06,-.98),Vector3(1.0,.12,1.96),""),"wood")


func _kitchen() -> void:
	# The screen door. It opens out over the porch and a spring pulls it shut.
	_screen = _set.get_node("screen")
	_screen_box = _hit(self,Vector3(.92,1.4,-7.9),Vector3(.88,2.06,.05),"screen")
	_bar(Vector3(-.41,FLOOR,-7.80),Vector3(.46,2.4,-7.75))		# the other leaf, open against the wall
	_bar(Vector3(-1.78,FLOOR,-7.72),Vector3(-1.05,1.95,-7.05))
	_soft(self,CHART,Vector3(.24,.3,.04),"chart")
	# Drainboard and range under the window, the platter on its edge against the wall.
	_bar(Vector3(1.12,FLOOR,-7.5),Vector3(1.70,1.27,-5.75))
	_bar(Vector3(1.04,FLOOR,-5.74),Vector3(1.70,1.27,-5.26))
	_platter = _set.get_node("platter")
	_shards = _set.get_node("shards")
	# Table with the pills.
	_bar(Vector3(.72,FLOOR,-5.25),Vector3(1.66,1.10,-4.25))
	_soft(self,Vector3(1.04,1.13,-4.95),Vector3(.24,.08,.09),"pillbox")
	for bottle in [["white",Vector3(.86,1.14,-4.72)],["yellow",Vector3(.98,1.14,-4.62)]]:
		_soft(self,bottle[1],Vector3(.09,.12,.09),bottle[0])
	if _knows(): _knife_and_board()
	else: _soft(self,Vector3(1.16,1.13,-4.72),Vector3(.11,.09,.12),"cutter")
	# The wall phone by the way to the stair. Its other end is upstairs.
	_hanging = _set.get_node("receiver")
	_soft(self,PHONE+Vector3.DOWN*DANGLE,Vector3(.2,.34,.26),"extension")
	_soft(self,Vector3(-1.73,1.62,-6.15),Vector3(.16,.3,.24),"extension")


func _parlor() -> void:
	_bar(Vector3(-1.78,FLOOR,-3.12),Vector3(-.98,.80,-1.18))
	_bar(Vector3(-1.78,.8,-3.12),Vector3(-1.55,1.25,-1.18))
	_bar(Vector3(1.05,FLOOR,-2.6),Vector3(1.75,.81,-1.9))
	_bar(Vector3(1.23,FLOOR,-3.73),Vector3(1.80,1.22,-2.99))
	_bar(Vector3(-1.62,FLOOR,-.72),Vector3(-1.34,1.8,-.44))
	# Two curtains to the floor. Behind the left one, as she would see it, the boots.
	_drape = _set.get_node("drape")
	_drawn = _set.get_node("drawn")
	_sofa = _set.get_node("sofa")
	_soft(self,Vector3(.85,1.4,-.36),Vector3(.95,2.05,.08),"curtain")
	_soft(self,Vector3(-.85,1.4,-.36),Vector3(.95,2.05,.08),"curtain_right")
	_boots = _set.get_node("boots")
	_wet = _set.get_node("wet")
	_wet_mat = _set.get_node("wet_mat")


func _upstairs() -> void:
	_door = _set.get_node("door")
	_knob = _door.get_node("knob")
	_hit(self,Vector3(-1.86,UPPER+1.05,-1.1),Vector3(.06,1.9,.84),"knob")
	_soft(self,Vector3(-1.94,UPPER+.05,-1.1),Vector3(.16,.12,.8),"gap")
	_given = _set.get_node("given")
	# A straight chair at the end of the landing.
	_chair = _set.get_node("chair")
	_chair_box = _bar(Vector3(-2.88,UPPER,-.44),Vector3(-2.46,UPPER+.45,-.04),"chair")


func _names() -> void:
	for pair in [["screen","Screen door"],["front","Front door"],["chart","Chart"],["pillbox","Pillbox"],
			["white","White tablets"],["yellow","Yellow tablets"],["cutter","Tablet cutter"],
			["extension","Telephone"],["curtain","Left curtain"],["curtain_right","Right curtain"],["knob","Alice's door"],
			["gap","Under the door"],["chair","Chair"],["drawer","Drawer"],["knife","Knife"],["board","Breadboard"]]:
		named(pair[0],pair[1])


# ---------------------------------------------------------------- coming and going

## "ride>house" is the only way here: she stands in the light of the truck.
func enter(_way: String) -> Dictionary:
	_settle()
	return {"at":Vector3(0,0,13.6),"yaw":0.,"pitch":.03}


func leave() -> void:
	_let_go()
	# It never comes out of this house: whoever drives away with it finds it on the board again. And
	# Alice sits in the truck. dump() cannot tell, it is black for a while after a load as well.
	var kept: Variant = town._kept.get(id)
	if kept is Dictionary:
		if kept.get("knife","")=="hand": kept.knife = "board"; kept.erase("errand")
		if night.has("house_done"): kept.did["left"] = true
	if town.held and town.held.holds()=="knife": town.held.restore({})
	light.close()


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
	_part_curtain(1. if did.get("curtain",false) else 0.)
	_stand_boots()
	_hang()
	_draw_up()
	# Whoever comes back after she has gone finds her window dark. The mat is wet
	# and there is nothing on it.
	var over: bool = did.get("left",false)
	lamp_level(0,0. if over else 1.)
	light.level(HER_LAMP,0. if over else 1.)
	if over and _flood.is_empty(): _rise()
	_given.visible = false
	_door.rotation.y = AJAR if did.get("open",false) else 0.
	_alice.visible = false
	if did.get("told",false) and did.get("over",false): _line_over()
	if did.get("open",false): _dark_upstairs()
	_set.get_node("hung").visible = _lost()
	_set.get_node("dark").visible = not _lost()
	_set.get_node("room").visible = _lost()
	if _lost(): _empty()
	_was_y = INF
	mouth("door",Vector3(-1.75,UPPER+1.15,-1.1))
	mouth("local",Vector3(-1.75,UPPER+1.15,-1.1) if stair>HEM else _tread(HEM)+Vector3(0,1.3,0))
	_slide = -1.
	_cut = -1.
	_hush = 0.
	_heard = 0.
	_lay_out()


func _free(body: CollisionObject3D, yes: bool) -> void:
	for child in body.get_children():
		if child is CollisionShape3D:
			child.set_deferred("disabled",yes)


## The straight chair stands at the end of the landing. Whoever has spoken to her, gone down and
## comes back finds it close beside her door, turned to it, as if to listen. Nobody has moved it.
func _draw_up() -> void:
	var near: bool = did.get("seat",false)
	_chair.position = Vector3(-2.17,UPPER,-.37) if near else Vector3(-2.67,UPPER,-.24)
	_chair.rotation.y = -1.42 if near else 0.
	light.loose(_chair,1. if near else 0.)
	_chair_box.position = _chair.position+Vector3(0,.225,0)


## The river has come into the house: the lowest stair is under, and the sofa
## lifts at one end. Nobody mentions it.
func _rise() -> void:
	var level: float = FLOOR+.13+.13*night.water
	var brown := {"murk":3.2,"rough_":.5}
	for part in [Rect2(-16,-24,13,48),Rect2(1.9,-24,14.1,48),Rect2(-3,-24,4.9,16.1),Rect2(-3,.13,4.9,23.87)]:
		_flood.append(air.pond(part,level,Vector2(.22,.10),brown))
	_flood.append(air.pond(Rect2(-3,-7.9,4.9,8.03),level,Vector2(.04,.02),{"murk":3.2,"rough_":.25,"open":.02,"rain":0.}))
	_sofa.position.y = FLOOR+.11
	_sofa.rotation = Vector3(.10,-.07,.02)
	for body: Node in find_children("*","StaticBody3D",true,false):
		if body.has_meta("surface") and (body as Node3D).position.y<1.: body.set_meta("surface","water")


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
			if not _can() and not _lost() and here().z<-7.9:
				play("latch",_screen.position+Vector3(-.8,1.,0))
			elif _ajar<.1:
				_swing = 1.
				_from = signf(here().z+7.9)
				play("screen_open",_screen.position+Vector3(0,1.1,0))
		"chart":
			did.chart = true
			night.tell("chart")
			night.note("At ten: HALF of the white one.")
			play("paper",CHART)
		"pillbox":
			play("pillbox",Vector3(1.04,1.13,-4.95))
		"white","yellow":
			if _cut>=0. and _cut<CUT: return true		# both hands are on the board
			play("pills",Vector3(.9,1.14,-4.7))
			if pill=="half": return true		# the half stays a half, whichever bottle she takes hold of
			pill = "whole" if what=="white" else "yellow"
		"cutter":
			if pill=="whole":
				pill = "half"
				play("cut",Vector3(1.16,1.13,-4.72))
			else:
				play("click",Vector3(1.16,1.13,-4.72))
		"drawer":
			_pull()
		"knife":
			_take_knife()
		"board":
			_at_the_board()
		"extension":
			if did.get("lifted",false): _let_go()
			else: _lift()
		"curtain":
			if not did.get("curtain",false):
				did.curtain = true
				play("curtain",_drape.position)
				night.tell("curtain")
				if did.get("half",false): night.flag("house_boots_seen")
				create_tween().tween_method(_part_curtain,0.,1.,.8)
		"curtain_right":
			play("curtain",Vector3(-.85,1.4,-.36))
		"chair":
			play("wood",_chair.position+Vector3(0,.4,0))
		"knob","gap":
			_at_her_door(what)
		"say:county":
			night.say("house_knob_a")
		"say:open":
			night.say("house_knob_b")
		"say:boots":
			# Not with that in the hand.
			if _in_her_hand(): _ask()
			else: night.say("house_boots")
		_:
			return false
	return true


## The cloth is pushed together to one side. At the end hangs the one modelled drawn.
func _part_curtain(how: float) -> void:
	_drape.visible = how<1.
	_drawn.visible = how>=1.
	_drape.scale.x = lerpf(1.,.32,how)
	_drape.position.x = lerpf(.85,1.17,how)
	# With the cloth drawn the headlight of the truck lies on the boots.
	if how==0. or how>=1.: light.turn_to("b" if how>=1. else "")


func _at_her_door(what: String) -> void:
	if did.get("open",false) or not _can() or night.busy() or _hush>0. or _heard>0.:
		# She has understood, and lays it down as soon as Alice has said the last word.
		if _must_lay(): _lays = true
		return
	if did.get("prove",false) and _in_her_hand():
		if did.get("asked",false): _lay_down()
		else: _ask()
	elif not did.get("knob",false):
		_turn = 1.
		play("handle",_door.position+Vector3(0,.95,.7))
		_true("knob")
		_lay_out()
		night.say("house_knob")
	elif not did.get("prove",false):
		_answer()
	elif not did.get("half",false):
		if what=="knob" and pill=="":
			_turn = 1.
			play("handle",_door.position+Vector3(0,.95,.7))
			# She says again what she wants to know. Nobody has said that asking is wrong.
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
			_true("half")
			night.say("house_half")
	pill = ""


## Whoever puts it to an ear hears him with Alice, and he is on the radio as well.
func _lift() -> void:
	did.lifted = true
	mouth("phone",PHONE+Vector3(.12,.1,0))
	play("receiver_up",PHONE)
	_hang()
	if _can() and not did.get("both",false) and not did.get("over",false):
		level(_mutter,-60.)
		night.tell("extension")
		night.say("house_extension")
	elif did.get("over",false): level(_hum,0.)
	else: level(_mutter,6.)


## Back on the cord. Nobody hangs up on Alice.
func _let_go() -> void:
	if not did.get("lifted",false): return
	did.lifted = false
	_swayed = 0.
	if did.get("over",false): level(_hum,-60.)
	else: level(_mutter,0.)
	mouth("phone",PHONE+Vector3.DOWN*(DANGLE+.09))
	play("receiver_down",PHONE+Vector3.DOWN*.5,-8.)
	_hang()


func _hang() -> void:
	var up: bool = did.get("lifted",false)
	_hanging.visible = not up and not _lost()


## She has laid her end down.
func _line_over() -> void:
	stop(_talk)
	stop(_mutter)


## With the receiver at her ear neither the light nor the knife is seen in a hand, and nothing is struck.
func arms_full() -> bool: return did.get("lifted",false)


## Behind the curtain, two toes under the hem, until the player is on the way down with her.
func _stand_boots() -> void:
	var gone: bool = did.get("boots_gone",false)
	_boots.visible = not did.get("left",false)
	_boots.position = MAT+Vector3(0,.0095,-.03) if gone else Vector3(1.,FLOOR,-.24)
	_boots.rotation.y = PI if gone else 0.				# heels to the wall, as he always did
	_wet.visible = did.get("curtain",false)
	_wet_mat.visible = gone
	light.loose(_boots,1. if gone else 0.)


# ---------------------------------------------------------------- the knife

## Everything in this part hangs on it. While it is false the house is the one of the first
## edition, to the last pixel and word.
func _knows() -> bool: return town!=null and town.held!=null and town.held.knows("knife")


func _in_her_hand() -> bool: return knife=="hand" and _knows()


## She has asked for it, and it is not on the way down to be used once more.
func _must_lay() -> bool:
	return _in_her_hand() and here().y>UPPER-1. and did.get("asked",false) and not _errand and not did.get("told",false)


func _knife_and_board() -> void:
	var kitchen: MeshInstance3D = _set.get_node("kitchen")
	_without_cutter(kitchen)
	_extra = load("res://town/house/knife.glb").instantiate()
	kitchen.add_child(_extra)
	light.dress(_extra,"res://town/house/knife.gd")
	for title in ["board_shade","knife_shade"]:
		var shade := ShaderMaterial.new()
		shade.shader = load("res://town/people/contact.gdshader")
		var node: MeshInstance3D = _extra.get_node(title)
		for i in node.mesh.get_surface_count(): node.set_surface_override_material(i,shade)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drawer = _extra.get_node("drawer")
	_knife = town.held.thing("knife")
	_knife.layers = LAYER
	add_child(_knife)
	_parts.drawer = _soft(_drawer,Vector3(-.005,.053,0.),Vector3(.075,.14,.52),"drawer")
	# Pulled out it is in the way as high as its bottom, so that nothing hides what lies in it.
	_parts.tray = _hit(_drawer,Vector3(OPEN*.5,.004,0.),Vector3(OPEN,.024,.48))
	_parts.front = _hit(_drawer,Vector3(.0095,.053,0.),Vector3(.019,.105,.48))
	_parts.front.set_meta("stuff","wood")
	_parts.tray.set_meta("stuff","steel")
	_parts.board = _soft(self,BOARD+Vector3(0.,.012,0.),Vector3(.26,.05,.44),"board")
	_parts.knife = _soft(self,Vector3.ZERO,Vector3(.36,.07,.09),"knife")
	for turned in [0.,PI]:
		var half: Node3D = _set.get_node("given").duplicate()
		add_child(half)
		half.rotation.y = turned
		half.visible = false
		_halves.append(half)


## The plastic cutter lies in one mesh with the rest of the kitchen, and so does the skirt of
## the sink, which must not hang through the drawer. The back of that skirt nobody ever sees: it
## pays for the drawer.
func _without_cutter(kitchen: MeshInstance3D) -> void:
	var there := AABB(Vector3(1.10,1.1003,-4.79),Vector3(.12,.09,.14))
	var opening := AABB(Vector3(1.128,1.0,-6.478),Vector3(.10,.1405,.496))
	var skirt := AABB(Vector3(1.128,.38,-7.46),Vector3(.07,.7605,1.70))
	var old := kitchen.mesh
	var mesh := ArrayMesh.new()
	var worn: Array[Material] = []
	for i in old.get_surface_count():
		worn.append(kitchen.get_surface_override_material(i))
		var arrays := old.surface_get_arrays(i)
		var stuff := old.surface_get_material(i)
		if stuff and stuff.resource_name=="parts":
			var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var of: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var kept := PackedInt32Array()
			for k in range(0,of.size(),3):
				if there.has_point(p[of[k]]) and there.has_point(p[of[k+1]]) and there.has_point(p[of[k+2]]): continue
				if skirt.has_point(p[of[k]]) and skirt.has_point(p[of[k+1]]) and skirt.has_point(p[of[k+2]]) and n[of[k]].x>.1 and n[of[k+1]].x>.1 and n[of[k+2]].x>.1: continue
				kept.append_array([of[k],of[k+1],of[k+2]])
			arrays[Mesh.ARRAY_INDEX] = kept
			for k in p.size():
				if opening.has_point(p[k]) and absf(n[k].y)<.4: p[k].y = .98
			arrays[Mesh.ARRAY_VERTEX] = p
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(i,stuff)
	kitchen.mesh = mesh
	for i in worn.size(): kitchen.set_surface_override_material(i,worn[i])


## Drawer, knife and what can be taken hold of, as `did` and `knife` say.
func _lay_out() -> void:
	if not _extra: return
	# Whoever has no more use for it has laid it aside.
	if knife=="hand" and (not _can() or did.get("told",false)): knife = "board"
	if _in_her_hand(): town.held.take("knife")
	elif town.held.holds()=="knife": town.held.lay()
	var out: bool = did.get("drawer",false) or knife!="" or _lost()
	if _slide<0.: _drawer.position.x = FACE-(OPEN if out else 0.)
	_extra.get_node("drawer/tray").visible = out
	_extra.get_node("drawer/heap").visible = out
	_extra.get_node("drawer/heap").position.x = 0.
	_extra.get_node("case_in").visible = out
	_free(_parts.tray,not out)
	_free(_parts.front,not out)
	_free(_parts.drawer,out or not _can() or not did.get("knob",false))
	_free(_parts.board,not _can())
	var parent: Node3D = _drawer if knife=="" else _extra if knife=="board" else _set.get_node("stair")
	if _knife.get_parent()!=parent:
		_knife.get_parent().remove_child(_knife)
		parent.add_child(_knife)
	_knife.visible = knife!="hand" and out
	match knife:
		"": _knife.transform = IN_DRAWER
		"board": _knife.transform = Transform3D(Basis(Vector3.UP,-1.40),BOARD+Vector3(.045,BOARD_TOP,.085))*FLAT
		"landing": _knife.transform = Transform3D(Basis(Vector3.UP,-.95),ON_LANDING)*FLAT
	var shade: Node3D = _extra.get_node_or_null("knife_shade")
	if not shade: shade = _set.get_node("stair/knife_shade")
	var under: Node3D = _set.get_node("stair") if knife=="landing" else _extra
	if shade.get_parent()!=under:
		shade.get_parent().remove_child(shade)
		under.add_child(shade)
	shade.visible = knife in ["board","landing"]
	if knife=="board": shade.transform = Transform3D(Basis(Vector3.UP,-1.40),BOARD+Vector3(.045,BOARD_TOP+.0006,.085))
	elif knife=="landing": shade.transform = Transform3D(Basis(Vector3.UP,-.95),ON_LANDING+Vector3(0.,.0006,0.))
	# On the landing it is of use only to whoever has nothing cut yet.
	_free(_parts.knife,not _knife.visible or not _can() or _lost() or did.get("told",false) or knife=="landing" and (pill=="half" or did.get("half",false)))
	var whole := _knife.transform
	if knife=="": whole = Transform3D(Basis.IDENTITY,_extra.transform*Vector3(FACE-OPEN,_drawer.position.y,_drawer.position.z))*whole
	_parts.knife.transform = Transform3D(Basis(Vector3.UP,atan2(-whole.basis.x.z,whole.basis.x.x)),whole*Vector3(-.0975,0.,0.)+Vector3(0.,.012,0.))


## It jerks open, and everything in it slides forward and settles.
func _pull() -> void:
	if did.get("drawer",false) or not _can() or not did.get("knob",false): return
	did.drawer = true
	_slide = 0.
	_lay_out()
	_free(_parts.knife,true)
	play("drawer",_drawer.position+Vector3(-.1,.06,0.),2.)
	night.tell("drawer")


func _take_knife() -> void:
	if not knife in ["","board","landing"] or not _can() or not town.held.take("knife"): return
	_errand = knife=="landing"
	play("knife_lift" if knife!="" else "knife_take",_knife.global_position-global_position)
	knife = "hand"
	_rest = REST
	night.tell("knife")
	_lay_out()


## Her tablet, the knife, one cut. Without a tablet the knife stays there.
func _at_the_board() -> void:
	if _cut>=0. or _rest>0.: return
	if knife=="board" and not did.get("told",false): _take_knife()
	elif not _in_her_hand():
		play("knife_tap",BOARD+Vector3.UP*BOARD_TOP)
	elif pill=="whole":
		# Without hands on the screen there is nothing to be seen of it, and it is cut all the same.
		if not town.held.press(to_global(TABLET)) and town.held.on and town.held.main.prefs.hands: return
		_cut = 0.
	else:
		knife = "board"
		_rest = REST
		play("knife_board",BOARD+Vector3.UP*BOARD_TOP)
		_lay_out()


## Where she can hear it.
func _lay_down() -> void:
	knife = "landing"
	_heard = 1.5
	play("knife_down",ON_LANDING,3.)
	night.tell("knife_down")
	_lay_out()


func _ask() -> void:
	night.say("house_knife_again" if did.get("asked",false) else "house_knife")
	did.asked = true
	_errand = false
	_came_up = true


func _mind_knife(at: Vector3, dt: float) -> void:
	_extra.get_node("crumbs").visible = at.distance_to(BOARD)<3.2
	# From the porch one looks along the table, and there every triangle is needed.
	var under: MeshInstance3D = _extra.get_node("board_shade")
	var dark := 1.-smoothstep(3.,3.7,at.distance_to(BOARD))
	under.visible = dark>0.
	if dark>0.: under.get_surface_override_material(0).set_shader_parameter("strength",.85*dark)
	# From further away its front hides what lies in it.
	var near: bool = knife!="" or did.get("drawer",false) or _lost()
	near = near and Vector2(at.x-FACE,at.z+6.23).length()<2.6 and at.y<1.5
	_extra.get_node("drawer/tray").visible = near
	_extra.get_node("drawer/heap").visible = near
	if knife=="": _knife.visible = near
	if _slide>=0.: _slide_open(at,dt)
	if _cut>=0.:
		var before := _cut
		_cut += dt
		if before<CUT and _cut>=CUT:
			play("knife_cut",BOARD+Vector3.UP*BOARD_TOP)
			pill = "half"
			night.tell("cut")
		if _cut>CUT+.9: _cut = -1.
	for i in 2:
		_halves[i].visible = _cut>=0.
		_halves[i].position = TABLET+Vector3(0.,0.,(-1. if i==0 else 1.)*(.0022 if _cut>=CUT else 0.))
	_heard = maxf(0.,_heard-dt)
	_rest = maxf(0.,_rest-dt)
	_breath = 0. if night.busy() else _breath+dt
	if _owes:
		_owes = false
		_slip()
	if _hush>0.:
		if _hush>HE_TOO and _hush-dt<=HE_TOO: _slip()
		_hush -= dt
		# Nor does anybody go on as long as he speaks.
		if _hush<=0. and night.busy(): _hush = .01
		elif _hush<=0. and not did.get("over",false) and not _lost():
			level(_talk,0.)
			level(_mutter,6. if did.get("lifted",false) else 0.)
	if not _in_her_hand():
		_lays = false
		return
	if at.y<UPPER-1.:
		_came_up = false
		_errand = false
	var there := at.y>UPPER-.3 and Vector2(at.x+1.9,at.z+1.1).length()<1.05
	if there and not _came_up and not _errand and did.get("prove",false) and not did.get("told",false) and _can() and _breath>.7 and _hush<=0.: _ask()
	if _lays and not night.busy():
		_lays = false
		if there: _at_her_door("knob")


## _open_to() takes the door for seen as long as she stands close before it with her back to it.
func _looks_north() -> bool:
	var ahead: Vector3 = -player.camera.global_basis.z
	return Vector2(ahead.x,ahead.z).normalized().y<.85


## With the drawer open before her there is so much to be drawn that the parlor waits behind its wall.
func _busy_there(at: Vector3) -> bool:
	return _extra!=null and at.z<-4.3 and at.y<1.5 and _extra.get_node("drawer/heap").visible


func _slide_open(at: Vector3, dt: float) -> void:
	var before := _slide
	_slide += dt
	var way := pow(clampf((_slide-.08)/.52,0.,1.),1.5)
	var back := .006*exp(-(_slide-.60)*14.)*absf(sin((_slide-.60)*24.)) if _slide>.60 else 0.
	_drawer.position.x = FACE-OPEN*way+back
	# What lies in it comes a moment later.
	var late := pow(clampf((_slide-.16)/.52,0.,1.),1.5)
	_extra.get_node("drawer/heap").position.x = (way-late)*.05
	if knife=="": _knife.position.x = IN_DRAWER.origin.x+(way-late)*.06		# quick hands have it on the board already
	if at.z<-5.68 and at.z>-6.78 and at.x>_drawer.position.x-BODY and at.x<FACE:
		player.global_position.x = to_global(Vector3(_drawer.position.x-BODY,0.,0.)).x
	if before<.75 and _slide>=.75: _lay_out_done()
	if _slide>1.8:
		_slide = -1.
		play("creak_up",Vector3(-1.2,UPPER,-1.2))


func _lay_out_done() -> void:
	var slid := _slide
	_slide = -1.
	_lay_out()
	_slide = slid


## With the knife in her hand a click on this is a blow, but only if she has taken it up again after
## Alice has asked for it. Until then her door says "Lay the knife down", and a click does that.
func strikes(what: String) -> bool:
	return what=="" or what=="knob" and _in_her_hand() and _errand and not night.busy()


## Small sounds, except at one door.
func struck(what: String, at: Vector3, body: Object) -> bool:
	var p := to_local(at)
	var stuff := _met_what(p,body)
	if stuff=="": return false
	play("tick_%s%d" % [stuff,randi()%2],p)
	if what=="knife" and str(body.get_meta("action",""))=="knob" and _can() and not did.get("open",false) and _hush<=0.:
		_hush = 4.
		level(_talk,-60.)
		level(_mutter,-60.)
	return true


## What the point has met, by the furniture that stands there. "" is nothing to be seen.
func _met_what(p: Vector3, body: Object) -> String:
	if body.has_meta("stuff"): return body.get_meta("stuff")
	match str(body.get_meta("action","")):
		"knob","chair","screen","front": return "wood"
	if absf(p.x)>10.7 or p.z<-14.7 or p.z>20.7: return ""
	if p.y<.03: return ""										# mud
	if p.z>14.9: return "steel"									# the truck
	if p.z>.02 or p.z<-7.9: return "wood"						# clapboard and porches
	if p.y>UPPER-.13 and p.y<UPPER+.02 and p.x<-1.8 or p.y<FLOOR+.02: return "wood"
	if p.x<-1.9: return "wood" if absf(p.z-(FOOT+(p.y-FLOOR)/RISE*TREAD))<.4 else "wall"
	if p.z<-3.94:
		if p.x>1.10 and p.z<-5.74 and p.z>-7.52 and p.y<1.28: return "china" if p.y>1.13 else "cloth"
		if p.x>1.02 and p.z<-5.24 and p.z>-5.76 and p.y<1.28: return "steel"
		if p.x>.70 and p.z>-5.27 and p.z<-4.23 and p.y<1.12: return "wood" if p.y>1.06 else "steel"
		if p.x<-1.03 and p.z<-7.03 and p.y<1.97: return "steel"		# the icebox
		return "wall"
	if p.z>-.5 and absf(absf(p.x)-.85)<.5 and p.y<2.45: return "cloth"
	if p.x<-.96 and p.z>-3.14 and p.z<-1.16 and p.y<1.27: return "cloth"	# the sofa in its cover
	if p.x>1.03 and p.z<-1.88 and p.y<1.23 or p.x<-1.32 and p.z>-.74 and p.y<1.82: return "wood"
	return "wall"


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
		"house_extension":
			_due = 1.1
		"house_both":
			if not did.get("over",false): level(_mutter,6. if did.get("lifted",false) else 0.)
		"house_boots":
			did.told = true
			if _extra: _lay_out()		# nobody takes it any more
			night.say("house_open")
		"house_open":
			# "He says I can come out now." From here on there is nobody on the line.
			did.over = true
			_line_over()
			night.say("house_down")
		"house_down":
			_opening = 0.
		"house_parlor":
			_away()


## Out of the receiver and out of the player's own radio in the same instant.
func _right_here() -> void:
	did.both = true
	voice("house_both",eye()+Vector3(0,-.45,0),"radio")
	night.say("house_both")


## The light goes out, the bolt slides, the door opens onto black.
func _come_out(dt: float) -> void:
	var before := _opening
	_opening += dt
	if before<=.4 and _opening>.4: _dark_upstairs()
	if before<=1.5 and _opening>1.5: play("bolt",_door.position+Vector3(0,1.2,.7))
	if before<=2.6 and _opening>2.6: play("door",_door.position+Vector3(0,1.,.4),-4.)
	if _opening>2.6: _door.rotation.y = AJAR*smoothstep(2.6,4.2,_opening)
	if _opening>4.2:
		_opening = -1.
		_true("open")
		night.tell("alice_out")


func _dark_upstairs() -> void:
	lamp_level(0,0.)
	light.level(HER_LAMP,0.)

## She comes when the player is down, and is only heard. When somebody steps back
## to the stair she waits, and there is nobody to be seen on it.
func _descend(at: Vector3, dt: float) -> void:
	# "I don't like anybody behind me on the stairs." Back up past the fifth is a mistake,
	# but only once she has set out: until then going to look is the natural thing.
	if at.y<FLOOR+.3: did.below = true
	elif did.get("below",false) and stair<12 and at.x<-1.9 and at.y>_tread(6).y-.05:
		did.below = false
		_slip()
		if _lost(): return
	var by_stair := at.x<-1.55 and at.z<-4. or at.y>FLOOR+.5
	_alice.visible = stair<=HEM and not by_stair and not did.get("left",false)
	if by_stair or night.busy():
		_waits = 0.
		# Whoever stays at the foot hears that she stands up there and waits for the way to be free.
		_held = _held+dt if by_stair and at.y<FLOOR+.3 and not night.busy() and not did.get("spoke",false) else 0.
		if _held>6.:
			_held = -9.
			play("wood",_tread(maxi(stair,6)))
		return
	_held = 0.
	_waits += dt
	if _waits<2.2: return
	if stair>HEM:
		_pace += dt
		if _pace>PACE:
			_pace = 0.
			stair -= 1
			play("slipper",_tread(stair)+Vector3(0,.03,0))
			if stair==5: play("stair",_tread(5),1.)
			if stair==HEM:
				_waits = 0.
				mouth("local",_tread(HEM)+Vector3(0,1.3,0))
	elif not did.get("spoke",false):
		# When the player has seen her, or the boots, or has stood about for a while.
		var sees := _seen(_alice.position+Vector3(0,.15,0),.9) and at.z>-3.8
		sees = sees or at.z<-4.7 and Vector2(at.x-MAT.x,at.z-MAT.z).length()<4. and _seen(MAT+Vector3(0,.2,0),.86)
		if sees and _waits>3.4 or _waits>9.:
			did.spoke = true
			night.say("house_parlor")


## The stand-in night of walk.gd does not count.
func _slip() -> void:
	if night.has_method("slip"): night.slip()


func _lost() -> bool: return night.has("house_lost")


## It is black, and she is gone. What is left is tidy.
func ninth() -> void:
	_let_go()
	_opening = -1.
	_due = -1.
	pill = ""
	# It lies in the open drawer again.
	knife = ""
	if town.held and town.held.holds()=="knife": town.held.restore({})
	_settle()


## Her door stands open on a made bed. The slippers point at whoever looks in, and down
## in the kitchen somebody has hung up.
func _empty() -> void:
	_line_over()
	stop(_hum)
	_hanging.visible = false
	_given.visible = false
	_boots.visible = false
	_dark_upstairs()
	_door.rotation.y = 1.42
	light.loose(_door,1.)
	_set.get_node("dark").visible = false
	for id in ["knob","gap"]:
		for node: Node in find_children("*","CollisionObject3D",true,false):
			if str(node.get_meta("action",""))==id: _free(node,true)
	if _walls: return
	_walls = true
	# She can go in and look.
	for wall in [[-1.86,UPPER-.10,-2.80,.62,UPPER,-.06],[.56,UPPER,-2.80,.68,5.3,-.06],[-1.80,UPPER,-2.86,.62,5.3,-2.74],[-1.80,UPPER,-.12,.62,5.3,0.],
			[-.46,UPPER,-2.18,.52,UPPER+.62,-.16],[-1.80,UPPER,-1.68,-1.05,UPPER+2.,-1.56]]:
		_bar(Vector3(wall[0],wall[1],wall[2]),Vector3(wall[3],wall[4],wall[5]))


## Black, two doors, and she sits in the truck.
func _away() -> void:
	if night.has("house_done"): return
	night.board("alice")
	night.flag("house_done")
	town.go("house>ride")


func _seen(point: Vector3, narrow := .45) -> bool:
	var ahead: Vector3 = -player.camera.global_basis.z
	return ahead.dot((point-eye()).normalized())>narrow


# ---------------------------------------------------------------- every frame

## The name of her door says what the next press gives away.
func _in_hand() -> void:
	var gives: String = {"yellow":"Push the yellow tablet under","whole":"Push the whole tablet under","half":"Push the half tablet under"}.get(pill,"")
	if not did.get("prove",false) or did.get("half",false): gives = ""
	var door := gives
	if _knows() and not _lost():
		if _in_her_hand():
			# While she speaks no press does anything, and it says so.
			gives = "Lay the knife down" if did.get("asked",false) and not night.busy() else ""
			door = "" if _errand else gives		# there a click is a blow
		named("board","Cut the white tablet in half" if _in_her_hand() and pill=="whole" else "Lay the knife down" if _in_her_hand() else "Breadboard")
	named("knob",door if door!="" else "Alice's door")
	named("gap",gives if gives!="" else "Under the door")


func frame(dt: float) -> void:
	var at := here()
	_in_hand()
	_sort(at)
	_screen_door(at,dt)
	_plate(at,dt)
	_fifth(at)
	if _extra: _mind_knife(at,dt)
	_turn = move_toward(_turn,0.,dt*1.1)
	_knob.rotation.x = sin(_turn*PI)*.55
	if _back>=0.:
		_back += dt
		_given.visible = _back>1.5
		_given.position.x = lerpf(-1.9,-2.08,smoothstep(1.5,3.2,_back))
		if _back>9.: _back = -1.
	elif _given.visible: _given.visible = false
	# It hangs as if it had been let go a moment before she comes into the kitchen.
	if not _met and at.z>-7.5 and at.distance_to(PHONE)<3.6:
		_met = true
		_swayed = 0.
	_swayed += dt
	_hanging.rotation.x = .085*exp(-_swayed/22.)*sin(_swayed*3.7)+.010*sin(_swayed*.9)
	_hanging.rotation.y = .11*sin(_swayed*.43)+.10*exp(-_swayed/40.)*sin(_swayed*.71)
	if _due>=0.:
		_due -= dt
		if _due<0.: _right_here()
	if did.get("lifted",false) and at.distance_to(Vector3(-1.7,FLOOR,-6.15))>1.5:
		_let_go()
	if did.get("half",false) and did.get("curtain",false) and not did.get("second_step",false) \
			and at.y<1. and at.z>-2.2 and not night.busy():
		_other += dt
		if _other>1.6:
			did.second_step = true
			play("stair",_tread(5))			# and nobody is on it
	if _opening>=0.: _come_out(dt)
	if did.get("open",false) and not _lost(): _down(at,dt)
	if at.distance_to(_still_at)>.4:
		_still_at = at
		_still = 0.
	_still += dt
	if _still>60.:
		_still = 0.
		_nudge()


## True if some of an opening may be in the picture. Never false by mistake.
func _open_to(gap: AABB) -> bool:
	for side: Plane in player.camera.get_frustum():
		var out := true
		for i in 8: out = out and side.is_point_over(to_global(gap.get_endpoint(i)))
		if out: return false
	return true


## What is behind walls is not drawn: the truck from indoors, the rooms from the road.
func _sort(at: Vector3) -> void:
	var indoors := at.z<.1 and at.z>-7.95 and at.x>-3. and at.x<1.9
	_truck.visible = not indoors and (at.z>-7.9 or at.x>2.7) and _open_to(CAR)
	# Yard and trees show indoors only through the window whose curtain is drawn.
	var yard: bool = not indoors or did.get("curtain",false) and at.y<1.5 and at.z>-5.5 and _open_to(WINDOW)
	var under := at.y>.2		# a porch roof hides the roof
	for each in _skin: each.visible = not indoors and not (under and (String(each.name).begins_with("roof") or String(each.name).begins_with("chimney")))
	# Rain is seen from indoors through the drawn curtain and the screen door.
	if air.rain: air.rain.visible = yard or at.z<-6. and not (indoors and _busy_there(at) and not (_open_to(DOOR) and _looks_north()))
	var drawn: bool = did.get("curtain",false)
	for each in _front: each.visible = yard and at.z>-7.9
	_boots.visible = (drawn or at.z>-5.5 or did.get("boots_gone",false)) and not did.get("left",false)
	_door.visible = _set.get_node("stair").visible and (at.x<-1. or _lost())
	var up_there: bool = _set.get_node("stair").visible and at.y>FLOOR+1.2
	_set.get_node("dark").visible = _set.get_node("stair").visible and not _lost()
	_chair.visible = _set.get_node("stair").visible
	_set.get_node("room").visible = up_there and _lost()
	_set.get_node("hung").visible = _set.get_node("kitchen").visible and _lost()
	if _lost(): _boots.visible = false
	if _far.size() and _far[0].visible!=yard:
		for each in _far: each.visible = yard
	# From the back porch one looks in at the screen door, past its jamb into the parlor or not.
	var near := at.z<=-7.95 and at.x<4.2 and _open_to(DOOR)
	var deep := near and 1.36+minf(0.,1.36-at.x)*3.9/maxf(.05,-7.9-at.z)>-1.2
	var up := at.y>UPPER-.6
	if did.get("prove",false) and not did.get("seat",false) and at.y<FLOOR+.3 and not _lost():
		did.seat = true
		_draw_up()
	for pair in [["kitchen",(indoors or near) and not (at.z>-3.8 and at.x>-1.8 and at.y<1.5 and not _open_to(OPENING))],["parlor",(indoors or deep) and not up and not (_busy_there(at) and not _open_to(OPENING))],["stair",indoors and (at.x<.9 or at.z>-4.2 or up)]]:
		if _set.get_node(pair[0]).visible!=pair[1]:
			_set.get_node(pair[0]).visible = pair[1]
			_set.get_node(pair[0]+"_trim").visible = pair[1]
			if pair[0]=="parlor": _sofa.visible = pair[1]
			if pair[0]=="kitchen": _set.get_node("receiver").visible = pair[1] and not _lost()


func _screen_door(at: Vector3, dt: float) -> void:
	if _swing>0.:
		_ajar = move_toward(_ajar,1.,dt*2.4)
		_free(_screen_box,true)
		var through := (at.z+7.9)*_from<-SHUT
		var left := at.distance_to(Vector3(.92,FLOOR,-7.9))>2.6
		if _ajar>=1. and (through or left):
			_swing = 0.
	elif _ajar>0.:
		# Slap, china, stair: the order of her call, however fast somebody walks.
		var ahead := 5. if at.z>-6.4 or at.x<-.3 else 1.
		_ajar = move_toward(_ajar,0.,dt*(1.1+3.5*(1.-_ajar))*ahead)
		if _ajar<=0.:
			play("screen",_screen.position+Vector3(-.4,1.,0),3.)
			_free(_screen_box,false)
			if at.z>-7.9 and not did.get("screen",false):
				_true("screen")
				_roll = 0.
	if _ajar!=_hung:
		_hung = _ajar
		_screen.rotation.y = -1.5*_ajar
		light.loose(_screen,minf(1.,_ajar*3.))


## On its rim along the drainboard, over the edge, down in front of whoever came in.
func _plate(_at: Vector3, dt: float) -> void:
	if did.get("screen",false) and not did.get("platter",false) and _roll<0.: _roll = 0.
	if _roll<0. or did.get("platter",false): return
	var before := _roll
	_roll += dt*(3. if _at.x<-1.2 else 1.)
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
		if at.y>line and _can() and did.get("platter",false): _true("stair5")
	_was_y = at.y


func _down(at: Vector3, dt: float) -> void:
	if at.y<UPPER-.3 and not did.get("boots_gone",false):
		# He has put them back where they belong. Nobody was down here.
		did.boots_gone = true
		_stand_boots()
		night.tell("boots_gone")
	if did.get("boots_gone",false) and not night.has("house_done"): _descend(at,dt)


## A minute without a step: something small at the next place.
func _nudge() -> void:
	if not _can(): return
	if not did.get("screen",false): play("latch",Vector3(.6,1.3,-7.9))
	elif not did.get("knob",false): play("wood",_tread(12))
	elif not did.get("half",false): play("paper",CHART)
	elif not did.get("curtain",false): play("curtain",_drape.position,-10.)


# ---------------------------------------------------------------- what the player is told

func goal() -> String:
	if _lost(): return ""		# the night knows where to now
	if not _can(): return "" if not night.has("house_done") else "Get back in the truck."		# she sits in it, or next door
	if not did.get("screen",false): return "Find a way into the house."
	if not did.get("knob",false): return "Go up to Alice."
	if _must_lay(): return "Lay the knife down."
	if not did.get("half",false): return "Show Alice you're no burglar." if did.get("prove",false) else "Get Alice to open the door."
	if not did.get("curtain",false): return "Look behind the left curtain in the parlor."
	if not did.get("over",false): return "Tell Alice what is behind the curtain."
	return "Go down first." if not did.get("boots_gone",false) else "Wait for Alice in the parlor."


func hints() -> Array:
	if not _can(): return []
	if not did.get("screen",false): return ["house_there_1","house_there_2","house_there_3"]
	if _must_lay(): return ["house_knife_1","house_knife_2","house_knife_2"]
	# Where the knives are is of use as long as hers lies with them.
	var last := "house_prove_3_knife" if _knows() and knife=="" and pill!="half" else "house_prove_3"
	if not did.get("half",false): return ["house_prove_1","house_prove_2",last] if did.get("prove",false) else [""]
	if not did.get("curtain",false): return ["house_curtain_1","house_curtain_2","house_curtain_3"]
	return [""]


func dump() -> Dictionary:
	# In the order in which a file gives it back.
	var kept := {}
	var keys := did.keys().map(func(key) -> String: return str(key))
	keys.sort()
	for key in keys:
		if key!="lifted": kept[key] = did[key]		# the receiver is laid down
	var out := {"did":kept,"pill":pill,"stair":stair}
	if knife!="": out.knife = knife
	if knife=="hand" and _errand: out.errand = true
	if _owes or _hush>HE_TOO: out.struck = true
	return out


func restore(data: Dictionary) -> void:
	did = data.get("did",{}).duplicate()
	did.erase("lifted")
	pill = data.get("pill","")
	stair = int(data.get("stair",12))
	knife = str(data.get("knife",""))
	if knife not in ["hand","board","landing"]: knife = ""
	_errand = knife=="hand" and data.has("errand")
	_owes = data.has("struck")
	# What she was just saying goes on from the save, and nobody says it a second time.
	_came_up = did.get("asked",false)
	did.erase("spoke")
	_settle()
	# Saved between her words and the door: she goes on from there.
	if did.get("over",false) and not did.get("open",false): _opening = 0.
	elif did.get("told",false) and not did.get("over",false): night.say("house_open")
