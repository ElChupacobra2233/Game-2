extends SceneTree
## Use the actual host, input handlers and audio clock. Run at normal speed.
## godot --headless --path game --max-fps 60 --script ../tools/audio/test_survey.gd

var game
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)

func playing() -> Array:
	var active := []
	for child in game.sound.get_children():
		if not child.has_meta("transient") or child.is_queued_for_deletion() or not child.playing:
			continue
		var key: String = child.get_meta("transient")
		if key.begins_with("wax_"): key = "wax"
		if key in ["wax","bus_pin","paper","click"]:
			active.append(key)
	return active

func peak(tap: AudioEffectCapture) -> float:
	var heard := tap.get_buffer(tap.get_frames_available())
	check(heard.size()>AudioServer.get_mix_rate()*.32 and not tap.get_discarded_frames(),"Incomplete survey recording")
	var level := 0.
	for sample in heard:
		level = maxf(level,maxf(absf(sample.x),absf(sample.y)))
	return level

func run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-survey-audio-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	await create_timer(1.5).timeout
	var map = game.field_view
	game.use("atlas")
	await create_timer(.96).timeout
	var channel: int = game.sound._index("room")
	var slot := AudioServer.get_bus_effect_count(channel)
	var tap := AudioEffectCapture.new()
	tap.buffer_length = 4.
	AudioServer.add_bus_effect(channel,tap)
	map._move(Vector2(.53,.47))
	map._mark()
	check(playing()==["wax"],"Fresh mark must start one pencil and no click")
	map._move(Vector2(.45,.53))
	check(playing()==["wax"],"Cursor motion lifted the hand before it finished the first circle")
	await create_timer(.86).timeout
	check(not playing().has("wax"),"Pencil held after circle closed")
	var pencil := peak(tap)
	map._toggle_bus()
	check(playing()==["click"],"Lifting the bus should release the model")
	map._move(Vector2(.47,.41))
	await create_timer(.60).timeout
	tap.clear_buffer()
	map._toggle_bus()
	check(playing()==["bus_pin"],"Lowering the model did not sound the axle once")
	await create_timer(.62).timeout
	var model := peak(tap)
	check(pencil>.009 and model>.009,"Pencil or bus missing from room output")
	AudioServer.remove_bus_effect(channel,slot)
	map._move(Vector2(.53,.47))
	map._mark()
	check(playing()==["click"],"Erasing a mark played a stroke")
	await create_timer(.63).timeout
	map._mark()
	var first = game.sound._wax
	map._move(Vector2(.49,.53))
	map._mark()
	check(playing()==["wax"] and is_instance_valid(first) and not first.playing, "Rapid marks overlap")
	map._toggle_bus()
	check(playing()==["click"],"Lifting the bus left a pencil under the hand")
	map._toggle_bus()
	map._move(Vector2(.51,.30))
	map._mark()
	game._index_sheet("crossings")
	check(playing().count("paper")==1 and not playing().has("wax"),"Road card must lift the pencil with one page turn")
	game._close()
	await create_timer(.68).timeout
	game.prefs.sway = 0.
	game.prefs.hands = false
	game.use("atlas")
	await create_timer(.96).timeout
	map._move(Vector2(.26,.52))
	map._mark()
	check(playing()==["wax"],"Missing reduced motion pencil")
	check(game._save("manual"),"Saving a mark")
	game._close()
	check(not playing().has("wax"),"Leaving the survey kept the stroke alive")
	game.begin(game.record.read("manual"))
	await process_frame
	check(game.modal=="atlas" and not playing().has("wax") and not playing().has("bus_pin"), "Restoring the map replayed a mark")
	for key in ["manual","auto","settings","checkpoint","casebook"]:
		game.record.erase(key)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	print("SURVEY AUDIO QA  %d checks / %d failures / peaks %.3f %.3f" % [checks,failures,pencil,model])
	quit(int(failures>0))
