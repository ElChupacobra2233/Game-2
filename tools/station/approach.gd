extends SceneTree
## A long view of the door from reachable places around the console. The
## incident is staged. Movement uses the actual capsule, neck pivot and
## resting optics, including the stock RMB magnification.

const RED := Vector3(.314,.913,.349)
const PANE := Vector3(.0,1.604,7.924)
const FINGERS := Vector3(.21,1.615,7.924)
var folder:=ProjectSettings.globalize_path("res://../build/station/approach")
var game
var player
var camera:Camera3D
var errors:=0

func _initialize()->void:
	_run.call_deferred()

func _check(value:bool,message:String)->void:
	if value: return
	push_error(message)
	errors+=1

func _step(to:Vector2)->void:
	var distance:=Vector3(to.x-player.position.x,.0,to.y-player.position.z)
	var hit:KinematicCollision3D=player.move_and_collide(distance)
	_check(hit==null,"The aisle to %s is blocked at %s."%[to,player.position])

func _place(key:String,x:float,z:float,aim:Vector3,zoom:bool,low:bool)->void:
	player.reset()
	if key.begins_with("seat"):
		_check(player.take_seat(true),"Could not take the dispatch seat.")
	else:
		if z<.61:
			var side:float=1.78 if key.begins_with("east") else -1.78
			_step(Vector2(side,1.24))
			_step(Vector2(side,z))
		_step(Vector2(x,z))
	player.crouch=low
	player._height=1.04 if low else player.EYE
	player._set_eye()
	var direction:=camera.global_position.direction_to(aim)
	player.rotation.y=atan2(-direction.x,-direction.z)
	player.pitch=asin(direction.y)
	player.head.rotation.x=player.pitch
	player._set_eye()
	player.zoom=zoom
	camera.fov=player.resting_fov()*(.57 if zoom else 1.)
	_check((-camera.global_basis.z).dot(camera.global_position.direction_to(aim))>.9999,"Camera missed its aim.")
	_check(camera.is_position_in_frustum(PANE) and camera.is_position_in_frustum(FINGERS),"Pressure left the lens at "+key)
	# The dispatcher's visible touch targets can be larger than a mesh.
	# This conservative ray reports a possible blocker for art inspection.
	var space:=camera.get_world_3d().direct_space_state
	var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(camera.global_position,FINGERS,0xffffffff,[player.get_rid()]))
	var block:String="none" if hit.is_empty() else str(hit.collider.get_meta("action",hit.collider.name))
	var red:String="behind" if camera.is_position_behind(RED) else str((root.get_final_transform()*camera.unproject_position(RED)).round())
	print(key," eye ",camera.global_position," field %.2f"%camera.fov," phone ",red," glass ray ",block)

func _run()->void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1280,720)
	var cuts:={
		"seat":[.0,1.24,1.051,false,false],
		"seat_zoom":[.0,1.24,1.051,true,false],
		"stand":[.0,1.24,.971,false,false],
		"corner":[1.675,.876,.922,true,false],
		"window":[-.219,-1.232,.687,false,false],
		"window_zoom":[-.219,-1.232,.687,true,false],
		"near":[-.296,-.885,.416,true,false],
		"gap":[-.046,-1.207,.993,true,true],
		"west":[-1.702,-.942,.621,true,false],
		"east":[1.702,-.763,.621,true,false],
		"walk":[.024,4.066,.748,false,false],
		"walk_zoom":[.024,4.066,.748,true,false],
	}
	var shots:=[]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="): folder=arg.trim_prefix("--dir=")
		else: shots.append(arg)
	if shots.is_empty(): shots=cuts.keys()
	DirAccess.make_dir_recursive_absolute(folder)
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-approach-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	player=game.player
	camera=player.camera
	game.set_process(false)
	player.set_physics_process(false)
	game.hud.visible=false
	game.vignette.set_shader_parameter("fade",0.)
	game.shift.time=2478.
	game.shift.state.knock_eta=2475.
	game.shift.state.seen.knocked=2475.
	game.shift.horror=5
	game.director.memory.tracks=true
	game.director.memory.visitor=true
	game._sync()
	await physics_frame
	await physics_frame
	for key in shots:
		if not cuts.has(key):
			_check(false,"Unknown eye position "+key)
			continue
		var entry:Array=cuts[key]
		_place(key,entry[0],entry[1],Vector3(.0,entry[2],7.934),entry[3],entry[4])
		game._sync()
		_check(game.station.threshold.contact.y>.99,"The pressure event was not active.")
		_check(game.station._footprints.visible,"Missing trail.")
		await process_frame
		if DisplayServer.get_name()!="headless":
			RenderingServer.force_draw(true)
			if key==shots[0]:
				await process_frame
				RenderingServer.force_draw(true)
			_check(root.get_texture().get_image().save_png(folder.path_join(key+".png"))==OK,"Image write failed.")
	for slot in ["auto","manual","checkpoint","settings","casebook"]: game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	print("Desk to hall: ",shots.size()," positions. Total failures: ",errors)
	quit(int(errors>0))
