extends SceneTree
## Route real stick and pointer events to the printed evidence. With a
## renderer, read back the centre pixel to catch covered aim indicators.
const Paper = preload("res://ui/documents.gd")
const Hud = preload("res://ui/hud.gd")
var paper := Paper.new()
var hud := Hud.new()
var failed := 0
var checks := 0
var hits := 0
var output := ""

func _init() -> void:
	run.call_deferred()

func expect(ok:bool, what:String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(what)

func steer(x:float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = paper.device
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = x
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func click(point:Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = root.get_final_transform()*paper.get_global_transform_with_canvas()*point
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame

func proof(tag:String) -> void:
	if DisplayServer.get_name()=="headless": return
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var at := Vector2i((root.get_final_transform()*paper.reticle.global_position).round())
	var dot := image.get_pixelv(at)
	# The small vermilion centre must survive the paper, route, marker
	# and HUD at the same location the next press will use.
	expect(dot.r>.72 and dot.g<.4 and dot.b<.4, "Visible red aim dot on %s at %s, saw %s" % [tag,at,dot])
	if output!="":
		expect(image.save_png(output.path_join(tag+".png"))==OK, "Write "+tag)

func exercise(id:String) -> void:
	var index := id=="map"
	paper.use_pad = true
	paper.document(id,[],{} if index else {"approach:orchard":"Front steps","approach:meter":"Office windows"})
	if index: paper.choose_trace("E2")
	hud.instrument = id
	hud.reading = true
	paper.reserve(147.)
	hud.caption("Kit","Check in with Sheriff Vega on one fifty-five point seven. Try a pin at the Pine Rest on the wall map.",34)
	hud.message("Shift saved   /   23:47:32")
	await process_frame
	await process_frame
	hud.frame(0.,"","","","",true,false,true)
	hud.paper_notices(paper)
	var origin := paper.cursor
	steer(.85)
	for frame in 8: await process_frame
	steer(0.)
	await process_frame
	expect(paper.cursor.x > origin.x+4., "Left stick moves the aim on "+id)
	expect(paper.reticle.is_visible_in_tree(), "Show aim on "+id)
	expect(paper.reticle.get_parent()==paper.sheet.get_parent() and paper.reticle.get_index()>paper.sheet.get_index(), "Aim above all print on "+id)
	paper.change_zoom(2.,paper.cursor)
	await process_frame
	var window := paper.aperture.get_global_rect()
	var at := paper.reticle.global_position
	expect(at.is_equal_approx(paper.get_global_transform()*paper.cursor) and window.has_point(at), "Cursor registration at zoom on "+id)
	expect(paper.aperture.clip_contents and paper.sheet.get_global_rect().position.y < window.position.y, "Oversize paper uses a clipped window")
	expect(window.position.y >= hud.alert.get_global_rect().get_center().y+12., "Status clear of zoomed print")
	expect(window.end.y < hud.caption_bg.get_global_rect().position.y, "Dialogue clear of print")
	proof(id+"-"+str(root.size.y))
	paper.toggle_read()
	expect(not paper.reticle.visible, "No aim over transcript")
	paper.toggle_read()
	paper.use_pad = false
	await process_frame
	expect(not paper.reticle.visible, "No second pointer in mouse mode")
	hits = 0
	await click(Vector2(640,10))
	await click(Vector2(640,690))
	expect(hits==0, "No click through status and command strips")
	await click(paper.cursor)
	expect(hits==1, "Reach visible print through clipping")
	paper.close()

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			output = arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(output)
	root.add_child(paper)
	root.add_child(hud)
	paper.pin_at.connect(func(_uv): hits+=1)
	paper.approach_at.connect(func(_route): hits+=1)
	for display in [Vector2i(1280,720),Vector2i(1024,768),Vector2i(1280,800)]:
		root.size = display
		await process_frame
		await process_frame
		await exercise("map")
		await exercise("photo_late")
	paper.queue_free()
	hud.queue_free()
	await process_frame
	print("Paper aiming • ",checks," checks, ",failed," failures.")
	quit(1 if failed else 0)
