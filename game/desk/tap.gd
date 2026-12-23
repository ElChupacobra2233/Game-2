extends "press.gd"
## The finger that dials on the telephone, stretched out to the switch with the
## others folded behind it. Whichever key it is on, the forearm comes from the
## same elbow and the wrist does the turning.

func _init() -> void:
	model = preload("res://desk/skin_tap.glb")
	pose = "tap"
	wrist = Vector3(.1509,.0735,-.0052)
	arm = Vector3(.94,.34,.0)

func lean(elbow: Vector3) -> void:
	var rest := _along(arm)
	var way := global_basis.inverse()*(elbow-_sleeve.global_position).normalized()
	_sleeve.basis = Basis(Quaternion(rest.z,rest.z.slerp(way,.7)))*rest
	_wrist(arm)
