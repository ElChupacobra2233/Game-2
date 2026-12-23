extends SceneTree
## Send real input events through the station interface independently of the
## campaign simulation. The stub only echoes committed routes back to the board.

var room
var player
var board
var actions: Array[String] = []
var cues: Array[String] = []
var state := {"campaign":true,"patch":[0,0,0,0,0,0],"chapter":2}
var failures := 0
var closed := false

func _initialize() -> void:
	call_deferred("_run")

func check(valid: bool, why: String) -> void:
	if not valid:
		push_error(why)
		failures += 1

# What burns in the line room, and what the hall next door hears of it.
func _line_lights() -> Dictionary:
	for frame in 30: room._process(1./30.)
	var lamps: Vector4 = room.service.Wing.state()
	check(is_equal_approx(room._hall.power.w,room.service.spill()),"The hall does not know what burns in the line room.")
	return {"tubes":lamps.x, "strip":lamps.y, "lens":lamps.z, "spill":room.service.spill()}

func _event(id: String) -> void:
	actions.append(id)
	var fields := id.split(":")
	if fields.size()==3:
		var previous: int = state.patch.find(int(fields[2]))
		if previous>=0:
			state.patch[previous]=0
		state.patch[int(fields[1])-1]=int(fields[2])
	elif fields[0]=="unplug":
		state.patch[int(fields[1])-1]=0
	room.sync(state)

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	check(room.handle(event),"Key was discarded: "+str(code))

