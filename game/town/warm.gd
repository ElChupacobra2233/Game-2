extends RefCounted
## Draws everything of a place once while the screen is still black on the way
## there, shown or not. Otherwise the picture would stop for a moment when the
## player first turns round, lifts the flashlight, or finds what a mission brings
## out only later.
##
## world/rehearsal.gd does this for the station before the title and says why.
## Out here two kinds of light are enough: the lamps of the town are a texture
## (place.gd), so the flashlight is the only light that comes and goes. Nothing in
## the place is moved or switched. Only the renderer is told, and the truth again
## at the end.
##
## What hangs on her eyes, her arms (held/held.gd), comes along into every place. It has
## been drawn before the title, but in the fog of the station, and out here there is none.
## And it goes where the few real lamps are, so it is drawn under one of those as well.

const Rehearsal := preload("res://world/rehearsal.gd")
## Microseconds of a frame after which the next one begins. What the disk has
## already takes no time, and a new program takes as long as it takes.
const BUSY := 30000
## The flashlight that reaches everything hangs this high and looks down.
const BEAM := 600.

static var told := {}	# What the renderer has last heard about each thing. For the test.

static func wanted(tree: SceneTree) -> bool: return Rehearsal.wanted(tree)

## Returns as soon as the place may be seen, with the number of kinds it has drawn.
static func run(place: Node3D, player) -> int:
	var tree: SceneTree = player.get_tree()
	var view: Viewport = player.get_viewport()
	told.clear()
	# Trees, water and rain are made only after build(), at the end of the frame.
	for i in 2: await tree.process_frame
	if not _stands(place): return 0
	var spare := _leaves(place)
	var hers: Array[Node] = player.camera.find_children("*","GeometryInstance3D",true,false)
	var things := place.find_children("*","GeometryInstance3D",true,false)+hers
	var kinds := {}
	var worn_by_her := {}
	for thing in hers:
		for kind: String in Rehearsal.kinds(thing): worn_by_her[kind] = true
	var torch: SpotLight3D = player.torch
	# An eye that does not see the layer of a lamp does not see its light either.
	var layers := torch.layers
	for thing in things:
		layers |= thing.layers
		for kind: String in Rehearsal.kinds(thing): kinds.get_or_add(kind,[]).append(thing)
	var eye := RenderingServer.camera_create()
	RenderingServer.camera_set_perspective(eye,Rehearsal.ANGLE,.5,Rehearsal.HEIGHT*2.)
	RenderingServer.camera_set_transform(eye,Rehearsal.above().translated(place.global_position))
	RenderingServer.camera_set_cull_mask(eye,layers)
	if player.camera.environment: RenderingServer.camera_set_environment(eye,player.camera.environment.get_rid())
	var light := RenderingServer.spot_light_create()
	RenderingServer.light_set_shadow(light,torch.shadow_enabled)
	RenderingServer.light_set_cull_mask(light,torch.light_cull_mask)
	RenderingServer.light_set_param(light,RenderingServer.LIGHT_PARAM_RANGE,Rehearsal.HEIGHT)
	RenderingServer.light_set_param(light,RenderingServer.LIGHT_PARAM_SPOT_ANGLE,80.)
	var beam := RenderingServer.instance_create2(light,place.get_world_3d().scenario)
	RenderingServer.instance_set_layer_mask(beam,torch.layers)
	RenderingServer.instance_set_transform(beam,Transform3D(Basis(Vector3.RIGHT,-PI*.5),place.global_position+Vector3.UP*BEAM))
	var glow := RenderingServer.omni_light_create()
	RenderingServer.light_set_param(glow,RenderingServer.LIGHT_PARAM_RANGE,Rehearsal.HEIGHT)
	var bulb := RenderingServer.instance_create2(glow,place.get_world_3d().scenario)
	RenderingServer.instance_set_layer_mask(bulb,layers)
	RenderingServer.instance_set_transform(bulb,Transform3D(Basis.IDENTITY,place.global_position+Vector3.UP*BEAM))
	RenderingServer.instance_set_visible(bulb,false)
	_say(things+[torch],false)
	RenderingServer.viewport_attach_camera(view.get_viewport_rid(),eye)
	var since := Time.get_ticks_usec()
	for kind: String in kinds:
		_say(kinds[kind],true)
		for near in ([false,true] if worn_by_her.has(kind) else [false]):
			RenderingServer.instance_set_visible(bulb,near)
			for lit in [true,false]:
				RenderingServer.instance_set_visible(beam,lit)
				RenderingServer.force_draw(false,.02)
		_say(kinds[kind],false)
		if Time.get_ticks_usec()-since<BUSY: continue
		await tree.process_frame
		since = Time.get_ticks_usec()
		if not _stands(place): break	# Somebody has loaded a save meanwhile.
	var own := view.get_camera_3d()
	RenderingServer.viewport_attach_camera(view.get_viewport_rid(),own.get_camera_rid() if own else RID())
	if is_instance_valid(spare): spare.free()
	_say(things+[torch])
	for each: RID in [bulb,glow,beam,light,eye]: RenderingServer.free_rid(each)
	return kinds.size()

## Some finishes of a place are put on only later: whoever steps before a lamp, or gets
## in beside her. A leaf of each stands in for them.
static func _leaves(place: Node3D) -> Node3D:
	var known := {}
	for thing in place.find_children("*","GeometryInstance3D",true,false):
		for material in Rehearsal.worn(thing):
			if material is ShaderMaterial and material.shader: known[material.shader.resource_path] = true
	var spare := Node3D.new()
	spare.name = "Spare"
	place.add_child(spare)
	var folders := [(place.get_script() as Script).resource_path.get_base_dir()]
	while folders:
		var folder: String = folders.pop_back()
		for file in ResourceLoader.list_directory(folder):
			var path := folder.path_join(file)
			if file.ends_with("/"): folders.append(path.trim_suffix("/"))
			elif file.get_extension()=="gdshader" and not known.has(path):
				var one := Rehearsal.leaf(path)
				if one: spare.add_child(one)
	return spare

static func _stands(place) -> bool: return is_instance_valid(place) and place.is_inside_tree()

## Without a second word it is the truth.
static func _say(things: Array, shown: Variant = null) -> void:
	for thing in things:
		if not is_instance_valid(thing): continue
		var seen: bool = thing.is_visible_in_tree() if shown==null else shown
		told[thing.get_instance()] = seen
		RenderingServer.instance_set_visible(thing.get_instance(),seen)
