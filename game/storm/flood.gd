extends RefCounted
## The maps the flood is made of. tools/storm/flood.py works out the waves,
## tools/storm/survey.gd measures what stands in them.
const MAPS := {
	"swell":preload("res://storm/flood_swell.png"),
	"chop":preload("res://storm/flood_chop.png"),
	"fine":preload("res://storm/flood_fine.png"),
	"shower":preload("res://storm/flood_rain.png"),
	"ring":preload("res://storm/flood_ring.png"),
	"scum":preload("res://storm/flood_scum.png"),
	"survey":preload("res://storm/flood_survey.png"),
}

# What keeps a lamp off the water, by its outline seen from above and its top.
const BOOTH := Rect2(-8.41,.655,1.36,1.13)
const BODY := Rect2(-.96,-2.36,1.92,4.86)
const CAB := Rect2(-.93,-2.32,1.86,3.1)
const SHED := Rect2(-6.01,11.28,3.4,3.62)
const TANK := Rect2(1.77,12.45,3.3,1.32)

## Called when everything stands in its place.
static func fill(world: Node3D) -> void:
	var water: ShaderMaterial = world._water
	for map: String in MAPS: water.set_shader_parameter(map,MAPS[map])
	var truck: Transform3D = world._service_truck.global_transform
	var at := PackedVector4Array()
	var half := PackedVector4Array()
	for thing: Array in [[Transform3D.IDENTITY,BOOTH,1.85],[truck,BODY,1.07],[truck,CAB,1.78],[Transform3D.IDENTITY,SHED,2.9],[Transform3D.IDENTITY,TANK,1.36]]:
		var pose: Transform3D = thing[0]
		var middle: Vector2 = thing[1].get_center()
		var place := pose*Vector3(middle.x,thing[2],middle.y)
		at.append(Vector4(place.x,place.z,place.y,0.))
		half.append(Vector4(thing[1].size.x*.5,thing[1].size.y*.5,pose.basis.x.x,-pose.basis.x.z))
	water.set_shader_parameter("stand_at",at)
	water.set_shader_parameter("stand_half",half)
	water.remove_meta("stand_half")

## Without the truck there is nothing in front of the east lamp.
static func shade_truck(water: ShaderMaterial, on: bool) -> void:
	var half: PackedVector4Array = water.get_shader_parameter("stand_half")
	if not water.has_meta("stand_half"): water.set_meta("stand_half",half.duplicate())
	var full: PackedVector4Array = water.get_meta("stand_half")
	for i in [1,2]: half[i] = full[i] if on else Vector4(.001,.001,full[i].z,full[i].w)
	water.set_shader_parameter("stand_half",half)
