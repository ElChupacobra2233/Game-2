extends Node3D
## The cord board of twelve positions and what lies on it. Only the seventh has
## light. The models come from tools/town/exchange/set.py.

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
## The chair at her left hand. Eleven women have pushed theirs in. While she listens to the last
## lamp and does not see it, this one comes out a little and turns to her. Nobody speaks of it.
var _chair: Node3D
var _chair_body: Node3D
var _chair_rest: Transform3D
var _taken := false
var _nudged := {}
var _time := 0.
var _out := 0.		# How far the plug has come, 0 in the shelf, 1 in the jack.
var _last := 0

func jack(index: int) -> Vector3: return jacks[index]

func build(owner_) -> void:
	place = owner_
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://town/exchange/jacks.json"))
	for each in plan.jacks: jacks.append(Vector3(each[0],each[1],each[2]))
	_chair = _part("chair5")
	for each in plan.chairs:
		var body: Node3D = place._hit(self,Vector3(each[0],.42,each[1]-.03),Vector3(.26,.84,.28))
		if absf(each[0]-_chair.position.x)<.01: _chair_body = body
	_chair_rest = _chair.transform
	var length := POSITION*12.+.05
	place._hit(self,Vector3(5.96,TOP*.5,FACE-.15),Vector3(length,TOP,.3))
	place._hit(self,Vector3(5.96,SHELF-.09,FACE+.235),Vector3(length,.18,DEEP))
	place._hit(self,Vector3(5.96,.35,FACE+.08),Vector3(length,.7,.16))
	_lights()
	_plug = _part("plug")
	_cord = MeshInstance3D.new()
	_cord.material_override = _loose({"kind":"part"})
	add_child(_cord)
	_head = _moving("headset",HEADSET,Vector3(.24,.07,.24),"headset",Vector3(0.,.02,0.))
	_shade_of_head()
	_key = _moving("key",KEY,Vector3(.055,.06,.07),"valley_key",Vector3(0.,0.,.03))
	place._soft(self,KEY+Vector3(-.09,0.,0.),Vector3(.11,.06,.02),"plate")
	_cut = _moving("cut",CUT,Vector3(.045,.22,.05),"cut_cord",Vector3(0.,-.09,.02))
	_sheet = _leaf("sheet",SHEET,Vector2(.216,.279))
	_photo = _leaf("photo65",PHOTO,Vector2(.203,.152))
	for i in CHILD: _names.append(_part("pencil%d" % i))

	var fall := Gradient.new()
	fall.offsets = PackedFloat32Array([0.,.05,.14,.32,.62,1.])
	fall.colors = PackedColorArray([Color(1.,.78,.42),Color(.62,.36,.13),Color(.25,.13,.04),Color(.085,.041,.011),Color(.02,.009,.002),Color.BLACK])
	var round_ := GradientTexture2D.new()
	round_.gradient = fall
	round_.fill = GradientTexture2D.FILL_RADIAL
	round_.fill_from = Vector2(.5,.5)
	round_.fill_to = Vector2(1.,.5)
	round_.width = 256
	round_.height = 256
	# What the lamps throw on the board. By the time of the last one everything else is dark.
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shine.albedo_texture = round_
	var faint := shine.duplicate()
	faint.albedo_color = Color(.42,.42,.42)
	for i in 7:
		var halo := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE*(.44 if i==CHILD else .16)
		halo.mesh = quad
		halo.material_override = shine if i==CHILD else faint
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.position = Vector3(0.,0.,.0025)
		_lamps[i].add_child(halo)

## A part of the set that moves. It is traced where it lies.
func _part(title: String) -> Node3D: return place.set_.find_child(title,true,false)

func _loose(what: Dictionary) -> ShaderMaterial:
	var stock: ShaderMaterial = place.light.make("cord",what)
	stock.set_shader_parameter("place_loose",1.)
	return stock

## Its shade is a picture under it (tools/town/exchange/headset_shade.py) and goes when it goes.
func _shade_of_head() -> void:
	var shade := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(.32,.32)
	shade.mesh = quad
	shade.rotation.x = -PI/2.
	shade.position.y = .0006
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_texture = preload("res://town/exchange/papers/headset_shade.png")
	dark.albedo_color = Color(1.,1.,1.,.72)
	shade.material_override = dark
	shade.layers = place.LAYER
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(shade)

func _moving(title: String, _at: Vector3, size: Vector3, action: String, middle: Vector3) -> Node3D:
	var node := _part(title)
	place._soft(node,middle,size,action)
	return node

func _lights() -> void:
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color("ffd08a")
	_glow.emission_enabled = true
	_glow.emission = Color("ffb45a")
	_glow.emission_energy_multiplier = 1.7
	var cap := SphereMesh.new()
	cap.radius = .0046
	cap.height = .0075
	cap.radial_segments = 5
	cap.rings = 2
	for i in 7:
		var lamp_ := MeshInstance3D.new()
		lamp_.mesh = cap
		lamp_.material_override = _glow
		lamp_.position = jacks[i]+Vector3(0.,.0165,.0015)
		add_child(lamp_)
		_lamps.append(lamp_)
		place._soft(self,jacks[i]+Vector3(0.,.008,.008),Vector3(.046,.048,.03),"jack_%d" % (i+1))
		place.named("jack_%d" % (i+1),"DISPATCH" if i==CHILD else "Lamp")

func _leaf(id: String, at: Vector3, size: Vector2) -> Node3D:
	var node: Node3D = place._at(self,at,0.,true)
	node.rotation.x = -PI/2.
	var path := "res://town/exchange/papers/%s.png" % {"sheet":"sheet65","photo65":"bunkhouse"}[id]
	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	face.mesh = quad
	var stock := ShaderMaterial.new()
	stock.shader = load("res://town/exchange/paper.gdshader")
	stock.set_shader_parameter("rough",.9 if id=="sheet" else .30)
	if ResourceLoader.exists(path): stock.set_shader_parameter("page",load(path))
	place.light.materials.append(stock)
	place.light._tell(stock)
	stock.set_shader_parameter("place_loose",1.)
	face.material_override = stock
	node.add_child(face)
	place._soft(node,Vector3.ZERO,Vector3(size.x,size.y,.012),id)
	return node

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
	if place.ringing and not _taken and not _sees_chair(): _take_chair()

func _sees_chair() -> bool:
	var eye: Vector3 = place.eye()
	var ahead: Vector3 = -(place.global_basis.inverse()*place.player.camera.global_basis).z
	return ahead.angle_to(_chair.position+Vector3(0.,.55,0.)-eye)<1.25

func _take_chair() -> void:
	_taken = true
	_chair.transform = Transform3D(_chair_rest.basis*Basis(Vector3.UP,-1.02),_chair_rest.origin+Vector3(.03,0.,.17))
	if _chair_body: _chair_body.position += Vector3(.03,0.,.17)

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
	var stuff := PackedVector2Array()
	var index := PackedInt32Array()
	for i in path.size():
		var way := (path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		var x := way.cross(Vector3.RIGHT).normalized()
		var y := x.cross(way)
		for j in SIDES+1:
			var n := x*cos(TAU*j/SIDES)+y*sin(TAU*j/SIDES)
			points.append(path[i]+n*radius)
			normals.append(n)
			colours.append(Color("4a1511"))
			stuff.append(Vector2(.82,5.))
			if i and j:
				var k := points.size()-1
				index.append_array([k,k-1,k-SIDES-1,k-1,k-SIDES-2,k-SIDES-1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = stuff
	arrays[Mesh.ARRAY_TEX_UV2] = stuff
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
