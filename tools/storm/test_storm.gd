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
	_check_mist(weather)
	_check_approach(weather)
	_check_patrol(weather)
	_check_sighting(weather,cam)
	_check_staff(weather,cam)
	_check_lamps(weather,cam)
	_check_booth(weather)
	_check_stage(weather,level0)
	_check_carrier_routes(weather)
	_check_views(weather,cam)
	_check_valley(weather,cam)
	_check_quality(weather)
	_check_window(weather,cam)
	_check_monitor(weather,cam)
	_check_reset(weather,cam)
	_check_background(weather,cam)
	print("Storm regression: ", failed, " failure(s).")
	quit(failed)

func _check_sighting(weather: Node3D, cam: Camera3D) -> void:
	# The chair puts the eye below the top of the monitor. Confirm that
	# the regular sighting clears its housing as well as the window frames.
	cam.position = Vector3(.0,1.015,1.085)
	cam.rotation = Vector3(-.061,.0,.0)
	cam.fov = 44.5
	var housing := AABB(Vector3(-.87,.758,-.549),Vector3(.532,.398,.429))
	for height in [1.11,1.36,1.71]:
		var feature: Vector3 = weather.SIGHTING+Vector3.UP*height
		_check(housing.intersects_segment(cam.position,feature)==null,"CRT masks the first sighting")
	weather.sync({"time":.0,"horror":0})
	var pass_order := {"choices":[{"id":"relay_police","time":1900.}],
			"relay_unit":"police","approach":"orchard","relay_eta":2140.}
	weather.sync({"time":1942.,"horror":2,"context":pass_order})
	_check(not weather._in_sight(),"Dispatcher sighting competed with the patrol pass")
	for i in range(21):
		weather._process(.1)
	_check(not weather._witnessed,"Patrol consumed the first sighting")
	weather.sync({"time":1953.,"horror":2,"context":pass_order})
	_check(weather._in_sight(),"Sitting at the desk lost the sighting")
	for i in range(13):
		weather._process(.1)
	_check(weather._figure.visible and weather._haze.visible,"Lightning left the empty approach unlit")
	_check(weather._figure.position==weather.SIGHTING,"Early sighting used the ending's angle")
	_check(weather._water.get_shader_parameter("caller").x==weather.SIGHTING.x,"Missing ankle ripples")
	weather.sync({"time":.0,"horror":0})
	_check(weather._water.get_shader_parameter("caller")==Vector4.ZERO,"Rewind left a wake")
	weather.set_witness(true)
	_check(weather._figure.position==weather.WATCHER,"Last call missed its zoom endpoint")
	weather.set_witness(false)
	_check(weather._figure.position==weather.SIGHTING,"Ending retained the wrong sighting mark")
	_check(weather._water.get_shader_parameter("caller")==Vector4.ZERO,"Ending retained a wake")

# night_mist.gdshader thins a sheet out along UV.y and by the red of its
# vertices. So each one has to reach from below the lowest flood to well above
# the highest, with UV.y 0 at the top, and to be clear at both open ends.
# The mist in the hills is a strip of land_valley.webp that has to close.
func _check_mist(weather: Node3D) -> void:
	var data := MeshDataTool.new()
	data.create_from_surface(weather._scenery.get_node("Rising mist").mesh,0)
	var sheets := {}
	for i in data.get_vertex_count():
		var p := data.get_vertex(i)
		var r := Vector2(p.x,p.z).length()
		var key := roundi(r*4.)
		if data.get_vertex_uv(i).y<.5:
			_check(p.y>=3. and (r<34. or r>74. or p.z>=-4. or p.y>=3.33),"Mist clipped above the water")
		else:
			_check(p.y<=-.5,"Mist ends above the lowest flood")
		if not sheets.has(key): sheets[key] = []
		sheets[key].append([atan2(p.x,-p.z),data.get_vertex_color(i).r])
	for key in sheets:
		var sheet: Array = sheets[key]
		for i in sheet.size():
			var a: float = sheet[i][0]
			var open := true
			for other in [-1.,1.]:
				open = true
				for q in sheet:
					var d: float = wrapf(q[0]-a,-PI,PI)*other
					if d>.002 and d<.6: open = false
				if open: _check(sheet[i][1]<.01,"A sheet of mist ends in a hard edge")
	_check(sheets.keys().any(func(k: int) -> bool: return k>120 and k<152)
			and sheets.keys().any(func(k: int) -> bool: return k>154 and k<192),"No mist on either side of the lamp")
	var strip := Image.load_from_file("res://storm/land_valley.webp")
	var k := strip.get_width()/2048.
	for channel in [0,1,3]:
		var most := 0.
		var gap := 0.
		for y in range(int(1620*k),int(2030*k),4):
			for x in range(0,strip.get_width(),32): most = maxf(most,strip.get_pixel(x,y)[channel])
			gap = maxf(gap,absf(strip.get_pixel(0,y)[channel]-strip.get_pixel(strip.get_width()-1,y)[channel]))
		_check(most>.4,"Missing high mist bank")
		_check(gap<.16,"The mist in the hills does not close")

