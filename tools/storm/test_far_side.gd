extends SceneTree
## The far bank. From game/: godot --headless --audio-driver Dummy --fixed-fps 60 -s ../tools/storm/test_far_side.gd
## With a display, "-- pictures /path" also takes it from the chair, behind the wet
## window: before, midway, after. Runs no station logic.
const View = preload("res://duty/view.gd")
const Far = preload("res://storm/far_side.gd")
var storm = preload("res://storm/storm.gd").new()
var state := {"time":600.,"rain":.72,"power":true,"seat_blend":1.,"reduced_flashes":true,"silence":true}
var checks := 0
var errors := 0

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _nodes() -> int: return storm.find_children("*","",true,false).size()
func _burning() -> int: return Array(storm._far.lit).filter(func(one: float) -> bool: return one>0.).size()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()>1 and args[0]=="pictures":
		await _pictures(args[1])
		quit()
		return
	root.add_child(storm)
	storm.set_process(false)
	storm.sync(state)
	var bare := _nodes()
	storm._process(.1)
	check(storm._far==null and _nodes()==bare and not storm.has_node("Bellwether exterior/Far bank"),"nothing is there before somebody asks")
	storm.far_side(false)
	check(storm._far==null and _nodes()==bare,"nor for a night that begins dark")

	storm.far_side(true)
	var row: MeshInstance3D = storm._far._row
	check(row.visible and _burning()==Far.ROW.size() and _nodes()==bare+1,"a loaded night has them lit at once")
	check(row.layers==2 and row.mesh.get_surface_count()==1,"one draw call, on the layer of the yard")
	state.power = false
	storm.sync(state)
	check(row.visible and _burning()==Far.ROW.size(),"our mains are not theirs")
	storm.far_side(false)
	check(not row.visible and _burning()==0,"and dark at once")

	var eye := View.EYE
	for lamp: Vector3 in Far.ROW:
		var a := deg_to_rad(lamp.x)
		var on := eye+Vector3(sin(a),(Far.HEIGHT-eye.y)/Far.AWAY,-cos(a))*((eye.z+1.7)/cos(a))
		check(on.y>.9 and on.y<2.1 and on.x>-.95 and on.x<1.12 and absf(on.x-.05)>.05,"the lamp at %.1f shows between the posts" % lamp.x)

	for seconds: float in [1.,3.,5.,12.,40.]:
		var span := clampf(seconds,3.,12.)
		storm.bridge_goes(seconds)
		check(row.visible and _burning()==Far.ROW.size(),"all of them burn when it begins")
		var before: PackedFloat32Array = storm._far.lit.duplicate()
		var now := 0.
		var first := -1.
		var last := -1.
		var ordered := true
		var falling := true
		while now<span:
			storm._process(1./60.)
			now += 1./60.
			var lit: PackedFloat32Array = storm._far.lit
			for i in lit.size():
				if lit[i]>before[i]: falling = false
				if i and lit[i]<lit[i-1]: ordered = false
			if first<0. and lit[0]<1.: first = now
			if last<0. and lit[-1]<=0.: last = now
			before = lit.duplicate()
		check(falling,"%.0f s: none of them flares up" % seconds)
		check(ordered,"%.0f s: from left to right" % seconds)
		check(absf(first-span*.48)<.05 and last>0. and last<span,"%.0f s: they go from %.2f to %.2f" % [seconds,first,last])
		check(not row.visible,"%.0f s: and that side is black" % seconds)
		if seconds==5.: check(storm._far._started.size()==3,"bell, siren and crash have had their turn")
		if seconds==5.:
			for take: String in Far.LEVEL:
				var voice = storm._far._voices.get(take)
				check(ResourceLoader.exists(Far.SOUNDS % take)==(voice!=null),take+" is heard if it has been recorded")
				if voice: check(absf(voice.position.distance_to(eye)-Far.EARSHOT)<.1 and voice.position.z<0. and voice.stream.get_length()>4.,take+" comes from over the river")
	storm.bridge_goes(5.)
	storm._process(2.8)
	storm.far_side(true)
	storm._process(4.)
	check(_burning()==Far.ROW.size() and storm._far._voices.is_empty(),"a load in the middle ends it")
	storm.far_side(false)
	storm._process(4.)
	check(_burning()==0,"dark for the rest of the night")
	storm.queue_free()
	await process_frame
	print("Far side ",checks," checks / ",errors," failures")
	quit(int(errors>0))

func _pictures(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var region := WorldEnvironment.new()
	region.environment = Environment.new()
	preload("res://world/atmosphere.gd").fill(region.environment)
	var camera := Camera3D.new()
	camera.near = .027
	camera.far = 300.
	var station = load("res://world/station.gd").new()
	var desk = load("res://desk/desk.gd").new()
	for node: Node in [region,camera,station,storm,desk]: root.add_child(node)
	camera.current = true
	View.seat(camera)
	for light: Light3D in root.find_children("*","Light3D",true,false):
		if not storm.is_ancestor_of(light): light.light_cull_mask &= ~2
	for part in [station,storm,desk]: part.sync(state)
	await _shot(folder,"never_called",6)
	# At rest her eyes are on the desk. The second round looks out.
	for pose: Array in [["chair",View.TILT],["looking_out",0.]]:
		camera.rotation.x = pose[1]
		await physics_frame
		await process_frame
		storm.focus.follow(camera,0.)
		storm.bridge_goes(5.)
		await _shot(folder,pose[0]+"_before",2)
		storm._far.tick(3.42-storm._far.age)
		await _shot(folder,pose[0]+"_midway",1)
		storm._far.tick(5.-storm._far.age)
		await _shot(folder,pose[0]+"_after",2)

func _shot(folder: String, stem: String, frames: int) -> void:
	for i in frames:
		await process_frame
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(stem+".png"))
	print(stem)
