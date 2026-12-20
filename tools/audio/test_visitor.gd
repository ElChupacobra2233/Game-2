extends SceneTree
## Live door, headset and chair, including the actual game camera/audio listener.
## From game/ run godot --headless --max-fps 60 -s ../tools/audio/test_visitor.gd
## Use real time. A fixed frame rate advances the scene ahead of the audio device.

const SHIFT := preload("res://sim/shift.gd")
const MIX := preload("res://sound/sound.gd")
var game
var rate := 44100.
var checks := 0
var failures := 0
var heard := -1.
var knock := -1.
var posted := []
var probes := {}
var markers := []
var model

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> bool:
	checks += 1
	if not ok:
		if failures < 10: push_error(why)
		failures += 1
	return ok

func listening() -> void:
	rate = AudioServer.get_mix_rate()
	for channel in ["master","speech","room"]:
		var bus: int = 0 if channel=="master" else game.sound._index(channel)
		# In the stress case, let the first two taps acquire real audio
		# before the third one is attached (e.g. a busy software renderer).
		if channel=="room" and "--stagger" in OS.get_cmdline_user_args():
			var deadline:=Time.get_ticks_msec()+1800
			while probes.master.tap.get_frames_available()<4096 and Time.get_ticks_msec()<deadline:
				await process_frame
		var probe := AudioEffectCapture.new()
		probe.buffer_length = 7.
		var slot := AudioServer.get_bus_effect_count(bus)
		AudioServer.add_bus_effect(bus,probe)
		probes[channel] = {"bus":bus,"slot":slot,"tap":probe}

	# Bus effects are added serially. Start the three captures at a common
	# mix boundary so time spent adding an effect is not measured as an
	# acoustic delay. Do not change the signal, search window or tolerances.
	var master:AudioEffectCapture=probes.master.tap
	var voice:AudioEffectCapture=probes.speech.tap
	var room:AudioEffectCapture=probes.room.tap
	AudioServer.lock()
	var lead:=master.get_frames_available()-room.get_frames_available()
	master.clear_buffer()
	voice.clear_buffer()
	room.clear_buffer()
	AudioServer.unlock()
	print("Pre-roll before room probe ",lead," samples")
	if "--stagger" in OS.get_cmdline_user_args():
		check(lead>=4096,"No staggered input to test")

func pcm(channel: String) -> PackedVector2Array:
	var tap: AudioEffectCapture = probes[channel].tap
	check(tap.get_discarded_frames()==0, "Recording overrun on "+channel)
	return tap.get_buffer(tap.get_frames_available())

func reference(path: String, duration: float) -> PackedVector2Array:
	var reader: AudioStreamPlayback = load(path).instantiate_playback()
	reader.start()
	var decoded := reader.mix_audio(1., roundi(duration*rate))
	reader.stop()
	return decoded

func rms(x: PackedVector2Array, start: float, end: float) -> float:
	var energy := 0.
	var section := x.slice(roundi(start*rate),roundi(end*rate))
	for v in section:
		energy += ((v.x+v.y)*.5)**2
	return sqrt(energy/maxi(1,section.size()))

# Find the original take inside the captured mix. Use small windows across
# the source to compare the mouthpiece, room return and two speech attacks.
func locate(x: PackedVector2Array, y: PackedVector2Array, t0: float, t1: float, lo: float, hi: float) -> Vector2:
	var first := roundi(t0*rate)
	var last := roundi(t1*rate)
	var stride := maxi(1,roundi((last-first)/79.))
	var best := -1.
	var lag := 0
	for i in range(maxi(-first,roundi(lo*rate)),mini(x.size()-last,roundi(hi*rate))+1):
		var corr := 0.
		var orig := 0.
		var heard_level := 0.
		for k in range(first,last,stride):
			var sum := x[k+i].x + x[k+i].y
			var part := y[k].x
			corr += sum*part
			orig += part*part
			heard_level += sum*sum
		corr /= sqrt(maxf(1e-16,orig*heard_level))
		if corr>best:
			lag=i
			best=corr
	return Vector2(lag/rate,best)

