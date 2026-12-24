extends CanvasLayer
## Draws every material of the station once, in every kind of light it can meet,
## before the title comes up.
##
## The renderer builds a program for a material the first time it is drawn, and
## another one whenever a new kind of light falls on it. On a graphics card that
## takes a good part of a second for each pair of eyes full of new things, so the
## first flashlight or the first look into the hall would stop the picture.
## What is built stays on the disk. Only the first start takes long.
##
## Nothing in the station is moved or switched for this. Lights, cameras and
## visibility are only told to the renderer, and it is told the truth again at
## the end.

const Type := preload("res://ui/skin.gd")
## New programs that one frame may have to wait for, counted in materials.
const AT_ONCE := 2
## Everything that is ever drawn fits into this view from above. The eye must
## have a real angle. Twigs and rain are never thinner than a pixel, and seen
## without perspective a pixel would count as many kilometres wide. Each of a
## hundred thousand twigs would then fill the whole picture.
const HEIGHT := 2500.
const ANGLE := 100.
## Seconds before the wait is explained, and before a key may cut it short.
const PATIENCE := 1.2
## Made at the first touch.
const LATER := ["res://desk/hand.gd","res://desk/tap.gd","res://desk/radio_reach.gd","res://desk/pencil/writing.gd",
	"res://desk/knock.gd","res://desk/pad.gd"]
## Where the pages, the pens and the camera pictures come from. They are drawn
## flat, and most of them do not exist before somebody opens one.
const FLAT := ["res://ui","res://duty","res://storm","res://campaign"]
## What is written or drawn by hand is not laid on as a sheet only. Lines and
## shapes have programs of their own.
const STROKES := ["dateline","held_mark","ink","ink_wax","lit","typed","wax"]
## Where the finishes of solid things come from. Those of the line room are only
## needed by the longer edition. The hub is what the open town adds to the station.
const SOLID := ["res://world","res://fixtures","res://desk","res://desk/pencil","res://storm","res://storm/relay","res://watch",
	"res://art","res://duty","res://epilogue","res://campaign","res://town/hub","res://town/people","res://town/first"]
const NEXT_DOOR := "wing_"
## Her own hands out in the town. They are there when the night begins, and come up with the first light.
const HANDS := "res://town/held"
## The cameras along the river, built when somebody tunes to them. Loaded for the
## drawing and let go again: a preload would keep their pictures for the whole night.
const FIELD := "res://storm/relay.gd"
## Which lights burn. A thing meets no other mixture than one of these.
## A lamp that throws a shadow counts apart from one that does not.
enum Light {ALL, NONE, BULBS, CONES, LAMPS, ROOM, AS_FOUND}
const REHEARSED := [Light.NONE,Light.BULBS,Light.LAMPS,Light.ROOM,Light.CONES,Light.ALL]

var steps := 0
var done := 0
var skipped := false
var closing := false	# Somebody closed the window meanwhile.
var told := {}		# What the renderer last heard about each thing: shown or not.
var _items := []		# [instance, node]
var _worlds := {}
var _groups := []		# Lists of instances that share a material.
var _pages: Array[Shader] = []
var _lights: Array[Light3D] = []
var _views := []		# [viewport, own camera, camera of the renderer]
var _own: Array[RID] = []
var _beam := RID()		# A flashlight that reaches everything.
var _bulb := RID()		# And a bulb. What is picked up meets lamps it did not lie under.
var _spare: Node3D		# Holds one of each thing that the station does not have yet.
var _cover: ColorRect
var _words: Label
var _share: Label
var _clock := 0
var _began := 0

## Tools bring a tree of their own and look at single places. A processor that
## draws has nothing to gain, because it prepares no programs for a card.
static func wanted(tree: SceneTree) -> bool:
	if OS.get_cmdline_user_args().has("--rehearse"): return true
	if DisplayServer.get_name()=="headless" or tree.get_script()!=null: return false
	return not is_drawn_by_processor(RenderingServer.get_video_adapter_name())