func _joy(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	check(room.handle(event),"Button was discarded: "+str(button))

func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	check(room.handle(event),"Axis was discarded.")

func _mouse(x: float, y: float) -> void:
	var event := InputEventMouseButton.new()
	event.position = player.camera.unproject_position(board.to_global(Vector3(x,y,.044)))
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	check(room.handle(event),"Missed click on "+str(Vector2(x,y)))

func _aim(from: Vector3, toward: Vector3) -> String:
	player.camera.global_position = from
	player.camera.look_at(toward)
	return player.ray_target()

func _check_terminals(source: int, destination: int) -> void:
	var wire: Mesh = board._cables[source].mesh
	var arrays := wire.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	check(uv.size()==vertices.size(),"Loose cable is missing its curve coordinates.")
	for end in 2:
		var center := Vector3.ZERO
		for k in 8:
			var i := k+end*(vertices.size()-8)
			center += vertices[i]*.125
			check(is_equal_approx(uv[i].x,float(end)) and uv[i].y>.01,"Loose end has a degenerate tangent.")
		var socket := Vector3(board.SOCKET*(2*end-1),board._row(destination if end else source),.108)
		check(center.distance_to(socket)<.0001,"Cable missed its socket.")

func _run() -> void:
	room=load("res://world/station.gd").new()
	player=load("res://dispatcher.gd").new()
	root.add_child(room)
	root.add_child(player)
	room.action_requested.connect(_event)
	room.feedback_requested.connect(func(id:String): cues.append(id))
	room.close_requested.connect(func():closed=true)
	await physics_frame
	await physics_frame
	check(room.service==null,"Demo allocated campaign furniture.")
	check(room._partition.collision_layer==1,"Demo closet is open.")
	var at_door := Transform3D(Basis.IDENTITY,Vector3(0.,.01,5.63))
	var east := Vector3(2.56,0.,0.)
	check(player.test_move(at_door,east),"Passage is open in demo.")
	room.sync(state)
	board=room.service.panel
	await physics_frame
	await physics_frame
	check(room._partition.collision_layer==0,"Line room cannot be entered.")
	check(not player.test_move(at_door,east),"Service doorway is obstructed.")
	check(not player.test_move(at_door.translated(east),-east),"Cannot return to the main station.")
	check(_aim(Vector3(2.314,1.51,1.872),Vector3(3.51,1.04,1.99))=="manual","Manual is out of reach.")
	for x in [1.56,2.21]:
		check(_aim(Vector3(x,1.51,2.073),Vector3(x,1.57,3.292))=="cabinet","Supplemental label did not enter cabinet.")
	check(_aim(Vector3(2.86,1.51,2.073),Vector3(2.86,1.035,3.292))=="archive","Campaign labels obstructed the register.")
	check(_aim(Vector3(3.225,1.51,5.91),Vector3(4.466,1.46,6.01))=="patch","Panel is out of reach.")
	var pose: Transform3D = player.camera.transform
	var field: float = player.camera.fov
	room.act("patch")
	room.enter(player.camera)
	check(actions==["patch"],"Activation emitted more than once.")
	_key(KEY_T)
	check(actions[-1]=="test:1","Source test used wrong line.")
	check(board._lamps[0].material_override==board._mat.dc,"Monitor key did not light.")
	board._process(.19)
	check(board._lamps[0].material_override==board._mat.empty,"Test light did not release.")
	_key(KEY_E)
	_key(KEY_S)
	board._process(.32)
	var tip: Vector3 = board._preview_end.position
	check(tip.z>.09 and absf(tip.y-board._row(1))<.019,"Preview missed the destination.")
	check(state.patch[0]==0,"Lifting a plug changed the live route.")
	_key(KEY_ENTER)
	check(actions[-1]=="patch:1:2","Keyboard routing failed.")
	check(board._cables[0].visible and board._numbers[1].text=="01","Route lamp and cable not connected.")
	check(board._plugs[0].position.is_equal_approx(tip),"Plug jumped on confirmation.")
	board._process(.063)
	check(board._plugs[0].position.z>0. and board._plugs[0].position.z<tip.z,"Plug did not travel into the jack.")
	board._process(.4)
	check(is_zero_approx(board._plugs[0].position.z) and board._seating<0,"Insertion did not settle.")
	_key(KEY_A)
	_key(KEY_W)
	_key(KEY_E)
	check(board._preview.visible and not board._cables[0].visible,"Selected lead still connected visually.")
	board._process(.07)
	check(board._preview_end.position.z>.05 and state.patch[0]==2,"Replacement displaced the live route before confirmation.")
	_key(KEY_BACKSPACE)
	check(actions[-1]=="unplug:1" and not board._cables[0].visible,"CUT did not release the wire.")
	check(cues==["patch_test","patch_lift","patch_in","patch_lift","patch_out"],"Unexpected spatial sound sequence.")
	_key(KEY_A)
	_key(KEY_W)
	_joy(JOY_BUTTON_DPAD_DOWN)
	_joy(JOY_BUTTON_A)
	_axis(JOY_AXIS_LEFT_Y,.82)
	_axis(JOY_AXIS_LEFT_Y,.98)
	_axis(JOY_AXIS_LEFT_Y,0.)
	_joy(JOY_BUTTON_A)
	check(actions[-1]=="patch:2:3","Controller route or stick latch failed.")
	_mouse(-.911,board._row(3))
	check(actions[-1]=="test:4","Mouse missed TEST key.")
	# All permutations can be reached by clicking both labels and the physical sockets.
	for i in 6:
		for j in 6:
			_mouse(-.52 if j%2 else -.354,board._row(i))
			_mouse(.61 if i%2 else .354,board._row(j))
			check(actions[-1]=="patch:%d:%d"%[i+1,j+1],"Clicked wrong circuit.")
			check(state.patch[i]==j+1,"Routing did not reach the requested target.")
			check(board._numbers[j].text=="%02d"%(i+1),"Displayed source number is wrong.")
			_check_terminals(i,j)
			board._process(.011)
			check(board._plugs[i].position.is_finite(),"Rapid replacement corrupted the plug pose.")
	state.reduced_flashes=true
	for source in [1,5]:
		for stage in ["ready","ridge","seen","lot","booth","done","idle"]:
			state.context={"lamp":{"stage":stage,"source":source}}
			room.sync(state)
			var live: bool = stage not in ["idle","done"]
			check(board._check_display.visible==live,"Spurious maintenance readout.")
			if live:
				check(board._check_display.text.contains("%02d"%source),"Maintenance reports the wrong line.")
			var target: bool = stage in ["ready","seen"]
			check((board._lamps[source-1].material_override==board._mat.trace)==target,"Maintenance light did not follow the requested line.")
			var intensity: float = board._mat.trace.emission_energy_multiplier
			board._process(.75)
			check(is_equal_approx(intensity,board._mat.trace.emission_energy_multiplier),"Flashing lamp while flashes are disabled.")
	state.context={"lamp":{"stage":"seen","source":5}}
	room.sync(state)
	for n in 2:
		_mouse(-.911,board._row(4))
		check(actions[-1]=="test:5","Unable to resend the tower test.")
		board._process(.2)
		check(board._lamps[4].material_override==board._mat.trace,"Monitoring displaced the test reminder.")
	state.context={}
	var ordinary := _line_lights()
	state.power=false
	room.sync(state)
	var backup := _line_lights()
	check(is_zero_approx(backup.tubes) and ordinary.tubes>0.,"The tubes of the line room burn without mains.")
	check(backup.strip<ordinary.strip and backup.strip>.5*ordinary.strip and backup.lens>ordinary.lens,"Line room failed to switch to battery lighting.")
	check(backup.spill<.25*ordinary.spill,"The dark line room still lights the hall.")
	_mouse(-.765,board._row(5))
	check(actions[-1]=="unplug:6","Battery operation failed.")
	state.power=true
	state.lights=false
	room.sync(state)
	var unlit := _line_lights()
	check(is_zero_approx(unlit.tubes) and unlit.strip==ordinary.strip and unlit.lens==ordinary.lens,"Mains recovery changed the wall switch or left battery lights on.")
	state.lights=true
	room.sync(state)
	check(_line_lights()==ordinary,"Wall switch failed after mains recovery.")
	_mouse(.827,-.465)
	check(closed,"Physical release button did not exit.")
	room.leave()
	check(player.camera.transform.is_equal_approx(pose) and is_equal_approx(player.camera.fov,field),"View did not restore.")
	room.sync({})
	await physics_frame
	check(not room.service.visible and room._partition.collision_layer==1,"Campaign items leaked into the demo.")
	check(_aim(Vector3(2.314,1.51,1.872),Vector3(3.51,1.04,1.99))!="manual","Hidden manual still captures interaction.")
	room.sync(state)
	check(room.service.visible and room._partition.collision_layer==0,"The utility wing did not restore.")
	await _behind_her()
	print("Line room test: ",actions.size()," actions. Total failures: ",failures)
	quit(1 if failures else 0)

class Night:
	var state := {"campaign":true,"chapter":5}
	var ending := ""

# How much of the doorway both panes of the board hold.
func _held() -> float:
	var edge: float = board._led.material_override.get_shader_parameter("leaf_edge")
	for glass in [board._check_display.material_override,board._surface[board._mat.board]]:
		check(is_equal_approx(glass.get_shader_parameter("leaf_edge"),edge),"The panes hold different doors.")
	return clampf((edge-5.18)/.9,0.,1.)

# How much of it the door itself leaves, seen from where the glass sees it.
func _left() -> float:
	var free := 0
	for i in 90:
		var far := Vector3(1.056,1.2,5.185+i*.01)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(5.889,1.2,6.01).lerp(far,.6),far)
		if player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): free += 1
	return free/90.

