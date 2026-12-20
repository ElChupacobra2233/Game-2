extends SceneTree
## Run from game/ after import with godot --headless --script ../tools/storm/test_relay.gd.
## This suite verifies the physical sets and their agreement with the dispatch feed.

var errors := 0
var checks := 0
var cam := Camera3D.new()
var relay := preload("res://storm/relay.gd").new()

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors += 1
		push_error(message)

func _run() -> void:
	root.add_child(cam)
	cam.current = true
	root.add_child(relay)
	check(not relay.visible and not relay.is_processing(), "Inactive network consumed frames")
	check(relay.get_child_count()==0,"Remote sets were built on the demo path")
	_spur()
	_dam()
	_grange()
	_mast()
	for index in [3,1,4,2,4]:
		relay.tune(cam,index,{})
		check(relay.channel==index and relay.visible,"Retuning failed")
		check(cam.global_position.distance_to(relay._active.to_global(relay._active.eye))<.001,
				"Mounted camera displaced from the selected lens")
		for site in relay.get_children():
			check(site.visible==(site==relay._active),"Another site's meshes or lights leaked")
	check(relay.get_child_count()==4,"Returning to a site built duplicate scenery")
	relay.tune(cam,0,{})
	check(not relay.visible and not relay.is_processing(),"Bad channel remained online")
	relay.off()
	relay.sync({})
	check(relay.channel==0 and relay._active==null,"Exit left an active broadcast")
	print("Relay: %d checks, %d failures" % [checks, errors])
	quit(errors)

func _spur() -> void:
	var state := {"time":2870.,"water":2.1,"flags":{"train":true}}
	relay.tune(cam,1,state)
	var scene = relay._active
	var start: float = scene.train.position.z
	var low: float = scene.flood.position.y
	scene.pulse(.0,false)
	check(scene.lamps[0].visible and not scene.lamps[1].visible,"Crossing did not sound the warning")
	scene.pulse(.75,false)
	check(not scene.lamps[0].visible and scene.lamps[1].visible,"Alternating lamps out of phase")
	scene.pulse(.75,true)
	check(scene.lamps[0].visible and scene.lamps[1].visible,"Reduced flashes must hold both lamps")
	state.time = 3409.99
	state.water = 8.73
	relay.sync(state)
	check(scene.train.position.z>start and scene.flood.position.y>low,"No arrival or rising river")
	check(not scene.wreck and not scene.debris.visible,"Impact shown before deadline")
	var approach: Vector3 = scene.train.position
	state.time = 3410.
	relay.sync(state)
	check(scene.wreck and scene.debris.visible,"Failure missed exact impact deadline")
	state.flags.spur_clear = true
	relay.sync(state)
	check(not scene.wreck and scene.held.visible and not scene.warning,"Saved truck still hit")
	check(scene.train.position.x < scene.trailing.position.x,"Stopped car missed the sand drag")
	state.time = 3409.99
	state.flags.spur_clear = false
	relay.sync(state)
	check(scene.train.position.is_equal_approx(approach) and not scene.debris.visible,"Retry retained the wreck")

	relay.sync({"results":{"spur":"lost"}})
	check(scene.wreck,"Loading an incident report lost the impact state")
	relay.sync({"results":{"spur":"saved"}})
	check(scene.clear and not scene.wreck,"Loading a cleared line left wreckage")

func _dam() -> void:
	var state := {"panel":{"gate":0,"head":8.}}
	relay.tune(cam,2,state)
	var scene = relay._active
	for index in [0,1,2,3,0]:
		state.panel.gate = index
		relay.sync(state)
		for i in range(3):
			var open: bool = index==i+1
			check(scene.beacons[i].visible==open,"Wrong gate beacon")
			check((scene.gates[i].position.y>6.)==open,"Gate and telemetry disagree")
		var plume: float = scene.water.get_shader_parameter("spill_x")
		check(is_equal_approx(plume,-100. if index==0 else scene.CENTERS[index-1]),"Turbulence under wrong gate")
	for meters in [7.,8.,10.5,11.2,12.,7.91]:
		state.panel.head = meters
		relay.sync(state)
		check(is_equal_approx(scene.flood.position.y+scene.DATUM,meters),"Gauge differs from measured head")

func _grange() -> void:
	relay.tune(cam,3,{})
	var scene = relay._active
	for bus in [false,true]:
		for burned in [false,true]:
			relay.sync({"flags":{"bus_at_grange":bus,"grange_burned":burned}})
			for obj in scene.coach:
				check(obj.visible==bus,"Bus and district markings disagree")
			for obj in scene.intact:
				check(obj.visible!=burned,"Intact and burned sash overlapped")
			for obj in scene.burned:
				check(obj.visible==burned,"Burnout or smoke on wrong route")

	var bay = scene.waiting
	for occupied in [true,false,true]:
		for burned in [false,true]:
			relay.sync({"flags":{"grange_waiting":occupied,"grange_burned":burned}})
			for obj in [bay.guest,bay.helper]:
				check(obj.visible==(occupied and not burned),"Reading room occupied after rescue or fire")
			check(bay.chair.visible==(occupied or burned),"Chair should be left behind only on the lost route")
			check(bay.lamp.visible==bay.chair.visible,"Lamp should reveal the empty chair")
			check((bay.lamp.material_override==bay.ash)==burned,"Shelter lighting disagrees with fire")
			scene.pulse(.0,false)
			var before: float = bay.helper.rotation.z
			scene.pulse(1.723,false)
			var moved := not is_equal_approx(before,bay.helper.rotation.z)
			check(moved==(occupied and not burned),"Volunteer movement inconsistent with occupancy")
	# Compare live captions to the physical bay at both sides of an arrival.
	var shift := preload("res://campaign/campaign.gd").new()
	shift.chapter = 2
	for action in ["yard","crew","kitchen"]:
		shift.state.orders.grange = {"id":action,"eta":2731.5}
		for t in [2731.499,2731.5,2731.499]:
			shift.time = t
			shift._instruments()
			relay.sync(shift.state)
			var visible: bool = bay.helper.visible
			check(visible==(action=="kitchen" or t<2731.5),"Waiting room disagrees with rescue ETA")
			check(visible==shift.camera_caption(3).contains("Two figures downstairs."),
					"Shelter caption disagrees with camera")
	shift.state.results.grange = "lost"
	shift.state.flags.grange_burned = true
	shift.time = 3015.
	shift._instruments()
	relay.sync(shift.state)
	check(not bay.helper.visible and scene.burned[0].visible,"Fire did not empty shelter")
	check(bay.chair.visible and shift.camera_caption(3).contains("Empty chair downstairs."),
			"Loss caption must identify the empty chair")

func _mast() -> void:
	relay.tune(cam,4,{})
	var scene = relay._active
	for tx in [false,true]:
		for aux in [false,true]:
			relay.sync({"flags":{"beacon_upper":tx,"beacon_lower":aux}})
			check(scene.upper.visible==tx and scene.lower.visible==aux,"Independent circuits crossed")
	scene.pulse(.0,false)
	var peak: float = scene.upper.material_override.emission_energy_multiplier
	scene.pulse(1.27,false)
	check(peak>scene.upper.material_override.emission_energy_multiplier,"Transmitter not pulsing")
	scene.pulse(.0,true)
	scene.pulse(1.27,true)
	check(is_equal_approx(peak,scene.upper.material_override.emission_energy_multiplier),"Reduced beacon fluctuated")
