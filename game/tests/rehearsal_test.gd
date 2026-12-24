extends SceneTree
## The drawing of every material before the title: that it reaches all of them,
## that it leaves the station as it was, and that a key ends it.
const Rehearsal := preload("res://world/rehearsal.gd")
var total := 0
var failed := 0

func _init() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	total += 1
	if not ok:
		failed += 1
		push_error(label)

## Everything that the rehearsal touches and has to put back.
func station(game) -> Dictionary:
	var found := {}
	for node in game.find_children("*","Node3D",true,false):
		found[node] = [node.visible,node.global_transform]
	for node in game.find_children("*","SubViewport",true,false):
		found[node] = [node.render_target_update_mode,node.get_camera_3d(),node.size]
	for node in game.find_children("*","Light3D",true,false):
		found[node].append_array([node.light_energy,node.light_cull_mask,node.shadow_enabled])
	found["torch"] = [game.player.torch.spot_range,game.player.torch.spot_angle]
	found["eye"] = [root.get_camera_3d(),root.get_camera_3d().cull_mask]
	return found

func compare(before: Dictionary, after: Dictionary, when: String) -> void:
	for key in before:
		if key is Object and not is_instance_valid(key): continue
		check(after.get(key)==before[key],"%s changed %s: %s to %s"%[when,key,before[key],after.get(key)])

## Those of the station. The town draws its own in the black of the way there
## (town/warm.gd), and tools/town/qa/warm.gd asks for them.
func shaders(at: String) -> Array:
	var found := []
	if at.begins_with("res://town"): return found
	for file in DirAccess.get_files_at(at):
		if file.ends_with(".gdshader"): found.append(at.path_join(file))
	for folder in DirAccess.get_directories_at(at):
		if not folder.begins_with("."): found.append_array(shaders(at.path_join(folder)))
	return found

