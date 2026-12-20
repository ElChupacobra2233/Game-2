extends MeshInstance3D
## Soft local grounding under the mug and the tapping knuckles.
func _init(surface: PrimitiveMesh, stops: PackedFloat32Array, opacities: PackedFloat32Array) -> void:
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	mesh = surface
	var tones := PackedColorArray()
	for amount in opacities:
		tones.append(Color(0.,0.,0.,amount))
	var gradient := Gradient.new()
	gradient.offsets = stops
	gradient.colors = tones
	var map := GradientTexture2D.new()
	map.gradient = gradient
	map.width = 64
	map.height = 64
	map.fill = GradientTexture2D.FILL_RADIAL
	map.fill_from = Vector2(.5,.5)
	map.fill_to = Vector2(1.,.5)
	var shadow := StandardMaterial3D.new()
	shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.albedo_texture = map
	material_override = shadow

func fade(opacity: float) -> void:
	visible = opacity>.002
	if visible:
		material_override.albedo_color.a = opacity
