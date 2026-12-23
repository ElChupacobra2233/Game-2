extends SubViewport
## What stands upside down in the water. A second eye as far below the surface as
## the player's is above it sees the place at half size; water.gdshader looks it
## up. Whatever lies under water is on the layer UNDER and not seen from there.

const UNDER := 1<<18		# Alone, without the layer of the place.
var eye := Camera3D.new()
var _air := Environment.new()

func _init() -> void:
	name = "Mirror"
	use_hdr_2d = true			# Light as it is, before the film.
	msaa_3d = Viewport.MSAA_2X
	positional_shadow_atlas_size = 1024
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_air.background_mode = Environment.BG_COLOR
	_air.background_color = Color.BLACK
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	eye.environment = _air
	add_child(eye)

## Follow the eye of the player. Height is that of the water, in the world.
func follow(camera: Camera3D, height: float, mask: int) -> void:
	var seen := camera.get_viewport().get_visible_rect().size
	var wanted := Vector2i((seen*.5).max(Vector2(64,64)))
	if size!=wanted: size = wanted
	var from := camera.global_transform
	var flip := func(v: Vector3) -> Vector3: return Vector3(v.x,-v.y,v.z)
	# Up is turned round once more, so that the picture is not inside out. The
	# shader reads it from the top down.
	eye.global_transform = Transform3D(Basis(flip.call(from.basis.x),-flip.call(from.basis.y),flip.call(from.basis.z)),
		Vector3(from.origin.x,2.*height-from.origin.y,from.origin.z))
	eye.fov = camera.fov; eye.near = camera.near; eye.far = 60.
	eye.keep_aspect = camera.keep_aspect
	eye.cull_mask = mask & ~UNDER	# Lamps too are only seen on layers of the camera.
	var room := camera.get_world_3d().environment if not camera.environment else camera.environment
	if room:
		_air.ambient_light_color = room.ambient_light_color
		_air.ambient_light_energy = room.ambient_light_energy
		_air.ambient_light_source = room.ambient_light_source