static func is_drawn_by_processor(adapter: String) -> bool:
	var name_ := adapter.to_lower()
	return ["llvmpipe","softpipe","swiftshader","basic render"].any(func(word: String) -> bool: return name_.contains(word))

func _ready() -> void:
	name = "Rehearsal"
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS

func _notification(what: int) -> void:
	# Cameras that the renderer still looks through must not outlive the station.
	# Everything is put back first, then the game closes as it does at any time.
	if what==NOTIFICATION_WM_CLOSE_REQUEST and _clock>0:
		closing = true
		skipped = true

func _input(event: InputEvent) -> void:
	if _clock==0: return
	get_viewport().set_input_as_handled()
	if _seconds()<PATIENCE or not event.is_pressed() or event.is_echo(): return
	# The game's own key for skipping, and two that nobody presses for nothing. A click, the volume or a change of windows
	# means something else.
	if (event is InputEventKey and not event.alt_pressed and event.keycode in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE]) or (
		event is InputEventJoypadButton and event.button_index==JOY_BUTTON_X): skipped = true

## Returns when the station may be shown.
func run(game) -> void:
	_clock = Time.get_ticks_usec()
	_began = _clock
	_lay_cover()
	var tree := get_tree()
	tree.paused = true
	gather(game)
	_take_over(game)
	_tell()
	await tree.process_frame
	# What was pressed on a window that did not answer yet counts for nothing.
	_clock = Time.get_ticks_usec()
	skipped = closing
	for i in range(0,_pages.size(),AT_ONCE):
		await _leaf_through(_pages.slice(i,i+AT_ONCE))
		if skipped: break
	for group: Array in [] if skipped else _groups:
		_open_worlds(group)
		var since := Time.get_ticks_usec()
		for state: int in REHEARSED:
			_light(state)
			_show(group,true)
			RenderingServer.force_draw(false,.02)
			_show(group,false)
			# A slow driver takes seconds for one group. The window answers meanwhile.
			if Time.get_ticks_usec()-since>100000:
				_tell()
				await tree.process_frame
				if skipped: break
				since = Time.get_ticks_usec()
		done += 1
		_tell()
		await tree.process_frame
		if skipped: break
	_blank()
	_give_back()
	tree.paused = false

## Lifts the cover from the picture that is under it by now.
func leave() -> void:
	_clock = 0
	for i in 2: await get_tree().process_frame
	var fade := create_tween()
	fade.tween_property(_cover,"color:a",0.,.7)
	fade.parallel().tween_property(_words,"modulate:a",0.,.2)
	fade.parallel().tween_property(_share,"modulate:a",0.,.2)
	await fade.finished
	queue_free()

## Finds everything that can be drawn, shown or not, and sorts it by material.
func gather(game) -> void:
	_make_ready(game)
	var by_kind := {}
	for node in game.find_children("*","GeometryInstance3D",true,false):
		_items.append([node.get_instance(),node])
		_worlds[node.get_instance()] = node.get_world_3d()
		for kind: String in kinds(node):
			if not by_kind.has(kind): by_kind[kind] = []
			by_kind[kind].append(node.get_instance())
	var many: Array = by_kind.values()
	for i in range(0,many.size(),AT_ONCE):
		var group := []
		for part: Array in many.slice(i,i+AT_ONCE): group.append_array(part)
		_groups.append(group)
	_pages = flat()
	steps = _groups.size()+ceili(_pages.size()/float(AT_ONCE))
	for node in game.find_children("*","Light3D",true,false): _lights.append(node)

## Everything drawn on the glass in front of the station and not in it.
static func flat() -> Array[Shader]:
	var found: Array[Shader] = []
	for place: String in FLAT:
		if not DirAccess.dir_exists_absolute(place): continue
		for file in ResourceLoader.list_directory(place):
			if file.get_extension()!="gdshader": continue
			var shader: Shader = load(place.path_join(file))
			if shader and shader.get_mode()==Shader.MODE_CANVAS_ITEM: found.append(shader)
	return found