func _check_approach(weather: Node3D) -> void:
	const County = preload("res://storm/county.gd")
	var car: Node3D = weather._scenery.get_node("Reserve car")
	var trim: MeshInstance3D = car.get_node("CountySedan")
	var trees: MeshInstance3D = weather._scenery.get_node("Winter apples")
	var lamps: MeshInstance3D = weather._scenery.get_node("Aviation lights")
	_check(trees.mesh.get_surface_count()==1,"Orchard draw split on import")
	_check(trim.mesh.get_surface_count()==County.SURFACES.size(),"Reserve unit lost trim")
	for i in trim.mesh.get_surface_count():
		var mat: ShaderMaterial = trim.get_surface_override_material(i)
		_check(mat.get_shader_parameter("part")>=0,"Unknown reserve unit finish")
	weather.sync({"time":.0,"lights":true,"lamp":false,"power":true})
	_check(not weather._glass.get_shader_parameter("task_light"),"Ceiling switch lit the task lamp")
	weather.sync({"time":.0,"lights":false,"lamp":true,"power":true})
	_check(weather._glass.get_shader_parameter("task_light"),"Desk lamp missing from north droplets")
	_check(not weather._side_glass.get_shader_parameter("task_light"),"Desk lamp leaked onto west panes")
	for mat in [weather._glass,weather._side_glass]:
		_check(mat.get_shader_parameter("electricity")==.0,"Room lamp remained after switch-off")
		_check(mat.get_shader_parameter("street_power")==1.,"Room switch killed street reflections")
	weather.sync({"time":.0,"lights":true,"lamp":true,"power":false})
	_check(not weather._glass.get_shader_parameter("task_light"),"Desk glow survived the outage")
	for mat in [weather._glass,weather._side_glass]:
		_check(mat.get_shader_parameter("street_power")==.0,"Grid cut left a street reflection")
	# The parked unit is on a lower apron. The tail lights stay on while the
	# county mains fail. Flash and rewinds must not move their reflected paths.
	var seat := Vector3(.0,1.015,1.085)
	var landmarks: Array[Vector3] = [weather.LAMP,lamps.get_aabb().get_center()]
	for sign_ in [-1.,1.]:
		var p: Vector3 = car.transform*(County.STOP*Vector3(sign_,1.,1.)-Vector3.BACK*.07)
		landmarks.append(p)
		for phase in [[.0,2.10,true],[12315.,7.86,false],[13500.,7.06,true],[.0,2.10,true]]:
			weather.sync({"time":phase[0],"context":{"water":phase[1]},"power":phase[2]})
			var name_ := "stop_left" if sign_>0. else "stop_right"
			var point: Vector3 = weather._water.get_shader_parameter(name_)
			_check(point.is_equal_approx(p),"Parked tail lights separated from reflected paths")
			_check(car.position.y<weather._flood.position.y and p.y>weather._flood.position.y,
					"Reserve unit left the water or its tail lights submerged")
	for p in landmarks:
		var glass := seat.lerp(p,(-1.70-seat.z)/(p.z-seat.z))
		_check(glass.x> -2.06 and glass.x<1.14 and glass.y>.872 and glass.y<2.12,
				"Exterior landmark fell outside the north bank")
		_check(absf(glass.x+1.025)>.054 and absf(glass.x-.05)>.054,
				"Exterior landmark directly behind a mullion")

func _check_lamps(weather: Node3D, cam: Camera3D) -> void:
	const Land := preload("res://storm/land.gd")
	var reply = weather._reply
	_check(not reply.ridge.visible and not reply.lot.visible,"Lamp test visible without the board")
	var state := {"time":6020.,"power":false,"reduced_flashes":true,
			"context":{"flags":{"ridge_reply":true}}}
	weather.sync(state)
	cam.fov = 57.
	var slope: PackedVector3Array = weather._scenery.get_node("High bench").mesh.get_faces()
	var timber := Image.load_from_file("res://storm/land_valley.webp")
	var mast: Vector3 = reply.ridge.get_aabb().get_center()
	for x in [-1.565,-.4875,.6175]:
		cam.position = Vector3(x,1.58,-1.29)
		cam.look_at(Vector3(-2.,.8,-12.))
		_check(cam.is_position_in_frustum(mast),"Ridge lamps out of view")
		for side in [-1.22,1.22]:
			# The two manual-test lenses are below the aviation lights.
			# Test each sightline against the new foreground ridge itself.
			var bulb: Vector3 = mast+Vector3.RIGHT*side
			for i in range(0,slope.size(),3):
				if Geometry3D.segment_intersects_triangle(cam.position,bulb,slope[i],slope[i+1],slope[i+2])!=null:
					_check(false,"Foreground slope hid a manual-test lens from x=%s" % x)
					break
			# The slope and its timber are pictures now. Look the lens up in both,
			# with as much round it as its bracket takes.
			for up in [-.35,0.,.35]:
				for strip in Land.STRIPS:
					_check(Land.cover(timber,strip,cam.position,bulb+Vector3.UP*up)<.12,
							"Timber hid a manual-test lens from x=%s" % x)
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
	var box: ShaderMaterial = weather._yard.booth._shell
	_check(is_equal_approx(box.get_shader_parameter("answer"),1.),"White pair burns without touching the booth")
	_check(is_zero_approx(weather._yard._alarm.light_energy),"White pair triggered amber ringer")
	weather.sync({"time":1.,"payphone":true})
	_check(not reply.ridge.visible and not reply.lot.visible,"Answer persisted on restart")
	_check(is_zero_approx(box.get_shader_parameter("answer")),"Booth still lit by a pair that is out")

