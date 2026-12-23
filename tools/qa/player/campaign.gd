extends "play.gd"
## Walk the extended shift with the same inputs as the demo. No replacement
## scene, direct command calls, edited save, synthetic signal or time warp.
const CONTROLS := {
	"manual": Vector3(3.51,1.04,1.99),
	"patch": Vector3(4.466,1.46,6.01),
	"telemetry": Vector3(2.18,1.148,4.671)
}
const PAGES := ["roster","routes","gates","pairs","inquest","relief"]
const CAMERAS := ["SPUR","DAM","GRANGE","TOWER"]
var operations: Array[String] = []

func default_controls() -> bool:
	return "--physical" in OS.get_cmdline_user_args()

func enter_extended() -> bool:
	save_prefix="campaign_"
	if not await select_action("campaign_menu"): return false
	if not check(game.menu.active=="campaign","Open the extended shift selector"): return false
	if not await select_action("campaign_new"): return false
	await frames(65)
	if not check(game.mode=="play" and game.shift.state.get("campaign",false),"Begin extended shift from title"): return false
	game.station.action_requested.connect(func(id): operations.append(id))
	game.desk.action_requested.connect(func(id): operations.append(id))
	return check(game.shift.state.chapter==1 and game.record.read("manual").is_empty(),"No demo save on first night")

func work_at(id: String) -> bool:
	await glance(CONTROLS[id]-game.player.camera.global_position)
	if not check(game.player.target==id,"Can aim at "+id): return false
	await use()
	await frames(18)
	return check(game.modal==("roster" if id=="manual" else id),"Operate "+id)

func switch_page(forward: bool, letter: bool=false) -> void:
	if pad:
		await press(JOY_BUTTON_DPAD_RIGHT if forward else JOY_BUTTON_DPAD_LEFT)
	elif letter:
		await tap(KEY_X if forward else KEY_Q)
	else:
		await tap(KEY_RIGHT if forward else KEY_LEFT)

func binder() -> bool:
	print("Walk to the physical duty binder")
	if pad: await press(JOY_BUTTON_BACK)
	else: await tap(KEY_TAB)
	check(game.modal=="notes" and control("review|roster")==null,"Discover binder before using it from the log")
	await dismiss()
	if not await walk(2.31,1.87): return false
	if not await work_at("manual"): return false
	for i in PAGES.size():
		var id: String = PAGES[i]
		if not check(game.modal==id and game.documents.active==id,"Binder sheet "+id): return false
		check(game.documents.sheet.is_visible_in_tree() and game.documents.sheet.texture==load("res://art/"+id+".png"),"Displayed "+id)
		if pad: await press(JOY_BUTTON_Y)
		else: await tap(KEY_T)
		if not check(game.documents.reading and game.documents.reader.is_visible_in_tree(),"Read text for "+id): return false
		var text: Label = game.documents.reader.get_child(0).get_child(0)
		check(not text.text.is_empty() and text.text==game.documents.transcripts[id],"Full transcript for "+id)
		if id=="pairs":
			for _j in 5:
				if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
				else: await tap(KEY_EQUAL)
			if pad:
				axis(JOY_AXIS_RIGHT_Y,1)
				await frames(31)
				axis(JOY_AXIS_RIGHT_Y,0)
			else:
				for _j in 4:
					await click(game.documents.reader.get_global_rect().get_center(),MOUSE_BUTTON_WHEEL_DOWN)
			var pos: int = game.documents.reader.scroll_vertical
			check(pos>0,"Scroll switchboard instructions")
			await capture("binder-reader")
			await quicksave()
			await dismiss()
			await load_manual()
			if not check(game.modal==id and game.documents.active==id and game.documents.reading,"Restore open binder transcript"): return false
			check(game.documents.reader.scroll_vertical==pos,"Restore position in switchboard instructions")
		if pad: await press(JOY_BUTTON_Y)
		else: await tap(KEY_T)
		check(not game.documents.reading,"Return to "+id)
		if id in ["roster","routes","inquest"]: await capture("binder-"+id)
		await switch_page(true,i%2==0)
	check(game.modal=="roster","Binder wraps forward")
	await switch_page(false,true)
	check(game.modal=="relief","Binder wraps backward")
	await dismiss()
	if not check(game.modal=="","Put down binder"): return false
	if not await walk(0,1.24): return false
	if pad: await press(JOY_BUTTON_BACK)
	else: await tap(KEY_TAB)
	if not await select_action("review|roster"): return false
	check(game.modal=="relief","Log opens the last binder sheet")
	if pad:
		await switch_page(true)
	else:
		await choose("page|roster")
	check(game.modal=="roster","Review roster via log")
	await quicksave()
	await dismiss()
	if not check(game.modal=="notes","Putting down a log reference returns to notes"): return false
	await dismiss()
	await load_manual()
	check(game.modal=="roster","Restore a sheet accessed via notes")
	await dismiss()
	check(game.modal=="notes","Restore reference back to notes")
	await dismiss()
	return check(game.modal=="","Close reference log")

