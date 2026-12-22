extends Node
## Water on the tiles shows the hall itself. A second camera, mirrored below
## the floor, draws the traced surfaces and the glass in the door. Its image
## keeps values above white, so a wet tile can return the storm at full
## strength. Nothing is drawn while no wet tile is in sight.

const FLOOR := Rect2(-.89,4.,1.78,4.)
const REACH := 9.5

var view: SubViewport
var lens: Camera3D
var materials: Array = []
var allowed := true
var fine := false
var active := false
var _walked := -1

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

## Boots leave more than their prints. Let the film run together round them.
func track(walked: bool) -> void:
	if int(walked)==_walked: return
	_walked = int(walked)
	for m in materials: m.set_shader_parameter("tracked",float(walked))

func _process(_delta: float) -> void:
	if view: follow(get_viewport().get_camera_3d())

func follow(eye: Camera3D) -> void:
	var seen := allowed and eye!=null and in_sight(eye)
	if seen!=active:
		active = seen
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if seen else SubViewport.UPDATE_DISABLED
		for m in materials: m.set_shader_parameter("hall_mirrored",seen)
	if not seen: return
	var frame: Vector2 = preload("res://storm/focus.gd").pixels(eye.get_viewport())
	var rows := clampi(roundi(frame.y*(.8 if fine else .5)),240,1080)
	var size := Vector2i(roundi(rows*frame.x/frame.y),rows)
	if view.size!=size: view.size = size
	lens.global_transform = below(eye.global_transform)
	lens.fov = eye.fov
	lens.near = eye.near
	lens.far = 14.
	lens.keep_aspect = eye.keep_aspect
	lens.h_offset = eye.h_offset
	lens.v_offset = -eye.v_offset
	for m in materials: m.set_shader_parameter("hall_eye",eye.global_position)

## Reflect a pose in the floor. Turning the vertical axis over once more keeps
## the basis right-handed, so the picture comes out upside down instead.
static func below(pose: Transform3D) -> Transform3D:
	var flip := func(v: Vector3) -> Vector3: return Vector3(v.x,-v.y,v.z)
	return Transform3D(Basis(flip.call(pose.basis.x),-flip.call(pose.basis.y),flip.call(pose.basis.z)),flip.call(pose.origin))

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
