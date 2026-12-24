extends RefCounted
## Draws everything of a place once while the screen is still black on the way
## there, shown or not. Otherwise the picture would stop for a moment when the
## player first turns round, lifts the flashlight, or finds what a mission brings
## out only later.
##
## world/rehearsal.gd does this for the station before the title and says why.
## Out here it is done with and without the flashlight, and both with and without the few
## lamps that a place burns itself, those that throw shadows and those that throw none. The
## renderer leaves out every lamp that is not in the picture, so whoever turns away from one
## needs a program without it. Nothing in the place is moved or switched. Only the renderer
## is told, and the truth again at the end.
##
## What hangs on her eyes, her arms (held/held.gd), comes along into every place. It has
## been drawn before the title, but in the fog of the station, and out here there is none.
##
## Water shows the place a second time (school/mirror.gd, cells/mirror.gd). A picture of its own needs
## programs of its own, and a place switches it on only where the water comes into sight: that would
## be the first step into the dark. So its eye is lent out here as well.

const Rehearsal := preload("res://world/rehearsal.gd")
## Microseconds of a frame after which the next one begins. What the disk has
## already takes no time, and a new program takes as long as it takes.
const BUSY := 30000
## The flashlight that reaches everything hangs this high and looks down.
const BEAM := 600.

static var told := {}	# What the renderer has last heard about each thing. For the test.
static var far := {}	# Whether it draws that thing from any distance now.

static func wanted(tree: SceneTree) -> bool: return Rehearsal.wanted(tree)

## Returns as soon as the place may be seen, with the number of kinds it has drawn.
static func run(place: Node3D, player) -> int:
	var tree: SceneTree = player.get_tree()
	var view: Viewport = player.get_viewport()
	told.clear()
	far.clear()
	# Trees, water and rain are made only after build(), at the end of the frame.
	for i in 2: await tree.process_frame
	if not _stands(place): return 0
	var spare := _leaves(place)
	var things: Array[Node] = place.find_children("*","GeometryInstance3D",true,false)
	things.append_array(player.camera.find_children("*","GeometryInstance3D",true,false))
	var lamps := place.find_children("*","Light3D",true,false).filter(func(lamp: Light3D) -> bool: return lamp.is_visible_in_tree())
	var small := things.filter(func(thing: GeometryInstance3D) -> bool: return thing.visibility_range_begin>0. or thing.visibility_range_end>0.)
	_from_afar(small,true)
	var kinds := {}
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
	var lent := _lend(place)
	RenderingServer.instance_set_layer_mask(beam,torch.layers)
	RenderingServer.instance_set_transform(beam,Transform3D(Basis(Vector3.RIGHT,-PI*.5),place.global_position+Vector3.UP*BEAM))
	_say(things+[torch],false)
	RenderingServer.viewport_attach_camera(view.get_viewport_rid(),eye)
	var since := Time.get_ticks_usec()
	for kind: String in kinds:
		_say(kinds[kind],true)
		_draw_along(lent)
		for burning: Array in _by_shadow(lamps):
			_say(lamps,false)
			_say(burning,true)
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
	_give_back(lent)
	if is_instance_valid(spare): spare.free()
	_say(things+lamps+[torch])
	_from_afar(small,false)
	for each: RID in [beam,light,eye]: RenderingServer.free_rid(each)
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

## Ferns and grass are left out a stone's throw away, and the eye up there is much farther off.
static func _from_afar(things: Array, on: bool) -> void:
	for thing in things:
		if not is_instance_valid(thing): continue
		far[thing.get_instance()] = on
		RenderingServer.instance_geometry_set_visibility_range(thing.get_instance(),0. if on else thing.visibility_range_begin,0. if on else thing.visibility_range_end,
			0. if on else thing.visibility_range_begin_margin,0. if on else thing.visibility_range_end_margin,
			RenderingServer.VISIBILITY_RANGE_FADE_DISABLED if on else thing.visibility_range_fade_mode)

## All lamps, none, and one of the two sorts without the other where there are both.
static func _by_shadow(lamps: Array) -> Array:
	var sorts := [lamps.filter(func(lamp: Light3D) -> bool: return lamp.shadow_enabled),
		lamps.filter(func(lamp: Light3D) -> bool: return not lamp.shadow_enabled)]
	if [] in sorts: sorts.clear()
	return [lamps]+sorts+([[]] if lamps else [])

## Every other picture that shows this place, its own eye, and the one that stands in for that.
static func _lend(place: Node3D) -> Array:
	var lent := []
	for picture: SubViewport in place.find_children("*","SubViewport",true,false):
		var own := picture.get_camera_3d()
		if not own or picture.find_world_3d()!=place.get_world_3d(): continue
		var eye := RenderingServer.camera_create()
		RenderingServer.camera_set_perspective(eye,Rehearsal.ANGLE,.5,Rehearsal.HEIGHT*2.)
		RenderingServer.camera_set_transform(eye,Rehearsal.above().translated(place.global_position))
		RenderingServer.camera_set_cull_mask(eye,own.cull_mask)
		if own.environment: RenderingServer.camera_set_environment(eye,own.environment.get_rid())
		RenderingServer.viewport_attach_camera(picture.get_viewport_rid(),eye)
		told[picture.get_viewport_rid()] = eye
		lent.append([picture,own,eye])
	return lent

## A place that goes on meanwhile may have switched it off again.
static func _draw_along(lent: Array) -> void:
	for each: Array in lent:
		if is_instance_valid(each[0]): RenderingServer.viewport_set_update_mode(each[0].get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_ALWAYS)

static func _give_back(lent: Array) -> void:
	for each: Array in lent:
		if is_instance_valid(each[0]) and is_instance_valid(each[1]):
			var picture: RID = each[0].get_viewport_rid()
			RenderingServer.viewport_attach_camera(picture,each[1].get_camera_rid())
			RenderingServer.viewport_set_update_mode(picture,each[0].render_target_update_mode)
			told[picture] = each[1].get_camera_rid()
		RenderingServer.free_rid(each[2])

static func _stands(place) -> bool: return is_instance_valid(place) and place.is_inside_tree()

## Without a second word it is the truth.
static func _say(things: Array, shown: Variant = null) -> void:
	for thing in things:
		if not is_instance_valid(thing): continue
		var seen: bool = thing.is_visible_in_tree() if shown==null else shown
		told[thing.get_instance()] = seen
		# What has never been shown has not told the renderer either where it stands: it would be drawn in the middle
		# of the world, seven hundred metres away. Rain and sparks count from there anyway.
		if seen and not thing.is_visible_in_tree() and not (thing is GPUParticles3D or thing is CPUParticles3D):
			RenderingServer.instance_set_transform(thing.get_instance(),thing.global_transform)
		RenderingServer.instance_set_visible(thing.get_instance(),seen)
