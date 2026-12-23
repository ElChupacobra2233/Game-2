extends Node3D
## The cord board of twelve positions and what lies on it. Only the seventh has
## light. The models come from tools/town/exchange/board_set.py.

const Stocks := preload("res://town/exchange/stocks.gd")
const CHILD := 6
const WEST := 2.6
const POSITION := .56
const FACE := -4.95
const SHELF := .78
const TOP := 1.32
const DEEP := .47
const MIDDLE := 6.24	# Of the seventh position.
const SEAT := Vector3(MIDDLE,0.,-4.1)
const HEADSET := Vector3(MIDDLE-.185,SHELF,FACE+.33)
const SHEET := Vector3(MIDDLE+.125,SHELF+.0015,FACE+.312)
const PHOTO := Vector3(MIDDLE+.135,SHELF+.0008,FACE+.300)
const ASIDE := Vector3(.225,.0,.012)	# Where the sheet goes once it was read.
const KEY := Vector3(MIDDLE+.215,1.262,FACE+.0145)
const CUT := Vector3(MIDDLE-.262,1.262,FACE+.016)
const HOLE := Vector3(MIDDLE+.024,SHELF+.004,FACE+.068)	# Where the cord in use comes up.
const RESTING := .073	# Of that, the length of plug and tip.

var place
var child_done := false
var jacks: Array[Vector3] = []
var _models := {}
var _lamps: Array[MeshInstance3D] = []
var _glow: StandardMaterial3D
var _cord: MeshInstance3D
var _plug: Node3D
var _head: Node3D
var _cut: Node3D
var _names: Array[Node3D] = []	# In pencil, beside the lamps.
var _sheet: Node3D
var _photo: Node3D
var _key: Node3D
var _nudged := {}
var _time := 0.
var _out := 0.		# How far the plug has come, 0 in the shelf, 1 in the jack.
var _last := 0

func jack(index: int) -> Vector3: return jacks[index]

func build(owner_) -> void:
	place = owner_
	var still := []	# What never moves.
	_models = Stocks.open("res://town/exchange/board.glb")
	for each in JSON.parse_string(FileAccess.get_file_as_string("res://town/exchange/jacks.json")).jacks:
		jacks.append(Vector3(each[0],each[1],each[2]))
	for i in 12:
		_stand(still,"lit" if i==CHILD else "bay%d" % ((i*2+i/3)%3),Vector3(WEST+POSITION*(i+.5),0.,FACE))
	_stand(still,"ends",Vector3(0.,0.,FACE))
	_stand(still,"backdoor",Vector3(WEST+POSITION*7.+.02,0.,FACE-.335))
	_stand(still,"rose",KEY)
	_stand(still,"lamp",Vector3(MIDDLE,2.05,-4.45))
	_stand(still,"bulb",Vector3(MIDDLE,2.05,-4.45))
	_stand(still,"leavings",Vector3(MIDDLE,SHELF,FACE))
	_chairs(still)
	Stocks.merge(self,still)
	var length := POSITION*12.+.05
	place._hit(self,Vector3(5.96,TOP*.5,FACE-.15),Vector3(length,TOP,.3))
	place._hit(self,Vector3(5.96,SHELF-.09,FACE+.235),Vector3(length,.18,DEEP))
	place._hit(self,Vector3(5.96,.35,FACE+.08),Vector3(length,.7,.16))
	_lights()
	_plug = place._at(self,HOLE,0.,true)
	_make_plug()
	_cord = MeshInstance3D.new()
	_cord.material_override = Stocks.material("wine")
	add_child(_cord)
	_head = _moving("headset",HEADSET,Vector3(.24,.07,.24),"headset",Vector3(0.,.02,0.))
	_key = _moving("key",KEY,Vector3(.055,.06,.07),"valley_key",Vector3(0.,0.,.03))
	place._soft(self,KEY+Vector3(-.09,0.,0.),Vector3(.11,.06,.02),"plate")
	_cut = _moving("cut",CUT,Vector3(.045,.22,.05),"cut_cord",Vector3(0.,-.09,.02))
	_sheet = _leaf("sheet",SHEET,Vector2(.216,.279))
	_photo = _leaf("photo65",PHOTO,Vector2(.203,.152))
	_plate()
	_pencil()

func _stand(still: Array, title: String, at: Vector3, yaw := 0.) -> void:
	still.append([_models[title],Transform3D(Basis(Vector3.UP,yaw),at)])

