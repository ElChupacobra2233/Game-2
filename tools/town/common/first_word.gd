extends SceneTree
## The first thing she hears: the bell of the beige phone, the receiver, his first
## word. Written down apart, so that first_word.py can say whether one covers the other.
##
##     godot --headless --path game --audio-driver Dummy -s ../tools/town/common/first_word.gd -- FOLDER

const Mixer := preload("res://sound/sound.gd")
const REACH := 1./preload("res://desk/desk.gd").REACH_SPEED	# host.gd waits as long, _lift().
const LINE := "t_intro_first_0"

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0,1.3,1.08)
	camera.current = true
	var ear = Mixer.new()
	root.add_child(ear)
	ear.there._make()
	var state := {"place":"","rain":.8,"power":true,"lights":true,"fan":true,"time":60.,"context":{}}
	ear.sync(state)
	await create_timer(2.5).timeout
	var tapes := {}
	for id in ["speech","weather","room","output"]:
		tapes[id] = AudioEffectRecord.new()
		AudioServer.add_bus_effect(ear._index(id),tapes[id])
		tapes[id].set_recording_active(true)
	await create_timer(.3).timeout
	state.ringing = "beige"
	ear.sync(state)
	await create_timer(1.1).timeout	# In the middle of the bell.
	state.ringing = ""
	state.receiver = "beige"
	ear.fx("pickup","beige")
	ear.sync(state)
	await create_timer(REACH).timeout
	var length: float = ear.voice(LINE,"Voice","phone",false)
	var fader := db_to_linear(AudioServer.get_bus_volume_db(ear._index("weather")))
	await create_timer(length).timeout
	for id: String in tapes:
		tapes[id].set_recording_active(false)
		tapes[id].get_recording().save_to_wav(folder.path_join("first_%s.wav" % id))
	print("weather ",fader," to ",db_to_linear(AudioServer.get_bus_volume_db(ear._index("weather"))))
	tapes.clear()
	await ear.drain()
	quit()
