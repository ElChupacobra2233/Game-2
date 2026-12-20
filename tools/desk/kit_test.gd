extends SceneTree
## Physical transport, battery fallback, interruption and the two chrome
## hook switches. These are visual followers. Only the host schedules speech.
var desk
var kit
var checks := 0
var failures := 0
var requests := 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		push_error(description)
		failures += 1

func heard(_id: String) -> void:
	requests += 1

func step(count: int, rate := 120.) -> void:
	for i in count:
		desk._process(1./rate)

func run() -> void:
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.make_current()
	preload("res://duty/view.gd").seat(eye)
	desk = preload("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	desk.action_requested.connect(heard)
	desk.feedback_requested.connect(heard)
	kit = desk._kit
	operate()
	resume()
	for fps in [24,30,60,120]:
		playback(fps)
		reverse(fps)
	interruptions()
	for id in ["red","beige"]:
		hook(id)
	desk.sync({"lift_red":1.})
	step(3)
	check(is_equal_approx(travel(desk._phones.red),.0086),"Red line hanging above the cradle lifts the plungers")
	desk.sync({})
	step(2)
	check(is_zero_approx(travel(desk._phones.red)),"Unanswered lift returns to closed circuit")
	check(requests==0,"Visual followers never request speech, controller feedback or input")
	desk.queue_free()
	await process_frame
	print("Transport checks: %d, failures: %d" % [checks,failures])
	quit(int(failures>0))

func operate() -> void:
	check(kit._keys.size()==3 and kit._reels.size()==2,"Three independently moving keys and both hubs")
	var state := {"kit_playing":true,"kit_cue":"handover_0","power":false}
	desk.kit_rewind()
	check(kit._rewind==.0,"Idle rewind is inert")
	desk.sync(state)
	desk._process(.035)
	check(is_equal_approx(kit._travel[kit.PLAY],1.),"Latch reaches full travel at 35 ms")
	check(kit._keys[kit.PLAY].basis!=Basis.IDENTITY,"Play cap rotates about its axle")
	check(kit._keys[kit.STOP].basis==Basis.IDENTITY,"Stop stays up on play")
	step(30)
	check(is_equal_approx(kit._travel[kit.PLAY],.72),"Play key settles in the sprung detent")
	check(desk._mats.TapeLed.emission_energy_multiplier>0.,"Battery drive is visible during mains failure")
	check(kit.window.get_shader_parameter("moving")==true,"Backlight follows drive")
	var shaft: Basis = kit._reels[0].basis
	check(not shaft.is_equal_approx(kit._reels[1].basis),"Unequal tape packs turn independently")
	for frame in 60:
		desk.sync(state)
		desk._process(1./60.)
	check(kit._elapsed>1.25 and not shaft.is_equal_approx(kit._reels[0].basis),"Repeated sync never resets progress")
	var previous: float = kit._position
	state.kit_cue = ""
	desk.sync(state)
	step(3)
	check(kit._position>previous and kit._line==0,"Silent gap keeps drive on")
	state.kit_cue = "handover_4"
	state.power = true
	state.reduced_flashes = true
	desk.sync(state)
	step(420)
	check(kit.window.get_shader_parameter("moving")==false and kit._running,"Reduced flash retains physical transport")
	check(kit._position>kit.mark(4) and kit._position<=kit.mark(5),"Forward skip catches up without crossing the next line")
	previous = kit._position
	state.kit_cue = "handover_0"
	desk.kit_rewind()
	desk.sync(state)
	step(24)
	check(kit._position>0. and kit._position<previous,"Rewind runs backwards")
	check(kit._travel[kit.BACK]>.90 and kit._travel[kit.PLAY]==.0,"Back key replaces play")
	step(32)
	check(kit._rewind==.0 and kit._position<.001 and kit._elapsed==.0,"Leader returns before the first syllable")
	step(10)
	check(kit._travel[kit.PLAY]>.7 and kit._travel[kit.BACK]==.0,"Play re-engages")
	desk.kit_rewind()
	step(10)
	desk.sync({"kit_playing":false,"tape_playing":true,"kit_cue":"bus_crash"})
	step(5)
	check(kit._travel[kit.STOP]>.98,"Caller interruption trips stop during rewind")
	check(not kit._running and kit._rewind==.0 and not desk._tape_playing,"External tape cue never restarts Kit")
	step(25)
	check(kit._travel[kit.PLAY]==.0 and kit._travel[kit.BACK]==.0 and kit._travel[kit.STOP]==.0,"Keys spring back")
	previous = kit._position
	step(120)
	check(kit._position==previous and kit._velocity==.0,"Brake settles without drift")

func resume() -> void:
	for i in 7:
		desk.sync({"kit_playing":true,"kit_cue":""})
		desk.sync({"kit_playing":true,"kit_cue":"handover_%d"%i})
		check(is_equal_approx(kit._position,kit.mark(i)),"Load exact section %d"%i)
		var clip: AudioStream = load("res://sound/vo/handover_%d.ogg"%i)
		check(is_equal_approx(clip.get_length(),kit._duration),"Replacement performance duration %d"%i)
		step(15)
		check(kit._position>kit.mark(i) and kit._position<=kit.mark(i+1),"Section %d runs from restored start"%i)
		desk.sync({})
		step(30)
		check(not kit._running and kit._travel[kit.PLAY]==.0,"No playback remains after end of %d"%i)
	desk.sync({"tape_playing":true,"kit_cue":"handover_995"})
	step(12)
	check(kit._line==-1 and kit._position>.0,"Legacy state and invalid line use bounded fallback")
	desk.sync({})
	step(30)

	desk.sync({"kit_playing":true,"kit_cue":"handover_3"})
	step(6)
	desk.kit_rewind()
	step(11)
	desk.kit_reset()
	check(kit._rewind==.0 and kit._position==.0 and kit._travel[kit.BACK]==.0,"Loading cancels an active rewind")
	check(not desk._tape_playing and desk._mats.TapeLed.emission_energy_multiplier==.0,"No stale indicator after load")
	desk.sync({"kit_playing":true,"kit_cue":"handover_3"})
	check(is_equal_approx(kit._position,kit.mark(3)),"Restored line replaces rewind during in-place load")
	desk.kit_reset()

func playback(fps: int) -> void:
	# Measure the actual two glTF hubs against the pack edges in the
	# window. Neither a sentence boundary nor a pause changes pitch.
	kit.reset()
	var axis: Vector3 = kit.SHAFT.normalized()
	var probe: Vector3 = kit.HINGE.normalized()
	var radii: Vector2 = kit.window.get_shader_parameter("radii")
	var area := radii.length_squared()
	var drift := .0
	var fastest := .0
	var slowest := INF
	var seconds := .0
	for i in 7:
		var clip: AudioStream = load("res://sound/vo/handover_%d.ogg"%i)
		kit.sync(true,"handover_%d"%i,false)
		check(absf(kit._position*kit._runtime-seconds)<.0001,"Cue %d position at %d fps"%[i,fps])
		for pause in [false,true]:
			if pause and i==6: break
			if pause: kit.sync(true,"",false)
			var remaining := .16 if pause else clip.get_length()
			seconds += remaining
			while remaining>.0000001:
				var dt := minf(remaining,1./fps)
				var prior := [kit._reels[0].basis*probe,kit._reels[1].basis*probe]
				kit.advance(dt)
				var next: Vector2 = kit.window.get_shader_parameter("radii")
				drift = maxf(drift,absf(next.length_squared()-area))
				if dt>.002:
					for k in 2:
						var turn: float = prior[k].signed_angle_to(kit._reels[k].basis*probe,axis)
						var speed := turn*(radii[k]+next[k])*.5/dt
						fastest = maxf(speed,fastest)
						slowest = minf(speed,slowest)
				radii = next
				remaining -= dt
	check(drift<.000000001,"Both tape packs conserve cross section")
	check(slowest>.0473 and fastest<.04795,"Both reels hold 1 7/8 ips at %d fps"%fps)
	check(is_equal_approx(kit._position,1.),"All seven clips play to the last wrap")
	check(still(),"The actual reel materials remain under normal playback at %d fps"%fps)
	print("Reels %d fps / %.4f to %.4f mm/s"%[fps,slowest*1000.,fastest*1000.])

func still() -> bool:
	return kit._reels[0].material_override==null and kit._reels[1].material_override==null

func reverse(fps: int) -> void:
	# During reverse, aliased hubs can appear to turn in the wrong direction.
	# Verify each hub's exposure against the unwrapped distance on its own pack.
	kit.rewind()
	var exposed := PackedInt32Array([0,0])
	var missing := 0
	var gap := .0
	for _sample in ceili(kit.REVERSE*fps)+1:
		var start: float = kit._position*kit._runtime*kit.SPEED-kit._slack
		var prior: Vector2 = kit.window.get_shader_parameter("radii")
		kit.advance(1./fps)
		if kit._rewind<=.0: break
		var end: float = kit._position*kit._runtime*kit.SPEED-kit._slack
		var radii: Vector2 = kit.window.get_shader_parameter("radii")
		for i in 2:
			var arc := 2.*absf(start-end)/(prior[i]+radii[i])
			var mat: ShaderMaterial = kit._reels[i].material_override
			if mat:
				exposed[i] += 1
				gap = maxf(gap,absf(mat.get_shader_parameter("arc")-arc))
			elif arc>PI/6.:
				missing += 1
	check(exposed[0]>0 and exposed[1]>0 and missing==0,"No aliased winding steps at %d fps"%fps)
	check(gap<.0001,"Shutter follows both physical hubs at %d fps"%fps)
	check(still() and kit._position==.0 and kit._rewind==.0,"Winding ends cleanly on the leader")

func interruptions() -> void:
	var worst := .0
	for fraction in [.03,.22,.5,.77,.95]:
		kit.reset()
		kit.sync(true,"handover_6",false)
		kit.rewind()
		kit.advance(kit.REVERSE*fraction)
		var before: Basis = kit._reels[1].basis
		kit.rewind()
		kit.advance(.0)
		check(before.is_equal_approx(kit._reels[1].basis),"Repeated rewind keeps the pack in place")
		kit.sync(false,"",false)
		kit.advance(1./120.)
		var delta: Basis = kit._reels[1].basis*before.transposed()
		worst = maxf(worst,delta.get_rotation_quaternion().get_angle())
		check(still(),"Stopped reel teeth immediately return to focus")
		for i in 42:
			kit.sync(false,"",false)
			kit.advance(1./120.)
		check(kit._slack==.0 and kit._travel[kit.STOP]==.0,"Repeated stop releases leader and key")
	check(worst<.04,"Caller interruption has no hub jump")
	kit.sync(true,"handover_0",false)
	kit.sync(false,"",false)
	kit.advance(.16)
	check(kit._travel[kit.STOP]==1.,"A slow frame still shows the stop stroke")
	kit.reset()

func travel(phone: Dictionary) -> float:
	return phone.hook.position.y-phone.closed.y

func hook(id: String) -> void:
	var phone: Dictionary = desk._phones[id]
	var pickup := {"receiver":id,"hands":true,"sway":1.}
	var end := {"hands":true,"sway":1.}
	desk.sync(pickup)
	step(18)
	check(travel(phone)==.0 and phone.lift==.0,id+" switch waits for fingers")
	desk.sync(end)
	step(40)
	check(travel(phone)==.0 and phone.reach==.0,id+" aborted reach remains closed")
	desk.sync(pickup)
	var released := .0
	for i in 72:
		step(1)
		var d := travel(phone)
		check(d>=-.000001 and d<=.008601,id+" switch travel limited")
		if released==.0 and d>.00001:
			released = (i+1)/120.
	check(absf(released-.161)<.025,id+" release aligns to pickup contact")
	check(is_equal_approx(travel(phone),.0086),id+" full 8.6 mm spring travel")
	desk.sync(end)
	var pressed := .0
	for i in 72:
		step(1)
		if pressed==.0 and travel(phone)<.0001:
			pressed = (i+1)/120.
	check(absf(pressed-.315)<.03,id+" hangup aligns to return click")
	check(is_zero_approx(travel(phone)),id+" hook rests against stop after bounce")
