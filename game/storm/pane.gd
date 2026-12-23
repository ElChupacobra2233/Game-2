extends RefCounted
## An off-axis reflection camera sees exactly the rectangular window, from the
## reflected eye through the pane. Looking around at the same position costs no
## extra renders, and neither the camera nor the image feeds back into the glass.

# Physical fixtures and the real dispatch chair only. Never recurse
# through another screen or show either of the surveillance-only actors.
const ROOM := 1 | 32
## The south hall has its own light, and the lamps in ROOM must not reach it.
const HALL := preload("res://world/hall.gd").TRACED
## The iron frames in the north wall have sagged. Their glass faces a little to
## the west and to the floor. If it were plumb, the post in the middle would stand
## before the mirrored door of whoever sits at the desk.
const SAGGED := Vector3(-.0523,-.0270,1.)
const NORTH := Vector3(-.46,1.501,-1.7)
const LIGHTS := [Vector2(-2.08,-1.05),Vector2(-1.,.025),Vector2(.075,1.16)]
## Whoever has sat still for so long gets one finer picture. It costs nothing
## until she moves again, or until her eyes have got used to another light.
const REST := .35
const FINER := 3
const ADAPTED := [1.6,3.6,7.]

var view: SubViewport
var lens: Camera3D
var glass: ShaderMaterial
var center: Vector3
var normal: Vector3
var plumb: Vector3	# The way the glass itself faces.
var side: Vector3
var width: float
var height: float
var eye := Vector3.INF
var _timer := .0
var _dirty := true
var active := false
var in_frame := false
var captures := 0
var quality := 0
var rested := false	# The picture is the fine one.
var _still := .0
var _at := Vector3.INF
var _lately := INF	# Since the light changed.
var _last_light := -1.

func _init(host: Node3D, surface: MeshInstance3D, span: float) -> void:
	center = surface.global_position
	normal = surface.global_basis.z
	side = -surface.global_basis.x
	plumb = SAGGED.normalized() if normal.z>.9 else normal
	width = span
	height = surface.mesh.size.y
	glass = surface.material_override
	glass.set_shader_parameter("sheet_size",Vector2(width,height))
	glass.set_shader_parameter("plumb",plumb)
	if DisplayServer.get_name() == "headless":
		return
	view = SubViewport.new()
	view.name = "Return on " + surface.name
	_set_resolution(0)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.canvas_cull_mask = 0
	view.gui_disable_input = true
	# A lamp in the glass is as much brighter than the desk as it is indoors.
	view.use_hdr_2d = true
	# Compatibility rendering can drop opaque surfaces in a shadowless
	# secondary viewport when the main camera has a shadow-casting light.
	# Reserve a small tile for each key light. A cached image only refreshes after translation.
	view.positional_shadow_atlas_size = 256
	for i in range(4):
		view.set_positional_shadow_atlas_quadrant_subdiv(i,2 if i==0 else 0)
	host.add_child(view)
	lens = Camera3D.new()
	lens.name = "Room"
	lens.cull_mask = ROOM|HALL
	lens.current = true
	view.add_child(lens)
	glass.set_shader_parameter("room",view.get_texture())

## The light of the room without the film response, which comes once at the
## end. The other window only shows as a dark opening.
func _stock() -> void:
	if lens.environment: return
	var source := view.get_parent().get_world_3d().environment as Environment
	if not source: return
	lens.environment = preload("res://storm/focus.gd").plain(source)
	lens.environment.background_mode = Environment.BG_COLOR
	lens.environment.background_color = Color(.05,.06,.07)

## Only grow a visible return. A disabled or hidden pane neither allocates
## the larger target nor renders a stale corner of the station. Preserve
## the angular mesh budget when doubling linear resolution.
func _set_resolution(mode: int, fine := false) -> void:
	quality = clampi(mode,0,1)
	rested = fine
	if view:
		view.size = target_size(quality)*(FINER-quality if fine else 1)
		view.msaa_3d = Viewport.MSAA_2X if fine else Viewport.MSAA_4X
		view.mesh_lod_threshold = 2. if quality==1 else 1.
	_dirty = true

func target_size(mode: int) -> Vector2i:
	var rows := 192 if mode>=1 else 96
	return Vector2i(roundi(rows*width/height),rows)

