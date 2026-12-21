extends SceneTree
## Run from repository root after import:
## godot --headless --path game --script ../tools/desk/test.gd

var desk
var camera: Camera3D
var errors := 0
var checks := 0

func _init() -> void:
	call_deferred("run")

func verify(result: bool, description: String) -> void:
	checks += 1
	if not result:
		errors += 1
		push_error(description)

# The vertical tag separates the movable receiver from the desk-height
# band of chips on the casting. Both share the same enamel material.
func tagged_for_grip(part: MeshInstance3D, material: Material, expected: bool) -> bool:
	var found := false
	for i in part.mesh.get_surface_count():
		if part.get_surface_override_material(i)!=material: continue
		var uv: PackedVector2Array = part.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV]
		for point in uv:
			if (point.y>.99)!=expected: return false
		found = not uv.is_empty()
	return found

func ray(origin: Vector3, target: Vector3) -> String:
	var query := PhysicsRayQueryParameters3D.create(origin,target+(target-origin).normalized()*.25)
	var hit := root.world_3d.direct_space_state.intersect_ray(query)
	return "" if hit.is_empty() else str(hit.collider.get_meta("action",""))

func run() -> void:
	desk = preload("res://desk/desk.gd").new()
	root.add_child(desk)
	var field := preload("res://duty/desk_papers.gd").new()
	root.add_child(field)
	desk.set_process(false)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.position = Vector3(0,1.51,1.24)
	camera.fov = 63.
	camera.look_at(Vector3(0,.984,0))
	await physics_frame
	await physics_frame
	var origin := camera.position
	var spots := {
		"crt": Vector3(-.474,.978,-.203), "red": Vector3(.314,.827,.349),
		"beige": Vector3(-.686,.815,-.078), "tape":Vector3(.373,.855,-.168),
		"radio":Vector3(-.047,.823,-.149), "lamp":Vector3(.485,1.112,-.149),
		"fan":Vector3(-1.143,1.022,-.258), "photo":Vector3(1.084,.863,-.326),
		"directory":Vector3(-.987,.787,.214), "notes": Vector3(-.026,.771,.142)
	}
	for key in spots:
		var id := ray(origin,spots[key])
		verify(id==key, "Spawn ray to "+key+" hit "+id)
	var seated_eye := preload("res://duty/view.gd").EYE
	for point in [Vector3(.723,.947,-.147),Vector3(.767,1.058,-.154),Vector3(.675,1.11,-.153)]:
		verify(ray(seated_eye,point)=="lamp","Follow the angle of the lamp from the chair")
		verify(ray(origin,point)=="lamp","Follow the angle of the lamp while standing")
	verify(ray(seated_eye,Vector3(.67,1.014,-.145))!="lamp","Open sight line between the two rails")
	for name in ["red","beige","tape","crt","radio","notes"]:
		var touched := ray(seated_eye,spots[name])
		verify(touched==name,"Seated ray to "+name+" hit "+touched)
	verify(ray(seated_eye,Vector3(.278,.876,-.152))=="tape","Briefing label remains reachable from the chair")
	for x in [.292,.334,.373,.402]:
		var tape := ray(seated_eye,Vector3(x,.854,-.168))
		verify(tape=="tape","Seated briefing controls at x="+str(x)+" hit "+tape)
	for x in [-.24,0.,.24]:
		var eye := origin + Vector3(x,0,0)
		var tape := ray(eye,Vector3(.373,.854,-.168))
		verify(tape=="tape", "Handover tape access from "+str(eye)+" hit "+tape)
	var handle := Vector3(.986,.594,.52)
	var drawer_eye := Vector3(.986,1.38,1.365)
	verify(ray(drawer_eye,handle)=="drawer","Right drawer closed grip")
	desk.sync({"fan":true,"drawer":false, "frequency":"162.4"})
	var first_dial: Basis = desk._dial.basis
	var wheel: Basis = desk._reels[1].basis
	var fan: Basis = desk._fan.basis
	var paper: Texture2D = desk._mats.Photo.albedo_texture
	desk.sync({"drawer":true,"frequency":"155.7","radio_playing":true,"tape_playing":true, "horror":2})
	for i in 12:
		desk._process(1./24.)
	await physics_frame
	verify(desk._mats.Photo.albedo_texture!=paper,"Photo changes")
	verify(desk._dial.basis != first_dial and desk._tuner._last=="155.7","Radio tuning")
	verify(desk._chatter>.45,"Radio signal moves VU needle")
	verify(desk._reels[1].basis != wheel and desk._mats.TapeLed.emission_energy_multiplier>0,"Voice recording spindle")
	verify(desk._fan.basis!=fan,"Fan oscillation")
	verify(ray(drawer_eye,handle+Vector3(0,0,.283))=="drawer","Right drawer open grip")
	desk.sync({"power":false, "screen":"23:47   BATTERY", "radio_playing":false, "frequency":"150.9"})
	for i in 90:
		desk._process(1./60.)
	verify(desk._mats.Photo.albedo_texture==paper,"Photo restored across earlier save")
	verify(desk._running==0. and (not desk._task.visible or desk._task.light_energy==0.), "Power cuts fan and lamp")
	verify(desk._display._last=="23:47   BATTERY" and desk._tuner._last=="150.9","Battery-backed displays update")
	for screen in [desk._display,desk._tuner]:
		var gain: float = screen.get_shader_parameter("brightness")
		verify(gain>0. and gain<1.,"Battery-backed display brightness")
	verify(desk._chatter<.4,"Radio quiet")
	for metal in [desk._mats.Iron,desk._mats.Rim]:
		verify(metal.get_shader_parameter("iron") and not metal.get_shader_parameter("red"),"Radio metal outside the red hook shadow")
		verify(not metal.get_shader_parameter("lamp") and not metal.get_shader_parameter("mains"),"Metal loses both lamp reflections")
	var dim: bool = not desk._fixture._neck.is_empty()
	for material in desk._fixture._neck:
		dim = dim and material.get_shader_parameter("microphone") and material.get_shader_parameter("lamp_on")==0.
	verify(dim and not desk._fixture._mats.Steel.get_shader_parameter("microphone"),"The microphone has its own finish on backup power")
	for id in ["red","beige"]:
		var phone: Dictionary = desk._phones[id]
		var enamel: Material = desk._mats.RedLacquer if id=="red" else desk._mats.IvoryResin
		verify(tagged_for_grip(phone.handset,enamel,true),id+" wear follows receiver")
		verify(tagged_for_grip(phone.body,enamel,false),id+" chips stay on fixed casting")
		var rest: Transform3D = phone.handset.global_transform
		desk.sync({"ringing":id})
		desk._process(.016)
		verify(phone.led.emission_energy_multiplier>0.,id+" ring starts on time")
		desk._process(1.58)
		desk._process(.016)
		verify(phone.led.emission_energy_multiplier==0.,id+" rests between rings")
		desk._process(4.42 if id=="beige" else 4.07)
		desk._process(.016)
		verify(phone.led.emission_energy_multiplier>0.,id+" next ring")
		desk.sync({"receiver":id})
		for i in 25:
			desk._process(1./60.)
		verify(phone.lift==1. and phone.lead.visible and not phone.cord.visible,id+" transferred to ear")
		var coords := camera.unproject_position(phone.handset.global_position) / root.get_visible_rect().size
		verify(coords.distance_to(Vector2(.90,.745)) < .005,id+" stays near right cheek")
		camera.rotate_y(-.47)
		desk._process(.016)
		var moved := camera.unproject_position(phone.handset.global_position) / root.get_visible_rect().size
		verify(coords.distance_to(moved)<.005,id+" follows head rotation")
		verify(phone.handset.global_basis.is_conformal(),id+" kept shape")
		camera.rotate_y(.47)
		desk.sync({"receiver":""})
		for i in 25:
			desk._process(1./60.)
		verify(phone.lift==0. and not phone.lead.visible and phone.cord.visible,id+" returned cord")
		verify(rest.is_equal_approx(phone.handset.global_transform),id+" exact rest pose")
	var beige: Dictionary = desk._phones.beige
	var red: Dictionary = desk._phones.red
	desk.sync({"afterimage":true})
	for i in 190:
		desk._process(1./60.)
	verify(beige.skew==1. and red.skew==0.,"Only the beige receiver shifts after the peephole")
	verify(ray(origin,beige.handset.global_position)=="beige","Askew handset can still be aimed at")
	verify(beige.glow.visible and beige.led.emission_energy_multiplier>0.,"Echo lamp breathes")
	var rest_plug: Vector3 = beige.rest * beige.plug
	verify(rest_plug.is_equal_approx(beige.handset.transform*beige.plug),"Shifted receiver keeps the cord connected")
	desk.sync({"afterimage":true,"receiver":"beige"})
	for i in 25:
		desk._process(1./60.)
	verify(beige.lift==1. and not beige.glow.visible,"Echo receiver remains playable")
	desk.sync({"afterimage":false})
	for i in 25:
		desk._process(1./60.)
	verify(beige.rest.is_equal_approx(beige.handset.transform),"Earlier save resets echo")
	var seated: Transform3D = red.handset.transform
	desk.sync({"lift_red":.5})
	desk._process(.01)
	verify(is_equal_approx(red.handset.position.y-seated.origin.y,.06),"Red rises half distance on cue")
	desk.sync({"lift_red":1.2})
	desk._process(.01)
	await physics_frame
	await physics_frame
	verify(is_equal_approx(red.handset.position.y-seated.origin.y,.12),"Red rise limited to 120 mm")
	verify((red.handset.basis*red.plug).y<red.plug.y,"Cord end droops")
	verify(red.cord.visible and not red.lead.visible and red.lift==0.,"Rising handset stays at desk")
	var offset: Vector3 = red.handset.transform*red.plug-seated*red.plug
	verify(offset.is_equal_approx(desk._suspension.get_shader_parameter("pull")),"Cord plug follows raised red receiver")
	verify(ray(origin,red.handset.global_position)=="red","Raised handset is directly usable")
	desk.sync({"receiver":"red"})
	desk._process(.001)
	verify(red.handset.position.y>seated.origin.y+.11,"Manual pickup takes off from the raised position")
	desk._process(.55)
	verify(red.lift==1. and red.lead.visible and desk._red_grip.collision_layer==0,"Manual pickup supersedes red cue")
	desk.sync({})
	desk._process(.55)
	verify(red.handset.transform.is_equal_approx(seated) and red.cord.material_override==null,"Red cue clears fully across saves")
	desk.queue_free()
	field.queue_free()
	await process_frame
	print("Desk checks: %d, failures: %d" % [checks,errors])
	quit(1 if errors else 0)
