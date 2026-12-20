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
	_traffic()
	_mast()
	for index in [3,1,4,2,4]:
		relay.tune(cam,index,{})
		check(relay.channel==index and relay.visible,"Retuning failed")
		check(cam.global_position.distance_to(relay._active.to_global(relay._active.eye))<.001,
				"Mounted camera displaced from the selected lens")
		for site in relay.get_children():
			check(site.visible==(site==relay._active),"Another site's meshes or lights leaked")
	check(relay.get_child_count()==4,"Returning to a site built duplicate scenery")
	for site in relay.get_children():
		var bank: MeshInstance3D = site.get_node("Bank")
		var cover: ShaderMaterial = bank.material_override
		check(cover.shader==preload("res://storm/timber.gdshader") and cover.get_shader_parameter("relay"),
				"County hillside used the distant dispatch panorama or lost its tree line")
		check(bank.get_aabb().position.y<-.5 and bank.get_aabb().end.y>5.,"Sky visible below tree roots")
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
	const FOOT := preload("res://storm/staff.gd").FOOT
	for foot in [1.,2.,3.]:
		var p := cam.unproject_position(scene.to_global(scene.GAUGE+Vector3.UP*FOOT*foot))
		var uv := p/root.get_visible_rect().size
		# Match the analog feed shader, including at square headless resolution.
		var size := root.get_visible_rect().size
		var horizontal := absf(uv.x-.5)*(size.x/size.y)*.75
		check(horizontal<.45 and uv.y>.14 and uv.y<.716,
				"SPUR gauge hidden by caption, timestamp or CRT crop.")
	var body: AABB = scene.truck.get_aabb()
	check(absf(body.position.y-.027)<.01,"Truck floating above road or buried in asphalt")
	check(scene.truck.mesh.get_surface_count()==1,"Farm truck fragmented into multiple draws")
	var start: float = scene.train.position.z
	var low: float = scene.flood.position.y
	check(low<scene.GAUGE.y,"Spur gauge submerged before initial release")
	var raised: float = scene.barrier.rotation.x
	state.time = 2872.
	relay.sync(state)
	check(raised>scene.barrier.rotation.x and scene.barrier.rotation.x>.01,"Crossing arm did not lower")
	scene.pulse(.0,false)
	check(scene.lamps[0].visible and not scene.lamps[1].visible,"Crossing did not sound the warning")
	scene.pulse(.75,false)
	check(not scene.lamps[0].visible and scene.lamps[1].visible,"Alternating lamps out of phase")
	scene.pulse(.75,true)
	check(scene.lamps[0].visible and scene.lamps[1].visible,"Reduced flashes must hold both lamps")
	state.time = 3409.99
	state.water = 6.61
	relay.sync(state)
	check(scene.train.position.z>start and scene.flood.position.y>low,"No arrival or rising river")
	check(not scene.wreck and not scene.debris.visible,"Impact shown before deadline")
	check(scene.train.position.z+.513<scene.truck.position.z-1.099,"Rail coupling intersects truck before impact")
	check(is_zero_approx(scene.barrier.rotation.x),"Crossing opened to a moving train")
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

	# Check the physical train against actual arrival times. The dispatch
	# tape can change first, while the patrol is still driving to the yard.
	if not ResourceLoader.exists("res://campaign/campaign.gd"):
		return
	var shift = load("res://campaign/campaign.gd").new()
	shift._transition(2)
	shift.state.active.append("spur")
	shift.state.records.spur = "c2_spur_safe"
	for action in ["drag","patrol","through"]:
		shift.state.orders.spur = {"id":action,"eta":3310.5}
		for t in [3310.499,3310.5,3310.499]:
			shift.time = t
			shift._instruments()
			relay.sync(shift.state.merged({"time":t}))
			var stopped: bool = action!="through" and t>=3310.5
			check(scene.held.visible==stopped and scene.warning!=stopped,
					"Crossing forecast replaced the physical train before arrival")
			check(scene.held.visible==shift.camera_caption(1).contains("Green signal"),
					"Crossing caption differs from the interlock")
	shift.state.patch[1] = 1
	shift._instruments()
	relay.sync(shift.state.merged({"time":shift.time}))
	check(scene.held.visible and not scene.warning,"Direct patch did not clear crossing")

	shift.state.active.append("release")
	shift.state.records.release = "c2_release_safe"
	for gate in [0,1,2,3,0]:
		shift.state.panel.gate = gate
		shift._instruments()
		relay.sync(shift.state.merged({"time":shift.time}))
		check(scene.inundated==(gate==2),"Wrong release flooded Low Road")
		check(scene.inundated==(shift._town().roads.Spur=="flooded"),"Camera contradicts road report")
		check(scene.inundated==shift.camera_caption(1).contains("Road flooded"),"Crossing caption misses flooding")
		check((scene.flood.position.y>.08)==scene.inundated,"Paint and rails submerged on open road")
	shift.state.active.clear()
	shift.state.results.spur = "lost"
	shift.state.flags.mill_wet = true
	var crest: float = .0
	for t in [12315.,13500.]:
		shift.time = t
		shift._instruments()
		relay.sync(shift.state.merged({"time":t}))
		check(is_equal_approx(scene.flood.position.y,scene.debris.position.y),"Apples sank below water")
		check(scene.inundated and scene.wreck,"Flooded wreck disappeared after release")
		var depth: float = (scene.flood.position.y-scene.GAUGE.y)/FOOT
		check(depth>1.0 and depth<2.0,"Flood failed to cover one foot on the road staff")
		if crest>.0:
			check(scene.flood.position.y<crest,"Packing house water did not recede")
		crest = scene.flood.position.y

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
		check(is_equal_approx(scene.ballast.get_shader_parameter("gate"),plume),"Boom pulled off course")
	for meters in [7.,8.,10.5,11.199,11.2,12.,11.201,11.199,7.91]:
		state.panel.head = meters
		relay.sync(state)
		check(is_equal_approx(scene.flood.position.y+scene.DATUM,meters),"Gauge differs from measured head")

		check(scene.overtopping==(meters>=11.2),"Spill bypasses opened or closed at the wrong head")
		check(scene.line.position.y==scene.flood.position.y,"Safety boom sank or floated above the reservoir")
		var flow: float = scene.water.get_shader_parameter("overflow")
		check((flow>.0)==scene.overtopping and flow==scene.ballast.get_shader_parameter("over"),
				"Spill foam and boom disagree")
		check(scene.selected==0 and not scene.beacons[0].visible,"Overflow changed HOLD")
	state.panel.gate = 3
	state.panel.since = 3560.25
	for age in [.0,4.5,17.9,18.,60.,.0]:
		state.time = state.panel.since+age
		relay.sync(state)
		check((scene.surge>.0)==(age<18.),"Gate surge failed to decay or rewind")
		check(scene.selected==3 and scene.beacons[2].visible,"Selected gate dropped out on a seek")
	if not ResourceLoader.exists("res://campaign/campaign.gd"):
		return
	var shift = load("res://campaign/campaign.gd").new()
	shift._transition(2)
	# The live head model samples rise and recession, with and without
	# release. HOLD must flood the side weirs without raising a shutter.
	for gate in [0,2]:
		shift.state.panel.gate = gate
		shift.state.panel.since = 3410.
		var saw_spill := false
		var consistent := true
		for stamp in range(3410,4271,2):
			shift.time = stamp
			shift._instruments()
			relay.sync(shift.state.merged({"time":stamp}))
			saw_spill = saw_spill or scene.overtopping
			consistent = consistent and scene.selected==gate
			consistent = consistent and scene.overtopping==shift.camera_caption(2).contains("spill")
			consistent = consistent and is_equal_approx(scene.flood.position.y+scene.DATUM,shift.state.panel.head)
		check(consistent,"Head or spill caption differed from intake visuals")
		check(saw_spill==(gate==0),"First crest and timely bypass produced identical water levels")

