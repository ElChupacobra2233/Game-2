extends SceneTree
## Headless physical tuning tests. The host echoes only successful requests through desk.sync.
var desk
var radio
var camera: Camera3D
var state := {"power":true,"frequency":"162.4","sway":1.}
var requests: Array[String] = []
var sounds: Array[String] = []
var checks := 0
var errors := 0

func _init() -> void:
	call_deferred("run")

func verify(result: bool, description: String) -> void:
	checks += 1
	if not result:
		push_error(description)
		errors += 1

func tune(value: String) -> void:
	requests.append(value)
	state.frequency = value
	desk.sync(state)

func key(code: Key, echo := false) -> bool:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.echo = echo
	return desk.radio_handle(event)

func button(code: JoyButton) -> bool:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = true
	return desk.radio_handle(event)

func click(position: Vector2, which := MOUSE_BUTTON_LEFT,down := true) -> bool:
	var event := InputEventMouseButton.new()
	event.button_index = which
	event.position = position
	event.pressed = down
	return desk.radio_handle(event)

func drag(position: Vector2,relative: Vector2) -> bool:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.relative = relative
	return desk.radio_handle(event)

func view(local: Vector3) -> Vector2:
	return radio._camera.unproject_position(radio.to_global(radio.ORIGIN+radio._axes*local))

func step(dt: float) -> void:
	radio._process(dt)
	desk._process(dt)