## A few pixels of each, under the cover.
func _leaf_through(pages: Array[Shader]) -> void:
	var scraps := []
	for shader in pages:
		var scrap := ColorRect.new()
		scrap.material = ShaderMaterial.new()
		scrap.material.shader = shader
		scrap.size = Vector2(8.,8.)
		scrap.position = Vector2(12.*scraps.size(),0.)
		if shader.resource_path.get_file().get_basename() in STROKES: scrap.draw.connect(_scribble.bind(scrap))
		add_child(scrap)
		move_child(scrap,0)
		scraps.append(scrap)
	# A sheet reaches the renderer only at the end of the frame that made it.
	await get_tree().process_frame
	RenderingServer.force_draw(false,.02)
	for scrap in scraps: scrap.queue_free()
	done += 1
	_tell()
	await get_tree().process_frame

static func _scribble(scrap: ColorRect) -> void:
	var corners := PackedVector2Array([Vector2.ZERO,Vector2(8.,0.),Vector2(0.,8.)])
	scrap.draw_colored_polygon(corners,Color.TRANSPARENT)
	scrap.draw_primitive(corners,PackedColorArray([Color.TRANSPARENT]),corners)

## Some parts are made only when they are needed.
func _make_ready(game) -> void:
	game.video._stand_in()
	game.video.actor.visible = false
	if game.storm.focus.lens: game.storm.focus._stock(game.player.camera)
	for pane in game.storm._panes:
		if pane.lens: pane._stock()
	game.storm.set_out()
	_spare = Node3D.new()
	add_child(_spare)
	for path: String in LATER: _spare.add_child(load(path).new())
	for place in load(FIELD).SITES: _spare.add_child(place.new())
	if game._campaign_ready() and not is_instance_valid(game.station.service):
		# The line room asks for its own shaders and maps, and lets them go again.
		var next_door = load("res://world/line_room.gd").new()
		next_door._bevels = game.station._bevels
		_spare.add_child(next_door)
	_make_up_for(game)
	# The console in the line room is made by the desk, when that edition begins.
	if game._campaign_ready(): _spare.add_child(load("res://desk/telemetry.gd").new())

## Some finishes are first put on in the middle of a night: a ticket on its peg,
## the reels while they fly back, a coat on the monitor. A small leaf of each does
## the same for the card, and nothing new can be forgotten here.
func _make_up_for(game) -> void:
	var known := {}
	for node in game.find_children("*","GeometryInstance3D",true,false):
		# A stroke that nobody has drawn yet has a finish and no shape.
		if node is MeshInstance3D and (node.mesh==null or node.mesh.get_surface_count()==0): continue
		for material in worn(node):
			if material is ShaderMaterial and material.shader: known[material.shader.resource_path] = true
	var hands := HANDS+"/held.gd"
	for place: String in SOLID+([HANDS] if ResourceLoader.exists(hands) and load(hands).wanted() else []):
		if not DirAccess.dir_exists_absolute(place): continue
		for file in ResourceLoader.list_directory(place):
			var path := place.path_join(file)
			if file.get_extension()!="gdshader" or known.has(path): continue
			if file.begins_with(NEXT_DOOR) and not game._campaign_ready(): continue
			var one := leaf(path)
			if one: _spare.add_child(one)

## A small piece of something that wears this finish. Nothing for one that is drawn flat.
static func leaf(path: String) -> MeshInstance3D:
	var shader: Shader = load(path)
	if not shader or shader.get_mode()!=Shader.MODE_SPATIAL: return null
	var one := MeshInstance3D.new()
	one.name = path.get_file().get_basename().to_pascal_case()
	one.mesh = QuadMesh.new()
	one.layers = 0xFFFFF	# The wet floor of the hall mirrors some of them.
	one.material_override = ShaderMaterial.new()
	one.material_override.shader = shader
	return one

