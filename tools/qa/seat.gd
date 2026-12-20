extends SceneTree
## Exercise the in-world desk without setting the camera transform. Pixel
## extents are measured at 1672x941. --mask also writes the physics coverage.
const Points:=preload("player/play.gd").POINTS
const Keys:=preload("res://controls.gd")
const View:=preload("res://duty/view.gd")
const COLORS:={"tape":"f7b848","red":"ae1430","lamp":"73563c","notes":"c4b688","crt":"409ce5","beige":"e8e1da","map":"937644","atlas":"937644","radio":"5dce8a","fan":"adbab9","directory":"ba68be","photo":"778aae","clock":"e4ccaa","window":"152032"}
var game
var camera:Camera3D
var checks:=0
var failed:=0

func _init()->void: run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(what)

func frames(n:int)->void:
	for i in n: await physics_frame

func tap(code:Key)->void:
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.physical_keycode=code
		key.keycode=code
		key.pressed=down
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		await frames(1)

func sample(from:Vector3,ray:Vector3)->String:
	var q:=PhysicsRayQueryParameters3D.create(from,from+ray*3.8,0xffffffff,[game.player.get_rid()])
	q.collide_with_areas=true
	var o:=camera.get_world_3d().direct_space_state.intersect_ray(q)
	if o.is_empty(): return ""
	var id:String=o.collider.get_meta("action","")
	if from.distance_to(o.position)>game.player.REMOTE.get(id,game.player.REACH): return ""
	return id

func screen(p:Vector2)->String:
	return sample(camera.global_position,camera.project_ray_normal(root.get_final_transform().affine_inverse()*p))

func coverage()->void:
	var dim:=Vector2i(836,471)
	var image:=Image.create(dim.x,dim.y,false,Image.FORMAT_RGB8)
	var total:={}
	for y in dim.y:
		for x in dim.x:
			var id:=screen(Vector2(2*x,2*y))
			image.set_pixel(x,y,Color(COLORS.get(id,"0a0b0a")))
			total[id]=total.get(id,0)+4
	print("Reachable pixels ",total)
	var where:=ProjectSettings.globalize_path("res://../build/duty")
	DirAccess.make_dir_recursive_absolute(where)
	image.save_png(where.path_join("seat-hits.png"))

# An old literal mouse delta looked into the gap between the two assemblies
# after the monitor swivel changed. Aim by the angular error to visible
# equipment, still passing through the input queue and the gameplay ray.
func face(point:Vector3,id:String)->void:
	var player=game.player
	var dir:=point-camera.global_position
	var aim:=Vector2(atan2(-dir.x,-dir.z),atan2(dir.y,Vector2(dir.x,dir.z).length()))
	for i in 4:
		var error:=Vector2(wrapf(player.rotation.y-aim.x,-PI,PI),player.pitch-aim.y)
		if error.length()<.001: break
		var rate:float=player.sensitivity*.00175*camera.fov/63.
		if game.prefs.invert: error.y=-error.y
		var mouse:=InputEventMouseMotion.new()
		mouse.position=root.get_final_transform()*root.get_visible_rect().get_center()
		mouse.global_position=mouse.position
		mouse.relative=root.get_final_transform().basis_xform((error/rate).limit_length(360.))
		mouse.screen_relative=mouse.relative
		Input.parse_input_event(mouse)
		Input.flush_buffered_events()
		await frames(1)
	await frames(3)
	check(player.target==id and game.hud.prompt_bg.visible,"Look at "+id+" and see its prompt")
	check(camera.global_position.distance_to(View.EYE)<.004,"Reach "+id+" without sliding")

