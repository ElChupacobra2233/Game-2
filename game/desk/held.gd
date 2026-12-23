extends Node3D
## The open receiver at the operator's cheek, at the edge of sight.
##
## Look away from the desk with the line open and the eye settles on the far
## end of the hall. The receiver is then much too close to be sharp. A small
## camera of its own draws it, and a sheet across the lens spreads every
## highlight over the disc of an open pupil.

const Focus := preload("res://storm/focus.gd")
const ROWS := 300		# It is never sharp, so it needs few pixels.
const FIELD := 43.		# Its place on screen holds while the real view zooms.
const IRIS := .0115		# Radius of the disc in picture heights.
const PLUG := Vector3(-.138,-.0196,0.)	# In the receiver's own axes.
const PLACE := Vector3(.0635,-.0925,-.31)	# From the left edge of the frame.
const BESIDE := .098	# Clear of the menu's column.
const TALL := 1.12		# So close to the lens it draws out, and its cheek leaves the frame.
# A dark red keeps a quarter of its light in green and blue, or the film
# turns it into a flat red cut out of paper.
const COAT := Color(.200,.054,.045)
const LEAD := Color(.180,.044,.037)
# The local set. The desk lamp behind her would turn the ivory from
# lacquer.gdshader brown, so it is paler and greener here.
const IVORY := Vector3(.50,.53,.41)
const IVORY_LEAD := Vector3(.38,.37,.26)
# The window of the south door, the caged lantern, the desk lamp, the tubes.
const SOURCES: Array[Vector3] = [Vector3(-.03,1.52,7.97),Vector3(.792,1.700,6.600),Vector3(.485,1.103,-.149),Vector3(.62,2.83,.87)]

var view: SubViewport
var shown := 0.		# 0 while it is out of sight, 1 at the cheek.
var staged := false	# The title holds it there without a call.
var aside := 0.		# 1 while the menu stands where the receiver would be.
var soft := true	# The setting for depth of field.
var local := false	# The ivory one is there. Both come out of the same mould.
var hall: RefCounted	# world/hall.gd, for the light at the far end.
var _lens: Camera3D
var _rig: Node3D
var _sheet: MeshInstance3D
var _overlay: ShaderMaterial
var _finish: Array[ShaderMaterial] = []
var _scarlet: Array[Vector3] = []
var _last := Basis.IDENTITY
var _drag := Vector2.ZERO
var _clock := 0.

## handset is the receiver from the desk. Only its mesh is borrowed.
func bind(handset: MeshInstance3D, axis: Basis) -> void:
	name = "Held receiver"
	visible = false
	if DisplayServer.get_name()=="headless": return
	view = SubViewport.new()
	view.name = "At the cheek"
	view.size = Vector2i(ROWS*16/9,ROWS)
	view.own_world_3d = true
	view.transparent_bg = true
	view.use_hdr_2d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.gui_disable_input = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	_lens = Camera3D.new()
	_lens.fov = FIELD
	_lens.near = .05
	_lens.far = 2.
	var plain := Environment.new()
	plain.background_mode = Environment.BG_CLEAR_COLOR
	plain.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	plain.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	plain.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_lens.environment = plain
	view.add_child(_lens)
	_lens.make_current()
	_rig = Node3D.new()
	view.add_child(_rig)
	var body := MeshInstance3D.new()
	body.mesh = handset.mesh
	# Turn the plug end towards the middle of the view and let it hang.
	var pose := Basis.from_scale(Vector3(1.,TALL,1.))*Basis(Vector3.BACK,-.06)*Basis(Vector3.UP,PI+.40)*Basis(Vector3.RIGHT,-.07)
	body.transform = Transform3D(pose*axis.inverse(),-(pose*PLUG))
	_rig.add_child(body)
	for i in body.mesh.get_surface_count():
		var dull: bool = body.mesh.surface_get_material(i)!=null and body.mesh.surface_get_material(i).resource_name=="Rubber"
		body.set_surface_override_material(i,_stock(Color(.012,.011,.010) if dull else COAT,.34 if dull else .22))
	var cord := MeshInstance3D.new()
	cord.mesh = _coil()
	# One round glint to every turn, and dark red between them.
	cord.material_override = _stock(LEAD,.28)
	cord.material_override.set_shader_parameter("shine",Vector4(.10,.05,0.,5.2))
	cord.material_override.set_shader_parameter("haze",0.)
	cord.material_override.set_shader_parameter("wound",1.)
	cord.material_override.set_shader_parameter("tint",Vector3(1.,.66,.63))
	_rig.add_child(cord)
	_sheet = MeshInstance3D.new()
	_sheet.name = "Across the lens"
	_sheet.mesh = QuadMesh.new()
	_overlay = ShaderMaterial.new()
	_overlay.shader = preload("res://desk/held_view.gdshader")
	_overlay.render_priority = 120
	_overlay.set_shader_parameter("picture",view.get_texture())
	_sheet.material_override = _overlay
	_sheet.layers = Focus.SHEET
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sheet)

func _stock(colour: Color, grit: float) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = preload("res://desk/held.gdshader")
	made.set_shader_parameter("coat",Vector3(colour.r,colour.g,colour.b))
	made.set_shader_parameter("grit",grit)
	_finish.append(made)
	return made

