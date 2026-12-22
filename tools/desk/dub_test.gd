extends SceneTree
## The case is a separate target. Run controller, keys, physical clicks and the silent path.
var desk
var deck
var transport
var sheet
var camera: Camera3D
var memo := {}
var state := {"campaign":true,"dub_available":true,"lamp":true,"power":true}
var attempts := 0
var failures := 0
var marked := 0
var closed := 0
var sounds := []

func _init() -> void:
	call_deferred("run")

func check(result: bool, why: String) -> void:
	attempts += 1
	if not result:
		failures += 1
		push_error(why)

func aim(at: Vector3) -> String:
	var world := camera.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(camera.global_position,at)
	var hit := world.intersect_ray(query)
	return "" if hit.is_empty() else hit.collider.get_meta("action","")

func update(seconds: float) -> void:
	desk.dub_update(seconds)
	desk.sync(state)
	desk._process(seconds)

func enter(pad:=false) -> void:
	state.dub = memo
	desk.sync(state)
	desk.dub_enter(camera,memo,pad,{"speech_bus":"Master","sway":.72,"caption_size":34})
	transport = desk._dub
	deck = transport._deck
	sheet = transport._sheet
	update(.3)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	check(desk.dub_handle(event),"Unclaimed key "+OS.get_keycode_string(code))

