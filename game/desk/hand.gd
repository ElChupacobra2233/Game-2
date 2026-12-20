extends Node3D
## Bind the wrist to each handset and aim the sleeve below the view while reaching.
const MODEL := preload("res://desk/grip.glb")
const SURFACE := preload("res://desk/grip.gdshader")
const FIBERS := preload("res://desk/hand_fibers.png")
const WRIST := Vector3(.029,.033,.069)
const PARTS := ["Palm","Nail","Shirt","Cuff","Wool"]
var roll := -2.53
var _rig: Node3D
var _hand: MeshInstance3D
var _sleeve: MeshInstance3D
var _materials := {}

func _ready() -> void:
	visible = false
	_rig = MODEL.instantiate()
	add_child(_rig)
	_hand = _rig.get_node("Grip")
	_sleeve = _rig.get_node("Sleeve")
	_sleeve.position = WRIST
	_sleeve.custom_aabb = AABB(Vector3.ONE*-3.3,Vector3.ONE*6.6)
	_hand.custom_aabb = AABB(Vector3.ONE*-.16,Vector3.ONE*.32)
	for part in [_hand,_sleeve]:
		for i in part.mesh.get_surface_count():
			var key = part.mesh.surface_get_material(i).resource_name
			var mat := ShaderMaterial.new()
			mat.shader = SURFACE
			mat.set_shader_parameter("fibers",FIBERS)
			mat.set_shader_parameter("part",PARTS.find(key))
			_materials[key] = mat
			part.set_surface_override_material(i,mat)

func grip(phone: Dictionary, camera: Camera3D) -> void:
	var contact: float = phone.reach
	visible = contact>0. and camera!=null
	if not visible:
		return
	var side: float = phone.side
	var target: Transform3D = phone.handset.global_transform*Transform3D(Basis(Vector3.UP,-side*.244),Vector3(0,.024,0))
	target.basis *= Basis(Vector3.RIGHT,lerpf(-1.09,roll,smoothstep(.045,.826,phone.lift)))
	var screen := get_viewport().get_visible_rect().size
	if contact<1.:
		var approach := smoothstep(0.,1.,contact)
		var start := camera.project_position(screen*Vector2(.5+side*.38,1.28),.437)
		target.origin = start.lerp(target.origin,approach)+Vector3.UP*.063*sin(PI*approach)
		target.basis = Basis(camera.global_basis.z,-.29*side*(1.-approach))*target.basis
	global_transform = target
	_rig.scale = Vector3(side,1.,1.)
	var joint := _sleeve.global_position
	# Aim the proximal cuff toward the floor before the elbow takes over.
	var rest_axis := Basis(Vector3.UP,.419)
	var down := _rig.global_basis.inverse()*camera.global_basis*Vector3(.24*side,-.76,.20).normalized()
	var elbow := camera.to_global(Vector3(.285*side,minf(-.53,camera.to_local(joint).y-.14),.12))
	var desired := (_rig.global_basis.inverse()*(elbow-joint)).normalized()
	var tangent := rest_axis.z.lerp(down,.52).normalized()
	# Avoid folding the cuff back on itself if the operator turns during a release.
	tangent = tangent.lerp(desired,.54*(1.-smoothstep(-.85,.22,tangent.dot(desired)))).normalized()
	_sleeve.basis = Basis(Quaternion(rest_axis.z,tangent))*rest_axis
	var axis := _sleeve.global_basis.inverse()*(elbow-joint)-Vector3.BACK*.062
	var dir := axis.normalized()
	var curve := _sleeve.global_basis.inverse()*camera.global_basis*Vector3(.012*side,lerpf(-.135,-.034,phone.lift),.046)
	for key in ["Palm","Nail"]:
		_materials[key].set_shader_parameter("looseness",1.-smoothstep(.64,1.,contact))
	for key in ["Shirt","Cuff","Wool"]:
		_materials[key].set_shader_parameter("direction",dir)
		_materials[key].set_shader_parameter("elbow",curve)
		_materials[key].set_shader_parameter("reach",clampf(axis.length()+.062,.33,3.15))
