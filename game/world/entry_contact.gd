extends RefCounted
## Entry contact on the hinge side of the frame. The wired glass stays clear,
## so whoever taps has the pane at the corner of their eye the whole time.
## The host records the rhythm and owns sound. The plate and indicator have
## no hidden timer affecting the input.

const MOUNT := Vector3(.753,1.373,-.029)
const CENTER := Vector3(-.753,1.298,7.88)
const VIEW := Vector3(-.437,1.452,7.137)
const LOOK := Vector3(-.548,1.391,7.94)
const FOV := 54.
static var hall: WeakRef	## Whose light falls on the hand that taps here.
var plate: Node3D
var pilot: StandardMaterial3D
var _age := 1.
var _steady := false
var _dead := false	# In the new night the door has a bolt and nothing else.

func build(s, door: Node3D) -> void:
	hall = weakref(s._hall)
	var body: Node3D = s._at(door,MOUNT)
	s._shade(body,Vector3(.012,-.022,.044),Vector2(.374,.575),true,true)
	s._fixture(body,"contact")
	var print_face: MeshInstance3D=s._card(body,Vector3(0.,0.,.118),Vector2(.220,.364),"entry_face")
	print_face.material_override.albedo_color=Color("cfc5ab")
	print_face.material_override.roughness=.66
	print_face.material_override.metallic=.12
	print_face.material_override.emission_enabled=true
	print_face.material_override.emission_texture=print_face.material_override.albedo_texture
	print_face.material_override.emission_energy_multiplier=.061
	var lamp := Vector3(-.063,.102,.121)
	s._glow("entry_test","ffac37",.24)
	pilot=s._mat.entry_test
	pilot.albedo_color=Color("873706")
	pilot.roughness=.23
	pilot.metallic=.11
	var cap: MeshInstance3D=s._ball(body,lamp+Vector3(0,0,.013),Vector3(.027,.027,.014),"entry_test")
	cap.mesh.radial_segments=30
	cap.mesh.rings=12
	# Spring-backed diaphragm. The stop sits behind the full six millimetres
	# of travel.
	var face := Vector3(0.,-.075,0.)
	plate=s._at(body,face,0.,true)
	var plunger: MeshInstance3D=s._c(plate,Vector3(0,0,.138),.0725,.020,"brass",true)
	plunger.mesh.radial_segments=56
	_disc(s)
	s._batch_unit(plate)
	# The door blocks the capsule. The contact is a shallow query target
	# that cannot trap a dispatcher standing against the latch.
	var target: StaticBody3D=s._hit(body,Vector3(0.,0.,.121),Vector3(.246,.386,.067),"strike")
	target.collision_layer=2
	target.collision_mask=0

func _disc(s) -> void:
	var ink: StandardMaterial3D=s._finish("ink_entry_disk","ffffff",.504,.21)
	ink.albedo_texture=load("res://world/finishes/entry_disk.png")
	ink.emission_enabled=true
	ink.emission_texture=ink.albedo_texture
	ink.emission_energy_multiplier=.073
	ink.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	top.set_normal(Vector3.BACK)
	top.set_uv(Vector2(.5,.5))
	top.add_vertex(Vector3.ZERO)
	for i in 56:
		var a := i*TAU/56.
		var v := Vector2(sin(a),cos(a))
		top.set_uv(Vector2(.5,.5)+v*Vector2(.5,-.5))
		top.add_vertex(Vector3(v.x,v.y,0.)*.072)
		for k in [0,i+1,(i+1)%56+1]:
			top.add_index(k)
	s._piece(plate,top.commit(),Vector3(0,0,.149),"ink_entry_disk")

func frame(camera: Camera3D) -> void:
	camera.global_position=VIEW
	camera.look_at(LOOK)
	camera.fov=FOV

func sync(reduced: bool, reset: bool, dead := false) -> void:
	_steady=reduced
	if dead!=_dead:
		_dead=dead
		pilot.emission_energy_multiplier=0. if dead else .24
		pilot.albedo_color=Color("240f08" if dead else "873706")
	if reset and _age<.24:
		advance(.25)

func strike() -> void:
	if _dead: return
	_age=0.
	advance(0.)

static func offset(age: float) -> float:
	return .006*exp(-37.*age)*cos(57.*age)*(1.-smoothstep(.057,.13,age))

func advance(delta: float) -> void:
	if _age>=.24:
		return
	_age+=delta
	plate.position.z=-offset(_age)
	var intensity := (.095 if _steady else 1.48)*(1.-smoothstep(.031,.211,_age))
	pilot.emission_energy_multiplier=.24+intensity
