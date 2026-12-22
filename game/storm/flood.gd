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
const BOOTH := Rect2(-8.47,.40,1.5,1.52)
const BODY := Rect2(-1.02,-2.4,2.04,4.88)
const CAB := Rect2(-.97,-2.38,1.94,3.4)

## Called when everything stands in its place.
static func fill(world: Node3D) -> void:
	var water: ShaderMaterial = world._water
	for map: String in MAPS: water.set_shader_parameter(map,MAPS[map])
	var truck: Transform3D = world._service_truck.global_transform
	var at := PackedVector4Array()
	var half := PackedVector4Array()
	for thing: Array in [[Transform3D.IDENTITY,BOOTH,1.72],[truck,BODY,.98],[truck,CAB,1.85]]:
		var pose: Transform3D = thing[0]
		var middle: Vector2 = thing[1].get_center()
		var place := pose*Vector3(middle.x,thing[2],middle.y)
		at.append(Vector4(place.x,place.z,place.y,0.))
		half.append(Vector4(thing[1].size.x*.5,thing[1].size.y*.5,pose.basis.x.x,-pose.basis.x.z))
	water.set_shader_parameter("stand_at",at)
	water.set_shader_parameter("stand_half",half)
