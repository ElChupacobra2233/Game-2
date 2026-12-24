extends "res://../tools/town/walk.gd"
## From the moment door six opens until Ora is in the truck: her front is never in
## the beam, though the key of the flashlight is pressed four times a second.
##	godot --headless --path game --fixed-fps 60 --disable-render-loop -s ../tools/town/motel_out/dark.gd -- "ride>motel" --flags=motel_called,bottle_full --script=tools/town/motel_out/walk.txt

const AFTER := ["stands","gone","along","back"]
var _ticks := 0
var _tested := {}
var _nearest := 180.

func _tick() -> void:
	var place = town.place if is_instance_valid(town) else null
	if not place or not "_s" in place or place._s.stage not in AFTER:
		await super()
		return
	_ticks += 1
	# As host.gd does on the key F.
	if _ticks%15==0: player.torch.visible = not player.torch.visible
	await super()
	if not is_instance_valid(town) or town.place!=place or place._s.stage not in AFTER: return
	var stage: String = place._s.stage
	_tested[stage] = int(_tested.get(stage,0))+1
	var torch: SpotLight3D = player.torch
	if not torch.visible: return
	if stage=="along": return fail("The flashlight burns while she carries it")
	if not torch.elsewhere is Transform3D: return fail("The flashlight is in the player's hand at "+stage)
	var lamp: Transform3D = torch.elsewhere
	for high: float in [.1,.8,1.5]:
		var way: Vector3 = (place.to_global(place._s.ora+Vector3.UP*high)-lamp.origin).normalized()
		var off := rad_to_deg(way.angle_to(-lamp.basis.z.normalized()))
		_nearest = minf(_nearest,off)
		if off<torch.spot_angle: fail("Her front is in the beam at %s, %.0f degrees from its middle" % [stage,off])

func _end() -> void:
	print("DARK  frames seen: ",_tested,", never nearer to the middle of the beam than %.0f degrees" % _nearest)
	for stage in AFTER:
		if not _tested.has(stage): fail("Never saw the stage "+stage)
	await super()
