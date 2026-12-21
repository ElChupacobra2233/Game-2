extends SceneTree
## Keep a single physical drawing under the clock. Its change is optional
## and persistent. Play the real routes before checking the room and save.
## Run from game/ with a display to save matched images.
## godot --disable-render-loop --fixed-fps 60 --resolution 1280x720 \
##     -s ../tools/station/room_test.gd -- --dir=/tmp/watch-wall
const Shift := preload("res://sim/shift.gd")
var game
var room
var lens: Camera3D
var failures := 0
var checks := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=8: push_error(label)

func _sheet(wet: bool, label: String) -> void:
	_check(room._submerged==wet,label+" state")
	_check(room._mat.ink_field_trip.uv1_offset.x==(.5 if wet else .0),label+" paper")

func _sightline() -> void:
	# The two upper hinges on the articulated arm in tools/fixtures/lamp.py.
	# Allow for both pressings, the rolled edges and the end cap. Keep the
	# passengers, number and wheels clear from the resting eye.
	var lamp: Node3D = game.desk._fixture.lamp
	var hinge := lamp.to_global(Vector3(.076,.298,-.014))
	var socket := lamp.to_global(Vector3(-.1074,.4012,-.0118))
	for corner: Vector3 in [Vector3(-.09,.008,.004),Vector3(.076,.008,.004),
			Vector3(-.01,-.026,.005),Vector3(-.071,-.054,.008),Vector3(.078,-.054,.008)]:
		var target: Vector3 = room.FIELD_TRIP+corner
		var hit := Geometry3D.get_closest_points_between_segments(lens.global_position,target,hinge,socket)
		_check(lens.is_position_in_frustum(target) and hit[0].distance_to(hit[1])>.022,
				"The lamp arm cuts across the bus")