func standby() -> bool:
	if not await interact("crt"): return false
	if control("act|advance"):
		if not await select_action("act|advance"): return false
	else:
		if not await select_action("act|skip_request"): return false
		if not check(game.shift.state.skip,"Confirm unresolved calls before waiting"): return false
		if not await select_action("act|skip_accept"): return false
	return check(game.modal=="","Standby returns to the desk")

func chapter_two() -> bool:
	print("Use terminal standby through the chapter handover")
	for _i in 12:
		if game.shift.state.chapter==2: break
		if not await standby(): return false
		await frames(20)
	if not check(game.shift.state.chapter==2,"Field control transferred at chapter two"): return false
	check(game.shift.state.bus_result=="lost","Waiting has consequences")
	await capture("chapter-two")
	return true

func field_feeds() -> bool:
	print("Test the remote cameras")
	if not await interact("crt"): return false
	if not await select_action("act|remote"): return false
	for i in CAMERAS.size():
		if i:
			if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
			elif i==2:
				# The radio is still live while the player switches to the shelter.
				var caption: Control = game.hud.caption_bg
				check(caption.is_visible_in_tree(),"Live speech during mouse camera switch")
				check(not caption.get_global_rect().intersects(control("view|2").get_global_rect()),"Caption leaves camera buttons exposed")
				await choose("view|2")
			else: await tap(KEY_1+i)
		await frames(23)
		var title: String = CAMERAS[i]
		if not check(game.feed.remote and game.feed.visible and game.feed.channel==i,"Remote feed "+title): return false
		check(game.feed.camera_name.text.contains(title),"Identify camera "+title)
		check(game.feed.description.visible and not game.feed.description.text.is_empty(),"Nonvisual description "+title)
		check(game.shift.state.feed==i+1,"Camera seen by chapter "+title)
		await capture("link-"+title.to_lower())
	await quicksave()
	await dismiss()
	await load_manual()
	if not check(game.feed.remote and game.feed.channel==3 and game.feed.visible,"Restore tower feed"): return false
	check(focus()=="view|3","Restore camera focus")
	if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
	else: await tap(KEY_1)
	check(game.feed.channel==0,"Return to camera one")
	await dismiss()
	check(game.modal=="crt","Remote exit to CRT")
	await dismiss()
	return check(game.modal=="" and game.player.camera.current,"Return to the station")

## The door is found half closed once, after work at the board. From then on
## its leaf stands in the straight line between the hall and the opening.
func lane() -> float:
	return 5.35 if game.director.memory.has("ajar") else 5.63

func enter_line_room() -> bool:
	return await walk(0,lane()) and await walk(2.18,lane()) and await walk(2.18,6.08)

func leave_line_room() -> bool:
	return await walk(2.18,lane()) and await walk(0,lane()) and await walk(0,1.24)

func gate_key(index: int) -> void:
	var panel = game.desk._telemetry
	await click(panel._camera.unproject_position(panel._keys[index].global_position))

func spillway(locked: bool) -> bool:
	print("Test spillway control ", "before" if locked else "after", " transfer")
	if not await work_at("telemetry"): return false
	var panel = game.desk._telemetry
	check(panel._focused and panel._camera.current,"Use spillway panel camera")
	if pad: await press(JOY_BUTTON_DPAD_RIGHT)
	else: await tap(KEY_2)
	check(panel._choice==1 and game.shift.state.panel.gate==0,"Choose north before committing")
	await use()
	if locked:
		check(game.shift.state.panel.gate==0 and panel._notice.contains("LOCKED"),"Before transfer the selector is locked")
	else:
		check(game.shift.state.panel.gate==1 and operations.count("telemetry:1")==1,"Commit north once")
		await frames(18)
		await capture("north")
		await quicksave()
		if pad: await press(JOY_BUTTON_DPAD_RIGHT)
		else: await gate_key(2)
		check(panel._choice==2,"Choose mill")
		if pad: await use()
		else: await gate_key(4)
		check(game.shift.state.panel.gate==2,"Commit mill")
		await dismiss()
		await load_manual()
		panel=game.desk._telemetry
		if not check(game.modal=="telemetry" and panel._focused and panel._camera.current,"Restore active spillway view"): return false
		check(game.shift.state.panel.gate==1 and panel._choice==1,"Restore last committed route")
		if pad:
			axis(JOY_AXIS_LEFT_X,-1)
			await frames(4)
			axis(JOY_AXIS_LEFT_X,0)
		else:
			await tap(KEY_KP_1)
		await use()
		check(game.shift.state.panel.gate==0,"Set hold after restoring")
	await dismiss()
	await frames(14)
	return check(game.modal=="" and game.player.camera.current,"Leave spillway panel")

func board_down(count: int) -> void:
	for _i in count:
		if pad: await press(JOY_BUTTON_DPAD_DOWN)
		else: await tap(KEY_DOWN)

func board_click(x: float, row: int) -> void:
	var panel = game.station.service.panel
	var location: Vector3 = panel.to_global(Vector3(x,.255-row*.113,.045))
	await click(game.player.camera.unproject_position(location))