## Only one of them can be there, so they change while it is out of sight.
func lend(ivory: bool) -> void:
	if ivory==local: return
	local = ivory
	if _scarlet.is_empty():
		for m in _finish: _scarlet.append(m.get_shader_parameter("coat"))
	for i in _finish.size():
		var coat := _scarlet[i]
		# The black rubber round the caps is the same on both.
		if local and coat.x>.05: coat = IVORY_LEAD if i==_finish.size()-1 else IVORY
		_finish[i].set_shader_parameter("coat",coat)

## The lead leaves the plug towards the operator's feet, wound tightly.
static func _coil() -> ArrayMesh:
	const TURNS := 32
	const STEPS := 18
	const SIDES := 9
	var guide := Curve3D.new()
	guide.bake_interval = .004
	guide.add_point(Vector3.ZERO,Vector3.ZERO,Vector3(.022,-.003,.004))
	guide.add_point(Vector3(.105,-.052,.014),Vector3(-.040,.012,-.003),Vector3(.040,-.021,.004))
	guide.add_point(Vector3(.205,-.170,.05),Vector3(-.03,.05,-.01),Vector3(.03,-.05,.01))
	var span := guide.get_baked_length()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := TURNS*STEPS
	# Some turns hang open, others still hold together, and past the elbow
	# the rubber has turned over and winds the other way.
	var laid := func(at: float) -> float:
		var run := at*1.093-.0085*(1.+tanh((at-.17)/.022))-.026*(1.+tanh((at-.41)/.034))-.012*(1.+tanh((at-.83)/.03))
		return run*TURNS
	var crossing: float = laid.call(.60)
	for i in rings+1:
		var t := float(i)/rings
		var ring := func(at: float) -> Vector3:
			var pose := guide.sample_baked_with_rotation(span*at,true)
			var open := smoothstep(.0,.05,at)
			var x: float = laid.call(at)-crossing
			var a := TAU*(crossing-sqrt(x*x+6.))
			var size := .95+.05*sin(31.*at)-.17*exp(-x*x/5.)
			return pose.origin+pose.basis*Vector3(cos(a),sin(a),0.)*.0057*size*open
		var here: Vector3 = ring.call(t)
		var along: Vector3 = (ring.call(minf(1.,t+.0004))-ring.call(maxf(0.,t-.0004))).normalized()
		var out := along.cross(Vector3.UP).normalized()
		var up := out.cross(along)
		var away: Vector3 = (here-guide.sample_baked(span*t,true)).normalized()
		for j in SIDES:
			var a := TAU*j/SIDES
			var n := out*cos(a)+up*sin(a)
			tool.set_normal(n)
			tool.set_uv(Vector2(n.dot(away),0.))
			tool.add_vertex(here+n*.0026)
	for i in rings:
		for j in SIDES:
			var a := i*SIDES+j
			var b := i*SIDES+(j+1)%SIDES
			for k in [a,b,a+SIDES,b,b+SIDES,a+SIDES]: tool.add_index(k)
	return tool.commit()

func follow(eye: Camera3D, wanted: bool, sway: float, delta: float) -> void:
	shown = move_toward(shown,1. if wanted else 0.,delta*2.1)
	var on := shown>0. and eye!=null
	if visible!=on:
		visible = on
		if on: _last = eye.global_basis
		if view: view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on or not view: return
	var frame := Focus.pixels(eye.get_viewport())
	var rows := ROWS if soft else clampi(roundi(frame.y),ROWS,1080)
	var size := Vector2i(roundi(rows*frame.x/frame.y),rows)
	if view.size!=size: view.size = size
	_overlay.set_shader_parameter("iris",IRIS if soft else 0.)
	_overlay.set_shader_parameter("region",Vector2(.46+.16*aside,.50))
	# It trails a turn of the head by a finger's width.
	var turned := _last.inverse()*eye.global_basis
	_last = eye.global_basis
	# The shader pins it to the lens. This only keeps it from being culled.
	_sheet.global_position = eye.global_position-eye.global_basis.z*.5
	var rate := Vector2(-turned.z.x,-turned.z.y)/maxf(delta,.001)
	_drag = _drag.lerp((rate*.012).limit_length(.03)*sway,1.-exp(-9.*delta))
	_clock = fmod(_clock+delta,TAU*40.)
	var ease_ := 1.-smoothstep(0.,1.,shown)
	var edge := -tan(deg_to_rad(FIELD)*.5)*frame.x/frame.y*absf(PLACE.z)
	_rig.position = Vector3(edge+PLACE.x+BESIDE*aside-_drag.x-.15*ease_,PLACE.y-_drag.y-.13*ease_+.0016*sway*sin(_clock*1.75),PLACE.z)
	_rig.rotation = Vector3(0.,0.,.012*sway*sin(_clock*.6)+1.2*_drag.x+.35*ease_)
	var ray: Array[Vector3] = []
	for source in SOURCES: ray.append(((source-eye.global_position)*eye.global_basis).normalized())
	for m in _finish: m.set_shader_parameter("toward",ray)
	# The lead hangs lower than the lamps, so every turn has its light on top.
	var above := ray.duplicate()
	above[3] = Vector3(.16,.93,.33).normalized()
	_finish.back().set_shader_parameter("toward",above)
	for m in _finish:
		m.set_shader_parameter("power",hall.sources if hall else Vector4.ONE)
