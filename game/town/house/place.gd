extends "res://town/place.gd"
## Alice Dunn's, the last house on West Bench. Metres, local. The road is south (+z).
## Whoever comes in makes every sound she has already heard through the telephone.
## Nobody says so.

const OpenAir := preload("res://town/open_air.gd")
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
const SHUT := .8			# the screen door slaps behind you, this far past it
const WAY_DOWN: Array[Vector3] = [Vector3(-1.45,UPPER,-1.1), Vector3(-2.41,UPPER,-1.2),
	Vector3(-2.41,UPPER,-1.96), Vector3(-2.41,FLOOR,-4.62), Vector3(-2.3,FLOOR,-5.2),
	Vector3(-.9,FLOOR,-5.3), Vector3(.5,FLOOR,-6.6), Vector3(.92,FLOOR,-7.5), Vector3(.92,FLOOR,-8.7),
	Vector3(3.6,0.,-8.8), Vector3(3.6,0.,3.), Vector3(1.,0.,12.)]

# Stock of things.glb: albedo, roughness, metal, opacity. Colours are sRGB.
const STOCKS := {
	"enamel":["d9d6c8",.28,0.,1.], "rubber":["3a3935",.8,0.,1.], "chrome":["b9bbba",.22,1.,1.], "steel":["8d9192",.35,1.,1.],
	"china":["dddbd0",.18,0.,1.], "laminate":["8f9a8c",.3,0.,1.], "bluebox":["4f7690",.35,0.,1.], "void":["050505",.9,0.,1.],
	"amber":["a8551a",.12,0.,.62], "ivory":["cdc19c",.32,0.,1.], "white":["e4e1d8",.7,0.,1.], "yolk":["d3a52c",.6,0.,1.],
	"glass":["c9d6d4",.05,0.,.22], "glass_green":["4d6a50",.08,0.,.6], "brass":["857049",.34,1.,1.], "chimney":["e8e4d6",.05,0.,.15],
	"flame":["ffb45a",1.,0.,1.], "water":["10171a",.04,0.,.55], "tread":["5c4a39",.42,0.,1.], "riser":["9c9a8d",.55,0.,1.],
	"rail":["35291f",.3,0.,1.], "iron":["2b2a28",.5,.7,1.], "paint":["b3b09f",.45,0.,1.], "porcelain":["d6d2c2",.14,0.,1.],
	"oak":["5a4938",.45,0.,1.], "velvet":["4c4338",.92,0.,1.], "rubber_wet":["0e100f",.16,0.,1.], "brocade":["7a7352",.85,0.,1.],
	"plastic":["d6dad2",.07,0.,.16], "cotton":["c6bfae",.95,0.,1.], "gown":["8f8c86",.95,0.,1.], "knit":["474a4c",.97,0.,1.],
	"shade":["14110f",.95,0.,1.], "hair":["7d7b77",.5,0.,1.], "slipper":["6f5a63",.95,0.,1.],
	"platter":["ffffff",.16,0.,1.], "photo":["ffffff",.12,0.,1.], "label_white":["ffffff",.7,0.,1.], "label_yellow":["ffffff",.7,0.,1.]}

# Stock of outside.glb: colour as on a screen, and what air/plain.gdshader knows.
const WEATHERED := {
	"siding":["bdbbae",{"rough":.62,"grain":.35}], "trim":["b4b2a5",{"rough":.55,"grain":.3}], "roof":["3b3a39",{"rough":.92}],
	"boards":["8f9188",{"rough":.75,"grain":.7,"rain":.1}], "deck":["6a6c69",{"rough":.6,"grain":.8}], "stone":["6e6c66",{"rough":.9}],
	"brick":["6b4a40",{"rough":.9}], "iron":["4a4d4c",{"rough":.5,"metal":.6}], "door":["3e4f47",{"rough":.4,"grain":.3,"rain":.2}],
	"void":["060708",{"rough":.9,"rain":0.}]}