func _place(title: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = title.capitalize()
	node.position = at
	add_child(node)
	Stocks.put(node,_models[title])
	return node

func _moving(title: String, at: Vector3, size: Vector3, action: String, middle: Vector3) -> Node3D:
	var node := _place(title,at)
	place._soft(node,middle,size,action)
	return node

## Eleven stand where eleven women have pushed them. One was pushed back.
func _chairs(still: Array) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 1965
	for i in 12:
		var at := Vector3(WEST+POSITION*(i+.5)+dice.randf_range(-.02,.02),0.,-4.12+dice.randf_range(-.015,.02))
		var yaw := dice.randf_range(-7.,7.)
		if i==CHILD:
			at = Vector3(6.72,0.,-3.30)
			yaw = -128.
		elif i in [0,9]: continue
		_stand(still,"chair",at,deg_to_rad(yaw))
		place._hit(self,at+Vector3(0.,.42,.02),Vector3(.36,.84,.36))

func _lights() -> void:
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color("ffd08a")
	_glow.emission_enabled = true
	_glow.emission = Color("ffb45a")
	_glow.emission_energy_multiplier = 5.
	var cap := SphereMesh.new()
	cap.radius = .0046
	cap.height = .0075
	cap.radial_segments = 10
	cap.rings = 5
	for i in 7:
		var lamp_ := MeshInstance3D.new()
		lamp_.mesh = cap
		lamp_.material_override = _glow
		lamp_.position = jacks[i]+Vector3(0.,.0165,.0015)
		add_child(lamp_)
		_lamps.append(lamp_)
		place._soft(self,jacks[i]+Vector3(0.,.008,.008),Vector3(.046,.048,.03),"jack_%d" % (i+1))
		place.named("jack_%d" % (i+1),"DISPATCH" if i==CHILD else "Lamp")

func _make_plug() -> void:
	var parts := [["phenol",[[0.,.0],[.0062,.0],[.0062,.003],[.0053,.006],[.0053,.037],[.0046,.041],[.003,.0412]]],
		["brass",[[.0033,.040],[.0033,.058],[.0024,.0586],[.0024,.0602],[.0033,.0612],[.0022,.0668],[0.,.0684]]]]
	for part in parts:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(0)
		tool.set_color(Color.WHITE)
		for i in 12:
			var a := TAU*i/12.
			var b := TAU*(i+1)/12.
			for j in part[1].size()-1:
				var low: Array = part[1][j]
				var high: Array = part[1][j+1]
				var quad := [Vector3(sin(a)*low[0],low[1],cos(a)*low[0]),Vector3(sin(b)*low[0],low[1],cos(b)*low[0]),
					Vector3(sin(b)*high[0],high[1],cos(b)*high[0]),Vector3(sin(a)*high[0],high[1],cos(a)*high[0])]
				for k in [0,2,1,0,3,2]: tool.add_vertex(quad[k])
		tool.generate_normals()
		var item := MeshInstance3D.new()
		item.mesh = tool.commit()
		item.material_override = Stocks.material(part[0])
		_plug.add_child(item)

func _leaf(id: String, at: Vector3, size: Vector2) -> Node3D:
	var node: Node3D = place._at(self,at,0.,true)
	node.rotation.x = -PI/2.
	var path := "res://town/exchange/papers/%s.png" % {"sheet":"sheet65","photo65":"bunkhouse"}[id]
	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	face.mesh = quad
	var stock := StandardMaterial3D.new()
	stock.roughness = .9 if id=="sheet" else .32
	stock.cull_mode = BaseMaterial3D.CULL_DISABLED
	if ResourceLoader.exists(path): stock.albedo_texture = load(path)
	stock.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	face.material_override = stock
	node.add_child(face)
	place._soft(node,Vector3.ZERO,Vector3(size.x,size.y,.012),id)
	return node

## The player's own pencil on the strip over the lamp.
func _pencil() -> void:
	var words := {"tomas":"Ríos","pete":"Ames","wesley":"Du","joe":"Lim","manny":"Romero","glen":"Yates"}
	for i in CHILD:
		var word := Label3D.new()
		word.text = words[place.CALLERS[i]]
		word.pixel_size = .00016
		word.font_size = 64
		word.outline_size = 0
		word.modulate = Color("2b2a2c")
		var side := MIDDLE+(.125 if jacks[i].x>MIDDLE else -.125)
		word.position = Vector3(clampf(jacks[i].x,side-.090,side+.090),jacks[i].y+.0318,jacks[i].z-.0005)
		add_child(word)
		_names.append(word)

func _plate() -> void:
	var label := Label3D.new()
	label.text = "ALL VALLEY\nNOT WHILE A LINE IS HELD.\nCLEAR IN ORDER RECEIVED."
	label.pixel_size = .0003
	label.font_size = 24
	label.modulate = Color("d9cda5")
	label.outline_size = 0
	label.position = KEY+Vector3(-.09,0.,.002)
	add_child(label)

## Something that wants to be looked at moves for a moment.
func nudge(what: String) -> void: _nudged[what] = 1.6

func frame(dt: float) -> void:
	_time += dt
	for what in _nudged.keys():
		_nudged[what] -= dt
		if _nudged[what]<=0.: _nudged.erase(what)
	_follow_cord(dt)
	_head.rotation.y = sin(_time*19.)*.05*float(_nudged.has("headset"))
	_key.rotation.z = lerp_angle(_key.rotation.z,-PI*.5 if place.turned else sin(_time*24.)*.05*float(_nudged.has("key")),minf(1.,dt*9.))
	_follow(_sheet,"sheet",SHEET+(ASIDE if place.aside else Vector3.ZERO),.07 if place.aside else -.03,dt)
	_follow(_photo,"photo65",PHOTO,.02,dt)
	var goal := 1. if place.plugged>=0 else 0.
	if place.plugged>=0 and place.plugged!=_last:
		_last = place.plugged
		_out = 0.
	if _out!=goal:
		_out = move_toward(_out,goal,dt*(3.4 if goal>_out else 2.2))
		_draw_cord()
	_burn()

## A paper in use stands before the eyes and turns to them.
func _follow(node: Node3D, id: String, rest: Vector3, turn: float, dt: float) -> void:
	var goal := Transform3D(Basis(Vector3.UP,turn)*Basis(Vector3.RIGHT,-PI/2.),rest)
	if place.held==id:
		var view: Basis = place.global_basis.inverse()*place.player.camera.global_basis
		goal = Transform3D(view*Basis(Vector3.RIGHT,-.12),place.eye()-view.z*(.33 if id=="sheet" else .27)-view.y*.012)
	if node.transform.is_equal_approx(goal): return
	node.transform = node.transform.interpolate_with(goal,1.-exp(-dt*11.))

## The cord marked 0009 comes off a hand long, painted over at the end. Whoever
## lays it down leaves it on the shelf.
func _follow_cord(dt: float) -> void:
	if not place.torn: return
	var goal := Transform3D(Basis(Vector3.UP,1.2)*Basis(Vector3.RIGHT,-PI/2.),Vector3(MIDDLE-.21,SHELF+.012,FACE+.17))
	if place.held=="cord":
		var view: Basis = place.global_basis.inverse()*place.player.camera.global_basis
		goal = Transform3D(view*Basis(Vector3.BACK,-.9),place.eye()-view.z*.30+view.x*-.07+view.y*.03)
	if not _cut.transform.is_equal_approx(goal): _cut.transform = _cut.transform.interpolate_with(goal,1.-exp(-dt*9.))

func _burn() -> void:
	for i in 7:
		var lit: bool = place.ringing and not child_done if i==CHILD else not place._gone(i)
		# The lamp of whoever is on the cord is out until the cord is pulled.
		if place.plugged==i: lit = false
		if i==CHILD: lit = lit and fmod(_time,1.1)<.8
		_lamps[i].visible = lit

## From its hole in the shelf the cord hangs in a bow to the plug.
func _draw_cord() -> void:
	var there := jacks[_last]
	var t := smoothstep(0.,1.,_out)
	# Up out of the shelf, over in a bow, and level into the jack.
	var tip_there := there+Vector3(0.,0.,.047)
	var at := HOLE.lerp(tip_there,t)+Vector3(0.,.06,.10)*sin(t*PI)
	var way := Vector3.UP.slerp(Vector3.FORWARD,smoothstep(.1,.8,t))
	_plug.position = at
	_plug.basis = Basis(Quaternion(Vector3.UP,way))
	_cord.visible = t>.01
	if not _cord.visible: return
	var from := HOLE+Vector3(0.,-.01,0.)
	var b := from+Vector3(0.,.10*t,.03*t)
	var c := at-way*.11*t+Vector3(0.,-.05*t,0.)
	var path := PackedVector3Array()
	for i in 19:
		var u := i/18.
		path.append(from.bezier_interpolate(b,c,at,u))
	_cord.mesh = _tube(path,.0032)

func _tube(path: PackedVector3Array, radius: float) -> ArrayMesh:
	const SIDES := 8
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var index := PackedInt32Array()
	for i in path.size():
		var way := (path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		var x := way.cross(Vector3.RIGHT).normalized()
		var y := x.cross(way)
		for j in SIDES+1:
			var n := x*cos(TAU*j/SIDES)+y*sin(TAU*j/SIDES)
			points.append(path[i]+n*radius)
			normals.append(n)
			colours.append(Color.WHITE)
			if i and j:
				var k := points.size()-1
				index.append_array([k,k-1,k-SIDES-1,k-1,k-SIDES-2,k-SIDES-1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func show_state() -> void:
	_head.visible = not place.headset
	for i in CHILD: _names[i].visible = place.pencilled&(1<<i)>0
	if _cord and not _cord.mesh:
		_out = 0.
		_draw_cord()
	_burn()
