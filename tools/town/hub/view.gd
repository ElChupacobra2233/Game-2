extends SceneTree
## Photographs of what stands in the station on the new night, in the running
## game. It stays open and reads its orders from a file, because one start takes
## minutes on a software renderer:
##
##   tools/town/hub/view.sh start          opens it once
##   tools/town/hub/view.sh "stage owen" "at .2,1.5,1.2 .6,.8,0 40" "shot desk"
##
## stage NAME       a moment of the night, see stages.gd
## set KEY=JSON     one entry of the state on top of it
## at EYE AIM FOV   three numbers each
## seat             the player's own eye at the desk
## torch on|off, lights on|off, power on|off, flash
## reload           scripts, shaders and models anew, after an import
## run SECONDS      lets the hub's own time pass
## use ID           a thing is used
## shot NAME        saves build/hub/NAME.png
## quit
var game
var hub: Node
var stages
var cam := Camera3D.new()
var state := {}
var torch := false
var flash := false
var live := false
var west: PackedStringArray = []
var age := -1.		# How long somebody has stood behind the pane.
var dir := ProjectSettings.globalize_path("res://../build/hub/")

func _init() -> void: run.call_deferred()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	game = load("res://main.tscn").instantiate()
	game.record.directory = "user://hub_view"
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	game.record.erase("auto")
	game.record.erase("settings")
	root.add_child(game)
	for i in 3: await process_frame
	if OS.get_environment("TITLE")!="":
		# The title once, as a player first sees it.
		RenderingServer.render_loop_enabled = false
		for i in 150:
			OS.delay_msec(20)
			await process_frame
		RenderingServer.force_draw(true,.02)
		RenderingServer.force_draw(true,.02)
		root.get_texture().get_image().save_png(dir+"title.png")
		RenderingServer.render_loop_enabled = true
	game.begin({},true)
	game.curtain = 0
	for key in ["intro_timer","help_timer","task_timer"]: game.hud.set(key,0.)
	game.hud.visible = false
	game.set_process(false)
	game.world.add_child(cam)
	cam.cull_mask = game.player.camera.cull_mask
	cam.near = .02
	cam.far = 300.
	game.player.set_physics_process(false)
	for i in 3: await process_frame
	reload()
	RenderingServer.render_loop_enabled = false
	print("READY")
	var orders := dir+"orders.txt"
	while true:
		if FileAccess.file_exists(orders):
			var lines := FileAccess.get_file_as_string(orders).split("\n",false)
			DirAccess.remove_absolute(orders)
			for line in lines:
				await obey(line)
				if line=="quit":
					quit()
					return
			var done := FileAccess.open(dir+"done.txt",FileAccess.WRITE)
			done.store_string("done")
			done.close()
		OS.delay_msec(60)
		await process_frame

func reload() -> void:
	if is_instance_valid(hub): hub.free()
	hub = null
	if not FileAccess.file_exists("res://town/hub/hub.gd"): return
	for file in DirAccess.get_files_at("res://town/hub"):
		if file.get_extension() in ["gdshaderinc","gdshader","png","glb","gd"]:
			ResourceLoader.load("res://town/hub/"+file,"",ResourceLoader.CACHE_MODE_REPLACE)
	# hub.gd names the others, so it has to be read after them.
	ResourceLoader.load("res://town/hub/hub.gd","",ResourceLoader.CACHE_MODE_REPLACE)
	load("res://world/wing.gd")._shaders.clear()
	stages = ResourceLoader.load(ProjectSettings.globalize_path("res://../tools/town/hub/stages.gd"),"",ResourceLoader.CACHE_MODE_IGNORE)
	hub = load("res://town/hub/hub.gd").new()
	hub.name = "Hub"
	# The host has brought one of its own; the pictures want the one just read.
	if is_instance_valid(game.host.hub):
		game.town._parts.erase(game.host.hub)
		game.host.hub.free()
		game.host.hub = null
	game.world.add_child(hub)
	hub.host = game.host
	hub.player = game.player
	game.host.hub = hub
	game.town._parts.append(hub)
	hub.build(game.station)
	hub.sync(state)

func three(text: String) -> Vector3:
	var v := text.split_floats(",")
	return Vector3(v[0],v[1],v[2])

