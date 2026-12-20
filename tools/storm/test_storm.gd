extends SceneTree
## Deterministic headless regression. From game/ after import:
## godot --headless --script ../tools/storm/test_storm.gd

var thunder_count := 0
var sighting_count := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_test")

func _check(condition: bool, description: String) -> void:
	if not condition:
		failed += 1
		push_error(description)

func _test() -> void:
	var weather := preload("res://storm/storm.gd").new()
	root.add_child(weather)
	weather.set_process(false)
	weather.thunder.connect(func(): thunder_count += 1)
	weather.witnessed.connect(func(): sighting_count += 1)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(-1.37,1.5,-1.)
	cam.current = true
	cam.look_at(Vector3(0.,1.,4.))
	weather.sync({"time":0.,"rain":.35,"horror":0})
	var level0 := weather._flood.position.y
	_check(is_equal_approx(weather._spill.position.y,level0), "Orchard spill started off the flood plane.")
	weather.sync({"time":1800.,"rain":.95,"horror":2,"power":false})
	_check(weather._flood.position.y > level0, "Flood did not rise.")
	_check(is_equal_approx(weather._spill.position.y,weather._flood.position.y), "Flood left the orchard spill behind.")
	_check(not weather._lamps[0].visible, "Power cut left yard lights on.")
	for i in range(30):
		weather._process(.1)
	_check(sighting_count == 0, "A sighting behind the player was consumed.")
	_check(not weather._panes[0]._seen(cam), "North mirror was visible behind the player.")
	cam.look_at(weather.WATCHER + Vector3.UP*1.4)
	_check(weather._panes[0]._seen(cam), "North mirror missed a close view of the witness.")
	weather.sync({"time":1802.,"horror":2,"watching":false})
	for i in range(20):
		weather._process(.1)
	_check(sighting_count == 0, "A UI panel consumed the sighting.")
	weather.sync({"time":1804.,"horror":2,"watching":true})
	for i in range(14):
		weather._process(.1)
	_check(sighting_count == 1 and weather._figure.visible, "Lightning failed to reveal the figure.")
	_check(thunder_count == 0, "Thunder too early.")
	for i in range(70):
		weather._process(.1)
	_check(thunder_count == 1 and not weather._figure.visible, "Delayed thunder or fade failed.")
	_check(sighting_count == 1, "Repeated sighting without rewinding.")
	weather.sync({"time":1822.,"horror":2,"reduced_flashes":true})
	weather.strike()
	weather._process(.1)
	_check(weather._lightning.light_energy < 1., "Reduced flash did not cap light energy.")
	weather.sync({"time":1830.,"silence":true,"horror":2})
	for i in range(60):
		weather._process(.1)
	_check(thunder_count == 1 and weather._lightning.light_energy == 0., "Silence left a queued strike.")
	weather.sync({"time":0.,"horror":0,"power":true})
	_check(weather._lamps[0].visible and weather._flood.position.y == level0, "Rewind missed power or water.")
	_check(is_equal_approx(weather._spill.position.y,level0), "Restoring the shift left the spill in the air.")
	_check(not weather._witnessed, "Rewind retained completed sighting.")
	weather.sync({"time":1890.,"horror":2,"witnessed":true})
	for i in range(30):
		weather._process(.1)
	_check(sighting_count == 1, "Reload repeated an already seen apparition.")
	weather.sync({"time":1700.,"horror":2,"witnessed":false})
	for i in range(14):
		weather._process(.1)
	_check(sighting_count == 2, "Rewinding to before the sighting failed to rearm it.")
	weather.sync({"time":0.,"horror":0})
	_check(not weather._figure.visible, "Restart left the figure in the parking lot.")
	weather.sync({"payphone":true,"power":false,"reduced_flashes":false})
	_check(weather._yard._alarm.light_energy > 2., "Line 0188 did not light on the independent feed.")
	weather._process(.95)
	_check(weather._yard._alarm.light_energy < .75, "Line 0188 lamp did not pulse.")
	weather.sync({"payphone":true,"power":false,"reduced_flashes":true})
	weather._process(.95)
	_check(weather._yard._alarm.light_energy > 2., "Reduced flashes did not hold a steady lamp.")
	weather.sync({"payphone":false,"power":true})
	_check(weather._yard._alarm.light_energy == 0., "Hanging up left the call lamp on.")
	weather.sync({"time":5200.,"horror":4,"witnessed":true,"silence":true,"reduced_flashes":true})
	weather.set_witness(true)
	for i in range(54):
		weather._process(.1)
	_check(weather._figure.visible and weather._haze.visible, "Scripted witness vanished early")
	_check(weather._lightning.light_energy==0. and sighting_count==2, "Held shot triggered another sighting")
	weather.set_witness(false)
	_check(not weather._figure.visible and not weather._haze.visible, "Scripted witness remained in view")
	weather.set_witness(true)
	weather.sync({"time":0.})
	_check(not weather._figure.visible and not weather._haze.visible, "Rewind retained the scripted witness")
	cam.position = Vector3(1.,2.7,-1.98)
	cam.look_at(Vector3(-2.,1.,-11.))
	_check(not weather._panes[0]._seen(cam) and not weather._panes[1]._seen(cam),
			"Outdoor CCTV should not refresh the station mirrors.")
	weather.strike()
	weather._process(.1)
	_check(weather._atmosphere._fork[0].visible, "First cloud-to-ground flash failed.")
	weather._process(1.2)
	_check(not weather._atmosphere._fork[0].visible, "Lightning channel failed to dissipate.")
	weather.sync({"time":2.,"reduced_flashes":true})
	weather.sync({"time":.0,"reduced_flashes":true})
	weather.strike()
	weather._process(.1)
	_check(not weather._atmosphere._fork[0].visible, "Reduced flash failed to suppress lightning channel.")
	_check_lamps(weather,cam)
	_check_stage(weather,level0)
	_check_views(weather,cam)
	print("Storm regression: ", failed, " failure(s).")
	quit(failed)