func mix_timing() -> void:
	var speech := pcm("speech")
	var room := pcm("room")
	var out := pcm("master")
	var ref := reference(MIX.take_path("behind_0"),4.2)
	var creak := reference(MIX.FIELD % "spindle",.614)
	var first := locate(speech,ref,.275,1.18,0.,.52)
	var a := first.x
	var palm := locate(speech,ref,1.30,1.53,a-.068,a+.068)
	var second := locate(speech,ref,2.53,3.52,a-.068,a+.068)
	var spindle := locate(room,creak,.042,.483,a+1.55,a+2.04)
	var direct := locate(out,ref,.275,1.18,a-.15,a+.15)
	var stop := locate(out,creak,.042,.483,spindle.x-.07,spindle.x+.07)
	print("Master delay %.1f ms • mouthpiece Δ %.1f ms • second phrase Δ %.1f ms • spindle %.3f s" %
		[(direct.x-a)*1000.,(palm.x-a)*1000.,(second.x-a)*1000.,stop.x-direct.x])
	print("Match  door %.3f  cup %.3f  chair %.3f  voice %.3f  output %.3f  spindle out %.3f" %
		[first.y,palm.y,spindle.y,second.y,direct.y,stop.y])
	check(minf(first.y,minf(palm.y,second.y))>.88, "Missing or changed speech")
	check(absf(palm.x-a)<.006 and absf(second.x-a)<.006, "Gap or swap changed the take")
	check(spindle.y>.60 and stop.y>.48, "No matching spindle in room and output")
	check(direct.y>.75 and absf(direct.x-a)<.035, "Voice delayed before master output")
	check(stop.x-direct.x>1.6 and stop.x-direct.x<1.87, "Spindle missed the gap")
	check(rms(speech,a+1.68,a+2.19)<.0001, "Chair leaked into speech")
	check(rms(room,a+.34,a+1.41)<.00075, "First voice leaked into the room")
	check(rms(room,a+2.65,a+3.45)<.00075, "Second voice acquired room sound")
	check(rms(out,a+2.58,a+3.45)>1.2*rms(out,a+.28,a+1.15), "Second voice never came close")
	var worst := 0.
	for point in markers:
		# Ignore snapshots between physics ticks while playback is starting.
		if point.x>.20 and point.x<3.6:
			worst = maxf(worst,absf(point.x-(point.y-direct.x)))
	print("Largest output offset from the voice clock %.1f ms" % (worst*1000.))
	check(worst < .135, "Pose clock separated from output")

func warning() -> bool:
	game.shift.tick(SHIFT.SELF-game.shift.time)
	game.dialogue.clear()
	game.sound.reset_timeline()
	game._sync()
	game.dialogue.started.connect(func(id,_who,_words): posted.append(id))
	game.dialogue.heard.connect(func(id):
		if id=="self_0": heard=game.shift.time)
	game.shift.effect.connect(func(id):
		if id=="knock": knock=game.shift.time)
	await create_timer(.45).timeout
	if not check(game.shift.ringing=="red", "No final call"): return false
	game.use("red")
	var limit := Time.get_ticks_msec()+23000
	while knock<0. and Time.get_ticks_msec()<limit:
		await process_frame
	if not check(heard>=0. and absf(knock-heard-3.)<.0001, "Three-second knock lost"): return false
	await create_timer(1.68).timeout
	game._close()
	# Put the same physical listener at an off-centre stance. Do not attach
	# it to the reversed camera used for the view through the glass.
	game.player.get_up()
	game.player.position = Vector3(.34,.005,6.638)
	game.player.rotation.y = atan2(.34,-1.26)
	game.player.pitch = .02
	game.player.head.rotation.x = .02
	await create_timer(1.5).timeout
	return check(game.shift.horror>=5 and game.player.ray_target()=="peephole","Not facing viewer • "+str(game.player.ray_target()))

