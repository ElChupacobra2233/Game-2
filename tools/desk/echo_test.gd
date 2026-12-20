extends SceneTree
## The dispatcher's shadow can move real keycaps, never originate a call.
var desk
var dial
var camera: Camera3D
var state := {"hands":true, "echo_digits":"", "echo_press":-1}
var heard: Array[String] = []
var checks := 0
var errors := 0

func _init() -> void:
	call_deferred("run")

func verify(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func step(dt := .08) -> void:
	desk.sync(state)
	desk._process(dt)

func repeat_number(digits: String, key: int, dt := .08) -> void:
	state.echo_digits = digits
	state.echo_press = key
	step(dt)

func cap(i: int) -> float:
	var row: Vector3 = dial.switches.get_shader_parameter(dial.ROWS[i/3])
	return row[i%3]

func active() -> bool:
	return dial.lcd.get_shader_parameter("active")==true

func values() -> Vector4i:
	return dial.lcd.get_shader_parameter("values")

func lamp() -> float:
	return desk._phones.beige.led.emission_energy_multiplier

func idle(label: String) -> void:
	verify(not active() and not dial.focused,label+" LCD is idle")
	verify(dial._travel.count(0.)==12,label+" all switches restored")
	verify(lamp()==0.,label+" message indicator is unlit")

func run() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(-.28,1.51,.86)
	root.add_child(camera)
	camera.make_current()
	camera.look_at(Vector3(-.455,.87,.27))
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	desk.digit_requested.connect(func(id): heard.append(id))
	desk.action_requested.connect(func(id): heard.append(id))
	desk.feedback_requested.connect(func(id): heard.append(id))
	desk.close_requested.connect(func(): heard.append("close"))
	dial = desk._dialer
	step()
	idle("Before the echo")
	for key in 10:
		var n := 10 if key==0 else key-1
		repeat_number(str(key),key,.011)
		verify(cap(n)>0. and cap(n)<1.,"Partial travel "+str(key))
		step()
		verify(cap(n)==1. and dial._travel.count(0.)==11,"Single numeric key depressed "+str(key))
		verify(active() and values()==Vector4i(key,-1,-1,-1),"Display digit "+str(key))
		verify(lamp()>.2 and lamp()<=.3,"Soft amber indicator "+str(key))
		step()
		verify(cap(n)==1. and not dial._animating,"No bounce while sustained "+str(key))
		repeat_number(str(key),-1)
		verify(cap(n)==0. and active(),"Cap returns before display "+str(key))
		verify(lamp()>.08 and lamp()<.22,"Damped indicator release "+str(key))
	repeat_number("",0)
	verify(active() and values()==Vector4i(-1,-1,-1,-1) and cap(10)==1.,"Zero before display")
	repeat_number("0",0)
	repeat_number("00",0,.01)
	verify(cap(10)>.0 and cap(10)<1.,"Same digit restruck without an intervening frame")
	repeat_number("0037",7)
	verify(values()==Vector4i(0,0,3,7),"Repeated leading zeroes preserved")
	verify(not dial.switches.get_shader_parameter("valid") and not dial.lcd.get_shader_parameter("ready"),"No call prompt")
	verify(dial._digits=="" and dial._connected=="" and not dial._card.visible,"No normal dialing data")
	verify(camera.current and not dial.focused and not desk.dial_handle(InputEventKey.new()),"Walking and input unchanged")
	verify(desk._phones.beige.handset.transform==desk._phones.beige.rest,"Receiver stays on the hook")
	repeat_number("0037",10)
	verify(active() and dial._travel.count(0.)==12,"Bad index cannot reach CALL")
	for invalid in ["13293","-348","888X"," 7"]:
		repeat_number(invalid,1)
		idle("Malformed exchange "+invalid)
	state.reduced_flashes = true
	state.power = false
	repeat_number("2",2,.5)
	var steady := lamp()
	verify(active() and cap(1)==1. and steady>0. and steady<.2,"Exchange battery with reduced flashes")
	repeat_number("2",-1,.9)
	verify(is_equal_approx(steady,lamp()) and dial.switches.get_shader_parameter("steady"),"No pulse when reduced")
	state.reduced_flashes = false
	state.power = true
	for kind in ["red","beige"]:
		repeat_number("6211",1)
		state.ringing = kind
		step(.01)
		var unit: Dictionary = desk._phones[kind]
		verify(not active() and cap(0)==.0 and unit.glow.visible,"Actual "+kind+" alert takes priority")
		var interval := 5.65 if kind=="red" else 6.
		step(interval-.16)
		step(.01)
		verify(not unit.glow.visible,"Ringer cadence independent of hand animation "+kind)
		step(.17)
		step(.01)
		verify(unit.glow.visible,"Next ring in phase "+kind)
		state.ringing = ""
		step()
		verify(active() and cap(0)==1.,"Idle display available again after ring "+kind)
		state.receiver = kind
		step(.01)
		idle("Answer "+kind)
		step(.53)
		state.receiver = ""
		step(.56)
	repeat_number("0037",7)
	state.receiver = "beige"
	state.number = "6211"
	step()
	verify(active() and values()==Vector4i(6,2,1,1) and cap(6)==0.,"Actual connected number wins")
	state.receiver = ""
	step(.6)
	step()
	verify(values()==Vector4i(0,0,3,7),"Fresh values replace real number on hook")
	desk.dial_enter(camera,"5")
	verify(active() and values()==Vector4i(5,-1,-1,-1) and cap(6)==0.,"Manual entry immediately overrides echo")
	step(.05)
	verify(dial.focused and dial._digits=="5" and lamp()==0.,"Stale host echo cannot interfere with keypad")
	verify(heard.is_empty(),"No digit, sound, hangup or action signals from echoes")
	var key := InputEventKey.new()
	key.keycode = KEY_4
	key.pressed = true
	verify(desk.dial_handle(key) and heard==["dial_key","4"],"Actual key still sends a single request and click")
	dial._process(.05)
	step()
	verify(cap(3)==1. and cap(6)==0.,"Host echo cannot move or clear real key travel")
	desk.dial_leave()
	repeat_number("0037",7)
	state.erase("echo_digits")
	state.erase("echo_press")
	step()
	idle("Restore without an echo")
	verify(heard==["dial_key","4"],"No trailing requests")
	print("Echo checks: %d, failures: %d" % [checks,errors])
	quit(1 if errors else 0)