func _check_booth(weather: Node3D) -> void:
	var site = weather._yard.booth
	var handset: Transform3D = site.handset.transform
	var door: Transform3D = site.door.transform
	_check(site.mari==null and site.ring==null,"Built west lot outcomes during the short shift")
	_check_breath(weather,site)
	var story := {"active":["booth"],"orders":{},"results":{},"patch":[0,0,0,0,0,0],"water":7.27}
	var state := {"time":8100.125,"context":story}
	weather.sync(state)
	_check(site.mari.root.visible and not site._hooked,"Missing Mari on her live call")
	_check(handset.origin.distance_to(site.handset.position)>.35,"Phone never lifted from the keeper")
	var start: Transform3D = site.mari.root.transform
	var eta := 8120.125
	story.orders.booth = {"id":"sleeve","eta":eta}
	var last_angle := .0
	var last := start.origin
	var receiver := Transform3D.IDENTITY
	var walking := Transform3D.IDENTITY
	for i in 401:
		state.time = eta-20.+i*.05
		weather.sync(state)
		_check(site._amount>=last_angle,"Booth door swung shut on rescue")
		last_angle = site._amount
		var p: Vector3 = site.mari.root.position
		_check(p.distance_to(last)<.088,"Mari jumped a step during rescue")
		last = p
		_check(site.mari.root.visible==(i<400),"Wrong side of the rescue ETA")
		for arm in site.mari.lower:
			_check(arm.transform.is_finite(),"Invalid hand pose")
		var cord: Vector3 = site._cord.get_shader_parameter("end")
		var socket: Vector3 = site.handset.transform*(Vector3.DOWN*.137)
		_check(socket.is_equal_approx(site.frame*cord),"Cable disconnected from moving handset")
		if i==98:
			receiver = site.handset.transform
		if i==270:
			walking = site.mari.root.transform
			_check(site.has_wake,"No displacement in water during exit")
	_check(not site.has_wake and site._amount>.92 and site._hooked,"Wrong final door or phone state")
	_check(handset.is_equal_approx(site.handset.transform),"Mari left the line off-hook on the good route")
	state.time = eta-6.5
	weather.sync(state)
	_check(walking.is_equal_approx(site.mari.root.transform),"Rewind missed a walking pose")
	state.time = eta-15.1
	weather.sync(state)
	_check(receiver.is_equal_approx(site.handset.transform),"Rewind missed a receiver pose")

	story.orders.booth = {"id":"sleeve","eta":site.STAMP+.25}
	state.time = site.STAMP-.01
	weather.sync(state)
	_check(site.mari.root.transform.is_equal_approx(start),"Late rescue appeared successful")
	story.orders.booth = {"id":"cut"}
	story.patch[5] = 6
	weather.sync(state)
	_check(site.mari.root.visible and site._amount>.22,"Shunt did not loosen her grip")
	story.patch[5] = 0
	weather.sync(state)
	_check(site.mari.root.visible and site.door.transform.is_equal_approx(door),"Disconnection left door open")
	story.active.clear()
	story.results.booth = "lost"
	state.time = site.STAMP
	weather.sync(state)
	_check(not site.mari.root.visible and site.ring.visible,"Missing empty booth or silver ring")
	_check(not site._hooked and site.handset.position.y<.34,"Receiver should hang low on failure")
	story.results.booth = "saved"
	weather.sync(state)
	_check(not site.ring.visible and site.mari.root.visible,"Shunt rescue lost the apprentice")
	state.time += 14.
	weather.sync(state)
	_check(not site.mari.root.visible and site._hooked and site._amount>.92,"Shunt rescue never ended")
	weather.sync({})
	_check(site._hooked and site.door.transform.is_equal_approx(door),"Side effects survived restart")
	_check(not site.mari.root.visible and not site.ring.visible and not site.has_wake,
			"West lot outcome survived restart")

func _check_breath(weather: Node3D, site) -> void:
	var glass: Array = site.door.find_children("*","VisibleOnScreenNotifier3D",true,false)
	_check(glass.size()==1,"Nothing counts the looks at the call box")
	weather.sync({})
	var sizes := {}
	for i in 5:
		var patch: Vector4 = site._fogged.get_shader_parameter("mouth")
		_check(patch.w>0. and patch.z>.07 and patch.z<.13,"Breath on the call box is gone or wider than a plate")
		_check(absf(patch.x)+patch.z<site.PANE.x*.5 and absf(patch.y)+patch.z<site.PANE.y*.5,"Breath lies beside the glass")
		_check(not sizes.has(patch.z),"Breath did not change between two looks")
		sizes[patch.z] = true
		glass[0].screen_entered.emit()
	weather.sync({"payphone":true})
	_check(site._fogged.get_shader_parameter("mouth").w>0.,"Breath went before anybody had answered the box")
	weather.sync({"context":{"seen":{"heard_booth":1.}}})
	_check(site._fogged.get_shader_parameter("mouth").w==0.,"Breath stayed after the call out of an empty box")
	glass[0].screen_entered.emit()
	_check(site._fogged.get_shader_parameter("mouth").w==0.,"Another look brought the breath back")
	weather.sync({})
	_check(site._fogged.get_shader_parameter("mouth").w>0.,"Restart left the glass clear")

func _check_stage(weather: Node3D, start: float) -> void:
	if not ResourceLoader.exists("res://campaign/campaign.gd"):
		return
	var shift = load("res://campaign/campaign.gd").new()
	_check(shift._deadline("booth")==weather._yard.booth.STAMP,"Payphone deadline drifted from the script")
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

