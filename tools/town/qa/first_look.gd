extends SceneTree
## What does the graphics driver still have to build when a place is seen for the
## first time? Run it by first_look.sh, which has the driver write down every
## program it builds. game/town/warm.gd has drawn the place before, so the answer
## has to be nothing: not when she turns round, not when the flashlight comes on,
## and not when a mission brings out what was hidden until then, and not when water that
## shows it all a second time comes into sight. With "cold" it does not draw before, and
## says how much that is. It also looks whether a tree of a MultiMesh stands mirrored and
## would be black in the flashlight, as warm.gd does for everything else.

class Night extends RefCounted:
	var state := {"place":"","radio":true}
	var history: Array[String] = []
	func act(_event: String) -> void: pass
	func has(_event: String) -> bool: return false

const LOOKS := [["ahead",0.,false],["back",PI,false],["to the side",PI*.5,false],["flashlight ahead",0.,true],["flashlight back",PI,true]]

func _initialize() -> void: _run.call_deferred()

func _built() -> int: return DirAccess.get_files_at(OS.get_environment("MESA_SHADER_CAPTURE_PATH")).size()

## The number of programs that are built for one picture.
func _look() -> int:
	var before := _built()
	RenderingServer.force_draw(false,.02)
	RenderingServer.force_sync()
	return _built()-before

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	root.add_child(world)
	var player = load("res://dispatcher.gd").new()
	root.add_child(player)
	var town = load("res://town/town.gd").new()
	root.add_child(town)
	town.bind(player)
	town.night = Night.new()
	for i in 2: _look()
	var before := _built()
	town.land("station>"+args[0])
	player.torch.visible = false
	var kinds := 0
	if args.has("cold"): await process_frame
	else: kinds = await load("res://town/warm.gd").run(town.place,player)
	var warmed := _built()-before
	var out := PackedStringArray()
	var late := 0
	for look in LOOKS:
		player.face(look[1],-.1)
		player.torch.visible = look[2]
		var fresh := _look()
		late += fresh
		out.append("%s %d" % [look[0],fresh])
	var hidden := 0
	for thing: Node3D in town.place.find_children("*","GeometryInstance3D",true,false):
		if not thing.is_visible_in_tree(): hidden += 1
		var up: Node = thing
		while up is Node3D and up!=town.place:
			up.visible = true
			up = up.get_parent()
	for lit in [true,false]:
		player.torch.visible = lit
		for turn in 2:
			player.face(PI*turn,-.1)
			late += _look()
	var second: Array = town.place.find_children("*","SubViewport",true,false).filter(func(picture: SubViewport) -> bool: return picture.get_camera_3d()!=null)
	for picture: SubViewport in second:
		picture.size = Vector2i(160,90)
		picture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var wet := 0
	for lit in [true,false]:
		player.torch.visible = lit
		for turn in 2 if second else 0:
			player.face(PI*turn,-.1)
			for picture: SubViewport in second:
				picture.get_camera_3d().global_transform = player.camera.global_transform
				picture.get_camera_3d().force_update_transform()
			wet += _look()
	late += wet
	out.append("in %d second pictures %d" % [second.size(),wet])
	out.append("with %d hidden things shown %d in all" % [hidden,late])
	var turned := PackedStringArray()
	for many: MultiMeshInstance3D in town.place.find_children("*","MultiMeshInstance3D",true,false):
		if many.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not many.multimesh or many.multimesh.transform_format!=MultiMesh.TRANSFORM_3D: continue
		for i in many.multimesh.instance_count:
			if (many.global_basis*many.multimesh.get_instance_transform(i).basis).determinant()<0.:
				turned.append(many.name); break
	if turned: out.append("mirrored and black in the flashlight: "+" ".join(turned))
	# Without a single program the driver has not written anything down.
	var good: bool = late==0 and before+warmed>0 and not args.has("cold") and turned.is_empty()
	print("%s: %d programs for %d kinds on the way there. New ones afterwards: %s" % [args[0],warmed,kinds,", ".join(out)])
	print("FIRST LOOK  %s  %s" % ["ok" if good else "NOT OK",args[0]])
	quit(0 if good else 1)
