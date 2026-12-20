extends RefCounted
## At the chair the lens can see the top of the approach road, the clock
## and both lines. All the objects below the sill have a physical position.
const EYE := Vector3(0,1.015,1.095)
const TILT := -.061
const FOV := 44.5
const RESOLUTION := Vector2i(1672,941)

static func seat(camera:Camera3D)->void:
	camera.global_position=EYE
	camera.global_rotation=Vector3(TILT,0.,0.)
	camera.fov=FOV