## Every material on a thing, with the ones that lie on top of another.
static func worn(node: GeometryInstance3D) -> Array[Material]:
	var stock: Array[Material] = [node.material_override,node.material_overlay]
	if node.material_override==null:
		if node is MeshInstance3D:
			for i in node.get_surface_override_material_count(): stock.append(node.get_active_material(i))
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			var mesh: Mesh = node.multimesh.mesh
			for i in mesh.get_surface_count(): stock.append(mesh.surface_get_material(i))
	var found: Array[Material] = []
	for material in stock:
		while material:
			found.append(material)
			material = material.next_pass
	return found

## One name for every program that the surfaces of a thing need.
static func kinds(node: GeometryInstance3D) -> Array:
	var crowd := "crowd " if node is MultiMeshInstance3D or node is GPUParticles3D or node is CPUParticles3D else ""
	var found := {}
	for material in worn(node): found[crowd+kind(material)] = true
	if found.is_empty(): found[crowd+node.get_class()] = true
	return found.keys()

## Materials without a shader of their own share one whenever all their
## switches agree, whatever their colours and pictures are.
static func kind(material: Material) -> String:
	if material is ShaderMaterial: return str(material.shader.get_rid().get_id()) if material.shader else "none"
	var switches := PackedStringArray()
	for property in material.get_property_list():
		if property.type in [TYPE_BOOL,TYPE_INT] and property.usage&PROPERTY_USAGE_STORAGE and property.name!="render_priority":
			switches.append(str(material.get(property.name)))
		elif property.type==TYPE_OBJECT and property.usage&PROPERTY_USAGE_STORAGE:
			switches.append("+" if material.get(property.name) else "-")
	return "standard "+"".join(switches)

static func above() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0.,HEIGHT,0.))

func _seconds() -> float:
	return (Time.get_ticks_usec()-_clock)/1000000.

# ---- What only the renderer is told

func _take_over(game) -> void:
	for item: Array in _items: _say(item[0],false)
	var world: World3D = get_viewport().find_world_3d()
	for view: Viewport in [get_viewport()]+game.find_children("*","SubViewport",true,false):
		var eye := view.get_camera_3d()
		if not eye or view.disable_3d: continue
		var stand := RID()
		if view.find_world_3d()==world:
			stand = RenderingServer.camera_create()
			_own.append(stand)
			RenderingServer.camera_set_perspective(stand,ANGLE,.5,HEIGHT*2.)
			RenderingServer.camera_set_transform(stand,above())
			# The eye itself sees the yard through the door and through the lens.
			RenderingServer.camera_set_cull_mask(stand,eye.cull_mask|(game.storm.focus.YARD if view==get_viewport() else 0))
			if eye.environment: RenderingServer.camera_set_environment(stand,eye.environment.get_rid())
			RenderingServer.viewport_attach_camera(view.get_viewport_rid(),stand)
			if view is SubViewport: RenderingServer.viewport_set_update_mode(view.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_ALWAYS)
		_views.append([view,eye,stand])
	# The flashlight can be carried anywhere. One like it shines on all there is.
	var torch: SpotLight3D = game.player.torch
	var beam := RenderingServer.spot_light_create()
	_own.append(beam)
	RenderingServer.light_set_shadow(beam,torch.shadow_enabled)
	RenderingServer.light_set_cull_mask(beam,torch.light_cull_mask)
	RenderingServer.light_set_param(beam,RenderingServer.LIGHT_PARAM_RANGE,HEIGHT)
	RenderingServer.light_set_param(beam,RenderingServer.LIGHT_PARAM_SPOT_ANGLE,80.)
	_beam = RenderingServer.instance_create2(beam,world.scenario)
	_own.append(_beam)
	RenderingServer.instance_set_layer_mask(_beam,torch.layers)
	RenderingServer.instance_set_transform(_beam,Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0.,60.,0.)))
	var bulb := RenderingServer.omni_light_create()
	_own.append(bulb)
	RenderingServer.light_set_cull_mask(bulb,torch.light_cull_mask)
	RenderingServer.light_set_param(bulb,RenderingServer.LIGHT_PARAM_RANGE,HEIGHT)
	_bulb = RenderingServer.instance_create2(bulb,world.scenario)
	_own.append(_bulb)
	RenderingServer.instance_set_layer_mask(_bulb,torch.layers)

