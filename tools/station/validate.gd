extends SceneTree
## Run via 'godot --headless --path game --script ../tools/station/validate.gd'.
## Exercise the physical hit targets with the actual dispatcher reach policy.
const Room := preload("res://world/room.gd")
const Traced := preload("res://../tools/station/traced.gd")

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_check_station")

func _expect(test: bool, reason: String) -> void:
	if not test:
		failures.append(reason)
		push_error(reason)

func _check_station() -> void:
	var room = load("res://world/station.gd").new()
	var player = load("res://dispatcher.gd").new()
	root.add_child(room)
	root.add_child(player)
	await physics_frame
	await physics_frame
	var views := {
		"clock":[Vector3(0,1.51,1.24),room.CLOCK_CENTER],
		"window":[Vector3(-2.7,1.51,.24),Vector3(-3.64,1.66,.24)],
		"map":[Vector3(1.83,1.51,.44),Vector3(3.61,1.6,.40)],
		"breaker":[Vector3(2.07,1.51,2.56),Vector3(3.57,1.4,2.64)],
		"archive":[Vector3(2.59,1.51,2.14),Vector3(2.86,1.03,3.3)],
		"cabinet":[Vector3(2.04,1.51,2.14),Vector3(2.21,1.03,3.3)],
		"switch":[Vector3(-.57,1.51,3.496),Vector3(-1.20,1.30,3.89)],
		"door":[Vector3(0,1.51,6.38),Vector3(0,1.02,7.92)],
		"peephole":[Vector3(.26,1.51,6.74),Vector3(0,1.54,7.90)],
	}
	for key in views:
		player.camera.global_position = views[key][0]
		player.camera.look_at(views[key][1])
		var result: String = player.ray_target()
		_expect(result == key,"Wanted %s, ray saw %s"%[key,result])
	for i in 3:
		var x: float = room.pane_at_x([-2.65,-.465,2.65][i])
		_expect(is_equal_approx(x,[-1.565,-.4875,.6175][i]),"Lens landed on a sash.")
		player.camera.global_position = Vector3(x,1.51,.07)
		player.camera.look_at(Vector3(x,1.55,-1.7))
		_expect(player.ray_target()=="window","New north pane unreachable.")
		_expect(room.window_side(player.camera)=="north","Wrong bank at a north opening.")
	var shell: Node3D = room.find_child("RainShell",true,false)
	_expect(is_instance_valid(shell),"Rain shell did not load.")
	if is_instance_valid(shell):
		var garment: Array[Node] = shell.find_children("*","MeshInstance3D",true,false)
		_expect(garment.size()==1,"Rain shell must render as a single mesh.")
		for piece in garment:
			var bounds: AABB = piece.global_transform*piece.mesh.get_aabb()
			_expect(bounds.end.x<=-.59 and bounds.position.y>.55,"Rain shell intrudes into the walking path.")
	_expect(not room._footprints.visible,"The trail should be hidden initially.")
	_expect(room._footprints.get_child_count()==1,"The trail should draw as one mesh.")
	var tread: MeshInstance3D=room._footprints.get_child(0)
	var step_faces: PackedVector3Array = tread.mesh.get_faces()
	_expect(step_faces.size()==72,"The two boots should leave six pairs.")
	var last_pos := Vector3(0.,.005,7.967)
	for i in 12:
		var center := (step_faces[i*6]+step_faces[i*6+2])*.5
		_expect(last_pos.z-center.z>.422 and last_pos.z-center.z<.542,"Broken stride.")
		_expect((center.x>0.)==(i%2==0),"The trail lost a left or right boot.")
		last_pos=center
	var initial_chair: float = room._chair.rotation.y
	room.sync({"markers":[[.25,.25],[.75,.75]],"time":960.,"horror":3,"power":false,"cabinet":true})
	room._process(.46)
	_expect(room._pinboard.get_child_count()==2,"Map pins failed to appear.")
	_expect(is_equal_approx(room._drawer.position.z,.31),"Cabinet did not open.")
	_expect(room._footprints.visible,"The impossible trail should be visible.")
	_expect(room._water_marks.get_shader_parameter("hall_power").y==0.,"Dead sconce reflected on the floor.")
	_expect(not is_equal_approx(room._chair.rotation.y,initial_chair),"Chair facing did not change.")
	_expect(Room._power.y==0. and Room._glow.w==0.,"Power outage did not cut mains lighting.")
	_expect(room._trip.rotation.x > 0., "The red breaker handle should point down when off.")
	_expect(Room._power.w>=Room.EXIT.y and Room._glow.x==Room.ALERT.y,"Inaccessible breaker during outage.")
	Room._wide = 0.
	Room._apply()
	var blind := Room._power.z
	Room.adapt(Room.PATIENCE)
	_expect(Room._power.z>blind*2.,"The eyes never got used to the outage.")
	_expect(is_equal_approx(Room.Night.used,1.),"The yard stayed as it was for eyes that are used to the outage.")
	_expect(Traced.takes(room._hardware),"The fittings left the traced light.")
	_expect(absf(room._clock_hands[1].rotation.z + TAU*3./60.)<.001,"At 12:03 minute hand must read 3.")
	room.sync({"time":1500.,"power":true,"director_memory":{},"visitor_has_turned":false})
	room._process(.46)
	await process_frame
	_expect(room._pinboard.get_child_count()==0,"Stale pins remained after restart.")
	_expect(is_zero_approx(room._drawer.position.z),"Cabinet did not close.")
	_expect(is_equal_approx(room._chair.rotation.y,initial_chair),"Chair facing persisted after restart.")
	_expect(not room._footprints.visible,"The trail persisted after restart.")
	_expect(room._water_marks.get_shader_parameter("hall_power").y>0.,"Wet prints missed the sconce on restore.")
	_expect(room._trip.rotation.x < 0., "Breaker handle failed to return to the on position.")
	_expect(Room._power.y>0. and Room._power.w==Room.EXIT.x,"Mains lighting failed to return.")
	_expect(is_zero_approx(Room.Night.used),"The yard kept the brightness of the outage under the tubes.")
	_expect(absf(room._clock_hands[1].rotation.z + TAU*12./60.) < .001,"At 12:12 minute hand must read 12.")
	room.leak_impact()
	room._process(.08)
	_expect(room._ripples[0].visible and room._splashes[4].visible,"Drip onset did not disturb the basin.")
	room._process(.92)
	_expect(not room._ripples[0].visible and not room._splashes[4].visible,"Basin disturbance did not settle.")
	room.sync({"chair_yaw":.673,"bolt_turn":-PI*.5})
	_expect(is_equal_approx(room._chair.rotation.y,.673),"Chair override was ignored.")
	_expect(is_equal_approx(room._bolt.rotation.z,-PI*.5),"Door bolt cue was ignored.")
	room.sync({})
	_expect(is_equal_approx(room._chair.rotation.y,initial_chair),"Cinematic chair state leaked.")
	_expect(is_zero_approx(room._bolt.rotation.z),"Cinematic bolt state leaked.")
	var archive := {"context":{"seen":{"archive":0}},"cabinet":true}
	room.sync(archive)
	room._process(.46)
	_expect(is_equal_approx(room._archive_drawer.position.z,.31),"Archive tray ignored a register read at the start.")
	_expect(is_zero_approx(room._drawer.position.z),"Both drawers opened together.")
	archive.listener_position = Vector3(2.86,1.51,2.93)
	room.sync(archive)
	room._process(.46)
	_expect(room._archive_drawer.position.z<.066,"Drawer clipped a nearby dispatcher.")
	archive.listener_position = Vector3(2.86,1.51,2.24)
	room.sync(archive)
	room._process(.46)
	_expect(is_equal_approx(room._archive_drawer.position.z,.31),"Drawer remained stuck after stepping away.")
	room.sync({})
	room._process(.46)
	_expect(is_zero_approx(room._archive_drawer.position.z),"Dead files tray stayed open on reset.")
	_check_trays(room)
	_check_stencil(room,player.camera)
	var actor = room.replacement
	for part in actor.find_children("*","MeshInstance3D",true,false):
		_expect(part.layers==actor.FIGURE_LAYER,"A body part leaked into the office reflection.")
	for bulb in actor.find_children("*","Light3D",true,false):
		_expect(bulb.light_cull_mask==actor.FIGURE_LAYER,"Viewing the double changed office illumination.")
	_expect(not actor.visible,"The relief dispatcher is visible in ordinary play.")
	room.sync({"double":true,"double_time":0.})
	_expect(actor.visible and actor.head.basis.z.z > .92,"Double did not face the console initially.")
	var first: Transform3D = actor.head.transform
	var typed := {1:Vector4.ZERO,-1:Vector4.ZERO}
	var replies := 0
	var bending := false
	for side in typed:
		var material: ShaderMaterial = actor._digits[side]
		_expect(material.get_shader_parameter("hand_side")==float(side),"Finger bend on wrong hand.")
	for frame in 240:
		var seconds := frame/40.
		actor.pose(seconds)
		var axis: Vector3 = actor._throat.get_shader_parameter("neck_axis")
		var lift: float = actor._throat.get_shader_parameter("neck_lift")
		_expect((actor.spine.basis*axis).is_equal_approx(actor.head.basis.y),"Neck missed the jaw.")
		_expect(lift>=0. and lift<.017,"The back of the neck stretched out of the collar.")
		for side in typed:
			var digits: Vector4 = actor._digits[side].get_shader_parameter("bend")
			_expect(digits.is_finite() and digits.length()<.28,"A finger curled out of range.")
			if seconds<1.:
				typed[side] = typed[side].max(digits)
			if seconds>=3. and seconds<4.05:
				_expect(digits.is_zero_approx(),"Typing continued during the stare.")
			if seconds>=4.05 and side<0:
				if digits.x>.01 and not bending:
					replies+=1
				bending = digits.x>.01
		var jack: Vector3 = actor._lead.get_shader_parameter("jack")
		_expect(jack.is_equal_approx(actor.head.transform*Vector3(-.104,.069,.016)),"Headset cable detached.")
		if frame==82:
			var grip: Vector4 = actor._digits[1].get_shader_parameter("bend")
			_expect(grip.x>.1 and grip.w>.05,"No pressure on the earpiece.")
			var hand: Vector3=actor._right[2].transform*Vector3(0.,.006,-.105)
			var ear: Vector3=actor.head.transform*Vector3(.122,.122,.013)
			_expect(hand.distance_to(ear)<.047,"The hand missed the earpiece.")
		_expect(actor.head.transform.is_finite(),"Nonfinite head pose at %f." % seconds)
		for rig in [actor._right,actor._left]:
			for limb in rig:
				_expect(limb.transform.is_finite(),"Nonfinite arm pose at %f." % seconds)
			_expect(is_equal_approx(rig[0].position.distance_to(rig[1].position),actor.UPPER),"Upper arm detached at %f." % seconds)
			_expect(is_equal_approx(rig[1].position.distance_to(rig[2].position),actor.LOWER),"Forearm detached at %f." % seconds)
	_expect(replies==2,"The caller should receive two movements in reply.")
	for side in typed:
		var movement: Vector4 = typed[side]
		_expect(movement[movement.min_axis_index()]>.04,"A finger did not reach the keypad.")
	_expect(actor.head.basis.z.z < -.94,"Double did not look back towards the door.")
	var samples := [0.,1.04,1.29,2.05,2.15,2.75,3.38,4.10,4.52,.19,4.18,4.433]
	var poses := []
	for t in samples:
		room.sync({"double":true,"double_time":t})
		poses.append(_pose(actor))
	room.sync({})
	for i in [4,7,1,8,11,5,3,9,2,6,10,0]:
		room.sync({"double":true,"double_time":samples[i]})
		_expect(poses[i]==_pose(actor),"Scrubbing gave a different pose or light level.")
	room.sync({"double":true,"double_time":0.})
	_expect(actor.head.transform.is_equal_approx(first),"Replay of the turn was nondeterministic.")
	room.sync({})
	_expect(not actor.visible,"Double remained in the room after the feed closed.")
	print("Station validation: ",views.size()," ray targets. Total failures: ",failures.size())
	quit(0 if failures.is_empty() else 1)

