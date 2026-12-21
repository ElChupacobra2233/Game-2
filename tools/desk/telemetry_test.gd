extends SceneTree
## Run from repository root after import:
## godot --headless --path game --script ../tools/desk/telemetry_test.gd
var desk
var board
var camera: Camera3D
var state := {
	"campaign":true,"chapter":1,"power":true,
	"panel":{"gate":1,"head":8.94,"trend":-.14,"battery":false,"fault":false}
}
var actions: Array[String] = []
var sounds: Array[String] = []
var closes := 0
var checks := 0
var errors := 0

func _init() -> void:
	call_deferred("run")

func verify(result: bool, description: String) -> void:
	checks += 1
	if not result:
		push_error(description)
		errors += 1

func aim() -> String:
	var ray := PhysicsRayQueryParameters3D.create(camera.position,Vector3(2.18,1.148,4.52))
	var result := root.world_3d.direct_space_state.intersect_ray(ray)
	return "" if result.is_empty() else str(result.collider.get_meta("action",""))

func key(code: Key, echo := false) -> bool:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.echo = echo
	return desk.handle(event)

func button(code: JoyButton) -> bool:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = true
	return desk.handle(event)

func stick(axis: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = axis
	desk.handle(event)

func point(index: int) -> Vector2:
	return board._camera.unproject_position(board._keys[index].global_position)

func click(index: int) -> bool:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point(index)
	event.pressed = true
	return desk.handle(event)

func run() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(2.18,1.51,6.08)
	root.add_child(camera)
	camera.make_current()
	camera.look_at(Vector3(2.18,1.148,4.67))
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	desk.action_requested.connect(func(id): actions.append(id))
	desk.feedback_requested.connect(func(id): sounds.append(id))
	desk.close_requested.connect(func(): closes += 1)
	desk.sync({})
	await physics_frame
	await physics_frame
	verify(desk._telemetry==null and aim().is_empty(),"No cabinet in The Wrong Time demo")
	verify(not key(KEY_ENTER),"No campaign controls in demo")
	desk.sync(state)
	board = desk._telemetry
	board.set_process(false)
	await physics_frame
	await physics_frame
	verify(aim()=="telemetry","Cabinet ray from utility aisle")
	verify(desk.prompt("telemetry").contains("NORTH") and desk.prompt("telemetry").contains("8.94"),"Aim shows live head and gate")
	# The simulation edits the same dictionary while the operator is away.
	var original: Dictionary = state.panel.duplicate()
	state.panel.head = 8.95
	desk.sync(state)
	verify(board._head_display._last=="08.95","Unattended head reading")
	state.panel.gate = 2
	desk.sync(state)
	verify(board._choice==2 and board._ticker._last.contains("MILL"),"Unattended gate transfer")
	state.panel.fault = true
	desk.sync(state)
	verify(board._lamps.Alarm==board.AMBER,"Unattended fault below warning level")
	state.panel = original
	desk.sync(state)
	verify(desk.prompt("red").is_empty(),"No help text leakage")
	verify(root.get_camera_3d()==camera and not key(KEY_ENTER),"Walking view keeps input and camera")
	desk.enter(camera)
	board._process(.3)
	verify(root.get_camera_3d()==board._camera,"Dedicated close-up camera")
	verify(board._ticker._last.contains("VIEW ONLY"),"Read-only notice before control passes to dispatch")
	verify(board._rate_display._last=="-0.14" and board._head_display._last=="08.94","Physical displays reflect state")
	verify(board._lamps.Mains==board.GREEN and board._lamps.Alarm==board.COLD,"Normal lights")
	key(KEY_3)
	key(KEY_ENTER)
	verify(actions.is_empty() and sounds.back()=="latch","Early transfer denied")
	verify(board._ticker._last.contains("LOCKED"),"Lock message")
	board._process(2.)
	state.chapter = 2
	state.panel.head = 10.5
	state.panel.trend = .28
	desk.sync(state)
	verify(board._lamps.Alarm==board.AMBER and board._lamps.Ready==board.GREEN,"Watch threshold 10.5")
	verify(board._rate_display._last=="+0.28","Rise sign")
	var needle: Basis = board._dial.basis
	var needle_rate: Basis = board._rate.basis
	board._process(.44)
	verify(board._dial.basis!=needle and board._rate.basis!=needle_rate,"Both analog needles track water")
	for i in 4:
		key(KEY_1+i)
		verify(board._choice==i and actions.size()==i,"Select without sending "+str(i))
		verify(board._lamps["Route"+str(state.panel.gate)]==board.WHITE,"Actual gate stays white until transfer")
		if board._choice!=state.panel.gate:
			verify(board._ticker._last.contains(board.FLOODS[i]),"Consequence shown before route "+str(i))
			verify(board._lamps["Route"+str(i)]==board.AMBER,"Pending route amber")
		verify(key(KEY_E),"Transfer key accepted")
		key(KEY_ENTER)
		verify(actions.size()==i+1 and actions.back()=="telemetry:"+str(i),"Debounced route "+str(i))
		verify(sounds.back()=="gate","Transfer sounds")
		state.panel.gate = i
		desk.sync(state)
		board._process(1.4)
		verify(board._gate==i and board._lamps["Route"+str(i)]==board.WHITE,"Gate confirmed "+str(i))
		verify(board._keys[i].position!=board._rest[i],"Interlock held down for actual gate")
	verify(not key(KEY_E,true),"Ignore held-key repeat")
	key(KEY_KP_ENTER)
	verify(actions.size()==5 and actions.back()=="telemetry:3","Deliberate confirmation repeats active route")
	board._process(.3)
	state.panel.head = 11.2
	state.panel.fault = true
	state.panel.battery = true
	state.power = false
	desk.sync(state)
	verify(board._lamps.Alarm==board.RED,"Spill threshold 11.2")
	verify(board._lamps.Battery==board.AMBER and board._lamps.Mains==board.COLD,"Visible DC operation")
	var gain: float = board._ticker.get_shader_parameter("brightness")
	verify(gain>0. and gain<1.,"DC displays dim without blanking")
	verify(button(JOY_BUTTON_DPAD_RIGHT) and board._choice==0,"D-pad wraps")
	stick(.81)
	stick(.91)
	verify(board._choice==1,"One selection per stick deflection")
	stick(.18)
	stick(-.89)
	verify(board._choice==0,"Stick resets inside dead zone")
	paused = true
	paused = false
	stick(.8)
	verify(board._choice==1,"Hydro selector accepts fresh input after pause")
	board.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	stick(-.81)
	verify(board._choice==0,"Hydro selector accepts fresh input after focus loss")
	button(JOY_BUTTON_A)
	verify(actions.back()=="telemetry:0","Transfer available with DC and fault")
	board._process(.3)
	for i in 6:
		verify(board._pick(point(i))==i,"Mouse on projected 3D key "+str(i))
	for i in 4:
		var legend: Vector3 = board.PLATE+board._board_basis*Vector3(.4,.164-.072*i,.002)
		var projected: Vector2 = board._camera.unproject_position(board.to_global(legend))
		verify(board._pick(projected)==i,"Clickable printed route row "+str(i))
	verify(click(2) and board._choice==2 and sounds.back()=="slider","Click physical selector")
	verify(click(board.SET) and actions.back()=="telemetry:2","Click red SET")
	click(board.BACK)
	button(JOY_BUTTON_B)
	key(KEY_ESCAPE)
	verify(closes==3,"Mouse, controller and keyboard request exit")
	desk.leave()
	verify(root.get_camera_3d()==camera and not key(KEY_ENTER),"Exit restores camera and yields input")
	desk.act("telemetry")
	verify(board._choice==board._gate,"Re-enter defaults to actual gate")
	desk.sync({"campaign":false})
	await physics_frame
	await physics_frame
	verify(desk._telemetry==null and root.get_camera_3d()==camera and aim().is_empty(),"Returning to demo clears cabinet and restores camera")
	print("Hydro checks: %d, failures: %d" % [checks,errors])
	quit(1 if errors else 0)
