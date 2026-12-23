extends SceneTree
## Lets people speak through every channel under every kind of rain, and writes down
## the voice, the weather and the room apart from each other. levels.py makes the table.
##
##     godot --headless --path game --audio-driver Dummy -s ../tools/town/common/levels.gd -- FOLDER [NAME ...]
##
## A recorder on a bus does not hear the fader of that bus, so the faders are noted.

const Mixer := preload("res://sound/sound.gd")
const HOME := {"place":"","rain":1.,"power":true,"lights":true,"fan":true,"time":60.}
const OPEN := {"place":"school","rain":1.}			# rain_open
const INSIDE := {"place":"school","echo":.5,"rain":1.}	# rain_in_school
const PORCH := {"place":"kit","rain":1.}			# rain_porch
const NEAR := Vector3(0,1.5,-1.3)	# She stands before a door,
const HALL := Vector3(0,2.6,-7.)	# and the loudspeaker hangs down the hall.
const ROWS := {
	"desk_speaker":[HOME,"t_intro_room_0","Voice","speaker"],
	"desk_phone":[HOME,"t_intro_first_0","Voice","phone","beige"],
	"desk_red_whisper":[HOME,"t_owen_red_0","Owen","red","red"],
	"open_phone":[OPEN,"t_intro_first_0","Voice","phone"], "school_phone":[INSIDE,"t_intro_first_0","Voice","phone"], "porch_phone":[PORCH,"t_intro_first_0","Voice","phone"],
	"open_radio":[OPEN,"t_intro_loud_0","Voice","radio"], "school_radio":[INSIDE,"t_intro_loud_0","Voice","radio"], "porch_radio":[PORCH,"t_intro_loud_0","Voice","radio"],
	"open_loudspeaker":[OPEN,"t_school_roll_0","Voice","loudspeaker",HALL], "school_loudspeaker":[INSIDE,"t_school_roll_0","Voice","loudspeaker",HALL], "porch_loudspeaker":[PORCH,"t_school_roll_0","Voice","loudspeaker",HALL],
	"open_door":[OPEN,"t_house_knob_a_0","Alice","door",NEAR], "school_door":[INSIDE,"t_house_knob_a_0","Alice","door",NEAR], "porch_door":[PORCH,"t_house_knob_a_0","Alice","door",NEAR],
	"open_local":[OPEN,"t_cells_three_1","Alice","local",NEAR], "school_local":[INSIDE,"t_cells_three_1","Alice","local",NEAR],
	"school_door_whisper":[INSIDE,"t_owen_who_a_0","Owen","door",NEAR],
	"school_headset_whisper":[INSIDE,"t_line_seven_0","Owen","headset"],
	"school_red_whisper":[INSIDE,"t_owen_red_0","Owen","red"],
}

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0,1.5,0)
	camera.current = true
	var ear = Mixer.new()
	root.add_child(ear)
	ear.there._make()
	var tapes := {}
	for id in ["speech","weather","room","output"]:
		tapes[id] = AudioEffectRecord.new()
		AudioServer.add_bus_effect(ear._index(id),tapes[id])
	# With names only these are heard again, and the others stay as they are.
	var told := {}
	if args.size()>1 and FileAccess.file_exists(args[0].path_join("levels.json")): told = JSON.parse_string(FileAccess.get_file_as_string(args[0].path_join("levels.json")))
	for name: String in ROWS:
		if args.size()>1 and name not in args.slice(1): continue
		var row: Array = ROWS[name]
		camera.position = Vector3(0,1.3,1.08) if row[0]==HOME else Vector3(0,1.5,0)
		var state: Dictionary = row[0].duplicate()
		if row.size()>4 and row[4] is String: state.receiver = row[4]
		state.context = {"pipe_fixed":true}
		ear.there.hush()
		ear.sync(state)
		if row.size()>4 and row[4] is Vector3: ear.there.mouth(row[3],row[4])
		await create_timer(2.6).timeout
		for each in tapes.values(): each.set_recording_active(true)
		await create_timer(.8).timeout
		var length: float = ear.voice(row[1],row[2],row[3])
		var faders := {"speech":[],"weather":[],"room":[]}
		var until := Time.get_ticks_msec()+int(length*1000.)
		while Time.get_ticks_msec()<until:
			await create_timer(.1).timeout
			if until-Time.get_ticks_msec()<length*1000.-700.:
				for id in faders: faders[id].append(db_to_linear(AudioServer.get_bus_volume_db(ear._index(id))))
		for id: String in tapes:
			tapes[id].set_recording_active(false)
			var tape: AudioStreamWAV = tapes[id].get_recording()
			if tape: tape.save_to_wav(args[0].path_join("%s_%s.wav" % [name,id]))
		ear.stop_voice()
		told[name] = {"faders":{},"length":length,"bus":str(ear._speech.bus)}
		for id in faders: told[name].faders[id] = faders[id].reduce(func(a,b): return a+b,0.)/maxi(1,faders[id].size())
		print(name," ",told[name])
	FileAccess.open(args[0].path_join("levels.json"),FileAccess.WRITE).store_string(JSON.stringify(told))
	tapes.clear()
	await ear.drain()
	quit()