func _pose(actor) -> Array:
	var result := [actor.spine.transform,actor.head.transform,actor._eyes.emission_energy_multiplier]
	for rig in [actor._right,actor._left]:
		for joint in rig:
			result.append(joint.transform)
	for side in [-1,1]:
		result.append(actor._digits[side].get_shader_parameter("bend"))
	for key in ["neck_axis","neck_lift"]:
		result.append(actor._throat.get_shader_parameter(key))
	for key in ["jack","hang","turn"]:
		result.append(actor._lead.get_shader_parameter(key))
	return result

func _check_stencil(room, camera: Camera3D) -> void:
	var cue := {"horror":3,"context":{"seen":{"archive":620.}},"director_memory":{}}
	var center := Vector3(-.75,1.13,5.78)
	camera.global_position = Vector3(.503,1.13,5.78)
	camera.look_at(center)
	room.sync(cue)
	_expect(not room._restencilled,"Coat changed in full view.")
	var viewport := camera.get_viewport().get_visible_rect().size
	var half_angle := atan(tan(deg_to_rad(camera.fov*.5))*viewport.x/viewport.y)
	camera.rotate_y(half_angle+.074)
	_expect(not camera.is_position_in_frustum(center),"Peripheral stencil check is not off-centre.")
	room.sync(cue)
	_expect(not room._restencilled,"Coat changed at the edge of the screen.")
	camera.look_at(camera.global_position+Vector3.RIGHT)
	cue.title = true
	room.sync(cue)
	_expect(cue.director_memory.is_empty(),"Title camera wrote to the shift.")
	cue.title = false
	cue.horror = 2
	room.sync(cue)
	_expect(not room._restencilled,"Label changed before the exchange incident.")
	cue.horror = 3
	cue.watching = false
	room.sync(cue)
	_expect(not room._restencilled,"Unseen change triggered during a modal.")
	cue.watching = true
	cue.context.seen.clear()
	room.sync(cue)
	_expect(not room._restencilled,"Label changed without reading the register.")
	cue.context.seen.archive = 620.
	var before: Dictionary = cue.duplicate(true)
	room.sync(cue)
	_expect(room._restencilled and cue.director_memory.get("stencil",false),"Label did not change offscreen.")
	_expect(room._coat.get_shader_parameter("returned")==true,"Label shader did not follow the shift.")
	var after: Dictionary = cue.duplicate(true)
	camera.look_at(center)
	room.sync(before)
	_expect(not room._restencilled,"Unchanged coat was lost on restore.")
	room.sync(after)
	_expect(room._restencilled,"Returned coat was lost on restore.")
	room.sync({})
	_expect(not room._restencilled,"Returned coat leaked across shifts.")