# Fixed things, by where they can be seen from.
const IN_KITCHEN := ["icebox","pan","drainboard","table","pillbox","white","yellow","cutter","glasses","oil","phone","mat"]
const BEYOND := ["stairs","sofa","photographs","rods","chair","casing","drape_right"]
const TRUCK := Vector3(0,0,17.72)
const LENS := Vector3(.72,.93,-2.47)		# the good one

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
var _pages: Array[MeshInstance3D] = []
var _drape: Node3D
var _drawn: Node3D
var _boots: Node3D
var _wet: Node3D
var _wet_mat: Node3D
var _bolted: StaticBody3D
var _door: Node3D
var _alice: Node3D
var _given: Node3D
var _receiver: Node3D		# on its hook
var _hanging: Node3D		# on its cord, where she left it
var _cord: Node3D
var _swayed := 0.			# seconds since it was let go
var _due := -1.				# until he answers her
var _tumbler: Node3D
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
var _talk := -1				# he, behind her door
var _mutter := -1			# and in the kitchen
var _parts_of := {}			# fixture: its nodes in things.glb
var _stock := {}
var air := OpenAir.new()
var _truck: Node3D
var _things := {}				# Fixtures by name, for what is drawn from where
var _other := 0.


func build() -> void:
	for i in WAY_DOWN.size()-1:
		_length += WAY_DOWN[i].distance_to(WAY_DOWN[i+1])
	add_child(air)
	air.build(self)
	var things: Node = load("res://town/house/things.glb").instantiate()
	for node in things.find_children("*","MeshInstance3D",true,false):
		_parts_of.get_or_add(String(node.name).get_slice("__",0),[]).append(node)
	_outside()
	_shell()
	_stairs()
	_kitchen()
	_parlor()
	_upstairs()
	_people()
	_names()
	_parts_of.clear()
	things.free()
	room(Vector3(-.5,1.6,-3.9),Vector3(4.8,2.6,7.8),.3)
	room(Vector3(-2.4,3.6,-1.6),Vector3(1.1,2.6,3.4),.35)
	# What comes out of the house: her window, and the oil lamp through the screen
	# door. The one good headlight of the truck looks at the front.
	air.lamp(0,Vector3(.35,4.2,.30),Vector3(1.0,.62,.30)*1.5,Vector3(0,-.25,1.),Vector2(.0,.55),1.1,.7)
	lamp(1,Vector3(.92,1.45,-8.02),Vector3(1.0,.60,.28)*.45,Vector3(0,-.25,-1.),Vector2(.0,.5),.3)
	lamp(2,TRUCK+LENS,air.LOW_BEAM*.55,Vector3(0,-.02,-1.),Vector2.ZERO,1.,-1,.075,2.)
	air._halo(2,TRUCK+LENS,1.4)
	_hers = _bulb(self,Vector3(.35,4.25,-.55),"ffb060",1.6,6.)
	_bulb(self,Vector3(1.2,1.75,-5.),"ffc080",.7,5.)
	_gap = _bulb(self,Vector3(-2.2,3.3,-1.1),"ffb060",.25,2.2)		# what comes under her door
	loop("rain")
	loop("drip",PAN,7.)
	_talk = loop("murmur",Vector3(-1.2,UPPER+.9,-1.1),3.6)		# he is still on her telephone
	_mutter = loop("mutter",PHONE+Vector3.DOWN*(DANGLE+.09),4.2)


# ---------------------------------------------------------------- models

