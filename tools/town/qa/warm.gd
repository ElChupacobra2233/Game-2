extends SceneTree
## Is everything in the nine places drawn once before anybody can see it?
##
##   godot --headless --path game -s ../tools/town/qa/warm.gd -- [release] [place ...]
##
## Every place is entered as in the game and drawn by game/town/warm.gd: all that is
## in it, shown or not, stands in that picture and under that flashlight, once with the
## lamps of the place and once without, and the renderer hears the truth again at the
## end, also when the place goes in the middle.
## Then the finishes of the town: every solid shader under res://town/ is worn by
## something in one of the places, or a leaf stands in for it there or at the station.
## As long as a place is a gray room, what it does not wear yet is only counted. With
## "release" it is a fault. The last line is WARM  ok or WARM  NOT OK, and the exit
## code follows it.

const Rehearsal := preload("res://world/rehearsal.gd")
const PLACES := ["yard","ride","poles","school","house","motel","cells","kit","exchange"]
const NOT_OURS := ["sample","sample_road","clothtest","blank"]	# Nobody goes there in the game.
const UNUSED := ["res://town/air/paint.gdshader"]	# Lines on a road. No place has any.
const FEW := 3

class Night extends RefCounted:
	var state := {"place":"","radio":true}
	var history: Array[String] = []
	func act(_event: String) -> void: pass
	func has(_event: String) -> bool: return false

var warm: GDScript
var town
var player
var arm: MeshInstance3D
var bad := 0
var worn := {}
var gray := PackedStringArray()
var waters := 0

func _initialize() -> void: _run.call_deferred()

func wrong(where: String, why: String) -> void:
	bad += 1
	if bad<=40: print("  %s: %s" % [where,why])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var release := args.has("release")
	var places: Array = Array(args).filter(func(id: String) -> bool: return ResourceLoader.exists("res://town/%s/place.gd" % id))
	warm = load("res://town/warm.gd")
	if warm.wanted(self): wrong("wanted","a tool with a tree of its own waits for it")
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	root.add_child(world)
	player = load("res://dispatcher.gd").new()
	root.add_child(player)
	town = load("res://town/town.gd").new()
	root.add_child(town)
	town.bind(player)
	town.night = Night.new()
	# Her arms hang on her eyes. Something like them stands in for them here.
	arm = MeshInstance3D.new()
	arm.name = "Arm"
	arm.mesh = BoxMesh.new()
	arm.layers = 2048
	arm.material_override = StandardMaterial3D.new()
	player.camera.add_child(arm)
	arm.visible = false
	for id: String in places if places else PLACES: await _enter(id)
	await _gone_meanwhile()
	if places.is_empty():
		_finishes(release)
		if waters<1: wrong("water","no place shows itself a second time any more")
	town.clear()
	var hint := "  only a gray room yet: "+", ".join(gray) if gray else ""
	print("WARM  %s  %d wrong%s" % ["NOT OK" if bad else "ok",bad,hint])
	for each in [town,player,world]: each.free()
	await process_frame
	quit(1 if bad else 0)

func _enter(id: String) -> void:
	town.land("station>"+id)
	if town.where!=id:
		wrong(id,"cannot be entered")
		return
	if town.place.get_script().resource_path.begins_with("res://town/blank/"): gray.append(id)
	for lit in [true,false]:
		player.torch.visible = lit
		var began := Time.get_ticks_msec()
		var drawn: int = await warm.run(town.place,player)
		var things: Array = town.place.find_children("*","GeometryInstance3D",true,false)
		if lit: print("%-9s %4d things of %3d kinds, %d ms" % [id,things.size(),drawn,Time.get_ticks_msec()-began])
		if things.size()<FEW or drawn<1: wrong(id,"there is nothing to draw")
		_told_the_truth(id,things+[arm])
		if lit: _inside_out(id,things)
		for lamp: Light3D in town.place.find_children("*","Light3D",true,false):
			if lamp.light_cull_mask&town.ARMS and not lamp.shadow_enabled: wrong(id,"%s asks for a program more for her arms" % lamp.name)
			var item := lamp.get_instance()
			if not warm.told.has(item):
				if lamp.is_visible_in_tree(): wrong(id,"nothing is ever drawn without %s" % lamp.name)
			elif warm.told[item]!=lamp.is_visible_in_tree(): wrong(id,"the renderer has a wrong idea of %s" % lamp.name)
		_second_pictures(id)
		if lit: _in_the_picture(id,things)
	_look_at_finishes(town.place)
	var leaves: Node3D = warm._leaves(town.place)
	_look_at_finishes(leaves)
	leaves.free()

