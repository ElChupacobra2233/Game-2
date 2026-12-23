extends MeshInstance3D
## Stays round the eye. For the sky and for the rain, whose drops know their own
## places in the world.

func _process(_dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye: global_position = eye.global_position
