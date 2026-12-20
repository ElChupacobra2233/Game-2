extends SceneTree
## godot --headless --path game -s ../tools/audio/test_downspout.gd
const Mixer := preload("res://sound/sound.gd")
var mix
var captions: Array = []
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _sample(age: float, extra := {}) -> void:
	var state := {"threshold_age":age, "rain":.87, "horror":5, "time":2478.+age}
	mix.sync(state.merged(extra, true))
	mix._ordinary_room(1./60.)

func _reset() -> void:
	mix.reset_timeline()
	captions.clear()

func _run() -> void:
	mix = Mixer.new()
	root.add_child(mix)
	mix.set_process(false)
	mix.sound_caption.connect(func(words): captions.append(words))
	for campaign in [false, true]:
		_reset()
		var scene := {"campaign":campaign, "chapter":5 if campaign else 1}
		_sample(25.59, scene)
		_check(captions.is_empty(), "Early water")
		_sample(25.61, scene)
		_sample(25.61, scene)
		_sample(25.64, scene)
		_check(captions == [Mixer.DETAIL_TEXT.downspout], "Expected exactly one caption")
		var player = mix._detail
		_check(is_instance_valid(player) and player.playing, "The return did not survive a mixer frame")
		if is_instance_valid(player):
			_check(player.position == Mixer.GUTTER and player.bus == mix._buses.weather, "Source moved")
			_check(is_equal_approx(player.volume_linear, .29) and player.pitch_scale == 1., "The pipe changed")
		_sample(-1., scene)
		_check(not is_instance_valid(mix._detail), "Reply left an active sound")
	for blocked in [{"director_memory":{"hold":2.}}, {"audio_quiet":true}, {"silent":true},
			{"radio_playing":true}, {"tape_playing":true}, {"watching":false}, {"receiver":"red"},
			{"ringing":"beige"}, {"title":true}, {"rain":.3}, {"horror":4}]:
		_reset()
		_sample(25.55)
		_sample(25.63, blocked)
		_sample(25.71)
		_check(captions.is_empty() and not is_instance_valid(mix._detail), "Deferred or masked "+str(blocked))
	for times in [[25.6,25.65], [24.,27.], [-1.,25.8], [25.57,-1.], [25.54,25.54]]:
		_reset()
		for age in times:
			_sample(age)
		_check(captions.is_empty(), "Load, seek, pause or early reply made a sound")
	_reset()
	_sample(25.59)
	_sample(25.60)
	_sample(25.61, {"ringing":"red"})
	_check(captions.size()==1 and not is_instance_valid(mix._detail), "Call lost priority")
	_reset()
	_sample(25.59)
	mix.voice("behind_0")
	_sample(25.61)
	_check(captions.is_empty() and not is_instance_valid(mix._detail), "The voice had to compete")
	_reset()
	_sample(25.59)
	mix.reset_timeline()
	_sample(25.61)
	_check(captions.is_empty(), "The old visit crossed into a restored one")
	_reset()
	mix.sync({"rain":.8, "horror":1})
	mix._ordinary_room(6.)
	_check(captions == [Mixer.DETAIL_TEXT.downspout], "Lost the original sound at the desk")
	await mix.drain()
	mix.free()
	print("Downspout • %d checks • %d failures" % [checks, failures])
	quit(1 if failures else 0)