func obey(line: String) -> void:
	var bits := line.split(" ",false)
	match bits[0]:
		"reload": reload()
		"stage":
			state = stages.of(bits[1])
			if hub: hub.sync(state)
		"set":
			var cut := line.substr(4)
			state[cut.get_slice("=",0)] = JSON.parse_string(cut.substr(cut.find("=")+1))
			if hub: hub.sync(state)
		"use": print("USE ",bits[1]," ",hub.use(bits[1]))
		"run":
			for i in ceili(bits[1].to_float()*60.): hub.frame(1./60.)
		"at":
			west = []
			cam.near = .02
			cam.global_position = three(bits[1])
			cam.look_at(three(bits[2]),Vector3.UP if absf((three(bits[2])-three(bits[1])).normalized().y)<.98 else Vector3.FORWARD)
			cam.fov = bits[3].to_float() if bits.size()>3 else 60.
			cam.make_current()
		# outside 0|1: the pane as the yard shows it, without and with somebody.
		"outside":
			var pane = load("res://town/hub/outside.gd").new()
			game.world.add_child(pane)
			pane.position = Vector3(0,1.604,8.13)
			pane.get_node("Glass").layers = 1
			pane.someone(bits[1]=="1")
		# west DEGREES 0|1: the west window from the call box, without and with
		# somebody in her chair. DEGREES turns the empty one, 0 faces the desk.
		"west":
			west = bits
			cam.near = 4.11
			cam.global_position = Vector3(-7.70,1.69,.24)
			cam.look_at(Vector3(0,1.69,.24))
			cam.fov = rad_to_deg(2.*atan(.76/4.))
			cam.make_current()
			root.size = Vector2i(1024,516)
			hub.sitter(bits[2]=="1")
		"age": age = bits[1].to_float()
		"seat": game.player.camera.make_current()
		"torch": torch = bits[1]=="on"
		"flash": flash = true
		# paint NAME COLOUR: every mesh of that name in one flat colour, to find out what is what.
		"paint":
			for part: MeshInstance3D in hub.find_children(bits[1]+"*","MeshInstance3D",true,false):
				var flat := StandardMaterial3D.new()
				flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				flat.albedo_color = Color(bits[2])
				for i in part.mesh.get_surface_count(): part.set_surface_override_material(i,flat)
				part.material_override = flat
		"hub": hub.visible = bits[1]=="on"
		"lights": game.items.lights = bits[1]=="on"
		"lamp": game.items.lamp = bits[1]=="on"
		"power":
			game.shift.state.power = bits[1]=="on"
			game.shift.power = bits[1]=="on"
		"shot": await shot(bits[1])
		# The real night with its story: night, do ID, say ANSWER, look THING, tick SECONDS, tell.
		"night":
			game.begin_night()
			hub = game.host.hub
			game.curtain = 0.
			game.hud.visible = false
			live = true
		"do": game.use(bits[1])
		"act": game.shift.act(bits[1])
		"tick":
			for i in ceili(bits[1].to_float()*20.):
				if game.dialogue.busy() and not game.dialogue.current.is_empty(): game.dialogue.remaining = minf(game.dialogue.remaining,.05)
				game.host.frame(.05)
			tell()
		# until TEXT: lets the night pass until its goal begins like that.
		"until":
			var goal := line.substr(6)
			for i in 6000:
				if game.shift.goal().begins_with(goal) and not game.dialogue.busy(): break
				if game.dialogue.busy() and not game.dialogue.current.is_empty(): game.dialogue.remaining = minf(game.dialogue.remaining,.05)
				game.host.frame(.05)
			tell()
		"tell": tell()
	if bits[0] in ["lights","lamp","power"]: game._sync(0.)

## What the player would be told now.
func tell() -> void:
	var night = game.shift
	print("GOAL ",night.goal()," | ringing ",night.ringing," | receiver ",game.items.receiver," | speaker ",night.hands_free," | ",{"date":night.state.sheet_date,"torch":night.state.torch,"radio":night.state.radio})

func shot(title: String) -> void:
	game._sync(0.)
	if age>0.: game.station.threshold.sync({"threshold_age":age})
	if hub and not live:
		hub.sync(state)
		hub.frame(0.)
	var light: SpotLight3D = game.player.torch
	light.visible = torch
	game.curtain = 0.
	game.hud.visible = false
	if torch: light.get_parent().global_transform = root.get_camera_3d().global_transform
	if not west.is_empty() and west[2]=="0":
		var chair = game.station.operator_chair
		for part in [chair._seat,chair._back]:
			if not part.has_meta("rest"): part.set_meta("rest",part.transform)
		chair._yaw = deg_to_rad(west[1].to_float())
		chair._heading = chair._yaw
		chair._blend = 1.
		chair._place(0.)
		chair._lap.visible = false
	for i in 2: await physics_frame
	for i in 3: await process_frame
	if not west.is_empty():
		# Nobody sits at the desk now. What moves has to be told to the renderer.
		if hub: hub.frame(0.)
		game.station.operator_chair._lap.visible = false
		for part: Node3D in game.station.operator_chair.find_children("*","Node3D",true,false): part.force_update_transform()
	if flash: game.storm._set_flash(1.)
	load("res://world/room.gd").adapt(20.)
	RenderingServer.force_draw(true,.02)
	RenderingServer.force_draw(true,.02)
	root.get_texture().get_image().save_png(dir+title+".png")
	print("SHOT ",title)
	if flash: game.storm._set_flash(0.)
	flash = false
