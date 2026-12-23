extends SceneTree
## The south hall with something in the hands, for pictures of a grip before it goes into
## the game. It waits for lines in build/things/ask.txt: a name and a dictionary that
## changes the settings in work.gd, fresh to load everything again, or quit. The pictures
## go to build/things/pic. A window is needed:
##
##     echo 'a {"show":["torch","hook"]}' > build/things/ask.txt
##     godot --path game --audio-driver Dummy --disable-render-loop -s ../tools/things/scene/scene.gd
static var HOME := OS.get_environment("HELD_HOME")+"/" if OS.has_environment("HELD_HOME") else ProjectSettings.globalize_path("res://")+"../"
const LAYER := 1<<9
var stage: Node3D
var camera: Camera3D
var room: Node3D
var torch: SpotLight3D
var beam: MeshInstance3D

func _initialize() -> void: _run.call_deferred()

func work() -> RefCounted:
	var s := GDScript.new()
	s.source_code = FileAccess.get_file_as_string(HOME+"tools/things/scene/work.gd")
	if s.reload()!=OK: return null
	var w: RefCounted = s.new()
	w.stage = stage
	w.camera = camera
	w.room = room
	w.torch = torch
	w.beam = beam
	w.tree = self
	var air := ShaderMaterial.new()
	air.shader = w.shader("beam.gdshader")
	beam.material_override = air
	return w

func _run() -> void:
	seed(14111997)
	stage = Node3D.new()
	root.add_child(stage)
	root.msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	load("res://world/atmosphere.gd").fill(env)
	camera = Camera3D.new()
	camera.environment = env
	stage.add_child(camera)
	camera.current = true
	camera.near = .027
	room = load("res://world/station.gd").new()
	stage.add_child(room)
	room.set_process(false)
	for light in room.find_children("*","Light3D",true,false): light.light_cull_mask &= ~(room._hall.TRACED|LAYER)
	torch = load("res://world/torch.gd").new()
	camera.add_child(torch)
	torch.set_process(false)
	beam = MeshInstance3D.new()
	beam.custom_aabb = AABB(Vector3.ONE*-20.,Vector3.ONE*40.)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(beam)
	var ask := HOME+"build/things/ask.txt"
	var now: RefCounted
	DirAccess.make_dir_recursive_absolute(HOME+"build/things/pic")
	print("hall ready ",Time.get_time_string_from_system())
	for wait in 40000:
		if not FileAccess.file_exists(ask):
			OS.delay_msec(200)
			continue
		var lines := FileAccess.get_file_as_string(ask).split("\n",false)
		DirAccess.remove_absolute(ask)
		for line in lines:
			if line=="quit":
				quit()
				return
			if now==null or line=="fresh":
				if now: now.clear()
				now = work()
				if now==null: break
				if line=="fresh": continue
			var cut := line.find(" ")
			var set_: Dictionary = now.START.duplicate(true)
			if cut>0: set_.merge(JSON.parse_string(line.substr(cut+1)),true)
			await now.shot(line if cut<0 else line.left(cut),set_)
	quit()
