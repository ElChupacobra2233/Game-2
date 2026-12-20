extends SceneTree
## Check the physical eye against the chair through the entire R turn.
## With --disable-render-loop run as a visual sweep using the actual host.
const VIEW=preload("res://duty/view.gd")
var home := ProjectSettings.globalize_path("res://../build/station/seat_camera")
var game
var player
var rig
var eye: Camera3D
var minimum := INF
var samples := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, reason: String) -> void:
	if ok: return
	if failures<4: push_error(reason)
	failures+=1

func _sample() -> void:
	var high: float=(rig._back.global_transform*rig._back.mesh.get_aabb()).end.y
	var rect:=root.get_visible_rect()
	for uv in [Vector2.ZERO, Vector2.ONE, Vector2.DOWN, Vector2.RIGHT]:
		var corner:=eye.project_position(rect.position+uv*rect.size,eye.near)
		minimum=minf(minimum,corner.y-high)
		_check(corner.y>high,"Near plane touched the operator chair.")
		samples+=1

func _draw(id:String) -> void:
	if DisplayServer.get_name()=="headless": return
	for i in 2:
		await process_frame
		RenderingServer.force_draw(true)
	var result:=root.get_texture().get_image().save_png(home.path_join(id+".png"))
	_check(result==OK,"Could not write "+id)

func _step() -> void:
	player._physics_process(1./60.)
	game._sync()
	rig.advance(1./60.)
	_sample()

func _run() -> void:
	if DisplayServer.get_name()=="headless": root.size=VIEW.RESOLUTION
	DirAccess.make_dir_recursive_absolute(home)
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-chair-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	player=game.player
	eye=player.camera
	rig=game.station.operator_chair
	game.set_process(false)
	game.station.set_process(false)
	player.set_physics_process(false)
	game.hud.visible=false
	game.vignette.set_shader_parameter("fade",0.)
	player.walking=true
	await physics_frame
	game._sync()
	_check(player.seated and eye.global_position.is_equal_approx(VIEW.EYE),"New shift did not start seated.")
	_check(rig.visible and rig.position.distance_to(Vector3(0.,0.,1.06))<.016,"Chair not present at start.")
	_sample()
	await _draw("seated")
	for pitch in [0.,-1.49,1.49]:
		player.take_seat(true)
		player.pitch=pitch
		player.head.rotation.x=pitch
		var label: String={0.:"level",-1.49:"down",1.49:"up"}[pitch]
		await _draw("start_"+label)
		player.turn_back()
		for frame in 26:
			_step()
			if frame==10 and pitch==0.:
				await _draw("mid_turn")
		_check(not player.turning and player.basis.z.z<-.999,"Turn did not reach the hall.")
		await _draw("back_"+label)
		var save:Dictionary=player.store()
		player.get_up()
		for frame in 42: _step()
		_check(rig.position.x<-.63,"Chair failed to roll aside.")
		player.restore(save)
		player.walking=true
		game.director.restore({})
		game._sync()
		_sample()
		_check(rig.position.distance_to(Vector3(0.,0.,1.06))<.016 and player.seated,"Loaded chair did not settle.")
	print("Operator eye: ",samples," near-plane samples. Minimum y clearance %.1f mm. Total failures: %d"%[1000.*minimum,failures])
	for slot in ["auto","manual","checkpoint","settings","casebook"]: game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
