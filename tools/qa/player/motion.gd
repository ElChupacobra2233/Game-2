extends SceneTree
## Measure the production dispatcher with real physics ticks and input events.
## The bare floor keeps walking measurements independent of station furniture.
var person := preload("res://dispatcher.gd").new()
var checks := 0
var failures := 0
var steps := 0

func _init() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		push_error(why)
		failures += 1

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func stick(which: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = person.device
	event.axis = which
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func interrupted_seat() -> void:
	# Walking during a reach must cancel it at the current position, even
	# within one frame of the button press or after reversing a second time.
	var worst := 0.
	var sharpest := 0.
	for delay in [0, 2, 6, 15, 24, 29]:
		person.reset()
		person.position = Vector3(.83, .005, 1.84)
		await ticks(2)
		check(person.take_seat(), "In range of chair")
		await ticks(delay)
		var before := person.camera.global_position
		key(KEY_A, true)
		await ticks(1)
		key(KEY_A, false)
		var gap := before.distance_to(person.camera.global_position)
		worst = maxf(worst, gap)
		check(not person.seated and gap < .075, "Walk away mid-sit at frame %d (%.3f m)" % [delay, gap])
		person.look(Vector2(610., 165.))
		before = person.camera.global_position
		var facing := person.camera.global_basis.z
		check(person.take_seat(), "Re-enter the moving chair")
		await ticks(1)
		var angle := facing.angle_to(person.camera.global_basis.z)
		sharpest = maxf(sharpest, angle)
		check(angle < .13 and before.distance_to(person.camera.global_position) < .075, "No snap on reversal at frame %d" % delay)
		await ticks(40)
		check(person.camera.global_position.distance_to(person.View.EYE) < .004, "Settle on the authored seated lens")
	print("Seat reversal / peak translation %.1f mm / peak yaw and pitch %.2f degrees" % [1000.*worst, rad_to_deg(sharpest)])

func strides(lower: bool) -> void:
	person.reset()
	if lower: key(KEY_CTRL, true)
	await ticks(30)
	var origin := person.position
	var previous := person.camera.position.y
	var peak := 0.
	steps = 0
	key(KEY_W, true)
	for tick in 480:
		await ticks(1)
		peak = maxf(peak, absf(previous-person.camera.position.y))
		previous = person.camera.position.y
	key(KEY_W, false)
	if lower: key(KEY_CTRL, false)
	await ticks(12)
	var distance := origin.z-person.position.z
	var stride := .48 if lower else .75
	print("Walk / crouch ", lower, " / %.3f m, %d steps / peak vertical %.2f mm per frame" % [distance, steps, peak*1000.])
	check(distance > 7. and steps == floori(distance/stride), "Footfalls keep their remainder across steps")
	check(peak < (.002 if lower else .003), "Head movement is continuous across footfalls")

func aim() -> void:
	person.reset()
	await ticks(5)
	stick(JOY_AXIS_RIGHT_X, person.dead_zone * .95)
	await ticks(12)
	check(absf(person.rotation.y)<.00001, "No controller drift inside dead zone")
	stick(JOY_AXIS_RIGHT_X, person.dead_zone + .045)
	await ticks(24)
	var fine := absf(person.rotation.y)
	check(fine>.001 and fine<.02, "Fine adjustment just beyond dead zone")
	var yaw := person.rotation.y
	var pitch := person.pitch
	var diagonal := (person.dead_zone+.045)/sqrt(2.)
	stick(JOY_AXIS_RIGHT_X, diagonal)
	stick(JOY_AXIS_RIGHT_Y, diagonal)
	await ticks(24)
	var moved := Vector2(person.rotation.y-yaw,person.pitch-pitch)
	check(absf(moved.length()-fine)<.0002 and absf(moved.x-moved.y)<.0002, "Fine diagonal adjustment has the same gain")
	stick(JOY_AXIS_RIGHT_X, 0.)
	stick(JOY_AXIS_RIGHT_Y, 0.)
	var previous := person.rotation.y
	person.turn_back()
	var peak := 0.
	var onset := 0.
	for i in 26:
		var before := person.rotation.y
		await ticks(1)
		var speed := absf(angle_difference(before,person.rotation.y))*60.
		if i==0: onset=speed
		peak = maxf(peak, speed)
	check(onset > .1 and onset < 3. and peak < 9.01, "Turn accelerates without exceeding the cruise speed")
	check(not person.turning and absf(angle_difference(previous, person.rotation.y))>PI-.02, "Half a turn")
	check(absf(angle_difference(PI, person.rotation.y))<.0001 and absf(person.pitch-person.View.TILT)<.0001, "Quick turn ends on the line to the door, eyes level")
	for start: Vector2 in [Vector2(.5,-.6), Vector2(-.85,.4), Vector2(PI-.5,-.3), Vector2(1.2,-.4), Vector2(-1.9,.2)]:
		# Everything on the desk turns to the door, the door to the desk. A
		# side wall turns to the other one and keeps the tilt of her head.
		person.rotation.y = start.x
		person.pitch = start.y
		person.turn_back()
		peak = 0.
		for i in 36:
			var before := person.rotation.y
			await ticks(1)
			peak = maxf(peak, absf(angle_difference(before,person.rotation.y))*60.)
		var aside := absf(start.x)>.9 and absf(start.x)<PI-.9
		var goal := start.x+PI if aside else (PI if absf(start.x)<1. else 0.)
		check(not person.turning and peak<9.01 and absf(angle_difference(goal, person.rotation.y))<.0001, "Half turn from %.2f" % start.x)
		check(absf(person.pitch-(start.y if aside else person.View.TILT))<.0001 and is_equal_approx(person.head.rotation.x, person.pitch), "Eyes after a half turn from %.2f" % start.x)
	person.turn_back()
	await ticks(4)
	person.look(Vector2.ZERO)
	check(person.turning, "A stationary pointer leaves the controller turn alone")
	person.look(Vector2(6., 0.))
	check(person.turning, "So does a hand that is not quite still")
	person.look(Vector2(90., 0.))
	previous = person.rotation.y
	await ticks(10)
	check(not person.turning and is_equal_approx(previous, person.rotation.y), "Mouse takes over quick turn immediately")
	# The stick that is pressed to turn never stays in the middle.
	person.rotation.y = 0.
	person.pitch = person.View.TILT
	person.turn_back()
	stick(JOY_AXIS_RIGHT_X, .34)
	stick(JOY_AXIS_RIGHT_Y, -.2)
	await ticks(9)
	stick(JOY_AXIS_RIGHT_X, 0.)
	stick(JOY_AXIS_RIGHT_Y, 0.)
	await ticks(27)
	check(not person.turning and absf(angle_difference(PI, person.rotation.y))<.06 and absf(person.pitch-person.View.TILT)<.06, "A tilted stick does not break off the turn it was pressed for")
	# Someone who is afraid presses twice.
	for pressed: Vector2i in [Vector2i(2,0), Vector2i(11,0), Vector2i(13,1), Vector2i(22,1)]:
		person.rotation.y = 0.
		person.turn_back()
		await ticks(pressed.x)
		person.turn_back()
		peak = 0.
		for i in 48:
			var before := person.rotation.y
			await ticks(1)
			peak = maxf(peak, absf(angle_difference(before,person.rotation.y))*60.)
		check(not person.turning and peak<9.01 and absf(angle_difference(PI*(1-pressed.y), person.rotation.y))<.0001, "A second press after %d ticks leaves her %s" % [pressed.x,"at the desk" if pressed.y else "at the door"])
	person.sway = 0.
	key(KEY_D, true)
	await ticks(30)
	check(person.camera.position.is_zero_approx() and person.camera.rotation.is_zero_approx(), "No cosmetic motion at zero sway")
	key(KEY_D, false)

func cord() -> void:
	person.reset()
	person.tether = true
	person.position.z = 1.95
	key(KEY_D, true)
	await ticks(27)
	key(KEY_D, false)
	var radius := Vector2(person.position.x, person.position.z).length()
	check(person.position.x>.5 and radius<=1.9501, "A sideways step follows a taut cord")
	key(KEY_W, true)
	await ticks(19)
	key(KEY_W, false)
	check(Vector2(person.position.x,person.position.z).length()<1.7, "Walk back toward the receiver base freely")

func prop(id: String, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("action",id)
	var contact := CollisionShape3D.new()
	var size := BoxShape3D.new()
	size.size = Vector3.ONE*.095
	contact.shape = size
	body.add_child(contact)
	body.position = at
	root.add_child(body)
	return body

func between_ticks() -> void:
	person.reset()
	person.sway = 0.
	await ticks(3)
	var view := person.camera.global_transform
	var turn := .33
	var delta := Vector2(turn/(person.sensitivity*.00175*person.camera.fov/63.),0)
	var radio := prop("radio",view.origin-view.basis.z)
	var notes := prop("notes",view.origin-view.basis.z.rotated(Vector3.UP,-turn))
	await ticks(2)
	check(person.target=="radio","Initial ray hits the radio")
	person.look(delta)
	check(person.target=="notes","An immediate click uses the new direction before another physics tick")
	check(person.target_shape==notes.get_child(0),"The shape and action belong to the same target")
	person.look(delta)
	check(person.target=="" and person.target_shape==null,"No stale interaction over an empty part of the desk")
	person.look(-delta*2.)
	check(person.target=="radio","Return to the original direction in the same tick")
	radio.free()
	notes.free()

func pressed_once(down: bool, button: MouseButton = MOUSE_BUTTON_RIGHT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await ticks(3)

func one_press() -> void:
	# For whoever cannot keep a button down: once to start, once to stop.
	person.reset()
	person.tether = false
	person.holds = false
	await ticks(3)
	for on in [true, false]:
		key(KEY_CTRL, true)
		await ticks(3)
		key(KEY_CTRL, false)
		await ticks(40)
		check(person.crouch==on and (person.head.position.y<1.15)==on, "One press of Ctrl, down %s" % on)
		await pressed_once(true)
		await pressed_once(false)
		check(person.zoom==on, "One press of the right button, closer %s" % on)
		stick(JOY_AXIS_TRIGGER_LEFT, .9)
		await ticks(3)
		stick(JOY_AXIS_TRIGGER_LEFT, .4)
		await ticks(3)
		stick(JOY_AXIS_TRIGGER_LEFT, .5)
		await ticks(3)
		stick(JOY_AXIS_TRIGGER_LEFT, 0.)
		await ticks(3)
		check(person.zoom!=on, "One pull of the trigger, closer %s" % (not on))
		await pressed_once(true)
		await pressed_once(false)
	# The button that puts a page down does not lean in as well.
	person.walking = false
	await ticks(3)
	person.walking = true
	await pressed_once(true)
	check(not person.zoom, "The press that closed a page is used up")
	await pressed_once(false)
	person.tether = true
	await ticks(3)
	await pressed_once(true)
	check(not person.zoom, "With a receiver in hand the button hangs up")
	person.tether = false
	await ticks(3)
	check(not person.zoom, "And stays used")
	await pressed_once(false)
	person.holds = true
	await pressed_once(true)
	check(person.zoom, "Held again")
	await pressed_once(false)
	check(not person.zoom, "And let go")

func run() -> void:
	var floor_body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(50., .2, 50.)
	collider.shape = box
	collider.position.y = -.1
	floor_body.add_child(collider)
	root.add_child(floor_body)
	root.add_child(person)
	person.walking = true
	person.footfall.connect(func(): steps += 1)
	await ticks(3)
	await interrupted_seat()
	await strides(false)
	await strides(true)
	await aim()
	await cord()
	await one_press()
	await between_ticks()
	print("Movement / ", checks, " checks / ", failures, " failures")
	quit(int(failures>0))