func run()->void:
	root.size=View.RESOLUTION
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-eye-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	var player=game.player
	camera=player.camera
	await frames(75)
	check(player.seated and player.seat_blend==1.,"Start at work")
	check(camera.global_position.distance_to(View.EYE)<.003,"Seat position")
	check(is_equal_approx(camera.fov,View.FOV),"Seat projection")
	check(is_equal_approx(camera.global_rotation.x,View.TILT),"Tilt at seat")
	if "--mask" in OS.get_cmdline_user_args(): coverage()
	await frames(262)
	check(not game.hud.prompt_bg.visible and not player.oriented,"The idle radio does not compete with the opening task")
	check(game.hud.objective.visible and "cassette" in game.hud.objective.text,"Handover direction is legible from the seat")
	for station in ["tape","red","beige","radio","crt","notes","lamp","fan","directory","photo","clock","atlas"]:
		var point:Vector3=Points[station] if station!="atlas" else Vector3(-.414,.78,.382)
		var ray:Vector3=(point-camera.global_position).normalized()
		var hits:={}
		var point2:Vector2=root.get_final_transform()*camera.unproject_position(point)
		for dx in [-1,0,1]:
			for dy in [-1,0,1]:
				var cursor:=point2+Vector2(dx,dy)*11.
				var hit:=screen(cursor)
				hits[hit]=hits.get(hit,0)+1
		print(station,"   ",point2.round(),"   ",hits)
		check(sample(camera.global_position,ray)==station,"Reach "+station+" in the chair")
		check(hits.get(station,0)>=7,"Forgiving aim at "+station)
	var original:Dictionary=player.store()
	# Test both sides of the handset, both sides of the phosphor and the
	# original centre rays. All points have to be reachable from the chair.
	var handset:Node3D=game.desk._phones.beige.handset
	var handset_axis:Basis=game.desk._phones.beige.axis
	for x in [-.093,.093]:
		await face(handset.to_global(handset_axis*Vector3(x,-.018,.0)),"beige")
	await face(Points.beige,"beige")
	var screen_axis:Vector3=game.console.CRT_UP.cross(game.console.CRT_NORMAL)
	for x in [-.118,.118]:
		await face(game.console.CRT_SURFACE+screen_axis*x,"crt")
	await face(Points.crt,"crt")
	check(player.oriented and game.hud.prompt_bg.visible,"A deliberate look reveals the equipment prompt")
	var post:Dictionary=player.store()
	check(camera.global_position.distance_to(View.EYE)<.004,"Look without sliding")
	game._save("manual")
	await tap(KEY_C)
	await frames(43)
	check(not player.seated and player.seat_blend==0. and camera.global_position.y>1.5,"Get up")
	check(camera.fov>62.,"Back to standing optics")
	game.begin(game.record.read(game._slot("manual")))
	await frames(2)
	check(player.seated,"Seat persists in save")
	check(is_equal_approx(player.rotation.y,post.yaw) and is_equal_approx(player.pitch,post.pitch),"Keep seated look when loading")
	var legacy:=original.duplicate()
	legacy.erase("seated")
	player.restore(legacy)
	check(not player.seated and camera.global_position.y>1.5,"Restore previous standing format")
	player.position+=Vector3(.57,0.,.26)
	player.rotation.y=1.
	var last:=camera.global_position
	await tap(KEY_C)
	for i in 45:
		await frames(1)
		check(camera.global_position.distance_to(last)<.13,"Continuous seat approach, frame "+str(i))
		last=camera.global_position
	check(last.distance_to(View.EYE)<.004 and absf(camera.global_rotation.y)<.01,"Settle at the desk")
	player.get_up()
	await frames(40)
	player.position.z=3.
	await tap(KEY_C)
	await frames(35)
	check(not player.seated and player.position.z>2.9,"Cannot teleport from other side of the room")
	var rebound:=Keys.STANDARD.duplicate()
	rebound.erase("seat")
	rebound.use=KEY_C
	var migrated:=Keys.validate(rebound)
	check(migrated.use==KEY_C and migrated.seat==KEY_E,"Respect old binding of C")
	print("Seat ",checks," checks, ",failed," failures")
	for slot in ["auto","manual","checkpoint","settings","casebook"]: game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failed>0))
