extends SceneTree
## Physical phone art checks. Invoke with -- --bench to disable surrounding station.
var desk
var room
var camera: Camera3D
var destination := ProjectSettings.globalize_path("res://../build/desk/")
var state := {
	"campaign":false,"chapter":1,"power":true,"lamp":true,"receiver":"beige"
}
var digits := ""

func _init() -> void:
	call_deferred("run")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(destination)
	root.size = Vector2i(1440,810)
	root.msaa_3d = Viewport.MSAA_2X
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("20394f")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("94acbb")
	world.environment.ambient_light_energy = .28
	world.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	world.environment.tonemap_exposure = 1.05
	world.environment.fog_enabled = true
	world.environment.fog_light_color = Color("274259")
	world.environment.fog_density = .015
	root.add_child(world)
	if not "--bench" in OS.get_cmdline_user_args():
		room = load("res://world/station.gd").new()
		root.add_child(room)
		room.sync(state)
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.near = .027
	camera.global_position = Vector3(-.197,1.51,1.24)
	camera.look_at(Vector3(-.451,.87,.27))
	camera.fov = 63.
	if "--echo" in OS.get_cmdline_user_args():
		await echo_views()
		quit()
		return
	desk.sync(state)
	desk.digit_requested.connect(digit)
	desk.dial_enter(camera,"")
	desk._dialer.set_process(false)
	for i in 32:
		desk._dialer._process(.01667)
		desk._process(.01667)
		if i==7 and "--lift" in OS.get_cmdline_user_args():
			await capture("lift")
	await capture("empty")
	for code in [KEY_6,KEY_2,KEY_1]:
		var key := InputEventKey.new()
		key.pressed = true
		key.physical_keycode = code
		desk.dial_handle(key)
		desk._dialer._process(.14)
		desk._dialer._process(.07)
	var event := InputEventJoypadButton.new()
	event.pressed = true
	event.button_index = JOY_BUTTON_DPAD_LEFT
	desk.dial_handle(event)
	event.button_index = JOY_BUTTON_DPAD_UP
	desk.dial_handle(event)
	event.button_index = JOY_BUTTON_A
	desk.dial_handle(event)
	desk._dialer._process(.05)
	await capture("press")
	desk._dialer._process(.21)
	desk._dialer._process(.09)
	event.button_index = JOY_BUTTON_DPAD_LEFT
	desk.dial_handle(event)
	event.button_index = JOY_BUTTON_DPAD_UP
	desk.dial_handle(event)
	await capture("ready")
	state.power = false
	if room:
		room.sync(state)
	desk.sync(state)
	await capture("dark")
	desk.dial_leave()
	desk.sync({"receiver":"","power":true,"lamp":true})
	if room:
		room.sync({"power":true})
	for i in 32:
		desk._process(.01667)
	await capture("closed")
	quit()

func echo_views() -> void:
	state.receiver = ""
	camera.global_position = Vector3(-.279,1.51,.795)
	camera.look_at(Vector3(-.45,.881,.267))
	camera.fov = 29.
	desk.sync(state)
	desk._process(.25)
	await capture("idle")
	state.echo_digits = "0037"
	state.echo_press = 7
	desk.sync(state)
	desk._process(.097)
	await capture("echo")
	state.power = false
	if room:
		room.sync(state)
	desk.sync(state)
	desk._process(.05)
	await capture("echo_dark")
	state.echo_press = -1
	desk.sync(state)
	desk._process(.41)
	await capture("echo_rest")

func digit(value: String) -> void:
	print("Press   ",value)
	if value=="DEL":
		digits = digits.left(-1)
	elif value!="CALL":
		digits += value
	desk.dial_update(digits)

func capture(id: String) -> void:
	await process_frame
	RenderingServer.force_draw(true)
	var filename := destination+"dial_"+id+".png"
	var status := root.get_texture().get_image().save_png(filename)
	if status != OK:
		push_error("Cannot capture "+filename)
		quit(1)
	print("Phone   ",filename)
