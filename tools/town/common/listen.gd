extends SceneTree
## Hears what she would hear and writes it down, so that it can be measured.
##
##     godot --headless --path game --audio-driver Dummy -s ../tools/town/common/listen.gd -- FOLDER SCENE [VOICE.ogg]
##
## Takes as long as the scene does. FOLDER gets SCENE.wav with everything, SCENE_speech.wav
## with the voices and SCENE_weather.wav with the beds, and SCENE.json with the moments at
## which the pipe was struck. measure.py reads them.

const Mixer := preload("res://sound/sound.gd")
const SCENES := {
	"desk":[{"place":"","rain":.8},{},"speaker"], "desk_fixed":[{"place":"","rain":.8},{"pipe_fixed":true},"speaker"],
	"phone":[{"place":"","rain":.8,"receiver":"beige"},{},"phone"],
	"school":[{"place":"school","echo":.5,"rain":.8},{},"radio"], "yard":[{"place":"yard","grounds":true,"rain":.8},{},"radio"],
	"box":[{"place":"yard","grounds":true,"rain":.8},{"box":"lifted"},"phone"],
}

var ear
var struck := []
var tapes := {}
var began := 0

func _initialize() -> void: _run.call_deferred()

func _tape(bus: String) -> AudioEffectRecord:
	var tape := AudioEffectRecord.new()
	AudioServer.add_bus_effect(AudioServer.get_bus_index(bus),tape)
	return tape

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var scene: Array = SCENES[args[1]]
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(-8.15,1.55,1.9) if args[1]=="box" else Vector3(0,1.3,1.08)
	camera.current = true
	ear = Mixer.new()
	root.add_child(ear)
	ear.there._make()
	var state: Dictionary = scene[0].duplicate()
	state.context = scene[1]
	state.merge({"power":true,"lights":true,"fan":true,"time":60.})
	ear.sync(state)
	await create_timer(2.5).timeout
	tapes = {"":_tape("Master"),"_speech":_tape(ear._buses.speech),"_weather":_tape(ear._buses.weather),"_room":_tape(ear._buses.room)}
	for each in tapes.values(): each.set_recording_active(true)
	began = Time.get_ticks_usec()
	ear.there.pipe.struck.connect(func(which,at): struck.append([.000001*(Time.get_ticks_usec()-began),which,at.x,at.y,at.z] if at!=Vector3.INF else [.000001*(Time.get_ticks_usec()-began),which]))
	await create_timer(3.).timeout
	var said := []
	for path in args.slice(2):
		var take := AudioStreamOggVorbis.load_from_file(path)
		ear.voice("t_none_0","Voice",scene[2],path==args[-1])
		# What voice() does as soon as there is a recording.
		var way: Dictionary = ear.there.route(scene[2])
		ear._speech = ear.there.speaker(way) if way.at!=Vector3.INF else ear._handset
		if ear._speech==ear._handset: ear._handset.bus = ear.there.bus(way.bus)
		ear._speech.stream = take
		ear._speech.play()
		said.append(.000001*(Time.get_ticks_usec()-began))
		await create_timer(take.get_length()).timeout
		ear.stop_voice()
		said.append(.000001*(Time.get_ticks_usec()-began))
		await create_timer(.16).timeout
	await create_timer(5.).timeout
	for each: String in tapes:
		tapes[each].set_recording_active(false)
		tapes[each].get_recording().save_to_wav(args[0].path_join(args[1]+each+".wav"))
	FileAccess.open(args[0].path_join(args[1]+".json"),FileAccess.WRITE).store_string(JSON.stringify({"struck":struck,"said":said}))
	tapes.clear()
	await ear.drain()
	quit()