func _grange() -> void:
	relay.tune(cam,3,{})
	var scene = relay._active
	for bus in [false,true]:
		for burned in [false,true]:
			relay.sync({"flags":{"bus_at_grange":bus,"grange_burned":burned}})
			for obj in scene.coach.parts:
				check(obj.visible==bus,"Bus and district markings disagree")
			for obj in scene.intact:
				check(obj.visible!=burned,"Intact and burned sash overlapped")
			for obj in scene.burned:
				check(obj.visible==burned,"Burnout or smoke on wrong route")

	var coach: MeshInstance3D = scene.coach.parts[1]
	var vehicle := coach.get_aabb()
	check(absf(vehicle.position.y-.0015)<.01,"Bus wheels missed road surface")
	check(coach.mesh.get_surface_count()==1,"School bus body fragmented into multiple draws")
	check(vehicle.position.z>2.5 and vehicle.end.z<6.419,"Bus left the curb lane")
	var elevations: Array[float] = []
	for stage in [2.1,6.77,7.86,7.06,7.86]:
		relay.sync({"water":stage,"flags":{"bus_at_grange":true}})
		elevations.append(scene.flood.position.y)
		check(scene.flood.position.y<-.05,"Shelter access lane submerged")
		check(coach.get_aabb()==vehicle,"Bus moved with the river")
	check(elevations[0]<elevations[1] and elevations[1]<elevations[2],"Shelter ditch did not rise")
	check(elevations[3]<elevations[2] and elevations[4]==elevations[2],"Ditch failed to recede or restore")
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
	if not ResourceLoader.exists("res://campaign/campaign.gd"):
		return
	var shift = load("res://campaign/campaign.gd").new()
	shift._transition(2)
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

