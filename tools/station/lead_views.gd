extends SceneTree
## Inspect the loose end at deterministic times without advancing the shift.

var room
var camera := Camera3D.new()
var board
var state := {"campaign":true,"power":true,"patch":[3,5,1,6,4,2]}
var path := ""

func _initialize() -> void:
	call_deferred("_run")

func _event(id: String) -> void:
	var fields := id.split(":")
	if fields[0]!="patch":
		return
	var destination := int(fields[2])
	var old: int = state.patch.find(destination)
	if old>=0: state.patch[old]=0
	state.patch[int(fields[1])-1] = destination
	room.sync(state)

func _key(key:Key) -> void:
	var input := InputEventKey.new()
	input.keycode=key
	input.pressed=true
	board.handle(input)

func _save(key:String, elapsed:float) -> void:
	board._process(elapsed)
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(path.path_join(key+".png"))
	print("Lead ",key," / ",board._preview_end.position," / ",board._flex.get_shader_parameter("travel"))

func _run() -> void:
	path = ProjectSettings.globalize_path("res://../build/leads")
	DirAccess.make_dir_recursive_absolute(path)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("20394f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("94acbb")
	env.ambient_light_energy = .28
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color("274259")
	env.fog_density = .015
	camera.environment=env
	camera.near=.025
	root.msaa_3d=Viewport.MSAA_2X
	root.add_child(camera)
	camera.current=true
	room=load("res://world/station.gd").new()
	root.add_child(room)
	room.action_requested.connect(_event)
	room.sync(state)
	board=room.service.panel
	room.enter(camera)
	board.set_process(false)
	await _save("idle",.01)
	_key(KEY_T)
	await _save("test",.08)
	_key(KEY_E)
	await _save("lift",.101)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	await _save("across",.052)
	await _save("candidate",.218)
	var pose := camera.transform
	var fov := camera.fov
	camera.global_position = board.to_global(Vector3(.865,-.198,.57))
	camera.look_at(board.to_global(Vector3(.304,-.283,.101)))
	camera.fov=29.
	await _save("tip",.025)
	_key(KEY_ENTER)
	await _save("seat",.065)
	await _save("settled",.4)
	camera.transform = pose
	camera.fov = fov
	await _save("complete",.01)
	room.leave()
	quit()