func _check_carrier_routes(weather: Node3D) -> void:
	# Public campaign actions. Exercise the battery route as well as the live
	# carrier. The export omits the fixture, the short version omits both.
	if not ResourceLoader.exists("res://campaign/campaign.gd") or not ResourceLoader.exists("res://tests/campaign_fixture.gd"):
		return
	var fixture = load("res://tests/campaign_fixture.gd")
	var campaign = load("res://campaign/campaign.gd")
	var feedback = weather._reply
	for route in ["patrol","blackout"]:
		var shift = campaign.new()
		fixture.opening(shift,"call","crew",route)
		fixture.route(shift,"tower")
		fixture.receive(shift)
		var line := "5" if route=="patrol" else "1"
		fixture.acts(shift,["patch:"+line+":3","test:"+line])
		weather.sync({"time":shift.time,"context":shift.state,"power":shift.power})
		_check(feedback.ridge.visible and not feedback.lot.visible,"Carrier did not reach the tower")
		for i in 36:
			weather._process(.1)
			_check(weather._beacon.get_shader_parameter("strength")>1.,"Missing red tower landmark")
		fixture.acts(shift,["window:north","test:"+line,"unplug:"+line,"window:west"])
		weather.sync({"time":shift.time,"context":shift.state,"power":shift.power})
		_check(feedback.lot.visible and not feedback.ridge.visible,"Removing the wire darkened the west lot")
		var snapshot: Dictionary = shift.dump()
		shift.act("dial:0188")
		weather.sync({"time":shift.time,"context":shift.state,"power":shift.power})
		_check(not feedback.ridge.visible and not feedback.lot.visible,"Carrier remained after dialing")
		shift.restore(snapshot)
		weather.sync({"time":shift.time,"context":shift.state,"power":shift.power})
		_check(feedback.lot.visible,"Restoring after a window visit lost the reply")
		fixture.acts(shift,["dial:0188","hangup","patch:"+line+":3"])
		fixture.route(shift,"booth")
		fixture.receive(shift)
		var site = weather._yard.booth
		weather.sync({"time":shift.time,"context":shift.state,"power":shift.power})
		_check(site.mari.root.visible,"Window empty after the West Lot call")
		_check(fixture.command(shift,"booth","sleeve"),"Dialing early blocked the rescue")
		shift.tick(11.175)
		weather.sync({"time":shift.time,"context":shift.state,"power":shift.power})
		var during: Transform3D = site.mari.root.transform
		var save: Dictionary = shift.dump()
		shift.tick(9.)
		weather.sync({"time":shift.time,"context":shift.state,"power":shift.power})
		_check(not site.mari.root.visible and site._hooked,"Live route did not vacate the booth")
		shift.restore(save)
		weather.sync({"time":shift.time,"context":shift.state,"power":shift.power})
		_check(site.mari.root.visible and site.mari.root.transform.is_equal_approx(during),
				"Actual save did not resume her rescue in place")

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
						var target: Vector3 = pane.center+pane.side*(pane.width*.498*uv.x)+Vector3.UP*(pane.height*.493*uv.y)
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


func _check_staff(weather: Node3D, cam: Camera3D) -> void:
	const FOOT := preload("res://storm/staff.gd").FOOT
	_check(is_equal_approx(weather.LOT_GAUGE.y,weather.ASPHALT),"Road gauge shifted off ground")
	# The last wide view needs an unbroken outline from the handset to
	# the cord disappearing below the surface, including the lower legs.
	var last_eye := Vector3(-1.35,1.47,-1.28)
	var crossing: Vector3 = last_eye.lerp(weather.WATCHER,
			(weather.LOT_GAUGE.z-last_eye.z)/(weather.WATCHER.z-last_eye.z))
	_check(absf(weather.LOT_GAUGE.x-crossing.x)>.39,"Gauge blocks the last parking lot call")
	for motor in [false,true]:
		cam.position = Vector3(3.52,2.5,-2.08) if motor else Vector3(.0,1.58,-1.29)
		cam.look_at(Vector3(-.36,.55,-9.2) if motor else Vector3(-2.,.8,-12.))
		cam.fov = 65. if motor else 57.
		for foot in [1.,2.,3.]:
			_check(cam.is_position_in_frustum(weather.LOT_GAUGE+Vector3.UP*FOOT*foot),
					"Lot gauge out of frame at %s feet."%foot)
	for mark in [[.0,2.1,0],[2430.,6.47,1],[12315.,7.86,1],[13500.,7.06,0],[.0,2.1,0]]:
		weather.sync({"time":mark[0],"context":{"water":mark[1]}})
		var feet: float = (weather._water_level-weather.LOT_GAUGE.y)/FOOT
		_check(floori(feet)==mark[2],"Flood obscures wrong number on road gauge")

