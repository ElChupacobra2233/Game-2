extends SceneTree
## Exercise real-time mixer cleanup under accelerated input and timeline restores.
## godot --headless --verbose --path game --fixed-fps 60 --time-scale 6 --script ../tools/audio/test_overlap.gd -- --campaign

const Mixer = preload("res://sound/sound.gd")
const FX := ["dial_0", "dial_6", "dial_key", "radio_knob", "paper", "step", "wet_step", "click",
	"switch", "hangup", "key", "static", "beep", "drawer", "pickup", "sit", "rise", "graphite", "page_down",
	"lamp", "cassette", "cassette_stop", "rewind", "ceiling", "bleed", "bearing", "wax", "bus_pin"]
const LATE_FX := ["patch_in", "patch_out", "gate", "latch", "slider", "brass_drop", "brass_pair"]
const VOICES := ["handover_0", "bus_river_1", "self_0", "booth_1", "bus_saved_2", "coda_old_0",
	"window_warning_0", "behind_0"]

var failures := 0

func check(passed: bool, message: String) -> void:
	if not passed:
		failures += 1
		if failures <= 8:
			push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var initial := AudioServer.bus_count
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0, 1.6, 1.24)
	camera.current = true
	var campaign := "--campaign" in OS.get_cmdline_user_args()
	var effects := FX.duplicate()
	var voices := VOICES.duplicate()
	if campaign:
		effects.append_array(LATE_FX)
		voices.append_array(["c2_transfer_0", "c6_end_chorus_0"])
	var most := 0
	var actions := 0
	for pass_index in 3:
		var mixer := Mixer.new()
		root.add_child(mixer)
		for i in 128:
			mixer.sync({"campaign":campaign, "time":float(i%61), "chapter":2+(i>>5), "power":i%23 != 0,
				"rain":.87, "fan":i%9!=1, "ringing":"red" if i%6==0 else "", "revisions":i>>4,
				"receiver":"beige" if i%4==1 else "", "danger":.77, "title":i%97==0})
			if i % 7 == 0:
				mixer.stop_voice()
			elif i % 3 == 0:
				var id: String = voices[(i+pass_index)%voices.size()]
				check(mixer.voice(id) > .1, "Missing voice " + id)
			for k in 5:
				mixer.fx(effects[(5*i+k)%effects.size()])
				actions += 1
			var live := 0
			for child in mixer.get_children():
				if child.has_meta("transient") and not child.is_queued_for_deletion():
					live += 1
			most = maxi(most, live)
			check(live <= Mixer.MAX_EFFECTS + Mixer.RESERVED.size(), "Unbounded overlap")
			await process_frame
		var before := Time.get_ticks_msec()
		await mixer.drain()
		check(Time.get_ticks_msec() - before >= 239, "Shutdown followed simulation time")
		var children := mixer.get_child_count()
		mixer.fx("knock")
		mixer.sync({"ringing":"red"})
		check(mixer.voice("self_0") == 0., "Voice restarted after shutdown")
		check(mixer.get_child_count() == children and not mixer.is_processing(), "Event after shutdown")
		mixer.queue_free()
		await process_frame
		check(AudioServer.bus_count == initial, "A bus survived mixer teardown")
	print("OVERLAP QA  %d actions / %d concurrent effects / %d failures" % [actions, most, failures])
	quit(1 if failures else 0)
