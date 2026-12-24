extends Node
## Draws the cells once more from below the river, for the river to show.
## Costs nothing while no water is in sight.

var level := -.935		# Of the water, in the world.
var area := AABB()		# The water, in the world.
var material: ShaderMaterial
var fine := false
var view: SubViewport
var lens: Camera3D
var active := false
var allowed := true	# The setting Window reflections.

func bind(water: ShaderMaterial, mask: int, air: Environment) -> void:
	name = "Below the river"
	material = water
	process_priority = 900
	if DisplayServer.get_name()=="headless": return
	view = SubViewport.new()
	view.use_hdr_2d = true
	view.gui_disable_input = true
	view.canvas_cull_mask = 0
	# Without tiles for their shadows the lamps are missing in the picture.
	view.positional_shadow_atlas_size = 2048
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	lens = Camera3D.new()
	lens.cull_mask = mask
	var plain: Environment = air.duplicate()
	plain.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	plain.tonemap_exposure = 1.
	plain.background_mode = Environment.BG_COLOR
	plain.background_color = Color.BLACK
	lens.environment = plain
	lens.current = true
	view.add_child(lens)
	material.set_shader_parameter("room",view.get_texture())

func _process(_dt: float) -> void:
	if not view: return
	var eye := get_viewport().get_camera_3d()
	var seen := allowed and eye!=null and eye.global_position.y>level+.02 and _in_sight(eye)
	if seen!=active:
		active = seen
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if seen else SubViewport.UPDATE_DISABLED
		material.set_shader_parameter("mirrored",seen)
	if not seen: return
	var frame := get_viewport().get_visible_rect().size
	var rows := clampi(roundi(frame.y*(.75 if fine else .5)),240,900)
	var size := Vector2i(roundi(rows*frame.x/frame.y),rows)
	if view.size!=size: view.size = size
	var pose := eye.global_transform
	var right := pose.basis.x*Vector3(1.,-1.,1.)
	var back := pose.basis.z*Vector3(1.,-1.,1.)
	# A mirror turns the hand over, so its picture stands on its head.
	lens.global_transform = Transform3D(Basis(right,back.cross(right),back),Vector3(pose.origin.x,2.*level-pose.origin.y,pose.origin.z))
	lens.fov = eye.fov
	lens.keep_aspect = eye.keep_aspect
	lens.near = eye.near
	lens.far = 30.
	lens.force_update_transform()
	material.set_shader_parameter("look",lens.get_camera_projection()*Projection(lens.global_transform.affine_inverse()))

func _in_sight(eye: Camera3D) -> bool:
	for plane in eye.get_frustum():
		if plane.distance_to(area.get_support(-plane.normal))>0.: return false
	return true
