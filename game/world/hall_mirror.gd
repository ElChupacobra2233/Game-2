extends Node
## Water on the tiles shows the hall itself. A second camera, mirrored below
## the floor, draws the traced surfaces and the glass in the door. Its image
## keeps values above white, so a wet tile can return the storm at full
## strength. Nothing is drawn while no wet tile is in sight.

const FLOOR := Rect2(-.89,4.,1.78,4.)
const REACH := 9.5
# Water that is not quite level looks this much higher or lower, in degrees.
const LEAN := 22.

var view: SubViewport
var lens: Camera3D
var materials: Array = []
var allowed := true
var fine := false
var active := false
var _walked := -1
var _laned := -1

func bind(users: Array, mask: int) -> void:
	name = "Wet floor"
	materials = users
	# Follow the camera after everything that can move it.
	process_priority = 900
	if DisplayServer.get_name()=="headless": return
	view = SubViewport.new()
	view.name = "Below the tiles"
	view.size = Vector2i(16,9)
	view.use_hdr_2d = true
	view.gui_disable_input = true
	view.canvas_cull_mask = 0
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# The torch needs a shadow tile here too, or solids drop out of the image.
	view.positional_shadow_atlas_size = 512
	for i in 4: view.set_positional_shadow_atlas_quadrant_subdiv(i,2 if i==0 else 0)
	add_child(view)
	var plain := Environment.new()
	plain.background_mode = Environment.BG_COLOR
	plain.background_color = Color.BLACK
	plain.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	plain.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	plain.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	lens = Camera3D.new()
	lens.name = "Mirrored eye"
	lens.cull_mask = mask
	lens.environment = plain
	lens.current = true
	view.add_child(lens)
	for m in materials: m.set_shader_parameter("hall_below",view.get_texture())

## Boots leave more than their prints: the film runs together round them. At the
## title it lies there before anybody has come in.
func track(walked: bool, before := false) -> void:
	if int(walked or before)!=_laned:
		_laned = int(walked or before)
		for m in materials: m.set_shader_parameter("laned",float(_laned))
	if int(walked)==_walked: return
	_walked = int(walked)
	for m in materials: m.set_shader_parameter("tracked",float(walked))

func _process(_delta: float) -> void:
	if view: follow(get_viewport().get_camera_3d())

func follow(eye: Camera3D) -> void:
	# Nobody sees it while the main picture itself is switched off.
	var seen := allowed and eye!=null and not eye.get_viewport().disable_3d and in_sight(eye)
	if seen!=active:
		active = seen
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if seen else SubViewport.UPDATE_DISABLED
		for m in materials: m.set_shader_parameter("hall_mirrored",seen)
	if not seen: return
	var frame: Vector2 = preload("res://storm/focus.gd").pixels(eye.get_viewport())
	var rows := clampi(roundi(frame.y*(.55 if fine else .35)),240,720)
	var size := Vector2i(roundi(rows*frame.x/frame.y),rows)
	if view.size!=size: view.size = size
	var pose := eye.global_transform
	# A shifted plate looks past its own axis. The water has to follow the picture.
	if eye.projection==Camera3D.PROJECTION_FRUSTUM:
		pose.basis = pose.basis*Basis(Vector3.UP,atan(-eye.frustum_offset.x/eye.near))
	var span := heights(eye)
	lens.global_transform = below(pose,.5*(span.x+span.y))
	lens.fov = span.y-span.x
	lens.near = eye.near
	lens.far = 14.
	lens.force_update_transform()
	var look := lens.get_camera_projection()*Projection(lens.global_transform.affine_inverse())
	for m in materials:
		m.set_shader_parameter("hall_look",look)
		m.set_shader_parameter("hall_eye",eye.global_position)

## Lowest and highest angle at which the floor in this picture sees the hall.
## Everything in it stands on the floor, so the far end is the lowest there is.
static func heights(eye: Camera3D) -> Vector2:
	var at := eye.global_position
	var ahead := -eye.global_basis.z.normalized()
	var down := rad_to_deg(asin(clampf(-ahead.y,-1.,1.)))
	var end := maxf(8.-at.z if ahead.z>-.6 else 0.,at.z-3.4 if ahead.z<.6 else 0.)
	var low := rad_to_deg(atan2(at.y,maxf(end,.3)))-1.
	return Vector2(low,clampf(down+.5*eye.fov+LEAN,low+24.,low+110.))

## The eye as it stands in the mirror, looking up at this angle.
static func below(pose: Transform3D, angle: float) -> Transform3D:
	var ahead := -pose.basis.z.normalized()
	if absf(ahead.y)>.96: ahead = pose.basis.y.normalized()*-signf(ahead.y)
	var turn := Basis(Vector3.UP,atan2(-ahead.x,-ahead.z))*Basis(Vector3.RIGHT,deg_to_rad(angle))
	return Transform3D(turn,Vector3(pose.origin.x,-pose.origin.y,pose.origin.z))

## Sample the floor. From the dispatch room only the part in line with the
## opening can be seen.
static func in_sight(eye: Camera3D) -> bool:
	var p := eye.global_position
	if p.y<=.02 or p.z>=8. or absf(p.z-6.)>REACH: return false
	var planes := eye.get_frustum()
	for i in 5:
		for j in 7:
			var q := Vector3(lerpf(FLOOR.position.x,FLOOR.end.x,i*.25),0.,lerpf(FLOOR.position.y,FLOOR.end.y,j/6.))
			if p.z<4. and q.z>4.:
				var cross := lerpf(p.x,q.x,(4.-p.z)/(q.z-p.z))
				if absf(cross)>.9: continue
			elif p.z>=4. and absf(p.x)>.9 and absf(p.x-q.x)>.9 and absf(q.z-5.63)>.5: continue
			var inside := true
			for plane in planes:
				if plane.is_point_over(q):
					inside = false
					break
			if inside: return true
	return false
