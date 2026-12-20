extends SceneTree
## Route real stick and pointer events to the printed evidence. With a
## renderer, read back the centre pixel to catch covered aim indicators.
const Paper = preload("res://ui/documents.gd")
const Hud = preload("res://ui/hud.gd")
const Terminal = preload("res://ui/console.gd")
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

func steer(x:float,axis:JoyAxis=JOY_AXIS_LEFT_X) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = paper.device
	event.axis = axis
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

func scroll_check(target:ScrollContainer,where:String,dual:=false) -> void:
	await process_frame
	await process_frame
	var from := target.scroll_vertical
	steer(.30,JOY_AXIS_RIGHT_Y)
	if dual: steer(.30,JOY_AXIS_LEFT_Y)
	for i in 8: await process_frame
	expect(target.scroll_vertical==from,where+" ignores drift before combining sticks")
	if dual: steer(0.,JOY_AXIS_LEFT_Y)
	steer(.81,JOY_AXIS_RIGHT_Y)
	for i in 8: await process_frame
	steer(0.,JOY_AXIS_RIGHT_Y)
	await process_frame
	expect(target.scroll_vertical>from+4,where+" scrolls deliberately")

func check_drift() -> void:
	paper.use_pad = true
	paper.dead_zone = .40
	paper.document("map",[])
	paper.change_zoom(2.)
	var start := paper.cursor
	var corner := paper.sheet.position
	steer(.30)
	steer(.30,JOY_AXIS_RIGHT_X)
	for i in 8: await process_frame
	expect(paper.cursor==start and paper.sheet.position==corner,"High dead zone prevents aim and pan drift")
	steer(.55)
	steer(.55,JOY_AXIS_RIGHT_X)
	for i in 8: await process_frame
	steer(0.)
	steer(0.,JOY_AXIS_RIGHT_X)
	expect(paper.cursor.x>start.x and paper.sheet.position.x<corner.x,"Small deliberate motions control both sticks")
	paper.toggle_read()
	await scroll_check(paper.reader,"Large-print reader",true)
	var history := []
	for i in 24: history.append("00:03   Bus 7 on line %d"%i)
	paper.journal("",history,"Check Bus 7.","00:03",false)
	await scroll_check(paper.journal_scroll,"Shift log")
	paper.close()
	var crt := Terminal.new()
	root.add_child(crt)
	crt.dead_zone=.40
	crt.on_glass("BUS 7",history,{})
	await scroll_check(crt.history_scroller,"CRT on glass")
	crt.terminal("BUS 7",history,{})
	await scroll_check(crt.history_scroller,"Alternate terminal")
	crt.queue_free()

func check_journal() -> void:
	var voices:=[]
	for i in 20:
		voices.append({"at":"00:03","who":"Cal Mercer","words":"%d. I can see the lights from the packing shed. There's a bell ringing. Can you hear it?"%i})
	var refs:=["roster","archive","map","directory","photo","evidence","timecard"]
	var goal:="Replay Medic 3 at the CRT or dial 3103. On foot by 00:12."
	paper.journal("Pine Rest",[],goal,"00:09",true,refs,voices,true)
	paper.journal_zoom(14)
	for i in 5: await process_frame
	for b in paper.actions:
		expect(not paper.editor.get_global_rect().intersects(b.get_global_rect()),"Preserve note area beside "+str(b.get_meta("command")))
	for widget in [paper.editor,paper.journal_toggle]:
		var motion:=InputEventMouseMotion.new()
		motion.position=widget.get_global_rect().get_center()
		motion.global_position=motion.position
		motion.relative=Vector2(120,20)
		root.push_input(motion,true)
		await process_frame
	expect(paper.editor.has_focus(),"Hover never takes keyboard input away from the note")
	await click(paper.get_global_transform().affine_inverse()*paper.journal_toggle.get_global_rect().get_center())
	expect(paper.journal_toggle.has_focus(),"Click still selects the log button")
	var row:Control=paper.journal_rows.get_child(3)
	paper.journal_scroll.scroll_vertical=roundi(row.position.y+row.size.y*.86)
	await process_frame
	var older:=paper.journal_place()
	voices.append({"at":"00:09","who":"Medic 3","words":"I can see a school bus."})
	paper.refresh_log()
	for i in 5: await process_frame
	var updated:=paper.journal_place()
	expect(older.has("entry") and older.entry==updated.get("entry") and older.offset==updated.get("offset"),"A new voice leaves older testimony in place")
	paper.journal_zoom(-14)
	for i in 5: await process_frame
	expect(paper.journal_place().get("entry")==older.get("entry"),"Shrinking type does not jump to another speaker")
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
		await check_journal()
	await check_drift()
	paper.queue_free()
	hud.queue_free()
	await process_frame
	print("Paper aiming • ",checks," checks, ",failed," failures.")
	quit(1 if failed else 0)
