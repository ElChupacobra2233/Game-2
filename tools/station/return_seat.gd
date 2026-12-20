extends "../qa/player/double.gd"
## Exercise real movement, a lifted copy and the operator's physical swivel
## on the same save. Remembering a hand must not move unrelated furniture.

var rest:Transform3D
var axles:=PackedFloat32Array()

func quicksave() -> void:
	var seat=game.station.operator_chair
	rest=seat._back.global_transform
	axles.clear()
	for wheel in seat._casters: axles.append(wheel.rotation.y)
	print("Before save / ",seat.position," / ",seat._yaw," / ",seat._speed)
	await super.quicksave()

func load_manual(cancel: bool=false) -> void:
	await super.load_manual(cancel)
	if cancel: return
	var seat=game.station.operator_chair
	var back:Transform3D=seat._back.global_transform
	print("After load / ",seat.position," / ",seat._yaw," / error ",rest.origin.distance_to(back.origin)," m")
	check(back.is_equal_approx(rest),"Physical chair shifted during CAM 03 restore")
	for i in seat._casters.size():
		check(absf(angle_difference(seat._casters[i].rotation.y,axles[i]))<.0001,"Caster %d changed at restore"%i)
