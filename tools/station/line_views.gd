extends SceneTree
## Stills of the line room in the light and with the grading of the game.
## godot --path game --disable-render-loop -s ../tools/station/line_views.gd --
##     [--dir=PATH] NAME[+OPTION...] ...
## Options for any view: dark is an outage, nolights the wall switch off and
## torch the flashlight of the player. Without names every view is taken once.

const Room := preload("res://world/room.gd")
const VIEWS := {
	"arch":[Vector3(-.23,1.51,4.421),Vector3(1.42,1.51,5.856)],
	"arrival":[Vector3(1.146,1.51,5.541),Vector3(4.355,1.423,5.539)],
	"evidence":[Vector3(1.857,1.51,2.073),Vector3(1.947,1.435,3.319)],
	"manual":[Vector3(2.282,1.51,1.746),Vector3(3.53,1.12,1.997)],
	"south":[Vector3(3.55,1.51,5.434),Vector3(2.391,1.26,7.75)],
	"telemetry":[Vector3(2.881,1.51,6.224),Vector3(2.18,1.148,4.671)],
	"bank":[Vector3(1.78,1.51,5.366),Vector3(4.416,1.45,6.019)],
	"west":[Vector3(4.0,1.51,5.8),Vector3(1.0,1.2,5.9)],
	"back":[Vector3(3.9,1.51,7.3),Vector3(1.6,1.2,4.6)],
	"return":[Vector3(3.7,1.51,6.0),Vector3(1.0,1.35,5.65)],
	"ceiling":[Vector3(3.3,1.45,7.2),Vector3(2.9,2.7,5.0)],
	"floor":[Vector3(1.9,1.51,5.4),Vector3(3.4,.0,6.4)],
	"knob":[Vector3(1.9,1.3,6.5),Vector3(1.4,1.0,6.2)],
	"lock":[Vector3(2.2,1.35,5.5),Vector3(1.82,1.0,6.13)],
	"gates":[Vector3.ZERO,Vector3.RIGHT],
	"bay":[Vector3.ZERO,Vector3.RIGHT],
	"preview":[Vector3.ZERO,Vector3.RIGHT],
	"dark":[Vector3.ZERO,Vector3.RIGHT],
	"ready":[Vector3.ZERO,Vector3.RIGHT],
	"ridge":[Vector3.ZERO,Vector3.RIGHT],
	"seen":[Vector3.ZERO,Vector3.RIGHT],
	"lot":[Vector3.ZERO,Vector3.RIGHT],
	"booth":[Vector3.ZERO,Vector3.RIGHT],
}
const CHECKS := ["ready","ridge","seen","lot","booth"]
var folder := ProjectSettings.globalize_path("res://../build/line")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	root.msaa_3d = Viewport.MSAA_2X
	var env := Environment.new()
	preload("res://world/atmosphere.gd").fill(env)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.environment = env
	camera.current = true
	camera.near = .026
	var torch := preload("res://world/torch.gd").new()
	camera.add_child(torch)
	var room = load("res://world/station.gd").new()
	stage.add_child(room)
	# main.gd keeps the old lamps off everything that was traced.
	for light in room.find_children("*","Light3D",true,false):
		light.light_cull_mask &= ~(room._hall.TRACED|Room.WING)
		if not light.is_in_group(Room.LIVE): light.light_cull_mask &= ~Room.TRACED
	var state := {"campaign":true,"chapter":2,"panel":{"gate":1,"head":10.7,"trend":.14,"fault":true},"patch":[3,5,1,6,4,2],
		"power":true,"lights":true,"horror":3,"operator_position":Vector3(2.9,1.51,5.8),"listener_position":Vector3(2.9,1.51,5.8)}
	# The desk brings the spillway console along. Its shadow is in the light.
	var console = load("res://desk/telemetry.gd").new()
	stage.add_child(console)
	console._camera.environment = env
	var names := []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="): folder = arg.trim_prefix("--dir=")
		elif not arg.begins_with("--"): names.append(arg)
	DirAccess.make_dir_recursive_absolute(folder)
	var failed := false
	for name: String in (names if names else VIEWS.keys()):
		var options := name.split("+")
		var key := options[0]
		var now := state.duplicate(true)
		now.power = not (key=="dark" or "dark" in options)
		now.lights = not "nolights" in options
		camera.position = VIEWS[key][0]
		camera.look_at(VIEWS[key][1])
		camera.fov = 63.
		if key in CHECKS:
			now.context = {"lamp":{"stage":key,"source":5}}
			now.patch = [4,0,0,0,3,0]
		room.sync(now)
		console.sync(now)
		torch.visible = "torch" in options
		# The ballasts need a moment, and the lamps follow the last state.
		for i in 40: room._process(1./30.)
		if key in CHECKS or key in ["bay","preview","dark"]: room.enter(camera)
		if key in CHECKS: room.service.panel._focus_cell(Vector2i(0,4))
		if key=="gates":
			console.enter(camera)
			for i in 40: console._process(1./30.)
		if key=="preview":
			var event := InputEventKey.new()
			event.keycode = KEY_ENTER
			event.pressed = true
			room.handle(event)
			event.keycode = KEY_DOWN
			room.handle(event)
		for i in 3: await process_frame
		if DisplayServer.get_name()!="headless":
			RenderingServer.force_draw(true)
			if root.get_texture().get_image().save_png(folder.path_join(name+".png"))!=OK: failed = true
		print("Line room ",name," draws ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" triangles ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		room.leave()
		console.leave()
	quit(int(failed))
