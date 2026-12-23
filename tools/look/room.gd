extends SceneTree
## Photographs of the dispatch room in the running game. Needs a display.
## godot --path game --audio-driver Dummy --disable-render-loop --fixed-fps 60 --resolution 1600x900 \
##   -s ../tools/look/room.gd -- FOLDER VIEW[+dark][+flash][+torch][+red][+nolamp][+nolights][+noshadow] ...
const Room = preload("res://world/room.gd")
const VIEWS := {
	"seat":[], "phone":[Vector3(.05,1.10,.62),Vector3(.60,.80,.02),38.], "lamp":[Vector3(.12,1.02,.52),Vector3(.50,1.10,-.15),40.],
	"left":[Vector3(-.35,1.08,.66),Vector3(-.75,.88,-.1),46.], "mug":[Vector3(.12,.98,.40),Vector3(.28,.84,-.12),34.],
	"north":[Vector3(.2,1.6,2.4),Vector3(.0,1.25,-1.6),68.], "south":[Vector3(.3,1.6,-.7),Vector3(-.2,1.3,4.),72.],
	"east":[Vector3(-1.2,1.6,1.2),Vector3(3.7,1.35,.9),68.], "west":[Vector3(1.8,1.6,1.2),Vector3(-3.7,1.2,1.2),70.],
	"corner":[Vector3(3.2,1.65,3.5),Vector3(-1.6,.9,-.4),70.], "clock":[Vector3(1.15,1.5,-.3),Vector3(1.55,1.62,-1.62),44.],
	"floor":[Vector3(-.2,1.4,2.9),Vector3(-1.8,.1,1.5),60.], "ceiling":[Vector3(-.3,1.3,2.2),Vector3(.7,2.8,.6),66.],
	"out":[Vector3(-.3,1.35,.6),Vector3(-.2,1.5,-1.7),52.], "glass":[Vector3(.35,1.5,-1.05),Vector3(.3,1.5,-1.7),57.],
	"cheek":[Vector3(.022,1.35,3.55),Vector3(.0,1.15,8.),63.], "art":[Vector3(.022,1.07,3.62),Vector3(.0,1.0,8.),43.], "cord":[Vector3(.15,1.55,3.5),Vector3(.1,.95,.2),63.], "turn":[Vector3(0.,1.05,1.12),Vector3(0.,1.05,8.),63.],
	"chair":[Vector3(-1.1,1.0,2.4),Vector3(-.44,.55,1.65),36.], "stain":[Vector3(1.9,1.5,.4),Vector3(2.0,1.4,-1.7),50.],
	"hallnear":[Vector3(-.1,1.5,6.2),Vector3(.89,1.4,6.9),60.], "halldoor":[Vector3(0.,1.5,6.6),Vector3(.1,1.35,7.95),60.], "hallfloor":[Vector3(0.,1.5,5.),Vector3(.05,0.,6.6),60.],
	"coats":[Vector3(.35,1.5,5.4),Vector3(-.8,1.3,6.1),60.], "desk":[Vector3(.2,1.55,2.2),Vector3(.1,.8,-.2),60.], "files":[Vector3(-.6,1.5,2.2),Vector3(1.9,.8,3.9),60.],
	"end":[Vector3(.10,1.36,4.50),Vector3(.045,.92,.38),32.], "blind":[Vector3(-1.05,1.80,.15),Vector3(-1.56,2.06,-1.6),44.],
	"staff":[Vector3(-1.6,1.55,1.9),Vector3(-2.9,.95,3.9),60.], "breaker":[Vector3(1.7,1.55,2.4),Vector3(3.7,1.4,2.6),56.],
}
var game
var cam := Camera3D.new()

func _init() -> void: run.call_deferred()

func rss() -> int:
	var f := FileAccess.open("/proc/self/status",FileAccess.READ)
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("VmRSS"): return int(l.replace("VmRSS:","").replace("kB","").strip_edges())/1024
	return 0

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	game = load("res://main.tscn").instantiate()
	game.record.directory = "user://look"
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	game.record.erase("auto")
	game.record.erase("settings")
	root.add_child(game)
	for i in 3: await process_frame
	game.begin()
	game.curtain = 0
	game.hud.intro_timer = 0.
	game.hud.help_timer = 0.
	game.hud.task_timer = 0.
	game.hud.visible = false
	game.world.add_child(cam)
	cam.cull_mask = game.player.camera.cull_mask
	cam.near = .02
	cam.far = 300.
	for i in 3: await process_frame
	for arg in args.slice(1):
		var bits: PackedStringArray = arg.split("+")
		var view: Array = VIEWS[bits[0]]
		if view.is_empty(): game.player.camera.make_current()
		else:
			cam.global_position = view[0]
			cam.look_at(view[1])
			cam.fov = view[2]
			cam.make_current()
		game.items.receiver = "red" if "red" in bits else ""
		game.items.lamp = not "nolamp" in bits
		game.items.lights = not "nolights" in bits
		if "dark" in bits:
			game.shift.state.power = false
			game.shift.power = false
		var task: SpotLight3D = game.desk._fixture.task
		task.shadow_enabled = not "noshadow" in bits
		task.light_specular = Room.SHADOWED if task.shadow_enabled else .5
		game._sync(0.)
		var env: Environment = game.environment
		if "lin" in bits:
			env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			env.tonemap_exposure = 1.
			env.glow_enabled = false
			env.adjustment_enabled = false
			env.fog_enabled = false
			game.vignette.set_shader_parameter("aperture",1.)
			for item in game.find_children("*","CanvasLayer",true,false): item.visible = false
		var torch: SpotLight3D = game.player.torch
		torch.visible = "torch" in bits
		if torch.visible:
			var eye: Camera3D = root.get_camera_3d()
			game.player.set_physics_process(false)
			torch.get_parent().global_transform = eye.global_transform
		if "flash" in bits: game.storm._set_flash(1.)
		if "off" in bits: task.visible = false
		for bit in bits:
			if bit.begins_with("p="):
				var v := bit.substr(2).split_floats("_")
				RenderingServer.global_shader_parameter_set("room_power",Vector4(v[0],v[1],v[2],v[3]))
				task.light_energy = v[0]/PI
			if bit.begins_with("g="):
				var v := bit.substr(2).split_floats("_")
				RenderingServer.global_shader_parameter_set("room_glow",Vector4(v[0],v[1],v[2],v[3]))
		for i in 3: await physics_frame
		for i in (24 if "settle" in bits or "red" in bits else 5): await process_frame
		if "flash" in bits: game.storm._set_flash(1.)
		Room.adapt(20.)
		RenderingServer.force_draw(true,.02)
		root.get_texture().get_image().save_png(out.path_join(arg.replace("+","_")+".png"))
		print("LOOK ",arg," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," prim ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," task ",task.light_energy," mask ",task.light_cull_mask," vis ",task.is_visible_in_tree()," rss ",rss()," video ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576)
		task.visible = true
		game.shift.state.power = true
		game.shift.power = true
	quit()