func pad(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = true
	check(desk.dub_handle(event),"Unclaimed controller button "+str(code))

func pointer(at: Vector2, button: MouseButton=MOUSE_BUTTON_LEFT, down:=true) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.pressed = down
	event.button_index = button
	check(desk.dub_handle(event),"Missed pointer at "+str(at))

func project(key_index: int) -> Vector2:
	var at := Vector3(deck.FIRST_KEY+deck.PITCH*key_index,.062,.074)
	return deck._camera.unproject_position(deck._model.to_global(at))

func run() -> void:
	camera = Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0,1.51,1.24)
	camera.make_current()
	camera.look_at(Vector3(.021,.957,-.06))
	var original := camera.transform
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	desk.dub_marked.connect(func(): marked+=1)
	desk.close_requested.connect(func(): closed+=1)
	desk.feedback_requested.connect(func(id): sounds.append(id))
	await physics_frame
	check(desk._dub==null,"No transport in the opening")
	check(aim(Vector3(.373,.854,-.168))=="tape","First interaction preserved")
	state.dub = memo
	desk.sync(state)
	await physics_frame
	check(aim(Vector3(.57,.801,.072))=="dub","C–2 case visible from spawn")
	check(aim(Vector3(.373,.854,-.168))=="tape","Kit replay remains reachable")
	check(desk.prompt("dub").contains("Fir Bend"),"Review prompt")
	var loose = desk._dub._deck
	var feet := [INF,INF]	# Of the lid and of the open tray behind it.
	for part in loose._case.mesh.get_surface_count():
		for at: Vector3 in loose._case.mesh.surface_get_arrays(part)[Mesh.ARRAY_VERTEX]:
			var side := 0 if at.z>0. else 1
			feet[side] = minf(feet[side],loose._case.to_global(at).y-.7605)
	check(absf(feet[0])<.0005 and absf(feet[1])<.0005,"Both legs of the case are on the wood")
	var tone: Variant = loose._caps[4].get_shader_parameter("pigment")
	check(tone is Vector4 and tone==loose._mats.Legend.get_shader_parameter("pigment"),"Keys keep the tone of the print")
	check(camera.current and camera.transform.is_equal_approx(original),"Passive availability leaves camera alone")
	enter()
	check(transport.focused and deck._camera.current and not camera.current,"Archive close-up")
	check(not desk._reels[0].visible and not deck._case.visible,"Kit reels and loose case stowed")
	check(memo.counter==.0 and memo.track==0 and not memo.marked and not transport.playing,"Start stopped")
	check(sheet._who.text.begins_with("PETE") and sheet._excerpt.text.contains("bus turn"),"Current caption even in silence")
	for i in 6:
		var clip: AudioStream = transport._clips[i]
		check(clip!=null and clip.get_length()>1. and clip.get_length()<transport.SLOT,"Full recorded cue "+str(i))
		var at := project(i)
		check(root.get_visible_rect().has_point(at) and deck.pick(at)==i,"Projected transport key "+str(i))
	pointer(project(2))
	update(.132)
	check(transport.playing and memo.counter>.1 and desk._tape_playing,"Play key and indicator")
	check(transport._speaker.playing and transport._speaker.stream==transport._clips[0],"Dedicated speaker on cue one")
	check(deck._keys[2].position.y<.052 and absf(deck._spools[0].rotation.y)>.05,"Key travel and turning reels")
	pointer(project(0))
	update(.35)
	var still := float(memo.counter)
	update(.5)
	check(not transport.playing and not transport._speaker.playing and memo.counter==still,"Stop parks counter and silences voice")
	pointer(project(3))
	check(memo.counter==6.0 and sheet._who.text.begins_with("WESLEY"),"Advance by complete fragment")
	pointer(project(4))
	check(memo.track==1 and memo.counter==6.0,"Compare at the same counter")
	pointer(project(5))
	check(not memo.marked and marked==0 and not transport._note.is_empty(),"Wrong reply cannot solve the puzzle")
	pointer(project(1))
	update(.44)
	check(memo.counter==.0 and not transport._rewinding and sounds.has("rewind"),"Rewind stops at the leader")
	var jog: Vector2 = deck._camera.unproject_position(deck._model.to_global(deck.JOG))
	pointer(jog)
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(86,-20)
	move.position = jog+move.relative
	desk.dub_handle(move)
	pointer(move.position,MOUSE_BUTTON_LEFT,false)
	check(memo.counter>4.9 and memo.counter<5.2 and not transport._jogging,"Continuous physical shuttle")
	pointer(jog)
	paused = true
	paused = false
	check(not transport._jogging,"Pause releases a held transport wheel")
	pointer(jog,MOUSE_BUTTON_WHEEL_DOWN)
	check(memo.counter>5.5 and memo.counter<5.8,"Fine wheel scrub")
	key(KEY_SPACE)
	update(.69)
	check(transport._speaker.stream==transport._clips[4] and sheet._excerpt.text.contains("put the next man"),"Audio and caption advance together")
	key(KEY_S)
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(not memo.marked and transport._note.contains("LINE"),"Authenticate caller before marking desk")
	key(KEY_TAB)
	check(memo.track==0 and sheet._who.text.begins_with("GLEN"),"Witness at the matching range")
	key(KEY_SPACE)
	update(1.5)
	check(transport._speaker.stream==transport._clips[2],"Playback uses the selected line")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(memo))
	desk.dub_leave()
	check(not transport.playing and not transport._speaker.playing and not transport._layer.visible,"Interruption stops transport")
	check(camera.current and original.is_equal_approx(camera.transform),"Original camera recovered")
	check(desk._reels[1].visible and deck._case.visible,"Kit player restored")
	memo = saved
	enter(true)
	check(memo.counter==13.5 and memo.track==0 and not transport.playing,"Restore exact stopped counter")
	pad(JOY_BUTTON_Y)
	check(memo.track==1 and memo.counter==13.5,"Y compares in place")
	pad(JOY_BUTTON_A)
	update(.37)
	check(transport._speaker.stream==transport._clips[5] and sheet._excerpt.text.contains("Twelve forty-six"),"Reply and caption match")
	pad(JOY_BUTTON_X)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(marked==1 and memo.marked and not transport.playing,"Mark event is idempotent")
	check(sheet._feedback.text.contains("5036"),"Follow-up number recorded")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	update(1.5)
	check(memo.counter==.0,"Shoulder rewind")
	pad(JOY_BUTTON_DPAD_RIGHT)
	pad(JOY_BUTTON_DPAD_LEFT)
	check(memo.counter==.0,"D-pad cue navigation")
	pad(JOY_BUTTON_B)
	check(closed==1,"B requests return")
	desk.dub_leave()
	memo = {}
	enter()
	pointer(sheet._blocks[2].get_global_rect().get_center())
	key(KEY_S)
	pointer(sheet._tracks[1].get_global_rect().get_center())
	check(memo.track==1 and memo.counter==12.,"Transcript is an alternative to seeking")
	key(KEY_ENTER)
	check(marked==2 and memo.marked,"Fully silent solve supported")
	key(KEY_ESCAPE)
	check(closed==2,"Escape requests return")
	desk.dub_leave()
	check(not desk.dub_handle(InputEventKey.new()),"Inactive transport releases input")
	memo = {"counter":1000.,"track":7,"marked":true}
	enter()
	check(memo.counter==transport.END and memo.track==1,"Bounds restored")
	state.dub_available = false
	desk.sync(state)
	await physics_frame
	check(desk._dub==null and camera.current and desk._reels[0].visible,"Campaign teardown restores existing player")
	check(aim(Vector3(.57,.801,.072))!="dub","Case collider removed")
	# Mixer disposal runs after a stream stops, independently of the physics clock.
	var clock := Time.get_ticks_msec()
	while Time.get_ticks_msec()-clock<280:
		await process_frame
	print("C–2 checks: %d, failures: %d" % [attempts,failures])
	quit(1 if failures else 0)
