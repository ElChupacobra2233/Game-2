extends SceneTree
## Pictures of one place without the game round it. Run from the root of the repository:
##
##     godot --path game --disable-render-loop --fixed-fps 60 --resolution 1600x900 --audio-driver Dummy \
##         -s ../tools/kit/look.gd -- motel /some/folder [name ...]
##
## tools/town/<place>/views.gd lists the pictures: const VIEWS := {"door":{"from":Vector3(),
## "to":Vector3(),"torch":true,"fov":70., "state":"", "power":Vector4.ONE}}. from and to are
## in the numbers of the place. If game/town/<place>/place.gd can stand alone it is built,
## otherwise the model is dressed as it is.
const Atmosphere := preload("res://world/atmosphere.gd")
const Torch := preload("res://world/torch.gd")
const ORIGIN := Vector3(-700.,0.,-100.)

var step := 1./60.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var words := OS.get_cmdline_user_args()
	var name := words[0]
	var out := words[1] if words.size()>1 else "/tmp"
	var told: Dictionary = (load(ProjectSettings.globalize_path("res://").path_join("../tools/town/"+name+"/views.gd")) as GDScript).get_script_constant_map()
	var views: Dictionary = told.VIEWS
	root.msaa_3d = Viewport.MSAA_4X
	root.use_debanding = false
	var world := Node3D.new()
	root.add_child(world)
	var sky := WorldEnvironment.new()
	var environment := Environment.new()
	Atmosphere.fill(environment)
	sky.environment = environment
	world.add_child(sky)
	var place := Node3D.new()
	place.position = ORIGIN
	world.add_child(place)
	var light
	var set_: Node3D
	var stage
	if told.has("STAGE"):
		# A room with a script of its own: views call it with "do":[["work",2,0.], ...].
		var host = (load("res://town/place.gd") as GDScript).new()
		host.town = Quiet.new()
		place.add_child(host)
		stage = (load(told.STAGE) as GDScript).new()
		stage.build(host,Transform3D(Basis(Vector3.UP,float(told.get("YAW",0.))),Vector3.ZERO))
		light = stage.light
		set_ = stage.model
		place = stage
	else:
		light = load("res://town/place_light.gd").new(place,"res://town/"+name)
		set_ = (load("res://town/"+name+"/set.glb") as PackedScene).instantiate()
		place.add_child(set_)
		light.dress(set_)
		_solid(set_,place)
	var eye := Camera3D.new()
	eye.near = .03
	eye.far = 200.
	world.add_child(eye)
	eye.make_current()
	var torch := Torch.new()
	eye.add_child(torch)
	torch.process_priority = 0
	var wanted := words.slice(2)
	for key: String in views:
		if wanted.size() and not key in wanted: continue
		var v: Dictionary = views[key]
		var state := String(v.get("state",""))
		if stage:
			for call: Array in v.get("do",[]): stage.callv(call[0],call.slice(1))
		else: light.turn_to(state,set_ if state else null)
		for node in set_.find_children("*","Node3D",true,false):
			var at := String(node.name)
			if at in v.get("hide",[]): node.visible = false
			elif at in v.get("show",[]): node.visible = true
		if not stage: light.level_all(v.get("power",Vector4.ONE))
		eye.fov = v.get("fov",70.)
		eye.global_position = place.to_global(v.from)
		eye.look_at(place.to_global(v.to),Vector3.UP if absf((v.to-v.from).normalized().y)<.98 else Vector3.FORWARD)
		torch.visible = v.get("torch",false)
		# The flashlight follows the eye and comes up in a tenth of a second.
		for i in (12 if torch.visible else 2):
			await physics_frame
			await process_frame
		RenderingServer.force_draw(true,step)
		var picture := root.get_texture().get_image()
		picture.save_png(out.path_join(key+".png"))
		print("%s  %d draws  %d triangles  %.1f MB of pictures" % [key,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1e6])
	light.close()
	quit()

## A town in which nothing is heard and nothing happens.
class Quiet extends RefCounted:
	func shot(_a, _b, _c, _d) -> void: pass
	func loop(_a, _b, _c, _d, _e) -> int: return 0
	func stop(_a) -> void: pass
	func level(_a, _b) -> void: pass
	func carry(_a, _b) -> void: pass
	func voice(_a, _b, _c) -> void: pass
	func mouth(_a, _b) -> void: pass
	func expect(_a) -> void: pass

## Walls for the ray of the flashlight.
func _solid(model: Node3D, place: Node3D) -> void:
	for node: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = node.mesh.create_trimesh_shape()
		body.add_child(shape)
		place.add_child(body)
		body.global_transform = node.global_transform