func _traffic() -> void:
	for feed in [1,3]:
		relay.tune(cam,feed,{})
		var bus = relay._active.coach
		var pickup: bool = feed == 1
		var key := "spur" if pickup else "grange"
		var previous := INF if pickup else -INF
		for phase in [-1.,-.62,-.09,.0,.000001,.53,1.]:
			var traffic := {}
			traffic[key] = phase
			relay.sync({"traffic":traffic})
			var pos: Vector3 = bus.parts[1].position
			check(bus.visible and bus.lamps.visible==(pickup or phase!=.0),"Wrong bus lights")
			check(bus.parts[2].position==pos and bus.lamps.position==pos,
					"School district livery or headlights detached")
			check(bus.parts[0].position.is_equal_approx(bus._stand.origin+Vector3.UP*.044+pos),
					"Bus moved without ground contact")
			check(pos.x<previous if pickup and phase<=.0 else pos.x>previous,"Coach failed to turn back")
			if pickup:
				var water: ShaderMaterial = relay._active.water
				check(is_equal_approx(water.get_shader_parameter("bus_x"),bus.DOCK.x+pos.x),
						"Headlamp reflection lagged on the flooded apron")
			previous = pos.x
		relay.sync({"traffic":{},"flags":{"bus_at_grange":true}})
		for part in bus.parts+[bus.lamps]:
			check(not part.visible,"Ghost coach after dispatch")
		if pickup:
			check(relay._active.water.get_shader_parameter("bus_x")==-100.,"Ghost reflection")
		# Jump directly to the target pose. Rendering a passage at 60 frames
		# per second must give the exact same transform as a slow CCTV or load.
		var traffic := {}
		traffic[key] = .5
		relay.sync({"traffic":traffic})
		var goal: Transform3D = bus.parts[1].transform
		relay.sync({})
		for i in range(-720,361):
			traffic[key] = i/720.
			relay.sync({"traffic":traffic})
		check(bus.parts[1].transform==goal,"Arrival or departure depends on simulated frame count")
	if not ResourceLoader.exists("res://campaign/campaign.gd"):
		return
	var shift = load("res://campaign/campaign.gd").new()
	shift._transition(2)
	shift.state.flags.bus_saved = true
	for t in [2507.99,2508.,2519.999,2520.,10440.,10452.,10452.01,
			10728.,10740.,10785.,10797.,10797.01,11073.,11085.,12185.,12197.,12198.,2512.]:
		shift.time = t
		shift.state.orders.clear()
		if t>=10440.:
			shift.state.orders.rescue = {"id":"bus","at":10440.,"eta":10740.}
		if t>=12185.:
			shift.state.orders.roll = {"id":"bus","at":12185.,"eta":12365.}
		shift._instruments()
		var count := 0
		for feed in [1,3]:
			relay.tune(cam,feed,shift.state.merged({"time":t}))
			var coach = relay._active.coach
			var caption: String = shift.camera_caption(feed)
			check(caption.contains("Bus 7")==coach.visible,"Caption and physical coach disagree")
			if coach.visible:
				count += 1
				var action := "arriving" if coach.phase<.0 else ("leaving" if coach.phase>.0 else "outside")
				check(caption.contains(action),"Wrong movement caption")
			if feed==3:
				check((coach.visible and coach.phase==.0)==shift.state.flags.bus_at_grange,
						"Vehicle disagrees with dispatch roll")
		check(count<=1,"Bus visible in two places")
	shift.state.flags.bus_saved = false
	shift._instruments()
	relay.tune(cam,3,shift.state)
	check(not relay._active.coach.visible,"A lost bus reached Grange Hall")
