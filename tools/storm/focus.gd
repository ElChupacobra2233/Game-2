extends SceneTree
## The yard belongs to a second camera while a window is in view. Whatever
## happens, the first one gets it back, and nothing indoors may light it.
const Focus := preload("res://storm/focus.gd")
var game
var checks := 0
var errors := 0

func _init() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

## Frames of play. Without a display nobody asks the storm which panes are in
## view, so ask it here.
func rest(count: int) -> void:
	for i in count:
		await process_frame
		if DisplayServer.get_name()=="headless": game.storm._frame(game.player.camera)
	# The end of a frame, before the next step of the player.
	if DisplayServer.get_name()=="headless": await create_timer(0.).timeout
	else: await RenderingServer.frame_post_draw

func run() -> void:
	var folder := "user://qa-focus-"+str(OS.get_process_id())
	game = preload("res://main.tscn").instantiate()
	game.record.directory = folder
	DirAccess.make_dir_recursive_absolute(folder)
	root.add_child(game)
	for i in 600:
		if game.ui_ready: break
		await process_frame
	var focus = game.storm.focus
	var eye: Camera3D = game.player.camera
	const OUTSIDE := Focus.YARD|Focus.BLIND

	# Lights. One that the second camera cannot see takes away what it lights.
	var lit := 0
	for light in game.world.find_children("*","Light3D",true,false):
		if light.light_cull_mask&Focus.YARD:
			lit += 1
			check(game.storm.is_ancestor_of(light),"%s must not reach the yard" % light.name)
			check(light.layers&Focus.YARD!=0,"%s lights the yard for both cameras" % light.name)
	check(lit>=5,"the yard keeps its own lamps: %d" % lit)

	# Panes stay visible to the operator and to the service monitor.
	check(focus._panes.size()==2,"both windows")
	for pane in focus._panes:
		check(pane.layers==Focus.GLASS and eye.cull_mask&Focus.GLASS!=0,"the operator sees the pane")
	const MONITOR: int = preload("res://watch/monitor.gd").ROOMS
	check(MONITOR&Focus.GLASS!=0 and MONITOR&(Focus.SHEET|Focus.BLIND)==0,"the monitor sees the pane and never the operator's picture")

	# The wall round each opening ends with the room.
	for pane in focus._panes:
		var box: AABB = pane.transform*Focus._surround(pane.transform,pane.mesh.size*.5).get_aabb()
		check(Focus.ROOM.grow(.02).encloses(box),"%s: the wall stays inside the room" % pane.name)

	if DisplayServer.get_name()=="headless":
		check(eye.cull_mask&OUTSIDE==OUTSIDE and focus.view==null,"nothing to draw, so nothing is taken away")
		# The camera is the same without a picture, so build it all the same.
		root.size = Vector2i(1280,720)
		focus._wire(focus._panes)
	game.begin({},false)
	await rest(20)
	check(focus.active and eye.cull_mask&OUTSIDE==0,"from the chair the second camera has the yard")
	check(focus.lens.global_transform.is_equal_approx(eye.global_transform) and is_equal_approx(focus.lens.fov,eye.fov),"with the same view")
	check(focus.view.size==root.size,"at the same size: %s in %s" % [focus.view.size,root.size])
	check(focus.power>.5,"focused on the desk: %.2f dioptres" % focus.power)
	check(focus.view.render_target_update_mode==SubViewport.UPDATE_ALWAYS and focus._panes.all(func(pane): return pane.material_override.get_shader_parameter("through")==true),"and the panes show its picture")
	game.player.rotation.y = PI
	await rest(6)
	check(not focus.active and eye.cull_mask&OUTSIDE==OUTSIDE,"facing the hall it hands the yard back")
	check(focus.view.render_target_update_mode==SubViewport.UPDATE_DISABLED and focus._panes.all(func(pane): return pane.material_override.get_shader_parameter("through")==false),"and draws nothing")
	game.player.rotation.y = 0.
	await rest(6)
	check(focus.active and eye.cull_mask&OUTSIDE==0,"and takes it again at the desk")
	game.prefs.focus = false
	await rest(6)
	check(not focus.active and eye.cull_mask&OUTSIDE==OUTSIDE,"the setting hands it back too")
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder+"/"+file)
	DirAccess.remove_absolute(folder)
	print("Focus ",checks," checks / ",errors," failures")
	quit(int(errors>0))