func watch() -> void:
	var save := false
	var cup_open := false
	var palm := false
	var seen := false
	var late := false
	var last := -1.
	var monotone := true
	var seat: Vector3
	var phases := []
	var wrist: Vector3
	var distance := INF
	var delay := 0.
	var maximum := 0.
	var nearest := INF
	var farthest := 0.
	var aligns := true
	var hand_node: Node3D = model.model.get_node("HandR")
	var limit := Time.get_ticks_msec()+11000
	game.use("peephole")
	while Time.get_ticks_msec()<limit:
		# A SceneTreeTimer runs after the host has posed the actor this frame.
		await create_timer(0.).timeout
		var t: float = game.sound.visitor_elapsed()
		if t<0.:
			if not game.dialogue.busy(): break
			continue
		markers.append(Vector2(t,probes.master.tap.get_frames_available()/rate))
		monotone = monotone and t>=last
		last=t
		var phase: int = game.dialogue._caption_phase
		if phase not in phases:
			print("Caption ",phase," at ",t," s • ",game.hud.speech.text)
			phases.append(phase)
			if phase==1: check(t>1.46 and t<1.84, "Chair caption timing")
			if phase==2: check(t>2.27 and t<2.65, "Second phrase caption timing")
		if t>.40 and not cup_open:
			cup_open=true
			wrist=hand_node.position
			check(model.visible and game.sound._local.position==MIX.BEYOND, "First phrase missing beyond door")
			check(model.cupped < .035, "Mouthpiece covered during first sentence")
		if not save and t>=.73:
			save=game._save("manual")
			check(save,"Could not save the first phrase")
		if t>.1 and t<3.58:
			delay=maxf(delay,absf(model._voice-t))
			maximum=maxf(maximum,model.cupped)
			if model._voice >= 1.6:
				var mic: Vector3 = model.head.transform * model.MIC
				var inside: Vector3 = hand_node.transform * model.COVER
				var contact := mic.distance_to(inside)
				nearest = minf(nearest,contact)
				farthest = maxf(farthest,contact)
				aligns = aligns and model.cupped>.98
			elif model._voice <= 1.11:
				aligns = aligns and model.cupped<.015
		if not palm and t>=1.39:
			palm=true
			check(model.cupped>.06 and model.cupped<1.01, "No movement on the cup sound")
		if not seen and is_instance_valid(game.sound._creak):
			seen=true
			seat=game.sound._chair
			var placed: Vector3 = game.station.operator_chair.global_position + Vector3.UP*.43
			check(t>=1.60 and t<=1.91 and game.sound._creak.position.is_equal_approx(placed),"Spindle not at the real seat")
			check(game.sound._local.position.is_equal_approx(seat+Vector3.UP*.81),"Voice not moved in the gap")
			check(not game.sound._handset.playing,"Competing centered voice")
			var hand: Vector3 = hand_node.position
			distance = hand.distance_to(model.head.position)
			print("Creak at %.3f s • seated origin %s • hand travel %.3f m • wrist to head %.3f m" %
				[t,seat,wrist.distance_to(hand),distance])
			check(model.cupped>.90 and distance<.343 and wrist.distance_to(hand)>.125, "Implausible reach")
		if not late and t>=3.02:
			late=true
			check(game.sound._local.position.is_equal_approx(seat+Vector3.UP*.81),"Second line moved to camera")
			check(model.cupped>.90, "Released mouthpiece too soon")
	check(monotone and last>=3.5, "Playback clock reversed or visitor cut short")
	check(cup_open and palm and seen and late and phases==[0,1,2],"Incomplete visitor")
	print("Pose delta %.1f ms • peak cup %.3f • covered mic %.1f–%.1f mm" %
		[1000.*delay,maximum,nearest*1000.,farthest*1000.])
	check(aligns and nearest>.024 and farthest<.042, "Palm missed the mouthpiece")
	check(delay<.142 and maximum>.93, "Pose detached from playback")
	mix_timing()

func interrupt() -> void:
	for when in [.7,1.85]:
		game._load_slot("manual")
		var limit := Time.get_ticks_msec()+7200
		var reached := false
		while Time.get_ticks_msec()<limit:
			await process_frame
			var t: float = game.sound.visitor_elapsed()
			if t<when: continue
			reached=true
			check(game.modal=="peephole" and t<when+.27,"Load missed first sentence")
			game._close()
			check(not model.visible and game.sound.visitor_elapsed()>=0., "Looking away cancelled or exposed the visitor")
			game.dialogue.skip()
			check(game.sound.visitor_elapsed()<0. and not is_instance_valid(game.sound._creak),"Skip left speech or spindle")
			game.use("peephole")
			await process_frame
			check(not game.dialogue.busy() and game.sound.visitor_elapsed()<0. and model.cupped>.9, "Second look replayed the visit")
			game._close()
			break
		check(reached,"Interrupted playback failed to restart")
	check(posted.count("behind_0")==1,"Second visitor log")
	check(game.items.log.filter(func(row):return row.get("cue","")=="behind_0").size()==1,"Repeated log")
	check(game.shift.options("door").has("hold") and game.shift.options("door").has("open"),"Lost choice")

func run() -> void:
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-visitor-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	model=game.station.replacement
	check("cupped" in model,"Missing grip")
	if await warning():
		await listening()
		await watch()
		for d in probes.values(): AudioServer.remove_bus_effect(d.bus,d.slot)
		await interrupt()
	game.quitting=true
	await game.sound.drain()
	for slot in ["casebook","settings","manual","auto","checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.queue_free()
	await process_frame
	print("VISITOR QA  %d checks / %d failures" % [checks,failures])
	quit(1 if failures else 0)
