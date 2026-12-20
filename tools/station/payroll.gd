extends SceneTree
## Exercise recorder timing, reversible changes, campaign slip and door clearance.
var room
var player
var clock
var checks := 0
var failures := 0
var hits := 0
var state := {"director_memory":{},"time":0.,"campaign":false,"context":{"coat":{"stage":"blank"}}}

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, text: String) -> void:
	checks+=1
	if not value:
		push_error(text)
		failures+=1

func _aim(origin: Vector3, point: Vector3) -> String:
	player.camera.global_position = origin
	player.camera.look_at(point)
	return player.ray_target()

func _paper(late: bool) -> void:
	var stock: StandardMaterial3D = clock._slip.material_override
	_check(stock.albedo_texture.resource_path==(clock.LATE if late else clock.EARLY),"Unexpected payroll stamp.")
	_check(stock.albedo_texture==stock.emission_texture,"The previous stamp bled through the card.")

func _cloth_contact() -> void:
	# Test the actual mesh against the folded pocket. The action target
	# can still be reached when the paper is detached or buried in a cuff.
	var canvas:Node3D=clock._pinned.get_node("Canvas")
	var holder:Node3D=canvas.get_child(0)
	var box:=AABB()
	for part:MeshInstance3D in holder.find_children("*","MeshInstance3D",true,false):
		var span:AABB=part.global_transform*part.mesh.get_aabb()
		box=box.merge(span) if box.has_volume() else span
	var overlap:=false
	var clear:=true
	for part:MeshInstance3D in room.find_child("RainShell",true,false).find_children("*","MeshInstance3D",true,false):
		var points:PackedVector3Array=part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex in points:
			var world:Vector3=part.global_transform*vertex
			if box.has_point(world): overlap=true
			var p:=canvas.to_local(world)
			if absf(p.x)<.108 and absf(p.y)<.071 and p.z>-.004: clear=false
	_check(overlap,"The pocket and receipt are hovering off the garment.")
	_check(clear,"A sleeve is covering the returned claim.")

func _run() -> void:
	room=load("res://world/station.gd").new()
	player=load("res://dispatcher.gd").new()
	root.add_child(room)
	root.add_child(player)
	room.set_process(false)
	room.punch_impact.connect(func():hits+=1)
	room.sync(state)
	clock=room.timeclock
	await physics_frame
	await physics_frame
	var pair := Vector3(.083,1.51,6.873)
	var sheet := Vector3(.811,1.48,7.172)
	var hook := Vector3(.029,1.51,5.989)
	var tag := Vector3(-.716,1.62,6.11)
	var tile := Vector3(.046,1.51,6.822)
	var slip:Vector3=clock.WET_AT
	_check(_aim(pair,sheet)=="timecard","The rack is out of reach.")
	_check(_aim(pair,Vector3(.82,1.438,6.98))=="timecard","The dial is out of reach.")
	_check(_aim(hook,tag)!="ticket","The campaign clue leaked into the short shift.")
	_paper(false)
	for t in [0.,539.99,540.,780.,8641.,12618.]:
		state.time=t
		room.sync(state)
		for i in 3:
			_check(is_equal_approx(room._clock_hands[i].rotation.z,clock._hands[i].rotation.z),"Mismatched office and payroll dials.")
	_paper(false)
	var lever_at_rest: float = clock._lever.rotation.z
	room.punch()
	room._process(.115)
	room.punch()
	room._process(.074)
	_check(hits==0 and clock._lever.rotation.z<lever_at_rest-.4,"A press did not animate before impact.")
	room._process(.002)
	_check(hits==1 and clock._carriage.position.y<clock.SLOT.y-.02,"Strike did not coincide with the moving card.")
	room._process(.6)
	_check(hits==1 and is_equal_approx(clock._lever.rotation.z,lever_at_rest),"Repeated or unreturned press.")
	_paper(false)
	var before := state.duplicate(true)
	state.director_memory.punched=true
	room.sync(state)
	room._process(.188)
	_paper(false)
	room._process(.006)
	_paper(true)
	for i in 5:
		room.sync(state)
		room._process(.2)
	_check(hits==2,"An automatic stroke was missed or repeated.")
	room.sync(before)
	room._process(.91)
	_paper(false)
	room.sync(state)
	room._process(.88)
	_paper(true)
	_check(hits==2,"A restored card played the strike again.")
	room.punch()
	room._process(.65)
	_check(hits==3,"A slower frame skipped the impact.")
	_paper(true)
	state.campaign=true
	for stage in ["blank","cut","floor","taken","paired","matched","kept","sent","filed","kit","other"]:
		state.context.coat.stage=stage
		room.sync(state)
		await physics_frame
		var on_hook: bool = stage in ["blank","cut","matched","kept","sent","filed","kit"]
		_check((_aim(hook,tag)=="ticket")==on_hook,"Peg action incorrect at "+stage)
		_check((_aim(tile,slip)=="ticket")==(stage=="floor"),"Tile action incorrect at "+stage)
		_check(clock._whole.visible==(stage=="blank"),"Full claim incorrectly visible at "+stage)
		_check(clock._stub.visible==(stage not in ["blank","other"]),"Missing or extra stub at "+stage)
		_check((_aim(hook,clock.PIN_AT)=="ticket")==(stage=="kit"),"Dry copy target incorrect at "+stage)
		_check(clock._pinned.visible==(stage=="kit"),"Dry copy incorrectly pinned at "+stage)
		_check(clock._wet.visible==(stage=="floor"),"Wet slip incorrectly visible at "+stage)
		_check(_aim(tile,Vector3(0,1.54,7.883))=="peephole","Clue blocked the peephole.")
		_check(_aim(tile,Vector3(.386,1.203,7.863))=="door","Clue blocked the bolt.")
		if stage=="kit": _cloth_contact()
		if stage=="floor":
			for x in [-.23,0.,.32]:
				var origin := Transform3D(Basis.IDENTITY,Vector3(x,.005,6.28))
				var collision := KinematicCollision3D.new()
				# End the sweep at the door itself. The peephole projects
				# 65 mm farther into the hall than the steel plate.
				var blocked: bool = player.test_move(origin,Vector3(0,0,1.73),collision)
				_check(blocked and collision.get_collider().get_meta("action","") in ["door","peephole"],"An item blocks the walk to the door.")
				_check(blocked and collision.get_travel().z>1.30,"Door clearance was reduced.")
	for cuts in 16:
		state.context.coat.cuts=cuts
		state.context.coat.issued=(0. if cuts%2 else 1980.086)
		state.context.coat.stage="kit" if cuts%2 else "floor"
		room.sync(state)
		var stamp := Vector4(23,47,0,0) if cuts%2 else Vector4(0,20,0,1)
		for copy in clock._copies:
			_check(copy.get_shader_parameter("issued")==stamp,"Desk copy has the wrong issue time.")
			var mask: Vector4=copy.get_shader_parameter("cuts")
			for corner in 4:
				_check(bool(mask[corner])==bool(cuts&(1<<corner)),"One physical copy has a mismatched cut.")
	state.title=true
	room.sync(state)
	_paper(false)
	_check(not clock._string.visible,"Ticket string leaked into the title.")
	_check(not clock._pinned.visible and clock._pocket.collision_layer==0,"Held ticket leaked into title.")
	print("Payroll and claims: ",checks," checks. Total failures: ",failures)
	quit(1 if failures else 0)
