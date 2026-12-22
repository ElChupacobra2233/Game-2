extends SceneTree
## Host coverage for both endings of the short shift's time-card event and
## integrated access to every object used by the optional garment claim.
var game
var checks:=0
var failed:=0
var impacts:=0
var slips:=0
var render:=DisplayServer.get_name()!="headless"
var target:=ProjectSettings.globalize_path("res://../build/records")

func _init()->void: call_deferred("run")

func check(yes:bool,msg:String)->void:
	checks+=1
	if not yes:
		failed+=1
		push_error(msg)

func capture(id:String)->void:
	game.hud.alert_timer=0
	game._process(.01)
	if not render: return
	for _i in 5: await process_frame
	RenderingServer.force_draw(true)
	check(root.get_texture().get_image().save_png(target.path_join(id+".png"))==OK,id)
	print("Saved ",id)

func press(k:int)->void:
	for down in [true,false]:
		var action:=InputEventKey.new()
		action.keycode=k
		action.pressed=down
		root.push_input(action,true)

func pad(key:JoyButton)->void:
	for down in [true,false]:
		var event:=InputEventJoypadButton.new()
		event.button_index=key
		event.pressed=down
		root.push_input(event,true)

func stick(axis:JoyAxis,value:float)->void:
	var event:=InputEventJoypadMotion.new()
	event.axis=axis
	event.axis_value=value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func read_card()->void:
	var doc=game.documents
	var id:String=doc.active
	for i in 8: pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(is_equal_approx(doc.zoom_factor,4.2),id+" maximum paper size")
	var from:Vector2=doc.sheet.position
	stick(JOY_AXIS_RIGHT_X,1.)
	stick(JOY_AXIS_RIGHT_Y,1.)
	for i in 6: await process_frame
	stick(JOY_AXIS_RIGHT_X,0.)
	stick(JOY_AXIS_RIGHT_Y,0.)
	check(doc.sheet.position.x<from.x and doc.sheet.position.y<from.y,id+" pans in both axes")
	pad(JOY_BUTTON_Y)
	for i in 8: pad(JOY_BUTTON_RIGHT_SHOULDER)
	for i in 4: await process_frame
	check(doc.reading and doc.transcript_scale==36,id+" maximum transcript size")
	var bar:VScrollBar=doc.reader.get_v_scroll_bar()
	check(bar.max_value>bar.page,id+" has text below the fold")
	stick(JOY_AXIS_RIGHT_Y,1.)
	for i in 40: await process_frame
	stick(JOY_AXIS_RIGHT_Y,0.)
	check(doc.reader.scroll_vertical>0 and bar.value>=bar.max_value-bar.page-1.,id+" scrolls to final line")
	stick(JOY_AXIS_LEFT_Y,-1.)
	for i in 40: await process_frame
	stick(JOY_AXIS_LEFT_Y,0.)
	check(doc.reader.scroll_vertical==0,id+" scrolls back to header")
	pad(JOY_BUTTON_Y)

func card()->void:
	game.use("timecard")
	check(game.modal=="timecard","Time card opened")
	var document=game.documents
	var texture:Texture2D=document.sheet.texture
	check(absf(texture.get_size().aspect()-document.sheet.size.aspect())<.001,"Paper proportion")
	check(document.sheet.get_rect().get_center().is_equal_approx(Vector2(640,344.5)),"Centered")
	document.change_zoom(2.,Vector2(590,300))
	document.sheet.position=Vector2(1400,2000)
	document.confine()
	check(document.sheet.get_rect().encloses(document.rest),"Pan clipped to card")
	document.change_zoom(.5)
	check(document.sheet.get_rect().is_equal_approx(document.rest),"Recenter after zoom")

func frames(steps:int)->void:
	for index in steps:
		game._process(1./60.)
		await process_frame