## A same-camera restore can still have a different coat, chair or lamp.
## Do not present the old room between the reset and the next capture.
func invalidate() -> void:
	_dirty = true
	_last_light = -1.
	_lately = INF
	_timer = .0
	_at = Vector3.INF
	eye = Vector3.INF
	in_frame = false
	if view:
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if active:
		glass.set_shader_parameter("reflection",false)
		active = false

## Where a place in the room stands for whoever looks into the glass.
func twin(place: Vector3) -> Vector3:
	return place-2.*plumb*(place-center).dot(plumb)

## Whether an eye has a place in the south hall before it in the windows at the
## desk: past the posts, and through the door of the room.
static func shows(cam: Camera3D, place: Vector3) -> bool:
	if not cam: return false
	var n := SAGGED.normalized()
	var image := place-2.*n*(place-NORTH).dot(n)
	var eye := cam.global_position
	if eye.z<=NORTH.z or not cam.is_position_in_frustum(image): return false
	var on := eye.lerp(image,(NORTH.z-eye.z)/(image.z-eye.z))
	if absf(on.y-NORTH.y)>.55: return false
	var clear := false
	for light: Vector2 in LIGHTS: clear = clear or (on.x>light.x+.11 and on.x<light.y-.11)
	if not clear or eye.z>=4.: return clear
	var jamb := on.lerp(place,(4.-on.z)/(place.z-on.z))
	return absf(jamb.x)<.8 and jamb.y<2.2

func _seen(cam: Camera3D) -> bool:
	var p := cam.global_position
	var delta := p-center
	if delta.dot(normal)<.064 or p.z>5.6 or p.x>3.78 or p.z < -1.68 or p.x < -3.68:
		return false
	# Near the glass, a long pane can straddle every individual plane
	# even when all four frustum corner rays point away from the wall.
	if cam.global_basis.z.dot(normal) < .0:
		var bounds := cam.get_viewport().get_visible_rect()
		var a := bounds.position
		var b := bounds.end
		if cam.project_ray_normal(a).dot(normal)>=.0 and cam.project_ray_normal(b).dot(normal)>=.0 and \
				cam.project_ray_normal(Vector2(a.x,b.y)).dot(normal)>=.0 and \
				cam.project_ray_normal(Vector2(b.x,a.y)).dot(normal)>=.0:
			return false
	# Project the whole pane onto each frustum plane. Checking only the
	# pane's centre or corners would miss close views through a side light.
	for plane in cam.get_frustum():
		var extent := absf(plane.normal.dot(side))*width*.5 + absf(plane.normal.y)*height*.5
		if plane.distance_to(center) > extent+.01:
			return false
	return true

func tick(cam: Camera3D, delta: float, mirrors: bool, room_light: float, busy: bool, detail := 0) -> bool:
	if not view:
		return false
	if not mirrors or not cam:
		if quality==1:
			_set_resolution(0)
		if active:
			glass.set_shader_parameter("reflection",false)
			active = false
		_dirty = true
		return false
	_timer += delta
	if busy or not in_frame:
		return false
	if quality!=detail:
		_set_resolution(detail)
	var p := cam.global_position
	# After a reset there is nothing on the glass yet. One picture will do, the finer.
	var first := _at==Vector3.INF
	_still = REST if first else _still+delta if _at.distance_squared_to(p)<.0001 else .0
	if first or _still==.0: _at = p
	var movement := eye.distance_squared_to(p)
	var refresh := .142 if quality==1 else .218
	var step2 := .0009 if quality==1 else .0036
	var used := _lately
	if _last_light!=room_light: _lately = .0 if _last_light>=.0 else INF
	else: _lately += delta
	for moment: float in ADAPTED: _dirty = _dirty or (used<moment and _lately>=moment and _lately<INF)
	var rest := _still>=REST
	if not _dirty and _last_light == room_light and movement < .36 and (
			_timer < refresh or movement < step2) and (rested or not rest):
		return false
	if rested!=rest: _set_resolution(quality,rest)
	_dirty = false
	_last_light = room_light
	_timer = .0
	_stock()
	eye = p
	lens.global_position = twin(eye)
	lens.look_at(lens.global_position+normal,Vector3.UP)
	var way := center-lens.global_position
	lens.set_frustum(height,Vector2(way.dot(side),way.y),way.dot(normal),24.)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	captures += 1
	glass.set_shader_parameter("capture_eye",eye)
	if not active:
		glass.set_shader_parameter("reflection",true)
		active = true
	return true
