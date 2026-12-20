extends RefCounted
## The manual test does not use the red aircraft marker or the amber
## ringer. The same two white lamps answer from two different places.

const Batch = preload("res://storm/batch.gd")
const CASE := Color("333c42")
const LENS := Color("667376")
var ridge: MeshInstance3D
var lot: MeshInstance3D
var _glare := ShaderMaterial.new()

func mount_tower(world, tower: Batch, top: Vector3) -> void:
	_glare.shader = preload("res://storm/reply.gdshader")
	_glare.render_priority = -1
	var base := top+Vector3(.0,-3.61,.694)
	tower.box(base+Vector3.FORWARD*.381,Vector3(2.913,.086,.378),CASE)
	for s: float in [-1.,1.]:
		tower.bar(base+Vector3(.0,-1.66,-.316),base+Vector3(1.36*s,.0,-.31),.049,CASE)
	ridge = _lights(world,tower,Transform3D.IDENTITY,base,1.22,4.16)

func mount_booth(world, booth: Batch, frame: Transform3D) -> void:
	lot = _lights(world,booth,frame,Vector3(.0,1.934,1.056),.378,.721)

func _lights(world, support: Batch, frame: Transform3D, p: Vector3,
		spacing: float, size: float) -> MeshInstance3D:
	var pair := Batch.new()
	pair.local = frame
	var radius := .151 if spacing>1. else size*.079
	var edge := Vector3.RIGHT*(size*.5)
	var high := Vector3.UP*(size*.5)
	for s: float in [-1.,1.]:
		var center := p+Vector3.RIGHT*spacing*s
		var bulb := center+Vector3.BACK*(size*.067)
		support.rod(center-Vector3.BACK*(size*.126),bulb,radius,CASE,12)
		support.rod(bulb,bulb+Vector3.BACK*(size*.012),radius*.79,LENS,12)
		var front := bulb+Vector3.BACK*(size*.036)
		pair.quad(front-edge+high,front+edge+high,front+edge-high,front-edge-high,Color.WHITE)
	var signal_pair: MeshInstance3D = world._add(pair.mesh(),"Lamp test",_glare)
	signal_pair.visible = false
	return signal_pair

func sync(flags: Dictionary) -> void:
	var answer: bool = flags.get("lot_reply",false)
	ridge.visible = flags.get("ridge_reply",false) and not answer
	lot.visible = answer
