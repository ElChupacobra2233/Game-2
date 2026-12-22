extends SceneTree
## Walk the actual capsule to the contact on both shifts. The instrument
## never takes precedence over the eye, knob, exterior door or bolt.

var room
var player
var contact
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(reason)

func _look(point: Vector3, id: String) -> void:
	player.camera.look_at(point)
	var hit: String=player.ray_target()
	_check(hit==id,"Wanted %s from %s to %s, found %s."%[id,player.camera.global_position,point,hit])

func _walk(campaign: bool) -> void:
	room.sync({"campaign":campaign})
	await physics_frame
	player.cinematic=true
	player.position=Vector3(0.,.005,3.84)
	for i in 52:
		player.move_and_collide(Vector3(0.,0.,.05))
	_check(player.position.z>6.39,"The corridor is blocked.")
	_look(contact.CENTER,"strike")
	_look(Vector3(0.,1.54,7.87),"peephole")
	_look(Vector3(.386,1.206,7.87),"door")
	_look(Vector3(0.,.992,7.81),"door")
	for x in [-.42,0.,.42]:
		player.position.x=x
		_look(contact.CENTER,"strike")
		_look(Vector3(0.,1.54,7.87),"peephole")
		_look(Vector3(0.,1.22,7.9),"door")
	player.position.x=-.253
	for i in 11:
		player.move_and_collide(Vector3(0.,0.,.05))
	_check(player.position.z>6.919,"Cannot walk closer to the contact.")
	_look(contact.CENTER,"strike")
	room.strike_pose(player.camera)
	_check(player.camera.global_position.is_equal_approx(contact.VIEW),"Unexpected closeup origin.")
	_check(is_equal_approx(player.camera.fov,contact.FOV),"Unexpected closeup field of view.")
	# The struck plate and the near edge of the glass stay in one frame, so
	# a player can watch the pane while the knock goes out.
	for point in [contact.CENTER,contact.plate.global_position,Vector3(-.39,1.42,7.976)]:
		_check(player.camera.is_position_in_frustum(point),"Lost the glass or plate in closeup at %s."%point)

func _run() -> void:
	room=preload("res://world/station.gd").new()
	player=preload("res://dispatcher.gd").new()
	root.add_child(room)
	root.add_child(player)
	room.set_process(false)
	contact=room.entry_contact
	await physics_frame
	await physics_frame
	var home: Vector3=contact.plate.global_position
	_check((home+Vector3(0,0,-.149)).is_equal_approx(contact.CENTER),"Strike face displaced from the fist.")
	for campaign in [false,true]:
		await _walk(campaign)
	var idle: float=contact.pilot.emission_energy_multiplier
	for delta in [.003,.07,.145,.53]:
		room.strike_hit()
		_check(is_equal_approx(contact.plate.global_position.z,home.z+.006),"Incorrect diaphragm travel.")
		_check(contact.pilot.emission_energy_multiplier>idle,"No pilot illumination.")
		room._process(delta)
	_check(contact.plate.global_position.is_equal_approx(home),"Spring did not settle.")
	_check(is_equal_approx(contact.pilot.emission_energy_multiplier,idle),"Pilot did not return to idle.")
	room.sync({"power":false,"reduced_flashes":true})
	room.strike_hit()
	_check(contact.pilot.emission_energy_multiplier<idle+.11,"Excessive light during reduced flashes.")
	room.sync({"director_memory":{}})
	_check(contact.plate.global_position.is_equal_approx(home),"An old contact moved during restore.")
	_check(is_equal_approx(contact.pilot.emission_energy_multiplier,idle),"An old contact lamp appeared during restore.")
	print("Entry contact: ",checks," checks. Total failures: ",failures)
	quit(1 if failures else 0)