func _check_trays(room) -> void:
	var sounds: Array[String] = []
	room.feedback_requested.connect(func(id:String): sounds.append(id))
	var shift := {"director_memory":{},"cabinet":true,"tray":"records","context":{"seen":{"archive":0}}}
	room.sync(shift)
	room._process(.42)
	_expect(is_equal_approx(room._drawer.position.z,.31) and is_zero_approx(room._archive_drawer.position.z),"Explicit records selection lost to legacy archive state.")
	shift.tray="archive"
	room.sync(shift)
	room._process(.1)
	room._process(.4)
	_expect(sounds==["archive_open"],"Opening sounded more than once.")
	shift.tray="records"
	room.sync(shift)
	room._process(.4)
	_expect(sounds==["archive_open","archive_close"],"Changing trays did not close the archive once.")
	var restored := shift.duplicate(true)
	restored.tray="archive"
	room.sync(restored)
	_expect(is_equal_approx(room._archive_drawer.position.z,.31),"Restore did not place the archive immediately.")
	room._process(.4)
	_expect(sounds.size()==2,"An archive restore made a sound.")
	restored.cabinet=false
	room.sync(restored)
	room._process(.46)
	_expect(sounds==["archive_open","archive_close","archive_close"],"Closing after restore did not play exactly once.")
	restored.listener_position=Vector3(2.86,1.51,3.)
	restored.cabinet=true
	room.sync(restored)
	room._process(.46)
	_expect(sounds.size()==3,"A blocked drawer made a sound without moving.")
	restored.listener_position.z=2.31
	room.sync(restored)
	room._process(.46)
	_expect(sounds.size()==4 and sounds.back()=="archive_open","Backing away lost the pending movement.")
	room.sync({})
	room._process(.46)
