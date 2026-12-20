extends SceneTree
## Headless physical dialing checks. The harness models main's four-digit cap and edit rules.
var desk
var dial
var camera: Camera3D
var entries: Array[String] = []
var sounds: Array[String] = []
var closes := 0
var digits := ""
var checks := 0
var errors := 0

func _init() -> void:
	call_deferred("run")

func verify(result: bool, description: String) -> void:
	checks += 1
	if not result:
		push_error(description)
		errors += 1

func key(code: Key, echo := false) -> bool:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.echo = echo
	return desk.dial_handle(event)

func button(code: JoyButton) -> bool:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = true
	return desk.dial_handle(event)

func stick(axis: JoyAxis,value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	desk.dial_handle(event)

func aim(i: int) -> Vector2:
	var point := Vector3(-.157,.0146,.0785) if i==12 else Vector3((i%3-1)*.034,dial.PLANE,(i/3)*.026)
	var world: Vector3 = dial._body.to_global(dial.CENTER+dial._axes*point)
	return dial._camera.unproject_position(world)

func click(pixel: Vector2, which := MOUSE_BUTTON_LEFT) -> bool:
	var event := InputEventMouseButton.new()
	event.button_index = which
	event.position = pixel
	event.pressed = true
	return desk.dial_handle(event)

func digit(value: String) -> void:
	entries.append(value)
	if value=="DEL":
		digits = digits.left(-1)
	elif value!="CALL" and digits.length()<4:
		digits += value
	desk.dial_update(digits)

func step(dt: float) -> void:
	dial._process(dt)
	desk._process(dt)

func run() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(-.197,1.51,1.24)
	root.add_child(camera)
	camera.make_current()
	camera.look_at(Vector3(-.451,.87,.27))
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	desk.close_requested.connect(func(): closes += 1)
	desk.digit_requested.connect(digit)
	desk.feedback_requested.connect(func(id): sounds.append(id))
	dial = desk._dialer
	verify(not key(KEY_0) and not dial._card.visible,"No input or card in walking view")
	desk.sync({"receiver":"beige"})
	desk.dial_enter(camera,"")
	step(.54)
	verify(root.get_camera_3d()==dial._camera and dial.focused,"Player camera temporarily replaced")
	verify(dial._card.visible and dial._card.position==dial._card_origin,"Laminated instructions slide out")
	verify(dial.memo.albedo_texture==dial.GUIDE,"Keyboard guide by default")
	verify(desk._phones.beige.lift==1. and desk._phones.beige.lead.visible,"Handset lifted with cord attached")
	var phone_at: Vector2 = dial._camera.unproject_position(desk._phones.beige.handset.global_position)
	verify(phone_at.x>root.get_visible_rect().size.x*.88,"Handset clears the keypad")
	for i in 12:
		var target := aim(i)
		verify(root.get_visible_rect().has_point(target),"Key fits in current view "+str(i))
		verify(dial._pick(target)==i,"Projected key picked "+str(i))
		click(target)
		verify(entries.back()==dial.ACTIONS[i],"Mouse action "+str(i))
		step(.04)
		verify(dial._travel[i]>=.96,"Key reaches bottom "+str(i))
		step(.08)
		step(.08)
		verify(dial._travel[i]==0.,"Key returns home "+str(i))
	verify(sounds.size()==12 and sounds.back()=="dial_key","One mechanical click per cap")
	verify(click(aim(12)) and closes==1,"Pull-out hangup strip")
	click(Vector2.ZERO,MOUSE_BUTTON_RIGHT)
	key(KEY_ESCAPE)
	button(JOY_BUTTON_B)
	verify(closes==4,"Direct exit on mouse, keyboard and controller")
	entries.clear()
	digits = ""
	key(KEY_0)
	key(KEY_KP_1)
	key(KEY_8)
	key(KEY_KP_8)
	verify(digits=="0188","Leading zero and mixed digit keys")
	verify(dial.lcd.get_shader_parameter("values")==Vector4i(0,1,8,8),"LCD shows digits including leading zero")
	verify(dial.switches.get_shader_parameter("valid"),"Green call indication on four digits")
	key(KEY_BACKSPACE)
	verify(digits=="018" and not dial.switches.get_shader_parameter("valid"),"Backspace releases call indication")
	verify(not key(KEY_8,true),"Ignore keyboard repeat")
	key(KEY_KP_8)
	key(KEY_ENTER)
	verify(entries.back()=="CALL" and digits=="0188","Enter sends without altering digits")
	desk.dial_leave()
	verify(root.get_camera_3d()==camera and not dial.focused,"Camera restored after outgoing call")
	verify(not key(KEY_E) and not dial._card.visible,"Closed dial yields input")
	verify(not dial.lcd.get_shader_parameter("active"),"LCD blank on exit")
	desk.sync({"receiver":"beige","number":"6211"})
	verify(dial.lcd.get_shader_parameter("active") and dial._digits=="6211","LCD shows connected number out of close-up")
	desk.sync({"receiver":""})
	verify(not dial.lcd.get_shader_parameter("active"),"Connected number clears on hangup")
	desk.sync({"receiver":"beige"})
	digits = "62"
	desk.dial_enter(camera,digits,true)
	step(.31)
	verify(dial.memo.albedo_texture==dial.GUIDE_PAD and dial._focus==4,"Controller guide and initial key 5")
	verify(dial.lcd.get_shader_parameter("values")==Vector4i(6,2,-1,-1),"Partial save displayed on reopen")
	button(JOY_BUTTON_DPAD_LEFT)
	button(JOY_BUTTON_DPAD_UP)
	button(JOY_BUTTON_A)
	button(JOY_BUTTON_A)
	verify(digits=="6211","A can repeat the same digit")
	button(JOY_BUTTON_LEFT_SHOULDER)
	verify(digits=="621","Left shoulder deletes")
	button(JOY_BUTTON_A)
	button(JOY_BUTTON_RIGHT_SHOULDER)
	verify(entries.back()=="CALL","Right shoulder calls")
	button(JOY_BUTTON_X)
	button(JOY_BUTTON_Y)
	verify(digits=="621" and entries.back()=="CALL","X and Y shortcuts")
	stick(JOY_AXIS_LEFT_X,-.85)
	stick(JOY_AXIS_LEFT_X,-.91)
	verify(dial._focus==2,"One move per stick deflection, wraps horizontally")
	stick(JOY_AXIS_LEFT_X,.1)
	stick(JOY_AXIS_LEFT_Y,-.87)
	verify(dial._focus==11,"Stick navigates vertically with wrapping")
	paused = true
	paused = false
	stick(JOY_AXIS_LEFT_X,-.66)
	verify(dial._focus==10,"Dial selection responds after releasing the stick in pause")
	dial.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	stick(JOY_AXIS_LEFT_Y,-.67)
	verify(dial._focus==7,"Dial selection responds after releasing the stick out of focus")
	key(KEY_1)
	verify(dial.memo.albedo_texture==dial.GUIDE,"Guide follows last active device")
	desk.dial_leave()
	desk.sync({"receiver":"","power":false})
	step(.53)
	verify(desk._phones.beige.lift==0.,"Replacement animation ends at cradle")
	desk.sync({"receiver":"beige","power":false,"reduced_flashes":true})
	desk.dial_enter(camera,"")
	step(.21)
	verify(dial.lcd.get_shader_parameter("active") and dial.lcd.get_shader_parameter("reduced"),"Battery and steady cursor")
	desk.dial_leave()
	print("Dial checks: %d, failures: %d" % [checks,errors])
	quit(1 if errors else 0)