func _plain(tint: Color, rough: float, metal := 0., path := "", toned := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://town/house/plain.gdshader")
	m.set_shader_parameter("tint",tint)
	m.set_shader_parameter("rough",rough)
	m.set_shader_parameter("metal",metal)
	m.set_shader_parameter("tone",1.275 if toned else 1.)
	if path: m.set_shader_parameter("print_",load(path))
	return m


func _stuff_of(kind: String) -> Material:
	if _stock.has(kind): return _stock[kind]
	var row: Array = STOCKS[kind]
	if row[3]>=1. and kind!="flame":
		var path := ""
		match kind:
			"platter": path = "res://town/house/platter.png"
			"photo": path = "res://town/house/photographs.png"
			"label_white","label_yellow": path = "res://town/house/labels.png"
		var solid := _plain(Color(row[0]),row[1],row[2],path,true)
		if kind.begins_with("label"): solid.set_shader_parameter("part",Vector4(1.,.5,0.,0. if kind=="label_white" else .5))
		_stock[kind] = solid
	else:
		var clear := StandardMaterial3D.new()
		clear.albedo_color = Color(row[0])
		clear.albedo_color.a = row[3]
		clear.roughness = row[1]
		if kind=="flame":
			clear.emission_enabled = true
			clear.emission = Color(row[0])
			clear.emission_energy_multiplier = 3.
		else: clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_stock[kind] = clear
	return _stock[kind]


## A fixture of things.glb. Fixed ones already stand where they belong.
func _model(title: String, parent: Node3D = null, at := Vector3.ZERO) -> Node3D:
	var root := Node3D.new()
	root.name = title.to_pascal_case()
	root.position = at
	(parent if parent else self).add_child(root)
	for part in _parts_of[title]:
		var node := MeshInstance3D.new()
		node.mesh = part.mesh
		var kind := String(part.name).get_slice("__",1)
		node.material_override = _stuff_of(kind)
		if STOCKS[kind][3]<1. or kind=="flame": node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
	dress(root)
	if title in IN_KITCHEN or title in BEYOND: _things[title] = root
	return root


## Only the obstacle. What is seen there is modelled.
func _bar(from: Vector3, to: Vector3, action := "") -> StaticBody3D:
	return _hit(self,(from+to)/2,(to-from).abs(),action)


func _page(path: String, back: bool) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(.216,.28)
	quad.material = _plain(Color.WHITE,.9,0.,path)
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.visible = not back
	_chart.add_child(node)
	dress(node)
	_pages.append(node)


# ---------------------------------------------------------------- gray boxes

func _mass(size: Vector3, colour: Color, at := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _plain(colour,.9)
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
	var plain := PlaneMesh.new()
	plain.size = Vector2(32,48)
	air.ground(plain,"res://town/house/yard",{},"")
	surface(_bar(Vector3(-16,-.3,-24),Vector3(16,0,24)),"mud")
	# Under the trees, as far as the eye gets.
	var floor_ := _mass(Vector3(150,.02,150),Color.BLACK,Vector3(0,-.05,0))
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
	_round_about()
	# The truck waits where the lane ends, one headlight on the house.
	_truck = load("res://storm/car_truck.glb").instantiate()
	_truck.transform = Transform3D(Basis(Vector3.UP,PI),TRUCK)
	add_child(_truck)
	for part: MeshInstance3D in _truck.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var label: String = part.mesh.surface_get_material(i).resource_name
			part.set_surface_override_material(i,air.finish("glass",{"runs":"res://storm/pane_runs.png","dirt":.12},1) if label=="Glass" else air.solid("res://storm/car_truck"))
	var lens := QuadMesh.new()
	lens.size = Vector2(.20,.13)
	var lit := MeshInstance3D.new()
	lit.mesh = lens
	lit.material_override = air.finish("glow",{"light":Vector3(1.,.86,.62)*4.,"lamp":2})
	lit.transform = Transform3D(Basis(Vector3.UP,PI),TRUCK+LENS+Vector3(0,0,.02))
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
	var white := Color(.55,.56,.53)
	surface(_block(Vector3(-2.98,0,-7.92),Vector3(1.86,FLOOR,.12),Color(.25,.24,.21)),"lino")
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
	_mass(Vector3(4.9,.05,5.8),Color(.5,.5,.47),Vector3(-.55,5.37,-2.85))


func _stairs() -> void:
	_model("stairs")
	_mass(Vector3(.98,.06,1.87),Color(.24,.20,.16),Vector3(STAIR_X,UPPER-.03,-.935))	# the landing
	# One slope over the treads. The landing carries by itself.
	_ramp(self,Vector3(STAIR_X,FLOOR,FOOT-TREAD),Vector3(STAIR_X,UPPER,FOOT+11*TREAD),.98,"wood")
	surface(_hit(self,Vector3(STAIR_X,UPPER-.06,-.98),Vector3(1.0,.12,1.96),""),"wood")


func _kitchen() -> void:
	# The screen door. It opens out over the porch and a spring pulls it shut.
	_screen = Node3D.new()
	_screen.position = Vector3(1.34,FLOOR,-7.9)
	add_child(_screen)
	for bar in [[Vector3(-.42,.05,0),Vector3(.84,.1,.03)],[Vector3(-.42,2.,0),Vector3(.84,.08,.03)],
			[Vector3(-.03,1.02,0),Vector3(.06,2.04,.03)],[Vector3(-.81,1.02,0),Vector3(.06,2.04,.03)],[Vector3(-.42,.95,0),Vector3(.84,.07,.03)]]:
		_mass(bar[1],Color(.5,.5,.46),bar[0],_screen).material_override = air.plain(Color("a5a396"),{"rough":.6,"grain":.4,"rain":.2})
	_screen_box = _hit(self,Vector3(.92,1.4,-7.9),Vector3(.88,2.06,.05),"screen")
	# Icebox and what hangs on it.
	_model("icebox")
	_bar(Vector3(-1.78,FLOOR,-7.72),Vector3(-1.05,1.95,-7.05))
	_chart = Node3D.new()
	_chart.position = Vector3(-1.415,1.56,-7.024)
	add_child(_chart)
	_page("res://town/house/chart_front.png",false)
	_page("res://town/house/chart_back.png",true)
	_soft(self,Vector3(-1.415,1.56,-7.01),Vector3(.24,.3,.04),"chart")
	_model("pan")
	# Drainboard under the window, the platter on its edge against the wall.
	_model("drainboard")
	_bar(Vector3(1.12,FLOOR,-7.5),Vector3(1.70,1.27,-5.75))
	_soft(self,Vector3(1.42,1.4,-6.9),Vector3(.5,.35,.5),"tap")
	_platter = Node3D.new()
	add_child(_platter)
	_model("platter",_platter).rotation.x = -PI/2
	_shards = _model("shards",null,Vector3(.86,FLOOR,-6.1))
	# Table with the pills.
	_bar(Vector3(.72,FLOOR,-5.25),Vector3(1.66,1.10,-4.25))
	for title in ["table","pillbox","white","yellow","cutter","glasses","oil"]: _model(title)
	_tumbler = _model("glass")
	_soft(self,Vector3(1.04,1.13,-4.95),Vector3(.24,.08,.09),"pillbox")
	for bottle in [["white",Vector3(.86,1.14,-4.72)],["yellow",Vector3(.98,1.14,-4.62)]]:
		_soft(self,bottle[1],Vector3(.09,.12,.09),bottle[0])
	_soft(self,Vector3(1.16,1.13,-4.72),Vector3(.11,.09,.12),"cutter")
	_soft(self,Vector3(1.36,1.16,-4.8),Vector3(.12,.14,.3),"glass")
	# The wall phone by the way to the stair. Its other end is upstairs.
	_model("phone")
	_receiver = _model("receiver",null,Vector3(-1.69,1.63,-6.205))
	_cord = _model("cord_up")
	_hanging = Node3D.new()
	_hanging.position = PHONE
	add_child(_hanging)
	_model("cord_down",_hanging)
	_model("receiver",_hanging,Vector3(-.022,-DANGLE,0)).rotation = Vector3(PI,.7,0)
	_soft(self,PHONE+Vector3.DOWN*DANGLE,Vector3(.2,.34,.26),"extension")
	_soft(self,Vector3(-1.73,1.62,-6.15),Vector3(.16,.3,.24),"extension")


func _parlor() -> void:
	for title in ["sofa","photographs","rods"]: _model(title)
	_bar(Vector3(-1.78,FLOOR,-3.12),Vector3(-.98,.80,-1.18))
	_bar(Vector3(-1.78,.8,-3.12),Vector3(-1.55,1.25,-1.18))
	_bar(Vector3(1.05,FLOOR,-2.6),Vector3(1.75,.81,-1.9))
	# Two curtains to the floor. Behind the left one, as she would see it, the boots.
	_drape = _model("drape_left",null,Vector3(.85,FLOOR,-.36))
	_drawn = _model("drape_drawn",null,Vector3(.85,FLOOR,-.36))
	_soft(self,Vector3(.85,1.4,-.36),Vector3(.95,2.05,.08),"curtain")
	_model("drape_right",null,Vector3(-.85,FLOOR,-.36))
	_soft(self,Vector3(-.85,1.4,-.36),Vector3(.95,2.05,.08),"curtain_right")
	_boots = _model("boots",null,Vector3(.85,FLOOR,-.17))
	_wet = _model("wet_marks",null,_boots.position)
	_model("mat",null,MAT)
	_wet_mat = _model("wet_marks",null,MAT+Vector3(0,.0095,0))
	_wet_mat.rotation.y = PI


func _upstairs() -> void:
	var white := Color(.55,.56,.53)
	_block(Vector3(-1.92,UPPER,-5.74),Vector3(-1.80,5.4,-1.52),white)
	_block(Vector3(-1.92,UPPER,-.68),Vector3(-1.80,5.4,.12),white)
	_block(Vector3(-1.92,UPPER+2.02,-1.52),Vector3(-1.80,5.4,-.68),white)
	# Her door, 2 cm above the floor. It opens inwards.
	_door = Node3D.new()
	_door.position = Vector3(-1.86,UPPER,-1.51)
	add_child(_door)
	_model("her_door",_door)
	_model("casing")
	_knob = _model("knob",_door,Vector3(-.022,.97,.75))
	_bolted = _hit(self,Vector3(-1.86,UPPER+1.05,-1.1),Vector3(.06,1.9,.84),"knob")
	_soft(self,Vector3(-1.94,UPPER+.05,-1.1),Vector3(.16,.12,.8),"gap")
	_given = _mass(Vector3(.011,.004,.006),Color(.9,.9,.88),Vector3(-2.02,UPPER+.004,-1.1))
	# A straight chair at the end of the landing.
	_model("chair")
	_bar(Vector3(-2.88,UPPER,-.44),Vector3(-2.46,UPPER+.45,-.04),"chair")
	# As much of her room as the open door shows.
	_mass(Vector3(3.6,.02,3.9),Color(.33,.25,.18),Vector3(0,UPPER,-1.95))
	_mass(Vector3(1.4,.5,1.95),Color(.55,.53,.47),Vector3(.95,UPPER+.27,-2.4))
	_mass(Vector3(3.6,2.4,.05),white,Vector3(0,UPPER+1.2,-3.9))


func _people() -> void:
	_alice = _model("alice")


func _names() -> void:
	for pair in [["screen","Screen door"],["front","Front door"],["chart","Chart"],["tap","Tap"],["pillbox","Pillbox"],
			["white","White tablets"],["yellow","Yellow tablets"],["cutter","Tablet cutter"],["glass","Water glass"],
			["extension","Telephone"],["curtain","Left curtain"],["curtain_right","Right curtain"],["knob","Alice's door"],
			["gap","Under the door"],["chair","Chair"]]:
		named(pair[0],pair[1])


# ---------------------------------------------------------------- coming and going

func enter(_way: String) -> Dictionary:
	_settle()
	return {"at":Vector3(0,0,13.6),"yaw":0.,"pitch":.03}


func leave() -> void:
	_let_go()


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
	_tumbler.visible = not did.get("glass",false)
	_stand_boots()
	_hang()
	# Whoever comes back after she has gone finds her window dark. The mat is wet
	# and there is nothing on it.
	var over: bool = did.get("left",false)
	lamp_level(0,0. if over else 1.)
	_hers.visible = not over
	_gap.visible = not over
	_pane.visible = not over
	_given.visible = false
	_door.rotation.y = 1.45 if did.get("open",false) else 0.
	_free(_bolted,did.get("open",false))
	_alice.visible = did.get("open",false) and not over
	_set_alice()
	if did.get("open",false): _line_over()
	_write_chart()
	_was_y = INF
	mouth("door",Vector3(-1.75,UPPER+1.15,-1.1))
	if _alice.visible: mouth("local",_alice.position+Vector3(0,1.35,0))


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
			_tumbler.visible = false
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


## The cloth is pushed together to one side. At the end hangs the one modelled drawn.
func _part_curtain(how: float) -> void:
	_drape.visible = how<1.
	_drawn.visible = how>=1.
	_drape.scale.x = lerpf(1.,.32,how)
	_drape.position.x = lerpf(.85,1.17,how)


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


## Whoever puts it to an ear hears him with Alice, and he is on the radio as well.
func _lift() -> void:
	did.lifted = true
	mouth("phone",PHONE+Vector3(.12,.1,0))
	play("receiver_up",PHONE)
	_hang()
	if _can() and not did.get("both",false) and not did.get("open",false):
		level(_mutter,-60.)
		night.tell("extension")
		night.say("house_extension")
	else: level(_mutter,6.)


## Back on the cord. Nobody hangs up on Alice.
func _let_go() -> void:
	if not did.get("lifted",false): return
	did.lifted = false
	_swayed = 0.
	level(_mutter,0.)
	mouth("phone",PHONE+Vector3.DOWN*(DANGLE+.09))
	play("receiver_down",PHONE+Vector3.DOWN*.5,-8.)
	_hang()


func _hang() -> void:
	var up: bool = did.get("lifted",false)
	var hooked: bool = did.get("left",false)			# somebody has put it back since
	_receiver.visible = hooked
	_cord.visible = hooked
	_hanging.visible = not up and not hooked


## She has laid her end down.
func _line_over() -> void:
	stop(_talk)
	stop(_mutter)


## Behind the curtain, until the player is on the way down with her.
func _stand_boots() -> void:
	var gone: bool = did.get("boots_gone",false)
	_boots.visible = not did.get("left",false)
	_boots.position = MAT+Vector3(0,.0095,-.03) if gone else Vector3(.85,FLOOR,-.17)
	_boots.rotation.y = PI if gone else 0.				# heels to the wall, as he always did
	_wet_mat.visible = gone


func _write_chart() -> void:
	_pages[0].visible = side==0
	_pages[1].visible = side==1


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
			level(_mutter,6. if did.get("lifted",false) else 0.)
		"house_boots":
			did.told = true
			night.say("house_open")
		"house_open":
			_come_out()


## Out of the receiver and out of the player's own radio in the same instant.
func _right_here() -> void:
	did.both = true
	voice("house_both",eye()+Vector3(0,-.45,0),"radio")
	night.say("house_both")


func _come_out() -> void:
	if did.get("open",false): return
	_true("open")
	play("bolt",_door.position+Vector3(0,1.2,.7))
	_free(_bolted,true)
	play("door",_door.position+Vector3(0,1.,.4))
	_line_over()
	create_tween().tween_property(_door,"rotation:y",1.45,1.8).set_delay(.7)
	_alice.visible = true
	along = 0.
	_set_alice()
	mouth("local",_alice.position+Vector3(0,1.35,0))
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
		mouth("local",_alice.position+Vector3(0,1.35,0))
	# Her back is all that is ever seen of her. She turns as slowly as whoever walks round her.
	var off := _alice.position-at
	if Vector2(off.x,off.z).length()>.05:
		var want := atan2(-off.x,-off.z)
		if not _seen(_alice.position+Vector3(0,.9,0)): _alice.rotation.y = want
		else: _alice.rotation.y = rotate_toward(_alice.rotation.y,want,dt*2.2)


func _seen(point: Vector3, narrow := .45) -> bool:
	var ahead: Vector3 = -player.camera.global_basis.z
	return ahead.dot((point-eye()).normalized())>narrow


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
	_sort(at)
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
	_swayed += dt
	_hanging.rotation.x = .16*exp(-_swayed/14.)*sin(_swayed*3.7)+.012*sin(_swayed*.9)
	_hanging.rotation.y = .5*sin(_swayed*.43)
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
	if did.get("open",false):
		_down(at,dt)
	if at.distance_to(_still_at)>.4:
		_still_at = at
		_still = 0.
	_still += dt
	if _still>60.:
		_still = 0.
		_nudge()


## What is behind walls is not drawn: the truck from indoors, the rooms from the road.
func _sort(at: Vector3) -> void:
	var indoors := at.z<.1 and at.z>-7.95 and at.x>-3. and at.x<1.9
	_truck.visible = not indoors and (at.z>-7.9 or at.x>2.7)
	var door := indoors or at.z<-7.9 and at.x<4.2
	if _things.icebox.visible!=door:
		for title in IN_KITCHEN: _things[title].visible = door
	if _things.sofa.visible!=indoors:
		for title in BEYOND: _things[title].visible = indoors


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
		# He has put them back where they belong. Nobody was down here.
		did.boots_gone = true
		_stand_boots()
		night.tell("boots_gone")
	var mat := Vector2(at.x-MAT.x,at.z-MAT.z).length()
	var sees := at.z<-4.7 and mat<4. and _seen(MAT+Vector3(0,.2,0),.86)
	if did.get("boots_gone",false) and not night.has("house_done") and at.y<1. and at.x>-1.75 and (sees or at.z<-6.6) and not night.busy():
		night.board("alice")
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
