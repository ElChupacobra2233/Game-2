extends Node
## The eye rests on the desk, so the yard behind the glass is out of focus.
## Look out and it comes sharp, and the water on the pane goes soft instead.
##
## A second camera with the same view draws the yard, and two sheets just
## outside the panes show its picture. The main camera leaves the yard out,
## so nothing is drawn twice.

const YARD := 2
const GLASS := 2048	# The panes. The main view and the service monitor see them.
const SHEET := 4096	# The picture of the yard. Only the main view sees it.
const BLIND := 8192	# Keeps the second camera from shading what walls hide.
const IRIS := .012	# Width of the pupil in metres. It is dark in here.
const NEAREST := .55
const ROOM := AABB(Vector3(-3.7,0.,-1.7),Vector3(7.4,2.85,5.7))
const SETTLE := .13	# The eye takes about four of these to refocus.
const ROWS := 1200.	# More than this is lost behind a wet window.

var view: SubViewport
var lens: Camera3D
var allowed := true
var active := false
var beyond := 0.	# 1 while the eye looks out through the glass.
var power := 0.		# What it is focused on, in dioptres. 0 is the horizon.
var _panes: Array = []
var _sheets: Array[ShaderMaterial] = []
var _blinds: Array[MeshInstance3D] = []
var _held: Camera3D
var _in_frame: Callable

## in_frame tells whether the camera can see a pane.
func bind(panes: Array[MeshInstance3D], in_frame: Callable) -> void:
	name = "Focus"
	_in_frame = in_frame
	# Follow the camera after everything that can move it.
	process_priority = 905
	for pane in panes:
		pane.layers = GLASS
		_panes.append(pane)
	if DisplayServer.get_name()=="headless": return
	view = SubViewport.new()
	view.name = "Yard"
	view.size = Vector2i(16,9)
	view.use_hdr_2d = true
	view.gui_disable_input = true
	view.canvas_cull_mask = 0
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# Without a shadow tile of its own this view loses its solid objects.
	view.positional_shadow_atlas_size = 256
	for i in 4: view.set_positional_shadow_atlas_quadrant_subdiv(i,2 if i==0 else 0)
	add_child(view)
	lens = Camera3D.new()
	lens.name = "Same eye"
	lens.cull_mask = YARD|BLIND
	lens.current = true
	view.add_child(lens)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	black.disable_fog = true
	for pane in panes:
		var stock := ShaderMaterial.new()
		stock.shader = preload("res://storm/focus.gdshader")
		stock.set_shader_parameter("yard",view.get_texture())
		_sheets.append(stock)
		var size: Vector2 = pane.mesh.size
		var sheet := _part(pane,"Yard in the pane",QuadMesh.new(),stock,SHEET)
		sheet.mesh.size = size+Vector2.ONE*.03
		sheet.position.z = -.012
		var frame := _part(pane,"Behind the wall",_surround(pane.transform,size*.5+Vector2.ONE*.16),black,BLIND)
		frame.position.z = -.02
		_blinds.append(sheet)
		_blinds.append(frame)

func _part(pane: Node3D, label: String, mesh: Mesh, material: Material, layer: int) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = mesh
	item.material_override = material
	item.layers = layer
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.visible = false
	pane.add_child(item)
	return item

## The wall round the opening, in the plane of the pane. It ends where the
## room does, or it would stand across the view from the other window.
static func _surround(pane: Transform3D, half: Vector2) -> ArrayMesh:
	var room := pane.affine_inverse()*ROOM
	var low := Vector2(room.position.x,room.position.y)
	var high := Vector2(room.end.x,room.end.y)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in [[Vector2(low.x,half.y),high],[low,Vector2(high.x,-half.y)],
			[Vector2(low.x,-half.y),Vector2(-half.x,half.y)],[Vector2(half.x,-half.y),Vector2(high.x,half.y)]]:
		var a: Vector2 = part[0]
		var b: Vector2 = part[1]
		for p: Vector2 in [a,Vector2(a.x,b.y),b,a,b,Vector2(b.x,a.y)]: tool.add_vertex(Vector3(p.x,p.y,0.))
	return tool.commit()

func _process(delta: float) -> void:
	if view: follow(get_viewport().get_camera_3d(),delta)

func follow(eye: Camera3D, delta: float) -> void:
	var seen: bool = allowed and eye!=null and eye.is_inside_tree() and _in_frame.call()
	if seen!=active or (seen and _held!=eye): _show(seen,eye)
	if not seen: return
	eye.cull_mask &= ~(YARD|BLIND)
	var aim := sight(eye)
	var ease_ := 1.-exp(-delta/SETTLE) if delta>0. else 1.
	power = lerpf(power,aim,ease_)
	beyond = lerpf(beyond,1. if aim<=0. else 0.,ease_)
	var window: Viewport = eye.get_viewport()
	var real := pixels(window)*window.scaling_3d_scale
	var size := Vector2i((real*minf(1.,ROWS/real.y)).max(Vector2(64.,64.)).round())
	if view.size!=size: view.size = size
	if view.msaa_3d!=window.msaa_3d: view.msaa_3d = window.msaa_3d
	lens.global_transform = eye.global_transform
	lens.fov = eye.fov
	lens.near = eye.near
	lens.far = eye.far
	lens.keep_aspect = eye.keep_aspect
	lens.h_offset = eye.h_offset
	lens.v_offset = eye.v_offset
	var iris := .25*IRIS*power/tan(deg_to_rad(eye.fov)*.5)
	for stock in _sheets: stock.set_shader_parameter("iris",iris)
	for pane in _panes: pane.material_override.set_shader_parameter("beyond",beyond)

func _show(on: bool, eye: Camera3D) -> void:
	# A camera that is no longer in use gets the yard back.
	if is_instance_valid(_held) and (not on or _held!=eye): _held.cull_mask |= YARD
	_held = eye if on else null
	active = on
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	for part in _blinds: part.visible = on
	if on:
		_stock(eye)
		power = sight(eye)
		beyond = 1. if power<=0. else 0.
	else:
		for pane in _panes: pane.material_override.set_shader_parameter("beyond",0.)

## The yard takes the light and the fog of the station. Exposure, bloom and
## film response come later, once, with the rest of the picture.
func _stock(eye: Camera3D) -> void:
	if lens.environment!=null: return
	var source := eye.get_world_3d().environment
	if source==null: return
	var plain: Environment = source.duplicate()
	plain.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	plain.tonemap_exposure = 1.
	# Glow stays on without a level to show. The engine then blends rain and
	# mist in the same linear buffer that the main picture uses.
	for level in 7: plain.set_glow_level(level,0.)
	plain.glow_intensity = 0.
	plain.glow_bloom = 0.
	plain.adjustment_enabled = false
	lens.environment = plain

## The size at which a viewport really draws. Its texture and its visible rect
## both answer in the units of the menu.
static func pixels(window: Viewport) -> Vector2:
	return window.get_visible_rect().size*window.get_stretch_transform().get_scale()

## Dioptres of whatever the eye is resting on. A window counts as the horizon.
static func sight(eye: Camera3D) -> float:
	var from := eye.global_position
	var query := PhysicsRayQueryParameters3D.create(from,from-eye.global_basis.z*9.)
	query.collide_with_areas = true
	var hit := eye.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or str(hit.collider.get_meta("action",""))=="window": return 0.
	return 1./maxf(NEAREST,from.distance_to(hit.position))