## A thing held to the eye lies in a small world of its own, with one light. One
## picture of it is enough.
func _open_worlds(group: Array) -> void:
	for entry: Array in _views:
		if entry[2].is_valid(): continue
		var view: Viewport = entry[0]
		if group.any(func(item: RID) -> bool: return _worlds.get(item)==view.find_world_3d()):
			RenderingServer.viewport_set_update_mode(view.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_ONCE)

func _say(item: RID, shown: bool) -> void:
	told[item] = shown
	RenderingServer.instance_set_visible(item,shown)

func _light(state: int) -> void:
	for light in _lights:
		var burns := state==Light.ALL
		match state:
			Light.AS_FOUND: burns = light.is_visible_in_tree()
			Light.BULBS: burns = light is OmniLight3D
			Light.CONES: burns = light is SpotLight3D
			Light.LAMPS: burns = light.shadow_enabled
			Light.ROOM: burns = light is OmniLight3D or light.shadow_enabled
		_say(light.get_instance(),burns)
	if _beam.is_valid(): RenderingServer.instance_set_visible(_beam,state in [Light.ALL,Light.CONES,Light.LAMPS,Light.ROOM])
	if _bulb.is_valid(): RenderingServer.instance_set_visible(_bulb,state in [Light.ALL,Light.BULBS,Light.ROOM])

func _show(group: Array, on: bool) -> void:
	for item: RID in group: _say(item,on)

## A screen that keeps its last picture must not keep one of these.
func _blank() -> void:
	for entry: Array in _views:
		if entry[2].is_valid(): RenderingServer.camera_set_cull_mask(entry[2],0)
	RenderingServer.force_draw(false,.02)

func _give_back() -> void:
	for item: Array in _items:
		if is_instance_valid(item[1]): _say(item[0],item[1].is_visible_in_tree())
	_light(Light.AS_FOUND)
	for entry: Array in _views:
		var view: Viewport = entry[0]
		if entry[2].is_valid(): RenderingServer.viewport_attach_camera(view.get_viewport_rid(),entry[1].get_camera_rid())
		if view is SubViewport: RenderingServer.viewport_set_update_mode(view.get_viewport_rid(),view.render_target_update_mode)
	_beam = RID()
	_bulb = RID()
	_own.reverse()
	for own in _own: RenderingServer.free_rid(own)
	_own.clear()
	_spare.free()

# ---- What the player sees meanwhile

func _lay_cover() -> void:
	_cover = ColorRect.new()
	_cover.color = Color("0b0f10")
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.draw.connect(_scribble.bind(_cover))	# Lines without a finish of their own.
	add_child(_cover)
	_words = _line(Type.BODY,17,Color("9aa39d"),-76.)
	_share = _line(Type.MONO,15,Color("c9a56a"),-104.)

func _line(font: Font, size_: int, ink: Color, up: float) -> Label:
	var line := Label.new()
	line.add_theme_font_override("font",font)
	line.add_theme_font_size_override("font_size",size_)
	line.add_theme_color_override("font_color",ink)
	add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	line.offset_left = 56.
	line.offset_top = up
	return line

func _tell() -> void:
	if Time.get_ticks_usec()-_began<PATIENCE*1e6: return
	_words.text = "Getting the station ready for your graphics card. Later starts are quicker.\nSpace, or X on a controller, skips this, but then the picture may stop for a moment during play."
	_share.text = "%d %%"%roundi(100.*done/maxi(steps,1))