func wire() -> bool:
	print("Patch emergency lines")
	if not await walk(3.22,5.91): return false
	if not await work_at("patch"): return false
	var panel = game.station.service.panel
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	check("test:1" in operations,"Test the dam line")
	await use()
	check(panel._preview.visible,"Lift first lead")
	await board_down(2)
	await use()
	if not check(game.shift.state.patch[0]==3,"Dam to tower"): return false
	check(panel._cables[0].visible and panel._numbers[2].text=="01","Lit destination matches cable")
	await capture("patched")
	await quicksave()
	await dismiss()
	await load_manual()
	if not check(game.modal=="patch" and game.shift.state.patch[0]==3,"Restore routed patch panel"): return false
	panel=game.station.service.panel
	check(panel._cables[0].visible and panel._numbers[2].text=="01","Cable geometry restored")
	if pad:
		await board_down(4)
		await use()
		await navigate(JOY_BUTTON_DPAD_UP,2)
		await use()
	else:
		await board_click(-.52,4)
		await board_click(.61,2)
	check(game.shift.state.patch[4]==3 and game.shift.state.patch[0]==0,"Desk replaces dam to tower")
	check(panel._numbers[2].text=="05" and not panel._cables[0].visible,"Displaced cable released")
	if pad:
		await press(JOY_BUTTON_DPAD_LEFT)
		await board_down(2)
		await press(JOY_BUTTON_X)
	else:
		await board_click(-.765,4)
	check(game.shift.state.patch[4]==0 and operations.count("unplug:5")==1,"Cut the desk wire once")
	await dismiss()
	await frames(18)
	if not check(game.modal=="" and game.player.camera.current,"Leave the patch panel"): return false
	return await walk(2.18,6.08)

func grange() -> bool:
	print("Read the shelter plan and direct the Grange evacuation")
	if game.shift.time<2475:
		if not await standby(): return false
	if not check(game.shift.ringing=="red","Grange line ringing"): return false
	if not await answer_red("grange"): return false
	if not await dial("4170"): return false
	if not await select_action("act|order:grange:count"): return false
	if not await select_action("act|order:grange:yard"): return false
	check(game.shift.state.orders.get("grange",{}).get("id")=="yard","Maris sent everyone into the pens")
	check(game.shift.state.records.grange=="c2_grange_safe","Changed shelter recording")
	await quicksave()
	await dismiss()
	await load_manual()
	check(game.items.number=="4170" and game.modal=="call" and game.shift.state.records.grange=="c2_grange_safe","Recover live chapter two conversation")
	await dismiss()
	return check(game.record.read("manual").is_empty() and game.record.read("auto").is_empty(),"Campaign left the demo slots untouched")

func quit_to_title() -> bool:
	if pad: await press(JOY_BUTTON_START)
	else: await tap(KEY_P)
	if not await select_action("title"): return false
	return check(game.mode=="title" and game.menu.active=="title","End shift at title screen")

func save_isolation() -> bool:
	print("Switch profiles, then resume the longer shift")
	if not await quit_to_title(): return false
	if not await select_action("new"): return false
	await frames(24)
	if not check(game.mode=="play" and not game.shift.state.get("campaign",false),"Begin demo without replacing campaign"): return false
	check(game.shift.time<30 and game.items.receiver.is_empty(),"Demo starts from handover")
	check(game.desk._telemetry==null and game.player.camera.current,"Campaign equipment removed for demo")
	save_prefix=""
	await quicksave()
	if not await quit_to_title(): return false
	if not await select_action("campaign_menu"): return false
	if not check(control("campaign_continue")!=null,"Extended shift still has a save"): return false
	if not await select_action("campaign_continue"): return false
	save_prefix="campaign_"
	if not check(game.mode=="play" and game.shift.state.get("chapter")==2,"Continue at chapter two"): return false
	check(game.shift.state.records.get("grange")=="c2_grange_safe","Retain shelter evacuation across profiles")
	check(game.desk._telemetry!=null and game.player.camera.current,"Restore line room and player")
	await load_manual()
	check(game.items.number=="4170" and game.modal=="call","Campaign manual slot survives demo save")
	await dismiss()
	if not await quit_to_title(): return false
	if not await select_action("continue"): return false
	return check(game.mode=="play" and not game.shift.state.get("campaign",false) and game.shift.time<35,"Continue the short shift independently")

func exercise_scene() -> void:
	var ok := await enter_extended()
	if ok: ok = await binder()
	if ok: ok = await enter_line_room()
	if ok: ok = await spillway(true)
	if ok: ok = await leave_line_room()
	if ok: ok = await chapter_two()
	if ok: ok = await field_feeds()
	if ok: ok = await enter_line_room()
	if ok: ok = await spillway(false)
	if ok: ok = await wire()
	if ok: ok = await leave_line_room()
	if ok: ok = await grange()
	if ok: ok = await save_isolation()
	check(ok,"Complete campaign equipment checks")