func _told_the_truth(id: String, things: Array) -> void:
	for thing in things+[player.torch]:
		var item: RID = thing.get_instance()
		if not warm.told.has(item): wrong(id,"%s is never drawn" % thing.name)
		elif warm.told[item]!=thing.is_visible_in_tree(): wrong(id,"the renderer has a wrong idea of %s" % thing.name)
		if thing is Light3D or thing.visibility_range_begin<=0. and thing.visibility_range_end<=0.: continue
		if not warm.far.has(item): wrong(id,"%s is left out so far away" % thing.name)
		elif warm.far[item]: wrong(id,"%s has not got its distance back" % thing.name)

## The renderer turns the shadows of whatever stands mirrored inside out: it lies in its own shadow, and in the
## flashlight it is a black hole. In the finished game that was the boy in the cupboard. Without a display nobody can
## ask where the single trees of a MultiMesh stand: first_look.gd does that.
func _inside_out(id: String, things: Array) -> void:
	for thing: GeometryInstance3D in things:
		if thing.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
		if thing.global_basis.determinant()<0.: wrong(id,"%s stands mirrored and will be black in the flashlight" % town.place.get_path_to(thing))

## Water shows the place once more. That picture has been drawn as well, and has its own eye again.
func _second_pictures(id: String) -> void:
	for picture: SubViewport in town.place.find_children("*","SubViewport",true,false):
		var own := picture.get_camera_3d()
		if not own or picture.find_world_3d()!=town.place.get_world_3d(): continue
		waters += 1
		if not warm.told.has(picture.get_viewport_rid()): wrong(id,"%s is never drawn on the way in" % picture.name)
		elif warm.told[picture.get_viewport_rid()]!=own.get_camera_rid(): wrong(id,"%s has not got its own eye back" % picture.name)
		if own.cull_mask&town.ARMS: wrong(id,"%s shows her arms" % picture.name)

## The eye of warm.gd, built once more as a camera, and its flashlight.
func _in_the_picture(id: String, things: Array) -> void:
	var middle: Vector3 = town.place.global_position
	var eye := Camera3D.new()
	eye.fov = Rehearsal.ANGLE
	eye.near = .5
	eye.far = Rehearsal.HEIGHT*2.
	root.add_child(eye)
	eye.global_transform = Rehearsal.above().translated(middle)
	var sides := eye.get_frustum()
	eye.free()
	var lamp: Vector3 = middle+Vector3.UP*warm.BEAM
	for thing: GeometryInstance3D in things:
		if thing is MeshInstance3D and thing.mesh==null: continue
		var size: AABB = thing.custom_aabb if thing.custom_aabb.has_surface() else thing.get_aabb()
		var box := (thing.global_transform*size).grow(thing.extra_cull_margin)
		for side: Plane in sides:
			if side.is_point_over(box.get_support(-side.normal)):
				wrong(id,"%s lies outside the picture" % thing.name)
				break
		var way := box.get_center()-lamp
		if way.length()>Rehearsal.HEIGHT or way.angle_to(Vector3.DOWN)>deg_to_rad(80.): wrong(id,"the flashlight does not reach %s" % thing.name)
		if not thing.layers&player.torch.light_cull_mask: wrong(id,"%s is on a layer that the flashlight never lights" % thing.name)

func _look_at_finishes(node: Node) -> void:
	for thing in node.find_children("*","GeometryInstance3D",true,false):
		# A thing without a shape shows no finish.
		if thing is MeshInstance3D and (thing.mesh==null or thing.mesh.get_surface_count()==0): continue
		for material in Rehearsal.worn(thing):
			if material is ShaderMaterial and material.shader: worn[material.shader.resource_path] = true

## A save is loaded while it still draws: the place is freed under it.
func _gone_meanwhile() -> void:
	town.land("station>"+PLACES[0])
	var ended := [false]
	var watch := func() -> void:
		await warm.run(town.place,player)
		ended[0] = true
	watch.call()
	await process_frame
	town.clear()
	for i in 12: await process_frame
	if not ended[0]: wrong("a place that goes in the middle","it is never done")
	for item: RID in warm.told:
		if item==player.torch.get_instance() and warm.told[item]!=player.torch.is_visible_in_tree(): wrong("a place that goes in the middle","the flashlight stays off")

func _finishes(release: bool) -> void:
	var missing := PackedStringArray()
	for path in _shaders("res://town"):
		if path.get_base_dir() in Rehearsal.SOLID+[Rehearsal.HANDS] or path in UNUSED: continue	# Drawn before the title, or never.
		if FileAccess.get_file_as_string(path).contains("shader_type spatial") and not worn.has(path): missing.append(path.trim_prefix("res://town/"))
	if missing.is_empty(): return
	print("Worn by nothing in the nine places: "+", ".join(missing))
	if gray.is_empty() or release: wrong("finishes","%d of them are drawn by nobody" % missing.size())

func _shaders(at: String) -> Array:
	var found := []
	for file in DirAccess.get_files_at(at):
		if file.ends_with(".gdshader"): found.append(at.path_join(file))
	for folder in DirAccess.get_directories_at(at):
		if folder not in NOT_OURS: found.append_array(_shaders(at.path_join(folder)))
	return found