func run() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(.16,1.51,1.24)
	root.add_child(camera)
	camera.make_current()
	camera.look_at(Vector3(.72,.94,-.12))
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	desk.tune_requested.connect(tune)
	desk.feedback_requested.connect(func(id): sounds.append(id))
	desk.sync(state)
	radio = desk._vhf
	# The captive laminated guide has to clear its recess without
	# floating above the housing or overhanging the right-hand edge.
	var lid := Vector3.INF
	var high := Vector3(-1.,-1.,-1.)
	var guide: MeshInstance3D = radio._guide
	for surface in guide.mesh.get_surface_count():
		if guide.get_surface_override_material(surface)!=radio.legend: continue
		for corner in guide.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var local: Vector3 = radio._axes.inverse()*(guide.global_transform*corner-radio.ORIGIN)
			lid = lid.min(local)
			high = high.max(local)
	verify(lid.x>-.103 and high.x<.183,"Laminated card clears the meter and shoulder")
	verify(absf(lid.y-.21895)<.00055 and absf(high.y-lid.y)<.0001,"Folded legend rests level in the cover")
	verify(lid.z>-.044 and high.z<.083,"Closed hinge and vent clearance")
	verify(radio._selected==2 and radio.legend.albedo_texture==radio.LABEL,"Weather preset at rest")
	verify(not key(KEY_Q) and root.get_camera_3d()==camera,"Walking view retains input")
	desk.radio_enter(camera,state.frequency)
	radio.set_process(false)
	step(.072)
	verify(desk._stow>.15 and desk._stow<.8,"Microphone folding while requests stay live")
	step(.26)
	verify(desk._stow==1.,"Microphone clears the channel labels")
	verify(radio.focused and root.get_camera_3d()==radio._camera,"Dedicated tuning view")
	verify(radio.legend.albedo_texture==radio.KEYS,"Printed keyboard guide")
	for i in 4:
		var target := view(radio.KEY0+Vector3(i*radio.PITCH,0,0))
		verify(root.get_visible_rect().has_point(target) and target.x<root.get_visible_rect().size.x*.5,"Preset visible on equipment side "+str(i))
		verify(radio._pick(target)==i,"Accurate projected preset "+str(i))
		verify(click(target) and requests.back()==radio.CHANNELS[i],"Physical preset requests frequency")
		step(.045)
		verify(radio._keys[i].position.distance_to(radio._rest[i])>.008,"Preset moves on press")
		step(.8)
		verify(desk._tuner._last==radio.CHANNELS[i] and desk._dial_angle==desk._next_angle,"LCD and detent settle")
		verify(radio._selected==i and radio._lamps[i].emission_energy_multiplier>.8,"Active indicator")
		# Test both edges of the actual printed channel column and its
		# centre. Positions are measured from the guide artwork in mm.
		for edge in [-.028,.0,.028]:
			var at := Vector3((i-1.5)*.06716+edge,.072,.00455)
			var label: Vector3 = guide.to_global(radio._axes*at)
			var pixel: Vector2 = radio._camera.unproject_position(label)
			verify(radio._pick(pixel)==i,"Printed guide target %d, edge %.3f"%[i,edge])
	verify(sounds.count("radio_preset")==4,"One click per physical preset")
	verify(key(KEY_E) and state.frequency=="155.7","E cycles forward")
	verify(key(KEY_Q) and state.frequency=="150.9","Q cycles backward")
	verify(key(KEY_2) and state.frequency=="154.3","Number row selects preset")
	verify(key(KEY_KP_3) and state.frequency=="162.4","Numpad selects preset")
	verify(not key(KEY_E,true),"Held keys ignored")
	verify(button(JOY_BUTTON_RIGHT_SHOULDER) and state.frequency=="150.9","Right bumper tunes next")
	verify(radio.legend.albedo_texture==radio.PAD,"Bumper hints after controller input")
	verify(button(JOY_BUTTON_LEFT_SHOULDER) and state.frequency=="162.4","Left bumper tunes previous")
	for b in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_A,JOY_BUTTON_B]:
		verify(not button(b),"Dialogue retains button "+str(b))
	for k in [KEY_DOWN,KEY_UP,KEY_ENTER,KEY_ESCAPE,KEY_SPACE]:
		verify(not key(k),"Dialogue retains key "+str(k))
	var knob := view(radio.WHEEL)
	verify(radio._pick(knob)==radio.KNOB,"Tuning knob faces camera")
	step(.54)
	var initial := requests.size()
	var resting: Basis = desk._dial.basis
	click(knob)
	drag(knob+Vector2(14.,0.),Vector2(14.,0.))
	step(.033)
	verify(desk._dial.basis!=resting and radio.preview<-.11,"Take up spring tension before changing channel")
	click(knob+Vector2(14.,0.),MOUSE_BUTTON_LEFT,false)
	step(.063)
	verify(requests.size()==initial and desk._dial.basis==resting,"Partial drag releases into same detent")
	verify(click(knob) and click(knob,MOUSE_BUTTON_LEFT,false) and state.frequency=="150.9","Click knob edge")
	step(.033)
	verify(desk._dial.basis!=resting and desk._dial_angle!=desk._next_angle,"Visible tuning between stations")
	verify(desk._tuner.get_shader_parameter("tracking")>.0 and desk._mats.LevelGlass.get_shader_parameter("tracking")>.0,"Squelch meter and readout react")
	var halfway: float = desk._dial_angle
	key(KEY_Q)
	verify(desk._start_angle==halfway,"Quick reverse starts at current knob angle")
	key(KEY_E)
	step(.6)
	verify(desk._dial_angle==desk._next_angle and desk._tuner.get_shader_parameter("tracking")==.0,"Detent settles exactly")
	state.reduced_flashes = true
	desk.sync(state)
	key(KEY_2)
	step(.034)
	verify(desk._tuner.get_shader_parameter("tracking")==.0,"Reduced flashes keeps the readout steady")
	state.sway = .0
	desk.sync(state)
	key(KEY_4)
	step(.016)
	verify(desk._dial_angle==desk._next_angle,"Reduced motion snaps to the selected channel")
	var before := requests.size()
	click(knob)
	var offset := Vector2(49.,0)
	verify(drag(knob+offset,offset) and requests.size()==before+1,"One detent on drag")
	verify(click(knob+offset,MOUSE_BUTTON_LEFT,false) and requests.size()==before+1,"Drag release does not double tune")
	verify(sounds.back()=="radio_knob","Knob feedback")
	drag(knob,Vector2(-2.,0.))
	verify(radio.legend.albedo_texture==radio.KEYS,"Guide follows mouse")
	verify(click(knob,MOUSE_BUTTON_WHEEL_UP) and state.frequency=="150.9","Wheel previous")
	verify(click(knob,MOUSE_BUTTON_WHEEL_DOWN) and state.frequency=="155.7","Wheel next")
	before = requests.size()
	click(knob)
	drag(knob+Vector2(100,0),Vector2(100,0))
	click(knob+Vector2(100,0),MOUSE_BUTTON_LEFT,false)
	verify(requests.size()==before+1 and state.frequency=="150.9","One fast turn lands three detents away without tuning intermediate channels")
	click(knob)
	for distance in [40,80,100]:
		drag(knob+Vector2(0,distance),Vector2(0,20 if distance==100 else 40))
	click(knob+Vector2(0,100),MOUSE_BUTTON_LEFT,false)
	verify(state.frequency=="155.7","Stepped reverse keeps the distance past each detent")
	click(knob)
	click(knob+Vector2(34,-33),MOUSE_BUTTON_LEFT,false)
	verify(state.frequency=="162.4","Read the end of a flick even without a motion sample")
	click(knob)
	drag(knob-Vector2(60,0),Vector2(-60,0))
	click(knob-Vector2(68,0),MOUSE_BUTTON_LEFT,false)
	verify(state.frequency=="155.7","Finish the last detent on release")
	before = requests.size()
	click(knob)
	click(knob+Vector2(128,0),MOUSE_BUTTON_LEFT,false)
	verify(requests.size()==before and state.frequency=="155.7","A single coalesced full turn does not reopen the same transmission")
	click(knob)
	drag(knob+Vector2(24,24),Vector2(24,24))
	click(knob+Vector2(24,24),MOUSE_BUTTON_LEFT,false)
	verify(requests.size()==before,"A diagonal with no net twist does not count as a click")
	for direction in [-1.,1.]:
		var diagonal: Vector2 = Vector2(.6,-.4)*direction
		click(knob)
		drag(knob+diagonal*31.95,diagonal*31.95)
		verify(state.frequency=="155.7","Stop just short of a detent on a scaled canvas")
		click(knob+diagonal*32.,MOUSE_BUTTON_LEFT,false)
		verify(state.frequency==("150.9" if direction<0. else "154.3"),"Turn exactly one detent on a diagonal")
		key(KEY_1)
	var outside := root.get_visible_rect().size*.76
	for interruption in ["pause","blur"]:
		before = requests.size()
		verify(click(knob) and radio._dragging,"Begin tuning before "+interruption)
		if interruption=="pause":
			paused = true
			paused = false
		else:
			radio.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		verify(not radio._dragging and radio._hover==-1,"Drop knob on "+interruption)
		drag(outside,outside-knob)
		click(outside,MOUSE_BUTTON_LEFT,false)
		verify(requests.size()==before,"Radio stays tuned through "+interruption)
	verify(not click(outside) and not click(outside,MOUSE_BUTTON_WHEEL_UP),"Right-hand dialogue owns mouse and scroll")
	state.power = false
	desk.sync(state)
	key(KEY_4)
	verify(state.frequency=="150.9" and radio._battery and radio.legend.emission_energy_multiplier>.4,"Presets and panel on battery")
	desk.radio_leave()
	desk._process(.21)
	verify(desk._stow==.0,"Gooseneck returns on exit")
	verify(not radio.focused and root.get_camera_3d()==camera,"Exit restores player camera")
	verify(not button(JOY_BUTTON_LEFT_SHOULDER) and not key(KEY_Q),"Closed radio yields controls")
	desk.radio_enter(camera,state.frequency,true)
	verify(radio.legend.albedo_texture==radio.PAD,"Opening with gamepad")
	desk.radio_leave()
	print("VHF checks: %d, failures: %d" % [checks,errors])
	quit(1 if errors else 0)