func _check_patrol(weather: Node3D) -> void:
	# A public dispatch command is the start of travel, not the earlier
	# future call or the eventual arrival of the deputy at the Exchange.
	var patrol = weather._patrol
	_check(patrol.body==null and patrol.lamps==null,"Built Vega before a vehicle was dispatched")
	var shift := preload("res://sim/shift.gd").new()
	for id in ["tape","radio:155.7","checkin","map","directory","dial:6211",
			"heard:motel_1","hangup","file_count","file"]:
		shift.act(id)
	shift.tick(960.)
	for id in ["red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]:
		shift.act(id)
	shift.tick(360.)
	for id in ["red","hangup","radio:154.3","fire_run"]:
		shift.act(id)
	shift.tick(570.875)
	for id in ["red","hangup","radio:154.3","relay_guide","photo"]:
		shift.act(id)
	var before := shift.dump()
	var order := shift.time
	for approach in ["meter","orchard"]:
		shift.restore(before)
		for id in ["approach:"+approach,"radio:155.7","relay_police"]:
			shift.act(id)
		_check(shift.state.relay_unit=="police","Vega declined a valid dispatch")
		# Tess rings back about it. Answered at once, she does not hold up the car.
		shift.tick(12.)
		_check(shift.ringing=="red","Tess did not ring back about the order")
		shift.act("red")
		shift.act("hangup")
		shift.tick(30.)
		var state := {"time":shift.time,"context":shift.state}
		weather.sync(state)
		var passing: bool = approach=="orchard"
		_check((state.patrol_elapsed>=.0)==passing,"Vega drove the route she walks")
		_check((patrol.body!=null)==passing,"Passing vehicle missing or detour built the wrong one")
	if not patrol.body:
		return
	var save := shift.dump()
	shift.tick(43.)
	var state := {"time":shift.time,"context":shift.state}
	weather.sync(state)
	_check(not patrol.body.visible and not patrol.lamps.visible,"Headlights left in the road")
	_check(weather._water.get_shader_parameter("cruiser")==Vector4.ZERO,"Light bar left in water")
	shift.restore(save)
	state = {"time":shift.time,"context":shift.state,"reduced_flashes":true}
	weather.sync(state)
	var center: Transform3D = patrol.body.transform
	_check(is_equal_approx(state.patrol_elapsed,10.) and is_zero_approx(center.origin.x),
			"Restored car did not pass the station on time")
	_check(patrol.body.mesh.get_surface_count()==1 and patrol.lamps.mesh.get_surface_count()==1,
			"Patrol detail fragmented into extra draws")
	var previous := -INF
	for i in range(0,1201):
		state.time = order+32.+i/60.
		weather.sync(state)
		_check(patrol.body.position.x>previous,"Deputy failed to move east")
		_check(state.patrol_position==patrol.body.position and state.patrol_position==patrol.lamps.position,
				"Audio position, body and headlamps split")
		_check(patrol.last.z==patrol.last.w,"Emergency lamps flashed in reduced mode")
		if i==600:
			_check(center==patrol.body.transform,"Low frame-rate position drifted")
		previous = patrol.body.position.x
	state.reduced_flashes = false
	for age in [31.999,32.,42.,52.,52.001,42.]:
		state.time = order+age
		weather.sync(state)
		var passing: bool = age>=32. and age<=52.
		_check(patrol.body.visible==passing and patrol.lamps.visible==passing,"Pass boundaries shifted")
		if age==42.:
			_check(patrol.last.z!=patrol.last.w,"Normal roof lights stopped rotating")
	# Nobody lifts. The car waits until the bell has stopped.
	shift.restore(before)
	for id in ["approach:orchard","radio:155.7","relay_police"]:
		shift.act(id)
	for wait in [42.,18.]:
		shift.tick(wait)
		weather.sync({"time":shift.time,"context":shift.state})
		_check(not patrol.body.visible,"Vega drove through the bell %.0f s after the order" % (shift.time-order))
	shift.tick(1.)
	weather.sync({"time":shift.time,"context":shift.state})
	_check(patrol.body.visible,"Vega never set out")
	weather.sync({})
	_check(not patrol.body.visible and not patrol.lamps.visible,"Restart retained a passing car")

func _check_valley(weather: Node3D, cam: Camera3D) -> void:
	weather.sync({"time":.0})
	var chair := Vector3(.0,1.015,1.085)
	cam.position = chair
	cam.rotation = Vector3(-.061,.0,.0)
	cam.fov = 44.5
	var frame := cam.global_transform
	_check(weather.valley_view(cam),"Seated camera lost the parked cruiser")
	_check(cam.global_transform==frame,"Checking the valley turned the player")
	cam.look_at(Vector3(.0,.76,.28))
	_check(not weather.valley_view(cam),"Reading paper counted as looking at the car")
	cam.look_at(Vector3(.0,1.,6.))
	_check(not weather.valley_view(cam),"Hall counted as looking at the car")
	cam.position = Vector3(.043,1.41,-1.64)
	cam.look_at(Vector3(.0,1.,-19.))
	_check(not weather.valley_view(cam),"Mullion let the entire cruiser through")
	for x in [-1.565,-.4875,.6175]:
		cam.position = Vector3(x,1.58,-1.29)
		cam.look_at(Vector3(-2.,.8,-12.))
		cam.fov = 57.
		_check(weather.valley_view(cam),"Inspection missed the cruiser")
	cam.position = Vector3(3.52,2.5,-2.08)
	cam.look_at(Vector3(-.36,.55,-9.2))
	_check(not weather.valley_view(cam),"Exterior feed triggered the office cue")
	_check(weather.approach_clear({"power":true}),"Available window stayed excluded")
	for item in [{"payphone":true},{"power":false},{"flags":{"ridge_reply":true}},
			{"context":{"flags":{"lot_reply":true}}}]:
		_check(not weather.approach_clear(item),"Window would interrupt a live clue")
	cam.global_transform = frame
	cam.fov = 44.5
	weather.sync({"time":1944.,"horror":2,"reserve_window":true})
	var remaining: float = weather._next
	for i in range(60):
		weather._process(.5)
	_check(not weather._figure.visible and weather.flash_strength()==.0 and weather._next==remaining,
			"Unscheduled weather intruded into a reserved interval")
	weather.sync({"time":.0})
	weather.strike()
	weather._process(.111)
	var origin: Vector3 = weather.thunder_origin()
	_check(weather.flash_strength()>.9 and weather.flash_strength()<=1.,"Lost normalized flash")
	_check(chair.distance_to(origin)>12. and chair.distance_to(origin)<16.,"Thunder source escaped mix range")
	_check(not weather.approach_clear(),"Window began in a storm strike")
	weather._process(1.1)
	_check(weather.flash_strength()==.0 and not weather.approach_clear(),"Pending thunder was ignored")
	cam.rotation.y = PI
	_check(weather.thunder_origin()==origin,"Turning moved an earlier strike")
	weather._process(5.)
	_check(weather.approach_clear(),"Window stayed blocked after the thunder")
	weather.strike()
	_check(weather.thunder_origin()!=origin,"Different strike shared an audio source")

func _check_quality(weather: Node3D) -> void:
	for pane in weather._panes:
		_check(pane.ROOM==(1 | 32),"Mirror showed a feed or lost the actual dispatch chair")
		_check(pane.target_size(0).y==96 and pane.target_size(1).y==192,"Reflection size changed")
		var width: float = pane.width/pane.height
		for mode in [0,1]:
			var size: Vector2i = pane.target_size(mode)
			_check(absf(float(size.x)/size.y-width)<.006,"Reflection stretched the room")
	for sample in [[true,1,1],[false,0,0],[true,8,1],[true,false,0],[true,-1,0]]:
		weather.sync({"reflections":sample[0],"reflection_quality":sample[1]})
		_check(weather._reflections==sample[0] and weather._reflection_quality==sample[2],
				"Reflection settings were coupled or invalid")
	weather.sync({})
	_check(weather._reflection_quality==0,"An older profile forced high-resolution reflections")

func _check_window(weather: Node3D, cam: Camera3D) -> void:
	weather.sync({"time":18.})
	weather.sync({})
	var window = weather._window
	var car = weather._scenery.get_node("Reserve car")
	var body: Transform3D = car.transform
	var frame := cam.global_transform
	var n := sighting_count
	var shot := {"time":1221.,"horror":2,"power":true,"context":{"water":4.3},
			"window_cue":{"path":"look","elapsed":.0}}
	_check(window.lamp!=null and window.corner!=null,"Parked headlights or side marker missing")
	_check(window.lens.is_equal_approx(body*window.LENS),"Beam is no longer tied to the lens")
	var samples := [0.,.119,.22,.487,.944,1.22,2.19,2.48,3.21,4.55,5.08,5.399,5.4,6.]
	for path in ["look","avoid"]:
		var look: bool = path=="look"
		var expiry: float = window.LOOK if look else window.AVOID
		shot.window_cue.path = path
		for t in samples:
			shot.window_cue.elapsed = t
			weather.sync(shot)
			var active: bool = t>window.CONTACT and t<expiry
			var shape: bool = look and t>1.41 and t<3.09
			_check(window.spill.visible==active and window.mist.visible==active,"Wrong lamp interval "+path)
			_check((window.gain>.0)==active,"Parked headlights stuck")
			_check(window.shoulder.visible==shape,"Mist resolved on wrong path or time")
			_check(window.lamp.get_shader_parameter("beam")==window.gain,"Lens and mist disagreed")
			_check(window.corner.get_shader_parameter("beam")==window.gain,"Side return detached from the sweep")
			_check(car.transform==body,"Cue moved the parked reserve")
			_check(cam.global_transform==frame,"Window moved the player")
			if active:
				_check(window.spill.global_basis.z.y<.0 if look else window.spill.global_basis.z.y>.0,
						"Spotlight aimed at the wrong surface")
				_check(window.spill.light_cull_mask==(1 | 32) and window.spill.spot_range<=3.601,
						"Water return escaped the dispatch room")
		# Match a 10 Hz host where t can be just below the end even
		# though the smoothstep fade already reached zero.
		for reduced in [false,true]:
			var elapsed := .0
			for i in range(57):
				shot.window_cue.elapsed = elapsed
				weather.sync(shot.merged({"reduced_flashes":reduced},true))
				_check(window.spill.visible==(window.gain>.0) and window.mist.visible==window.spill.visible,
						"Residual spill on %s at step %d" % [path,i])
				elapsed += .1
			_check(not window.spill.visible and window.spill.light_energy==.0,"Terminal sweep retained light")
			for reset in [false,true]:
				window.spill.visible = true
				window.spill.light_energy = 1.
				if reset:
					weather.reset_timeline()
				weather.sync({"time":shot.time})
				_check(not window.spill.visible and window.spill.light_energy==.0,"Stale zero-gain spill on restore")
	shot.window_cue = {"path":"look","elapsed":2.215}
	weather.sync(shot)
	var pose: Transform3D = window.spill.transform
	var strength: float = window.gain
	var clock: float = weather._next
	for i in range(12):
		weather._process(.5)
		weather.sync(shot)
	_check(weather._next==clock and sighting_count==n,"Second sighting interrupted window")
	_check(window.spill.transform==pose and window.gain==strength,"Window used an independent clock")
	shot.reduced_flashes = true
	shot.reflections = false
	weather.sync(shot)
	_check(window.shoulder.visible and window.gain<strength*.56,"Reduced glare removed the sightline")
	shot.reduced_flashes = false
	weather.sync({"time":.0})
	_check(window.gain==.0 and not window.shoulder.visible,"Rewind kept an old window cue")
	weather.sync(shot)
	_check(window.spill.transform==pose and window.gain==strength,"Mid-cue seek drifted")
	for interruption in [{"payphone":true},{"power":false},{"window_cue":{}},
			{"context":{"flags":{"lot_reply":true}}},{"context":{"flags":{"ridge_reply":true}}},
			{"window_cue":{"path":"look","elapsed":NAN}},{"window_cue":{"path":"other","elapsed":1.}},
			{"time":1942.,"context":{"choices":[{"id":"relay_police","time":1900.}],
			"relay_unit":"police","relay_eta":2140.,"approach":"orchard"}}]:
		weather.sync(shot.merged(interruption,true))
		_check(window.corner.get_shader_parameter("beam")==.0,"Side light lingered after cancellation")
		_check(not window.spill.visible and window.gain==.0 and not window.shoulder.visible,
				"Window failed to clear after "+str(interruption))
		weather.sync(shot)
		_check(window.spill.visible,"Cue failed to restore after "+str(interruption))
	weather.sync({})
	_check(not window.spill.visible and not window.mist.visible and not window.shoulder.visible,
			"Skip retained the reserve lights")

func _check_monitor(weather: Node3D, cam: Camera3D) -> void:
	var monitor := SubViewport.new()
	monitor.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(monitor)
	weather.bind_return(monitor)
	var eye := Camera3D.new()
	monitor.add_child(eye)
	eye.position = Vector3(-.548,2.091,2.403)
	eye.look_at(weather.SIGHTING+Vector3.UP*1.7)
	cam.position = Vector3(.0,1.51,1.24)
	cam.look_at(Vector3(.12,1.41,6.))
	weather.sync({"time":1811.,"horror":2})
	weather._frame(cam)
	_check(not weather._scenery.visible,"Dormant monitor kept hidden scenery")
	_check(not weather._service_truck.visible,"East wall did not cover the radio truck")
	var count := sighting_count
	var actors: int = weather._scenery.get_child_count()
	monitor.render_target_update_mode = SubViewport.UPDATE_ONCE
	weather._frame(cam)
	_check(weather._scenery.visible,"An incoming monitor frame lost the lot")
	_check(weather._service_truck.visible,"Monitor capture lost the far side of the apron")
	for i in range(18):
		weather._process(.1)
	_check(not weather._panes[0].in_frame and not weather._panes[1].in_frame,
			"Surveillance camera recursively refreshed mirrors")
	_check(sighting_count==count and not weather._figure.visible,"Monitor gaze consumed an apparition")
	_check(weather._scenery.get_child_count()==actors,"Second camera duplicated the exterior")
	monitor.render_target_update_mode = SubViewport.UPDATE_DISABLED
	weather._frame(cam)
	_check(not weather._scenery.visible,"Paused monitor retained hidden scenery")
	_check_corridor(weather,cam,monitor)
	var truck: MeshInstance3D = weather._service_truck
	var hull := truck.global_transform*truck.get_aabb()
	var pane = weather._panes[0]
	for p in [Vector3(-.21,1.015,1.085),Vector3(.0,1.015,1.085),Vector3(.21,1.015,1.085)]:
		cam.position = p
		cam.rotation = Vector3(-.061,.0,.0)
		weather._frame(cam)
		_check(not truck.visible,"A hidden maintenance vehicle reached the seated view")
		for corner in range(8):
			var v := hull.get_endpoint(corner)
			var on_glass: Vector3 = p.lerp(v,(pane.center.z-p.z)/(v.z-p.z))
			_check(on_glass.x>pane.center.x+pane.width*.5,"Culled a visible service truck corner")
	for p in [Vector3(-.49,1.58,-1.29),Vector3(3.52,2.5,-2.08),Vector3(.0,1.54,8.19)]:
		cam.position = p
		cam.look_at(hull.get_center())
		weather._frame(cam)
		_check(truck.visible,"Inspection or outdoor camera lost the radio truck")
	cam.position = Vector3(.0,1.51,1.24)
	cam.look_at(weather.SIGHTING+Vector3.UP*1.7)
	weather.sync({"time":1813.,"horror":2,"enlarged":true})
	for i in range(18):
		weather._process(.1)
	_check(sighting_count==count,"Enlarged feed counted as direct gaze")
	monitor.free()
	_check(not weather._return_due(),"Removed camera remained active")
	weather.bind_return(null)
	weather._frame(cam)
	_check(weather._service_truck.visible,"Removed monitor left the service truck clipped")
	weather.sync({})

func _check_corridor(weather: Node3D, cam: Camera3D, monitor: SubViewport) -> void:
	var angle := cam.fov
	cam.fov = 63.
	for p in [Vector3(.15,1.51,4.64),Vector3(-.31,1.535,6.08),Vector3(.146,1.509,7.345)]:
		cam.position = p
		cam.look_at(Vector3(.0,1.54,7.94))
		weather._frame(cam)
		_check(not weather._scenery.visible,"Rear door retained the exterior")
		_check(weather._lightning.is_visible_in_tree(),"Hall turn hid lightning")
		monitor.render_target_update_mode = SubViewport.UPDATE_ONCE
		weather._frame(cam)
		_check(weather._scenery.visible,"Rear door blocked a fresh monitor capture")
		monitor.render_target_update_mode = SubViewport.UPDATE_DISABLED
		# A sliver of the opening is enough to restore both window views.
		for point in [Vector3(-.89,.01,4.),Vector3(.89,2.31,4.),Vector3(.0,1.42,4.)]:
			cam.look_at(point)
			weather._frame(cam)
			_check(weather._scenery.visible,"Turning into dispatch clipped a window")
	cam.position = Vector3(.37,1.51,6.21)
	cam.look_at(Vector3(4.4,1.42,6.1))
	weather._frame(cam)
	_check(not weather._scenery.visible,"Side wall retained the exterior")
	cam.position = Vector3(.0,1.51,4.04)
	cam.look_at(Vector3(.0,1.51,7.94))
	weather._frame(cam)
	_check(weather._scenery.visible,"Doorway lost its safety margin")
	for p in [Vector3(.0,1.54,8.19),Vector3(.81,2.46,8.44),Vector3(.0,1.54,7.67)]:
		cam.position = p
		cam.look_at(Vector3(.0,1.41,14.))
		weather._frame(cam)
		_check(weather._scenery.visible,"An inspection lens lost the service yard")
	cam.fov = angle

func _check_reset(weather: Node3D, cam: Camera3D) -> void:
	cam.position = Vector3(.0,1.015,1.085)
	cam.rotation = Vector3(-.061,.0,.0)
	cam.fov = 44.5
	for stamp in [1810.,1810.5,2695.]:
		weather.reset_timeline()
		weather.sync({"time":1810.,"horror":2})
		weather.strike(true)
		weather._process(.24)
		_check(weather._figure.visible and weather.flash_strength()>.0,"Missing pre-restore strike")
		var flashes := sighting_count
		var booms := thunder_count
		weather.reset_timeline()
		weather.sync({"time":stamp,"horror":2,"witnessed":true,"power":true})
		_check(not weather._figure.visible and not weather._haze.visible and weather.flash_strength()==.0,
				"Old strike entered the new timeline")
		_check(weather.approach_clear(),"Old thunder blocked the next warning")
		for i in range(7):
			weather._process(1.)
		_check(booms==thunder_count and flashes==sighting_count,"Saved visit emitted an old event")
		weather.set_witness(true)
		weather.reset_timeline()
		weather.sync({"time":stamp,"window_cue":{"path":"look","elapsed":2.19}})
		_check(weather._window.shoulder.visible and not weather._fixed_witness,
				"Restored light sweep collided with previous ending")
		weather.reset_timeline()
		_check(not weather._window.spill.visible and not weather._window.mist.visible,
				"Same-clock restore retained a headlight")
		weather.sync({"time":stamp,"horror":2,"witnessed":false})
		for i in range(13):
			weather._process(.1)
		_check(sighting_count==flashes+1,"A pre-sighting save could not rearm the visit")
	weather.reset_timeline()
	weather.sync({})

func _check_background(weather: Node3D, cam: Camera3D) -> void:
	cam.position = Vector3(.0,1.015,1.085)
	cam.rotation = Vector3(-.061,.0,.0)
	cam.fov = 44.5
	for reduced in [false,true]:
		weather.reset_timeline()
		var state := {"time":1811.,"horror":2,"background_clear":true,"reduced_flashes":reduced}
		var count := sighting_count
		var booms := thunder_count
		weather.sync(state)
		for i in range(10):
			weather._process(.1)
		# An incoming voice interrupts a nearly complete look.
		state.background_clear = false
		weather.sync(state)
		for i in range(18):
			weather._process(.1)
		_check(weather._watched==.0 and weather._reveal_armed and sighting_count==count,
				"Incoming speech consumed or precharged a sighting")
		weather.strike(true)
		weather._process(.1)
		_check(weather.flash_strength()>.0 and not weather._figure.visible and not weather._haze.visible,
				"Blocked strike lost its lightning or gained a figure")
		for i in range(49):
			weather._process(.1)
		_check(thunder_count==booms+1 and sighting_count==count,"Speech suppressed the storm or spent the visit")
		weather._next = .01
		weather._process(.1)
		_check(weather.flash_strength()>.0,"Scheduled lightning stopped during speech")
		state.background_clear = true
		weather.sync(state)
		for i in range(20):
			weather._process(.1)
			_check(not weather._figure.visible,"A late clearance inserted a figure mid-pulse or skipped the dwell")
		for i in range(2):
			weather._process(.1)
		_check(sighting_count==count+1 and weather._figure.visible,"A clear look failed to recover the visit")
		state.background_clear = false
		weather.sync(state)
		weather._process(.12)
		_check(weather._figure.visible,"A new line cut off a silhouette already fading in")
		for i in range(14):
			weather._process(.1)
		_check(not weather._figure.visible and sighting_count==count+1,"Active flash repeated or failed to finish")
		# The warning, the manual test and the last call are deliberate.
		weather.reset_timeline()
		state.window_cue = {"path":"look","elapsed":2.19}
		weather.sync(state)
		_check(weather._window.shoulder.visible,"Background gate cancelled the authored window scene")
		state.erase("window_cue")
		state.context = {"flags":{"ridge_reply":true}}
		weather.sync(state)
		_check(weather._reply.ridge.visible,"Background gate hid a critical test lamp")
		weather.set_witness(true)
		weather._process(.33)
		_check(weather._figure.visible and weather._fixed_witness,"Background gate hid the scripted witness")
	weather.reset_timeline()
	weather.sync({})