func _round_trip(extended: bool) -> void:
	# Start with the real seat. A peripheral view should not count.
	game.begin({},extended)
	_check(game.full_shift==extended,"Wrong edition at the clock")
	game.set_process(false)
	game.player.set_physics_process(false)
	game._sync()
	_check(not game.director.memory.has("field_trip"),"The opening noticed its own note")
	_sightline()
	lens.look_at(room.CLOCK_CENTER)
	game._sync()
	_check(game.director.memory.get("field_trip",0)==1,"Glance at the clock missed the picture")
	_sheet(false,"First glance")
	var sim: Shift = game.shift.get_script().new()
	var cues: Array[String] = []
	sim.line.connect(func(id: String, _actor: String, _caption: String): cues.append(id))
	sim.tick(Shift.BUS)
	sim.act("red")
	sim.finish_take(cues.back())
	for cmd in ["hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]:
		sim.act(cmd)
	sim.tick(Shift.MEDIC-sim.time)
	sim.act("red")
	sim.act("hangup")
	sim.tick(1574.25-sim.time)
	var unanswered := sim.dump()
	sim.act("dial:6211")
	sim.act("motel_clinic")
	sim.act("hangup")
	game.shift.restore(sim.dump())
	game.director.quiet = 17.
	game.hud.alert_timer = 0.
	lens.look_at(Vector3(0.,1.,5.))
	game._sync()
	_sheet(false,"Uncompared recording")
	_check(game._background_clear(),"Host never reached a quiet moment")
	var traffic: Vector4 = game.storm._traffic
	_check(traffic.x>traffic.y and traffic.y>0.,"Host lost either vehicle")
	_check(game.storm._high_bench.get_shader_parameter("traffic")==traffic,"Wrong lights on the spur")
	game.prefs.flash_reduce=true
	game.prefs.reflections=false
	var battery_shift: Shift = game.shift.get_script().new()
	battery_shift.restore(sim.dump())
	battery_shift.act("breaker")
	game.shift.restore(battery_shift.dump())
	game._sync()
	var batteries: Vector4 = game.storm._traffic
	_check(not game.shift.power and batteries.x==traffic.x and batteries.y==traffic.y,
			"Cutting power stopped traffic")
	_check(is_equal_approx(batteries.w,.67),"Host did not steady the rescue lights")
	game.prefs.flash_reduce=false
	game.prefs.reflections=true
	game.shift.restore(sim.dump())
	lens.look_at(room.FIELD_TRIP)
	sim.act("replay:bus")
	_check(not sim.state.seen.has("compared:bus"),"Selecting a recording completed it")
	sim.finish_take(cues.back())
	_check(sim.state.seen.has("compared:bus"),"The new recording never finished")
	game.shift.restore(sim.dump())
	game._sync()
	_sheet(false,"Watched comparison")
	_check(game._save("school_before"),"Save the first sheet")
	lens.look_at(Vector3(0.,1.,5.))
	# The same listen without the clinic assignment leaves Ora ringing.
	# Give her the dispatcher's full attention even if they turn away.
	var assigned := sim.dump()
	sim.restore(unanswered)
	sim.act("replay:bus")
	sim.finish_take(cues.back())
	game.shift.restore(sim.dump())
	game._sync()
	_check(game.shift.ringing=="beige" and game.shift.state.seen.has("compared:bus")
			and not game._background_clear(),"Ora should still be calling")
	_sheet(false,"While Ora rings")
	sim.restore(assigned)
	game.shift.restore(assigned)
	game.hud.alert_timer = 2.
	game._sync()
	_sheet(false,"Busy room")
	game.hud.alert_timer = 0.
	game._sync()
	_sheet(true,"Quiet look away")
	_check(game._save("school_after"),"Save the second sheet")
	for wet in [false,true,false,true]:
		game._load_slot("school_after" if wet else "school_before")
		_sheet(wet,"Restored drawing")
		_check(game.storm._traffic==traffic,"Loading moved the rescue lights")
		_check(game.director.memory.get("field_trip",0)==(2 if wet else 1),"Saved state mismatch")
	if extended:
		# Let the actual chapter break take the vehicles off this stretch
		# of road while the same dispatcher remains in the same room.
		sim.tick(2431.-sim.time)
		game.shift.restore(sim.dump())
		game._sync()
		_check(game.shift.state.chapter==2 and game.storm._traffic==Vector4.ZERO,
				"Ridge lights returned on the next chapter")
		_sheet(true,"Handover")
	game._title()
	_check(game.storm._traffic==Vector4.ZERO,"Title carried rescue lights")
	_sheet(false,"Fresh shift")

func _views() -> void:
	var state := {"director_memory":{},"watching":true,"background_clear":true,
			"context":{"bus_result":"saved","seen":{"compared:bus":1560.}}}
	lens.position=Vector3.ZERO
	lens.global_position=Vector3(.7,1.464,.331)
	lens.look_at(Vector3(0.,1.,5.))
	room.sync(state)
	room.sync(state)
	_sheet(false,"Never saw the first picture")
	for blocked in [{"chapter":2},{"watching":false},{"background_clear":false},{"title":true},
			{"context":{"bus_result":"lost","seen":{"compared:bus":1551.}}}]:
		state.director_memory.field_trip=1
		room.sync(state.merged(blocked,true))
		_sheet(false,"Out of scope "+str(blocked))
	var exposed := 0
	var revised := 0
	for size: Vector2i in [Vector2i(1280,720),Vector2i(1280,800),Vector2i(1920,1080)]:
		root.size=size
		# At the normal approach to the watch wall, a held inspection
		# should leave at least 16 physical pixels for a 2 cm crayon letter.
		lens.global_position=Vector3(1.436,1.515,-.787)
		lens.look_at(room.FIELD_TRIP)
		lens.fov=game.player.resting_fov()*.57
		var base := lens.unproject_position(room.FIELD_TRIP)
		var cap := lens.unproject_position(room.FIELD_TRIP+Vector3.UP*.02)
		var pixels: float = base.distance_to(cap)*size.y/root.get_visible_rect().size.y
		_check(pixels>=16.,"Watch wall lettering too small at "+str(size))
		lens.global_position=Vector3(.7,1.464,.331)
		lens.fov=game.player.resting_fov()
		for y in range(72):
			lens.global_rotation=Vector3(-.07,TAU*y/72.,0.)
			state.director_memory.field_trip=1
			room._sync_note(state,lens,false)
			var corner_seen := false
			for i in 4:
				var off := Vector3(.141 if i&1 else -.141,.11 if i&2 else -.11,.01)
				if lens.is_position_in_frustum(room.FIELD_TRIP+off): corner_seen=true
			if corner_seen: exposed+=1
			if room._submerged: revised+=1
			_check(not (room._submerged and corner_seen),"Drawing changed in view")
	_check(exposed>20 and revised>75,"Exercise both sides of the lens")

func _lights() -> void:
	room.sync({})
	var steady: float = room._main.light_energy
	for state in [{"power":false},{"lights":false}]:
		room.sync(state)
		_check(room._main.light_energy==.0,"Work lights still running")
		room.sync({})
		var last: float = room._main.light_energy
		_check(last>steady*.5 and last<steady,"Cold start missing")
		for i in 30:
			room.sync({})
			room._process(1./60.)
			var current: float = room._main.light_energy
			_check(current>=last and current<=steady,"Starter flicker or overshoot")
			last = current
		_check(last==steady,"Fluorescent did not settle")
	for state in [{"reduced_flashes":true},{"flicker":false},{"director_memory":{}},{"title":true}]:
		room.sync({"power":false})
		room.sync(state)
		_check(room._main.light_energy==steady,"Unexpected light transition")
	room.sync({"lights":false})
	room.sync({})
	room.sync({"reduced_flashes":true})
	_check(room._main.light_energy==steady,"Enabling reduced flashes left a dim tube")
	room.sync({"lamp":false})
	_check(room._main.light_energy==steady and room._return_light.light_energy==.0,"Task light leaked")
	room.sync({})
	for mask in 8:
		var line := bool(mask&1)
		var overhead := line and bool(mask&2)
		var lamp := line and bool(mask&4)
		room.sync({"power":line,"lights":bool(mask&2),"lamp":bool(mask&4)})
		_check((room._mat.route_strip.emission_energy_multiplier>.0)==overhead,"Map lamp circuit")
		_check((room._mat.amber.emission_energy_multiplier>.0)==line,"Warmer circuit")
		_check(room._lens.get_shader_parameter("sources")==Vector2(float(overhead),float(lamp)),
				"Clock reflection outlived the source")
	room.sync({"flicker":false})
	for dt in [29.14,.265,79.6]:
		room._process(dt)
		_check(room._main.light_energy==steady,"Periodic ballast stutter")

func _frame(path: String) -> void:
	game.player.cinematic = true
	game._sync()
	game.hud.visible = false
	game.vignette.set_shader_parameter("fade",.0)
	for i in 9: await process_frame
	RenderingServer.force_draw(true)
	var image := root.get_texture().get_image()
	_check(image!=null and not image.is_empty() and image.save_png(path)==OK,"Write "+path)
	print("Watch wall ",path," ",root.size," at ",game.clock_text())

func _captures(home: String) -> void:
	if home.is_empty() or DirAccess.make_dir_recursive_absolute(home)!=OK:
		_check(false,"Supply a writable capture directory")
		return
	# Same time, route, weather and lens. Restore real saves either side
	# of the quiet turn, without setting the memory or paper by hand.
	for wet in [false,true]:
		game._load_slot("school_after" if wet else "school_before",false)
		_sheet(wet,"Capture")
		if not wet:
			game.player.reset()
			game.player.take_seat(true)
			await _frame(home.path_join("blocked.png"))
		game.player.reset()
		game.player.position = Vector3(1.436,.005,-.787)
		lens.look_at(room.FIELD_TRIP)
		lens.fov = game.player.resting_fov()*.57
		await _frame(home.path_join("revised.png" if wet else "first.png"))
	game.begin()
	await _frame(home.path_join("seat.png"))

func _run() -> void:
	var size := root.size
	root.size=Vector2i(1280,720)
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-school-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	room=game.station
	lens=game.player.camera
	_round_trip(false)
	if game._campaign_ready():
		_round_trip(true)
	_views()
	_lights()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			if DisplayServer.get_name()=="headless":
				_check(false,"Captures require a renderer")
				break
			root.size = size
			await _captures(arg.trim_prefix("--dir="))
			break
	for slot in ["auto","manual","checkpoint","school_before","school_after"]:
		game.record.erase(slot)
		game.record.erase(game._slot(slot,true))
	for slot in ["settings","casebook"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	print("Watch wall and lighting ",checks," checks, ",failures," failures")
	quit(int(failures>0))
