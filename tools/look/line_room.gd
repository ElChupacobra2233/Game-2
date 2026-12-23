extends SceneTree
## Photographs of the line room in the running game (Extended shift). Needs a display.
## ... -s ../tools/look/line_room.gd -- FOLDER VIEW[+dark][+torch][+nolights] ...
const VIEWS := {
	"door":[Vector3(-.1,1.5,4.9),Vector3(1.5,1.35,5.75),63.],
	"enter":[Vector3(1.15,1.5,5.55),Vector3(4.6,1.3,6.0),63.],
	"board":[Vector3(3.2,1.5,6.0),Vector3(4.6,1.4,6.0),63.],
	"south":[Vector3(3.3,1.5,5.2),Vector3(2.5,1.0,7.9),63.],
	"batteries":[Vector3(2.9,1.35,6.6),Vector3(2.6,.55,7.8),55.],
	"cabinet":[Vector3(2.9,1.5,5.6),Vector3(3.9,1.0,4.3),60.],
	"west":[Vector3(4.0,1.5,5.8),Vector3(1.0,1.2,5.9),66.],
	"ceiling":[Vector3(3.3,1.45,7.2),Vector3(2.9,2.7,5.0),66.],
	"floor":[Vector3(1.9,1.5,5.4),Vector3(3.4,.0,6.4),60.],
	"knob":[Vector3(1.9,1.3,6.5),Vector3(1.4,1.0,6.2),50.],
	"frame":[Vector3(3.2,1.4,6.6),Vector3(2.8,1.7,7.9),45.],
	"back":[Vector3(3.9,1.5,7.3),Vector3(1.6,1.2,4.6),66.],
	"player":[], "patch":[], "gates":[], "return":[Vector3(3.7,1.52,6.0),Vector3(1.0,1.35,5.65),63.],
}
var game
var cam := Camera3D.new()

func _init() -> void: run.call_deferred()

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
	game.begin({},true)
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
		if bits[0]=="patch":
			game.shift.state.patch = [3,5,1,6,4,2]
			game._sync(0.)
			game.player.camera.global_transform = Transform3D(Basis.IDENTITY,Vector3(3.3,1.5,6.0))
			game.station.enter(game.player.camera)
		if bits[0]=="gates":
			game.player.camera.global_transform = Transform3D(Basis.IDENTITY,Vector3(2.2,1.5,5.6))
			game.desk.enter(game.player.camera)
		game.items.lights = not "nolights" in bits
		if "dark" in bits:
			game.shift.state.power = false
			game.shift.power = false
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
		for i in 3: await physics_frame
		for i in (24 if "settle" in bits else 5): await process_frame
		RenderingServer.force_draw(true)
		root.get_texture().get_image().save_png(out.path_join(arg.replace("+","_")+".png"))
		print("LINE ",arg," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," prim ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		game.shift.state.power = true
		game.shift.power = true
	quit()