func run() -> void:
	check(not Rehearsal.wanted(self),"A tool with a tree of its own does not wait for it")
	for slow in ["llvmpipe (LLVM 20.1.2, 256 bits)","SwiftShader Device","Microsoft Basic Render Driver"]:
		check(Rehearsal.is_drawn_by_processor(slow),slow+" draws with the processor")
	for quick in ["NVIDIA GeForce GTX 1050","Intel(R) UHD Graphics 620","AMD Custom GPU 0405 (RADV VANGOGH)"]:
		check(not Rehearsal.is_drawn_by_processor(quick),quick+" is a card")
	var game = load("res://main.tscn").instantiate()
	game.record.directory = "user://rehearsal"
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	await process_frame
	await process_frame
	check(game.ui_ready and game.mode=="title","The title does not wait without a card")
	# The people who only show on the monitor are built for the first of these.
	var way := Rehearsal.new()
	game.add_child(way)
	way.gather(game)
	var reached := {}
	for group: Array in way._groups:
		for item: RID in group: reached[item] = true
	var things: Array = game.find_children("*","GeometryInstance3D",true,false)
	for thing in things: check(reached.has(thing.get_instance()),"%s is never drawn"%thing.get_path())
	check(things.size()>200,"There is a station to draw: %d things"%things.size())
	var eye := Camera3D.new()
	eye.fov = Rehearsal.ANGLE
	eye.near = .5
	eye.far = Rehearsal.HEIGHT*2.
	game.add_child(eye)
	eye.global_transform = Rehearsal.above()
	for thing: GeometryInstance3D in things:
		if thing.get_world_3d()!=game.get_world_3d(): continue
		var size: AABB = thing.custom_aabb if thing.custom_aabb.has_surface() else thing.get_aabb()
		var place := (thing.global_transform*size).grow(thing.extra_cull_margin)
		for side: Plane in eye.get_frustum():
			check(not side.is_point_over(place.get_support(-side.normal)),"%s lies outside the picture"%thing.get_path())
	eye.free()
	check(way.steps>20 and way.steps<160,"%d steps"%way.steps)
	print("rehearsal: %d things, %d lights, %d steps"%[things.size(),way._lights.size(),way.steps])
	var used := {}
	for thing in things:
		# A stroke that nobody has drawn yet has nothing to show its finish on.
		if thing is MeshInstance3D and (thing.mesh==null or thing.mesh.get_surface_count()==0): continue
		var stock := [thing.material_override,thing.material_overlay]
		if thing is MeshInstance3D: for i in thing.get_surface_override_material_count(): stock.append(thing.get_active_material(i))
		for material in stock:
			while material:
				if material is ShaderMaterial and material.shader: used[material.shader.resource_path] = true
				material = material.next_pass
	for path: String in shaders("res://"):
		if path.get_file().begins_with(Rehearsal.NEXT_DOOR) and not game._campaign_ready(): continue
		if FileAccess.get_file_as_string(path).contains("shader_type spatial"): check(used.has(path),path+" is never drawn before the title")
	var pages: Array = Rehearsal.flat().map(func(shader): return shader.resource_path)
	for path: String in shaders("res://"):
		if not FileAccess.get_file_as_string(path).contains("shader_type canvas_item"): continue
		# What stands in front of the yard is there from the first picture on.
		if path!="res://storm/focus.gdshader": check(path in pages,path+" is never drawn before the title")
	way.queue_free()
	await process_frame
	way = Rehearsal.new()
	game.add_child(way)
	# The title has not started when this plays before it.
	game.ui_ready = false
	paused = true
	await process_frame
	var before := station(game)
	var seen := {}
	way.child_entered_tree.connect(func(page):
		if page is ColorRect and page.material: page.draw.connect(func(): if not page.is_queued_for_deletion(): seen[page.material.shader.resource_path] = true))
	await way.run(game)
	for path: String in Rehearsal.flat().map(func(shader): return shader.resource_path): check(seen.has(path),path+" is thrown away before it is drawn")
	check(way.done==way.steps and not way.skipped,"It plays to the end: %d of %d"%[way.done,way.steps])
	compare(before,station(game),"The rehearsal")
	for thing in game.find_children("*","VisualInstance3D",true,false):
		if way.told.has(thing.get_instance()): check(way.told[thing.get_instance()]==thing.is_visible_in_tree(),"The renderer was left with a wrong idea of %s"%thing.get_path())
	check(not paused,"The station runs again")
	paused = true
	check(way._own.is_empty(),"Its cameras are gone")
	check(way.find_children("*","ColorRect",false,false).size()==1,"So are the pages")
	way.leave()
	await create_timer(1.2).timeout
	check(not is_instance_valid(way),"The cover is gone")
	# A key ends it, but not one that was meant for the menu before.
	way = Rehearsal.new()
	game.add_child(way)
	way.run(game)
	await process_frame
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	way._clock = Time.get_ticks_usec()
	way._input(key)
	check(not way.skipped,"A key pressed too early counts for nothing")
	way._clock = Time.get_ticks_usec()-int(3e6)
	var moved := InputEventMouseMotion.new()
	way._input(moved)
	check(not way.skipped,"Moving the mouse ends nothing")
	# Neither does what she does with the window or the computer meanwhile.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	way._input(click)
	for code in [KEY_ALT,KEY_META,KEY_VOLUMEUP,KEY_PRINT,KEY_SHIFT,KEY_ESCAPE]:
		var other := InputEventKey.new()
		other.keycode = code
		other.physical_keycode = code
		other.pressed = true
		way._input(other)
	check(not way.skipped,"A click, the volume or a change of windows ends nothing")
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_X
	button.pressed = true
	way._input(button)
	check(way.skipped,"X on a controller ends it")
	way.skipped = false
	way._input(key)
	check(way.skipped,"A key ends it")
	for i in 6:
		if paused: await process_frame
	check(way.done<way.steps and way._own.is_empty() and not paused,"And everything is put back at once")
	compare(before,station(game),"The interrupted rehearsal")
	game.ui_ready = true
	way.leave()
	await create_timer(1.2).timeout
	# So does the window. Nothing of it may be left when the engine goes.
	way = Rehearsal.new()
	game.add_child(way)
	game.ui_ready = false
	paused = true
	await process_frame
	before = station(game)
	way.run(game)
	await process_frame
	check(not way._own.is_empty(),"The renderer looks through other cameras")
	way._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(way.closing,"The window can be closed meanwhile")
	for i in 6:
		if paused: await process_frame
	check(way.done<way.steps and way._own.is_empty() and not paused,"The station is whole before the game closes")
	compare(before,station(game),"The closed window")
	game.ui_ready = true
	way.leave()
	await create_timer(1.2).timeout
	print("Rehearsal: %d checks, %d failed"%[total,failed])
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