func _check_lamps(weather: Node3D, cam: Camera3D) -> void:
	var reply = weather._reply
	_check(not reply.ridge.visible and not reply.lot.visible,"Lamp test visible without the board")
	var state := {"time":6020.,"power":false,"reduced_flashes":true,
			"context":{"flags":{"ridge_reply":true}}}
	weather.sync(state)
	cam.fov = 57.
	for x in [-1.344,.0,1.344,2.688]:
		cam.position = Vector3(x,1.58,-1.29)
		cam.look_at(Vector3(-2.,.8,-12.))
		_check(cam.is_position_in_frustum(reply.ridge.get_aabb().get_center()),"Ridge lamps out of view")
	for i in 27:
		weather._process(.1)
		_check(reply.ridge.visible and not reply.lot.visible,"Test pair did not hold on the ridge")
		_check(is_equal_approx(weather._beacon.get_shader_parameter("strength"),1.37),
				"Ordinary marker varied with reduced flashes")
	state.context.flags = {"lot_reply":true}
	weather.sync(state)
	cam.position = Vector3(-3.31,1.58,1.01)
	cam.look_at(Vector3(-13.,1.,1.))
	_check(cam.is_position_in_frustum(reply.lot.get_aabb().get_center()),"West booth lights out of view")
	_check(reply.lot.visible and not reply.ridge.visible,"Answer did not move to the empty booth")
	_check(is_zero_approx(weather._yard._alarm.light_energy),"White pair triggered amber ringer")
	weather.sync({"time":1.,"payphone":true})
	_check(not reply.ridge.visible and not reply.lot.visible,"Answer persisted on restart")

func _check_stage(weather: Node3D, start: float) -> void:
	if not ResourceLoader.exists("res://campaign/campaign.gd"):
		return
	var shift = load("res://campaign/campaign.gd").new()
	var crest := .0
	var level := start
	for t in range(0,int(shift.FINISH)+1,15):
		shift.time = t
		shift._instruments()
		weather.sync({"time":shift.time,"context":shift.state})
		var height: float = weather._water_level
		if t==0:
			_check(is_equal_approx(height,start), "Lot did not start at its short-shift level.")
		elif t<=shift.LAST_CREST:
			_check(height>=level, "Falling lot before the crest at %d."%t)
		else:
			_check(height<=level, "Rising lot after the crest at %d."%t)
		_check(weather._spill.position.y==weather._flood.position.y, "Orchard spill stranded at %d."%t)
		if t==2430:
			_check(height>start and height<-.046, "Bus shift did not leave the landing exposed.")
		if t==shift.LAST_CREST:
			crest = height
			_check(crest>-.031 and crest<.0, "Crest must cover the threshold but leave the station dry.")
		level = height
	_check(level<-.407, "Bottom step was still hidden after June's report.")
	shift.time = shift.LAST_CREST
	shift._instruments()
	weather.sync({"time":shift.time,"context":shift.state})
	_check(weather._water_level==crest, "Restoring at the crest did not reflood the landing.")

func _check_views(weather: Node3D, cam: Camera3D) -> void:
	weather.sync({"time":.0,"watching":true})
	# Check the centre and all four corners of each pane from eye locations
	# in both halves of the room, including narrow and oblique angles.
	for x in [-3.38,.0,3.29]:
		for y in [.98,1.57,2.13]:
			for z in [-1.29,1.24,3.46]:
				cam.position = Vector3(x,y,z)
				cam.fov = 17. if z<.0 else 72.
				for pane in weather._panes:
					for uv in [Vector2.ZERO,Vector2(-1.,-1.),Vector2(-1.,1.),Vector2(1.,-1.),Vector2(1.,1.)]:
						var target: Vector3 = pane.center+pane.side*(pane.width*.498*uv.x)+Vector3.UP*(.747*uv.y)
						cam.look_at(target)
						weather._frame(cam)
						_check(pane.in_frame and weather._scenery.visible,"Exterior clipped at "+str(cam.position))
	cam.position = Vector3(.0,1.51,1.24)
	cam.fov = 63.
	cam.look_at(Vector3(.71,1.49,7.8))
	weather._frame(cam)
	_check(not weather._scenery.visible, "Closed interior unnecessarily rendered the entire exterior.")
	_check(weather._lightning.is_visible_in_tree(), "Turning around disabled lightning on the walls.")
	cam.position = Vector3(.81,2.46,8.44)
	cam.look_at(Vector3(-.51,.61,14.1))
	weather._frame(cam)
	_check(weather._scenery.visible, "Service camera did not restore its exterior.")
