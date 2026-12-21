extends SceneTree
## Measure the last spoken word against audio samples from the dialogue bus.
## godot --headless --path game --max-fps 30 --script ../tools/audio/test_playback.gd

const Mixer = preload("res://sound/sound.gd")
const Dialogue = preload("res://dialogue.gd")
const LINE := "handover_3"
var mix := Mixer.new()
var feed := Dialogue.new()
var caption_text := ""
var starts := []
var ends := []
var checks := 0
var failures := 0

class TestClock:
	var position := -1.
	var stopped := false
	func voice(_id:String) -> float:
		stopped = false
		return 4.
	func voice_elapsed() -> float:
		return position
	func stop_voice() -> void:
		stopped = true

func check(ok:bool, message:String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func caption(_who:String, words:String, _size:int) -> void:
	caption_text = words

func _initialize() -> void:
	run.call_deferred()

func begin_line() -> void:
	var lines = JSON.parse_string(FileAccess.get_file_as_string("res://sim/lines.json"))
	var line:Dictionary = lines.handover[3]
	feed.enqueue(LINE,line.speaker,line.text)
	feed.tick(.25)

func control_checks() -> void:
	# The simulation and the caption must survive a failed output device.
	var clock := TestClock.new()
	feed.sound = clock
	for position in [-1.,0.,.31]:
		clock.position = position
		begin_line()
		await process_frame
		feed.tick(3.95)
		check(feed.busy() and not caption_text.is_empty(),"Short caption with no device")
		feed.tick(.06)
		check(not feed.busy() and caption_text.is_empty() and clock.stopped,"Waiting on absent audio")
	begin_line()
	await process_frame
	clock.position = 3.76
	feed.tick(4.08)
	check(feed.busy() and not clock.stopped and not caption_text.is_empty(),"Lost final word")
	feed.tick(1.35)
	check(not feed.busy() and clock.stopped,"A stalled audio clock held the line")
	# The final word of a six-second line was being cut when the running
	# audio device delivered 5.57 seconds during 7.74 seconds of UI time.
	for moving in [true,false]:
		begin_line()
		await process_frame
		clock.position=2.93
		feed.tick(4.08)
		for i in 14:
			if moving: clock.position+=.070
			feed.tick(.1)
		check(feed.busy()==moving,"Follow only the moving device beyond startup grace")
		if moving:
			clock.position=4.
			feed.tick(.18)
		check(not feed.busy() and clock.stopped,"Release once the slow device has completed")
	begin_line()
	await process_frame
	clock.position=3.39
	feed.tick(4.85)
	clock.position=3.86
	feed.tick(.56)
	feed.tick(.48)
	check(not feed.busy() and clock.stopped,"A word frozen during the extension must still release")
	clock.position=3.76
	begin_line()
	await process_frame
	feed.tick(4.08)
	var old_count := starts.size()
	var saved := feed.dump()
	feed.clear()
	check(clock.stopped and not feed.busy(),"Clearing a late line failed")
	feed.queue = saved
	feed.tick(.2)
	check(starts.size()==old_count and is_equal_approx(feed.remaining,4.),"Reload replayed the log or resumed mid-word")
	await process_frame
	feed.tick(4.08)
	var previous := ends.size()
	feed.skip()
	check(ends.size()==previous+1 and clock.stopped and not feed.busy(),"Skipping did not release late audio")
	feed.enqueue("bus_river_3","Cal","Seven")
	feed.tick(.2)
	await process_frame
	clock.position = 1.95
	feed.tick(2.5)
	check(caption_text=="Seven","The latch caption anticipated a delayed strike")
	clock.position = 2.23
	feed.tick(.1)
	check(caption_text=="[Metal scrapes. Two clicks.]","No caption at the latch")
	feed.clear()
	feed.sound = mix
	for volume in [Vector2(0.,1.),Vector2(1.,0.),Vector2(1.,1.)]:
		mix.levels(volume.x,0.,volume.y)
		AudioServer.set_bus_mute(mix._index("speech"),volume==Vector2.ONE)
		begin_line()
		await process_frame
		check(mix.voice_elapsed()<0.,"Muted sound overrode caption time")
		feed.tick(feed.remaining+.02)
		check(not feed.busy(),"Muted speech held the next line")
		AudioServer.set_bus_mute(mix._index("speech"),false)
	mix.levels(1.,0.,1.)
	begin_line()
	mix._speech.stop()
	await process_frame
	feed.tick(feed.remaining+.02)
	check(not feed.busy(),"Interrupted device held the line")

func last_word(x:PackedVector2Array, rate:float, duration:float) -> float:
	var decoder:AudioStreamPlayback = load(Mixer.take_path(LINE)).instantiate_playback()
	decoder.start()
	var y := decoder.mix_audio(1.,roundi(rate*duration))
	decoder.stop()
	var first := roundi((duration-.515)*rate)
	var last := roundi((duration-.233)*rate)
	var best := 0.
	for lag in range(0,mini(x.size()-last,roundi(.28*rate))+1):
		var similarity := 0.
		var original := 0.
		var recorded := 0.
		for i in range(first,last,113):
			var a := x[lag+i].x
			var b := y[i].x
			similarity += a*b
			original += a*a
			recorded += b*b
		best = maxf(best,similarity/sqrt(maxf(1.e-16,original*recorded)))
	return best

func run() -> void:
	root.add_child(mix)
	feed.sound = mix
	feed.hud = self
	feed.prefs = {"subtitles":true,"caption_size":24}
	feed.started.connect(func(id,_who,_words): starts.append(id))
	feed.heard.connect(func(id): ends.append(id))
	await control_checks()
	await create_timer(.34).timeout
	var bus := mix._index("speech")
	var slot := AudioServer.get_bus_effect_count(bus)
	var tap := AudioEffectCapture.new()
	tap.buffer_length = 10.
	AudioServer.add_bus_effect(bus,tap)
	begin_line()
	var rate := AudioServer.get_mix_rate()
	var duration := feed.remaining
	var stressed := "--slow-output" in OS.get_cmdline_user_args()
	var time := 0.
	var wall_start:=Time.get_ticks_msec()
	var last_position := -1.
	var progressed_at := -1.
	var live_extension := false
	var invalid_extension := false
	while feed.busy():
		await process_frame
		# The UI is moving a little faster than the audio device under load.
		var dt := root.get_process_delta_time()*1.10
		# Reproduce 5.57 s of captured output in 7.74 s of UI time. The
		# normal 10% wall-clock test above remains independent of this case.
		if stressed:
			dt=maxf(.0,tap.get_frames_available()*1.39/rate-time)
		time += dt
		# A loaded host can deliver 5.31 s of audio in 7.93 s of UI time
		# without the forced slowdown. Check the real output clock before
		# ticking, since ending a line stops the stream and clears it.
		var position := mix.voice_elapsed()
		if last_position>=0. and position>last_position:
			progressed_at=time
		last_position=position
		feed.tick(dt)
		if time>=duration+1.8 and feed.busy():
			live_extension=true
			if position<time*.60 or position>=duration or time-progressed_at>=.34 or caption_text.is_empty():
				invalid_extension=true
		if time>duration/.60+.1 or Time.get_ticks_msec()-wall_start>20000: break
	check(not feed.busy() and ends.back()==LINE,"Late handover line remained active")
	check(not invalid_extension,"A stale, stopped or finished voice held the caption beyond grace")
	check(caption_text.is_empty(),"Caption held after the last word")
	if stressed:
		check(time>duration+1.8 and time<duration*1.49,"The slow output never crossed the old cutoff or did not release")
	elif live_extension:
		check(time>=duration+1.8 and time<duration/.60+.1,"Live output exceeded its hard limit")
	else:
		check(time>=duration and time<duration+1.91,"Caption outside bounded grace")
	var actual := tap.get_buffer(tap.get_frames_available())
	check(tap.get_discarded_frames()==0,"Recording overrun")
	AudioServer.remove_bus_effect(bus,slot)
	var match_score := last_word(actual,rate,duration)
	check(match_score>.94,"Final voiced word missing from the speech bus")
	print("PLAYBACK QA  %d fps / %d checks / %d failures / timer %.3f s, heard %.3f s, final word %.3f" % [Engine.max_fps,checks,failures,time,actual.size()/rate,match_score])
	await mix.drain()
	mix.queue_free()
	await process_frame
	quit(int(failures>0))