func _walk(path: Array) -> bool:
	for i in path.size()-1:
		if player.test_move(Transform3D(Basis.IDENTITY,path[i]),path[i+1]-path[i]): return false
	return true

# The door behind whoever works the board comes to stand half way closed, once and
# unseen. The glass tells the truth about it, and nobody is shut in.
func _behind_her() -> void:
	var director = load("res://director.gd").new()
	var night := Night.new()
	var here := Vector3(3.05,0.,5.9)
	var visit := func(free := true) -> bool:
		director.ajar(night,player,false,free)
		director.ajar(night,player,true,free)
		return director.memory.has("ajar")
	player.position = here
	room.enter(player.camera)
	night.state.chapter = 4
	for i in 4: check(not visit.call(),"The door moved in an early night.")
	director.restore()
	night.state.chapter = 5
	for i in 2: check(not visit.call(),"The door moved before her third time at the board.")
	check(not visit.call(false),"The door moved during a call.")
	director.memory.hold = 3.
	check(not visit.call(),"The door moved during another trace.")
	director.memory.hold = 0.
	player.position = Vector3(1.9,0.,5.5)
	check(not visit.call(),"The door moved within her reach.")
	player.position = here
	var east: Transform3D = player.camera.global_transform
	player.camera.look_at(Vector3(1.5,1.1,5.7))
	check(not visit.call(),"The door moved before her eyes.")
	player.camera.global_transform = east
	director.ajar(night,player,true,true)
	check(not director.memory.has("ajar"),"The door moved while she stood at the board.")
	check(visit.call() and director.memory.hold>9.,"The door never moves.")
	var saved = load("res://director.gd").new()
	saved.restore(director.memory)
	check(saved.memory.has("ajar"),"A saved night forgot the door.")
	room.leave()
	var way := [Vector3(0.,.01,5.63),Vector3(1.15,.01,5.46),Vector3(2.15,.01,5.3),here+Vector3(0.,.01,0.)]
	var back := way.duplicate()
	back.reverse()
	var shares := []
	for memory in [{},director.memory,{}]:
		state.director_memory = memory
		room.sync(state)
		for i in 2: await physics_frame
		shares.append(_held())
		check(absf(_held()-_left())<.05,"The glass holds another door than the one behind her.")
		check(_walk(way) and _walk(back),"The door of the line room is in the way.")
	check(shares[0]>.9 and absf(shares[1]/shares[0]-.5)<.02 and shares[2]==shares[0],"The door is not half way closed.")
