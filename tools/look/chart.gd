extends SceneTree
## Exercise restored desk states and check that the wall and foldout still
## share the same marks when the presentation changes under the player.
var checks:=0
var failures:=0
var g
var home:=""
func _init()->void: run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func frames(count:int)->void:
	for i in count: await physics_frame

func shot(id:String)->void:
	if home=="" or DisplayServer.get_name()=="headless": return
	RenderingServer.force_draw(true)
	RenderingServer.force_draw(true)
	check(root.get_texture().get_image().save_png(home.path_join(id+".png"))==OK,"Save "+id)

func key(k:Key)->void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=k
		event.keycode=k
		event.pressed=down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await physics_frame

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			home=arg.trim_prefix("--dir=")
			DirAccess.make_dir_recursive_absolute(home)
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1280,720)
	g=preload("res://main.tscn").instantiate()
	g.record.directory="user://qa-foldout-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(g.record.directory)
	root.add_child(g)
	g.begin()
	await frames(111)
	var cam:Camera3D=g.player.camera
	var before:=cam.global_position
	g.use("atlas")
	await frames(12)
	check(g.modal=="atlas" and g.field_view.visible and g.player.cinematic,"Map mode")
	g.field_view._move(Vector2(.525,.474))
	await frames(12)
	await key(KEY_E)
	await frames(12)
	shot("drawing")
	check(g.items.markers.size()==1 and g.shift.state.pin=="Cider","Mark Cider")
	await frames(52)
	await key(KEY_M)
	g.field_view._move(Vector2(.406,.443))
	await frames(12)
	await key(KEY_M)
	await frames(14)
	shot("bus")
	await key(KEY_EQUAL)
	var prev:Dictionary=g.items.field.duplicate(true)
	check(prev.zoom>1.,"Zoom from keyboard")
	check(g._save("manual"),"Save at the map")
	await key(KEY_ESCAPE)
	await frames(33)
	check(not g.player.cinematic and cam.global_position.distance_to(before)<.004,"Return to chair")
	g.begin(g.record.read("manual"))
	await frames(16)
	check(g.modal=="atlas" and g.items.field.bus==prev.bus and is_equal_approx(g.field_view.zoom,prev.zoom),"Read bus location and zoom")
	shot("saved")
	await key(KEY_Q)
	await frames(5)
	check(g.modal=="map" and g.documents.active=="crossings","Road card")
	await key(KEY_ESCAPE)
	await frames(16)
	g.use("atlas")
	await frames(4)
	await key(KEY_T)
	check(g.documents.reading,"Text option")
	g._close()
	await frames(12)
	g.prefs.physical=false
	g.use("atlas")
	await frames(4)
	check(g.modal=="map" and g.documents.visible and g.documents.active=="map","Flat option")
	g._close()
	check(g.items.markers.size()==1,"Changing presentation preserves pins")
	for slot in ["manual","auto","settings","checkpoint","casebook"]: g.record.erase(slot)
	DirAccess.remove_absolute(g.record.directory)
	g.quitting=true
	await g.sound.drain()
	g.queue_free()
	await process_frame
	print("Foldout ",checks," checks • ",failures," failures")
	quit(int(failures>0))