func run()->void:
	DirAccess.make_dir_recursive_absolute(target)
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-timecard-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.station.punch_impact.connect(func(): impacts+=1)
	game.director.sound.connect(func(id): slips+=int(id=="slip"))
	game.begin()
	game.curtain=0
	game.set_process(false)
	card()
	check(game.documents.active=="timecard","No second entry before change")
	await capture("first_stamp")
	await read_card()
	game._close()
	game.shift.tick(1893)
	while game.shift.ringing=="red":
		var count:int=game.shift.state.read.size()
		game.use("red")
		game._close()
		if game.shift.state.read.size()==count: break
	game.dialogue.clear()
	game.use("breaker")
	game.dialogue.clear()
	# Tess rings out of the dark first. The room counts from the end of that.
	game._process(5.)
	check(game.shift.called_back=="relay" and game.shift.ringing=="red","Tess rings back")
	game._process(9.3)
	check(not game.director.memory.has("punched"),"The payroll clock holds still under a bell")
	game.use("red")
	game._close()
	game.dialogue.clear()
	# For somebody who sits still the night keeps the stamp. She has got up.
	game.player.get_up()
	game._process(8.9)
	check(not game.director.memory.has("punched"),"Room waits nine seconds")
	game._process(.12)
	check(game.director.memory.has("punched"),"Punch started")
	await frames(13)
	check(impacts==1 and game.station.timeclock._shown,"One synchronized impact")
	card()
	check(game.documents.active=="timecard_late" and game.profile.earned.has("PAYROLL"),"Second entry")
	await capture("second_stamp")
	await read_card()
	game._panel_command("card_copy|timecard")
	press(KEY_T)
	game._save("manual")
	game._load_slot("manual")
	check(game.documents.active=="timecard" and game.documents.reading,"Restore earlier transcript")
	game._panel_command("card_copy|timecard_late")
	check(game.documents.reading and game.documents.active=="timecard_late","Keep text on change")
	await capture("stamp_text")
	game._close()
	await frames(37)
	check(impacts==1,"Load does not stamp the card again")
	game.use("notes",false)
	check("timecard" in game._references(),"Retained copy")
	game._panel_command("review|timecard")
	check(game.documents.active=="timecard_late","Journal returns to last stamp")
	game._close()
	game._close()
	if game._campaign_ready():
		await coat()
	else:
		check(not game.ticket,"No campaign controls needed for the demo")
	for slot in ["auto","manual","casebook","settings","checkpoint","campaign_auto","campaign_manual","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting=true
	print("Timecard and coat ",checks," checks, ",failed," failures")
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failed>0))

func coat()->void:
	game.begin({},true)
	game.curtain=0.
	game.shift.tick(1975)
	game.dialogue.clear()
	var cloth=game.ticket
	check(not cloth.visible and not game.director.memory.has("punched"),"Fresh shift")
	game.use("ticket")
	check(game.modal=="ticket" and cloth.visible and cloth.origin=="ticket","Slicker peg")
	press(KEY_2)
	press(KEY_3)
	check(game.shift.state.coat.cuts==6,"Chosen corners")
	press(KEY_T)
	game._save("manual")
	game._load_slot("manual")
	check(game.modal=="ticket" and cloth.reading and game.shift.state.coat.cuts==6,"Save with cuts")
	press(KEY_T)
	cloth.send("coat:cut")
	check(game.shift.state.coat.stage=="cut","Tear off claim")
	press(KEY_ESCAPE)
	check(game.modal=="" and not cloth.visible,"Put down")
	game.shift.tick(10216.-game.shift.time)
	game.dialogue.clear()
	game._process(.1)
	check(game.shift.state.coat.stage=="floor" and game.director.memory.get("returned",false),"Slip at deadline during silence")
	check(game.shift.ringing=="red" and slips==0,"Paper never competes with the red line")
	game.use("ticket")
	check(cloth.visible,"Wet ticket")
	await capture("wet_return")
	cloth.send("coat:take")
	press(KEY_ESCAPE)
	game.use("drawer")
	check(game.modal=="ticket" and cloth.origin=="drawer" and game.items.drawer,"Find dry copy")
	cloth.send("coat:pair")
	check(game.shift.state.coat.stage=="paired","Pair copies")
	press(KEY_ESCAPE)
	game.use("window")
	check(cloth.origin=="window" and cloth.visible,"Backlight at window")
	cloth.send("ordinary")
	check(game.modal=="window" and not cloth.visible,"Window remains available")
	game._close()
	if game.shift.power:
		game.use("lamp")
		check(cloth.origin=="lamp" and cloth.visible,"Lamp backlight")
		cloth.send("ordinary")
		check(not game.items.lamp and game.modal=="","Normal switch still works")
		game.use("lamp")
		check(game.items.lamp and game.modal=="","Turn lamp on")
		game.use("lamp")
	else:
		game.use("window")
	press(KEY_A)
	press(KEY_S)
	var pos:Vector2=cloth.delta
	game._save("manual")
	game._load_slot("manual")
	check(cloth.delta==pos and game.modal=="ticket" and not cloth.dragging,"Restore in-progress alignment")
	await capture("watermark")
	cloth.send("coat:align:0:0")
	check(game.shift.state.coat.stage=="matched","Read impossible out time")
	press(KEY_ESCAPE)
	game._process(1.1)
	check(game.profile.earned.has("OVERCOAT") and slips==0,"One discovery, no duplicate movement")
	check(game.shift.state.coat.out==game.shift.state.coat.returned+540,"Nine minutes")
	for id in ["timecard","manual","archive","photo","directory","map"]:
		game.use(id)
		game._close()
	game._supplement("carbon")
	game._close()
	game.use("notes",false)
	check(game._references().size()==7,"All seven references")
	var editor:Rect2=game.documents.editor.get_global_rect()
	for b in game.documents.actions:
		if b.get_meta("command").begins_with("review|"):
			check(not editor.intersects(b.get_global_rect()),"Reference clears text field")
	await capture("seven_references")
	game._close()
