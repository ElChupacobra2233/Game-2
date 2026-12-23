extends SceneTree
## Drive the production scene through the input queue. Start with a private save folder,
## test resolution and flat keypad setting. Walking, decisions and loads use player inputs.
const Game = preload("res://main.tscn")
const ClosingReport = preload("res://tests/closing_report.gd")
const FREQUENCIES := ["155.7","154.3","162.4","150.9"]
const POINTS := {
	"crt": Vector3(-.474,.978,-.203), "red": Vector3(.314,.827,.349), "beige": Vector3(-.697,.815,-.055),
	"radio": Vector3(-.047,.823,-.149), "tape": Vector3(.278,.876,-.152), "directory": Vector3(-.987,.787,.214),
	"notes": Vector3(-.026,.771,.142), "photo": Vector3(1.084,.863,-.326), "lamp": Vector3(.485,1.112,-.149),
	"fan": Vector3(-1.143,1.022,-.258), "drawer": Vector3(.98,.59,.52), "clock": Vector3(1.528,1.703,-1.60),
	"map": Vector3(3.61,1.60,.4), "breaker": Vector3(3.57,1.4,2.64), "switch": Vector3(-1.2,1.30,3.88),
	"cabinet": Vector3(2.21,1.03,3.3), "archive": Vector3(2.86,1.03,3.3),
	"door": Vector3(0,1.02,7.92), "peephole": Vector3(0,1.54,7.92), "window": Vector3(-3.7,1.5,1.05)
}
## What people say when they ring the desk back on the beige phone.
const THANKS := {"2174":"cal_aftermath","0188":"booth","0009":"exchange_grief"}
var game
var rang_back: Array[String] = []
var save_prefix := ""
var checks := 0
var failures := 0
var captures := ""
var verbose := false
var pad := false
var native_pointer := false
var steps := 0
var sent := 0

func _init() -> void:
	run.call_deferred()

func state() -> String:
	return "%s/%s/%s  %s  at %s  ray=%s  focus=%s" % [game.mode,game.menu.active,game.modal,game.clock_text(),game.player.position,game.player.target,focus()]

func check(ok: bool, title: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", title, "   ", state())
	elif verbose:
		print("ok   ", title)
	return ok

func focus() -> String:
	var node := root.gui_get_focus_owner()
	if node == null: return "(none)"
	return node.get_meta("command",node.get_class())

func frames(n: int = 2) -> void:
	for _i in n:
		await process_frame

func send(event: InputEvent) -> void:
	sent += 1
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func key(code: Key, pressed: bool, letter: int = 0) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.unicode = letter
	e.pressed = pressed
	send(e)

func tap(code: Key, letter: int = 0) -> void:
	key(code,true,letter)
	await frames(1)
	key(code,false,letter)
	await frames(2)

func type_text(text: String) -> void:
	for letter in text:
		await tap(letter.to_upper().unicode_at(0),letter.unicode_at(0))

func button(code: JoyButton, pressed: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = code
	e.pressed = pressed
	e.pressure = 1.0 if pressed else 0.0
	send(e)

func press(code: JoyButton) -> void:
	button(code,true)
	await frames(1)
	button(code,false)
	await frames(2)

func axis(code: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = code
	e.axis_value = value
	send(e)

func motion(pos: Vector2, delta: Vector2 = Vector2.ZERO, mask: int = 0) -> void:
	var e := InputEventMouseMotion.new()
	e.position = root.get_final_transform() * pos
	e.global_position = e.position
	e.relative = root.get_final_transform().basis_xform(delta)
	e.screen_relative = e.relative
	if native_pointer and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:
		DisplayServer.warp_mouse(e.position)
	e.button_mask = mask
	send(e)

func mouse_look(pixels: Vector2) -> void:
	# A captured camera stroke is measured in screen pixels. The general
	# motion helper takes canvas coordinates for dragging documents.
	var delta := root.get_final_transform().affine_inverse().basis_xform(pixels)
	motion(root.get_visible_rect().get_center(),delta)

func mouse(pos: Vector2, code: MouseButton, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = code
	e.position = root.get_final_transform() * pos
	e.global_position = e.position
	e.pressed = pressed
	e.button_mask = (1 << (code-1)) if pressed else 0
	send(e)

func click(pos: Vector2, code: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	motion(pos)
	await frames(1)
	mouse(pos,code,true)
	await frames(1)
	mouse(pos,code,false)
	await frames(2)

func control(command: String) -> Button:
	for panel in [game.menu,game.documents,game.console,game.feed]:
		if not panel.visible: continue
		for b in panel.actions:
			if b.get_meta("command","") == command and b.is_visible_in_tree():
				return b
	return null

func choose(command: String) -> void:
	var b := control(command)
	if check(b != null, "Clickable "+command):
		await click(b.get_global_rect().get_center())

func navigate(code: JoyButton, count: int = 1) -> void:
	for _i in count:
		await press(code)

func activate(command: String) -> bool:
	if not check(focus() == command, "Focus reaches "+command):
		return false
	await press(JOY_BUTTON_A)
	return true

func use() -> void:
	if pad: await press(JOY_BUTTON_A)
	else: await tap(KEY_E)

func dismiss() -> void:
	if pad: await press(JOY_BUTTON_B)
	else: await tap(KEY_ESCAPE)

func glance(dir: Vector3) -> void:
	# Aim with observed angular error. Use physical relative mouse events or a
	# closed-loop stick movement, never set a transform or a raycast target.
	var yaw := atan2(-dir.x,-dir.z)
	var pitch := atan2(dir.y,Vector2(dir.x,dir.z).length())
	for _i in (155 if pad else 8):
		var err := Vector2(wrapf(game.player.rotation.y-yaw,-PI,PI),game.player.pitch-pitch)
		if game.prefs.invert: err.y *= -1.0
		if err.length() < (0.023 if pad else 0.003):
			break
		if pad:
			axis(JOY_AXIS_RIGHT_X,clampf(err.x*17,-1,1))
			axis(JOY_AXIS_RIGHT_Y,clampf(err.y*17,-1,1))
			await frames(1)
		else:
			var factor: float = game.player.sensitivity * .00175 * game.player.camera.fov / 63.0
			mouse_look((err/factor).limit_length(380.0))
			await frames(1)
	if pad:
		axis(JOY_AXIS_RIGHT_X,0)
		axis(JOY_AXIS_RIGHT_Y,0)
	await frames(3)

func look_at_object(id: String) -> bool:
	await glance(POINTS[id]-game.player.camera.global_position)
	return check(game.player.target == id, "Can aim at "+id)

func interact(id: String) -> bool:
	if not await look_at_object(id): return false
	await use()
	return true

func walk(x: float, z: float) -> bool:
	var goal := Vector3(x,game.player.position.y,z)
	await glance(goal-game.player.position)
	if pad: axis(JOY_AXIS_LEFT_Y,-1)
	else: key(KEY_W,true)
	var distance := 100.0
	for _i in 255:
		await frames(1)
		var current := goal.distance_to(game.player.position)
		if current < .14 or current > distance+.003:
			break
		distance = current
	if pad: axis(JOY_AXIS_LEFT_Y,0)
	else: key(KEY_W,false)
	await frames(14)
	return check(game.player.position.distance_to(goal) < .155, "Walk to (%.2f, %.2f)" % [x,z])

func capture(id: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless":
		return
	await frames(2)
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	var result := root.get_texture().get_image()
	check(result != null and result.save_png(captures.path_join(id+".png")) == OK, "Capture "+id)

func keyboard_menus() -> bool:
	check(focus()=="new","Default title action")
	await tap(KEY_DOWN)
	check(focus()=="settings","Arrow down to settings")
	await tap(KEY_ENTER)
	if not check(game.menu.active=="settings", "Enter opens settings"): return false
	await tap(KEY_RIGHT)
	check(game.prefs.master > .86,"Master volume keyboard adjustment")
	await tap(KEY_DOWN)
	await tap(KEY_LEFT)
	check(game.prefs.speech < 1,"Speech volume keyboard adjustment")
	await capture("settings")
	await choose("defaults")
	check(game.prefs.master == .86 and game.prefs.speech == 1,"Defaults via mouse")
	await choose("tab|3")
	if not check(game.menu.category==3,"Open accessibility controls"): return false
	await choose("toggle|physical")
	check(game.prefs.physical,"Physical desk controls")
	await choose("toggle|physical")
	check(not game.prefs.physical,"Return to larger desk controls")
	await choose("tab|4")
	await choose("bind|light")
	if not check(game.menu.capture_key=="light","Start keyboard binding"): return false
	await tap(KEY_R)
	check(game.prefs.keys_map.light==KEY_R and game.prefs.keys_map.turn==KEY_F,"Swap occupied key")
	await choose("defaults")
	check(game.prefs.keys_map.light==KEY_F and game.prefs.keys_map.turn==KEY_R,"Restore keyboard layout")
	await tap(KEY_Q)
	check(game.menu.category==3,"Previous section with Q")
	await choose("back")
	if not check(game.menu.active=="title","Mouse returns to menu"): return false
	await choose("help")
	check(game.menu.active=="help","Controls")
	await tap(KEY_ESCAPE)
	await choose("credits")
	check(game.menu.active=="credits","Credits")
	await tap(KEY_ESCAPE)
	await choose("new")
	if not check(game.mode=="play","Click new game"): return false
	await frames(65)
	return true

func keyboard_basics() -> void:
	print("Keyboard movement and optics")
	await capture("start")
	check(game.player.seated and game.player.camera.global_position.distance_to(game.player.View.EYE)<.004,"Start at the desk")
	await tap(KEY_C)
	await frames(45)
	check(not game.player.seated and game.player.seat_blend==0.,"Stand using C")
	var center := root.get_visible_rect().get_center()
	mouse(center,MOUSE_BUTTON_RIGHT,true)
	await frames(15)
	check(game.player.camera.fov < 48,"Right mouse zooms")
	mouse(center,MOUSE_BUTTON_RIGHT,false)
	await frames(22)
	check(game.player.camera.fov > 60,"Right mouse release")
	key(KEY_CTRL,true)
	await frames(18)
	check(game.player.crouch and game.player.head.position.y < 1.15,"Ctrl lowers eye")
	key(KEY_CTRL,false)
	await frames(30)
	await tap(KEY_F)
	check(game.player.torch.visible,"Flashlight keyboard on")
	await tap(KEY_F)
	key(KEY_W,true)
	await frames(52)
	key(KEY_W,false)
	await frames(12)
	check(game.player.position.z > .75 and game.player.position.z < .8,"Desk blocks forward walking")
	key(KEY_S,true)
	await frames(15)
	key(KEY_S,false)
	await frames(15)
	check(absf(game.player.position.z-1.24)<.06,"Back away from desk")
	key(KEY_D,true)
	await frames(30)
	key(KEY_D,false)
	await frames(15)
	check(game.player.position.x > .87,"Strafe right")
	if await interact("drawer"):
		check(game.items.drawer,"Open desk drawer")
		await frames(32)
		await glance(Vector3(.98,.6,.78)-game.player.camera.global_position)
		await use()
		check(not game.items.drawer,"Shut desk drawer")
	key(KEY_A,true)
	await frames(30)
	key(KEY_A,false)
	await frames(15)
	check(absf(game.player.position.x)<.05,"Strafe back")
	for target in ["lamp","fan"]:
		if await interact(target):
			check(not game.items[target],"Switch off "+target)
			await use()
			check(game.items[target],"Switch on "+target)
	await interact("clock")
	check(game.hud.alert_timer > 0 and game.hud.alert.text.contains("NOV"),"Wall clock time")
	await interact("photo")
	if check(game.modal=="photo","Photograph in hand"):
		await tap(KEY_EQUAL)
		check(game.documents.zoom_factor>1,"Photo zoom via key")
		await tap(KEY_E)
	await interact("notes")
	if check(game.modal=="notes","Notes editor opens"):
		await type_text("pine rest 6")
		check(game.items.notes == "pine rest 6","Text accepts movement, pause and use letters")
		check(game.mode=="play","Typing p does not pause")
		await capture("notes")
		await dismiss()
	await tap(KEY_TAB)
	check(game.modal=="notes" and game.documents.editor.text=="pine rest 6","Reopen shift notes")
	await tap(KEY_TAB)
	check(game.modal=="","Tab closes notes")

func pad_menus() -> bool:
	print("Controller menu focus")
	check(focus()=="new","Default title command")
	axis(JOY_AXIS_LEFT_Y,1)
	await frames(5)
	axis(JOY_AXIS_LEFT_Y,0)
	await frames(5)
	check(focus()=="settings","Left stick navigates title")
	await press(JOY_BUTTON_DPAD_UP)
	check(focus()=="new","D-pad returns from stick navigation")
	await press(JOY_BUTTON_DPAD_DOWN)
	if not await activate("settings"): return false
	if not check(game.menu.active=="settings","Controller accepted settings"): return false
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(game.prefs.master > .86,"D-pad adjusts master volume")
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_LEFT)
	check(game.prefs.speech < 1,"D-pad adjusts speech volume")
	await navigate(JOY_BUTTON_DPAD_DOWN,game.menu.ROWS[0].size()-2)
	var old_size: int = game.prefs.caption_size
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(game.prefs.caption_size==old_size+1,"D-pad increases captions")
	await press(JOY_BUTTON_DPAD_LEFT)
	for page in [1,2,3,4]:
		await press(JOY_BUTTON_RIGHT_SHOULDER)
		if not check(page==game.menu.category,"Right shoulder to section %d"%page): return false
		var rows:Array=game.menu.ROWS[page]
		for i in rows.size():
			if i>0: await press(JOY_BUTTON_DPAD_DOWN)
			var row:Array=rows[i]
			var id:String=row[0]
			if not check(root.gui_get_focus_owner()==game.menu.widgets[id],"D-pad to "+id): break
			if id in ["subtitles","invert","guide","flash_reduce","stay","contrast","physical","pace"]:
				var was: bool = game.prefs[id]
				await press(JOY_BUTTON_A)
				check(game.prefs[id]!=was,"Toggle "+id)
				await press(JOY_BUTTON_A)
				check(game.prefs[id]==was,"Reset "+id)
		if page==3: await capture("controller-settings")
	await press(JOY_BUTTON_A)
	if not check(game.menu.capture_key=="forward","Keyboard assignment prompt"): return false
	await press(JOY_BUTTON_B)
	check(game.menu.capture_key=="" and game.menu.active=="settings","Cancel assignment without leaving settings")
	await press(JOY_BUTTON_LEFT_SHOULDER)
	check(game.menu.category==3,"Switch back with left shoulder")
	await dismiss()
	check(game.menu.active=="title","Pad backs out of settings")
	await navigate(JOY_BUTTON_DPAD_DOWN,2)
	await activate("help")
	check(game.menu.active=="help","Pad opens controls")
	await dismiss()
	if not await activate("new"): return false
	await frames(65)
	if not check(game.mode=="play","Controller started shift"): return false
	await press(JOY_BUTTON_Y)
	check(game.player.torch.visible,"Controller flashlight")
	check(game.player.seated,"Start seated on controller")
	await press(JOY_BUTTON_DPAD_DOWN)
	await frames(45)
	check(not game.player.seated and game.player.seat_blend==0.,"Stand using D-pad")
	await press(JOY_BUTTON_Y)
	axis(JOY_AXIS_TRIGGER_LEFT,1.0)
	await frames(25)
	check(game.player.camera.fov < 48,"Trigger zoom")
	axis(JOY_AXIS_TRIGGER_LEFT,0.0)
	await frames(25)
	check(game.player.camera.fov > 60,"Trigger release")
	button(JOY_BUTTON_LEFT_STICK,true)
	await frames(20)
	check(game.player.crouch,"Stick crouch")
	button(JOY_BUTTON_LEFT_STICK,false)
	await frames(25)
	await press(JOY_BUTTON_BACK)
	check(game.modal=="notes","View opens log")
	await press(JOY_BUTTON_START)
	await press(JOY_BUTTON_START)
	check(focus()=="close","Restore log focus after pause")
	await press(JOY_BUTTON_BACK)
	check(game.modal=="","View closes log")
	await press(JOY_BUTTON_START)
	check(game.mode=="pause","Start pauses")
	var paused_time: float = game.shift.time
	await frames(40)
	check(paused_time==game.shift.time,"Pause freezes simulated time")
	await press(JOY_BUTTON_START)
	return check(game.mode=="play","Start resumes")

func inspect_transcript() -> void:
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	if not check(game.documents.reading and game.documents.reader.is_visible_in_tree(),"Read plain-text map"): return
	var initial: int = game.documents.transcript_scale
	for _i in 4:
		if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
		else: await tap(KEY_EQUAL)
	check(game.documents.transcript_scale==initial+8,"Increase document type size")
	if pad:
		axis(JOY_AXIS_RIGHT_Y,1)
		await frames(33)
		axis(JOY_AXIS_RIGHT_Y,0)
	else:
		for _i in 3: await click(game.documents.reader.get_global_rect().get_center(),MOUSE_BUTTON_WHEEL_DOWN)
	check(game.documents.reader.scroll_vertical>0,"Scroll accessible map")
	if await select_action("pin|Quarry"):
		check(game.items.markers.size()==1 and game.shift.state.pin=="Quarry","Pin Quarry via transcript")
		await capture("transcript")
		var scroll: int = game.documents.reader.scroll_vertical
		await quicksave()
		check(focus() in ["read","pin|Quarry"],"Return focus to transcript after save")
		await dismiss()
		await load_manual()
		check(game.documents.reading and game.documents.reader.visible and game.shift.state.pin=="Quarry","Restore readable map and marker")
		check(game.documents.reader.scroll_vertical==scroll,"Restore scroll position")
		await select_action("pin|Quarry")
		check(game.items.markers.is_empty(),"Lift transcript pin")
	for _i in 4:
		if pad: await press(JOY_BUTTON_LEFT_SHOULDER)
		else: await tap(KEY_MINUS)
	check(game.documents.transcript_scale==initial,"Decrease document type size")
	if pad: await press(JOY_BUTTON_Y)
	else: await choose("read")
	check(not game.documents.reading and game.documents.sheet.is_visible_in_tree(),"Return to paper")

func steer_pin(uv: Vector2) -> bool:
	var goal: Vector2 = game.documents.sheet.position + game.documents.sheet.size * uv
	for _i in 150:
		var delta: Vector2 = goal - game.documents.cursor
		if delta.length() < 5.0: break
		axis(JOY_AXIS_LEFT_X,clampf(delta.x/25,-1,1))
		axis(JOY_AXIS_LEFT_Y,clampf(delta.y/25,-1,1))
		await frames(1)
	axis(JOY_AXIS_LEFT_X,0)
	axis(JOY_AXIS_LEFT_Y,0)
	await frames(2)
	var panel = game.documents
	var aim: Node2D = panel.reticle
	if not check(is_instance_valid(aim) and aim.is_visible_in_tree(),"Show the gamepad ring on "+panel.active): return false
	if not check(aim.get_parent()==panel.sheet.get_parent() and aim.get_index()>panel.sheet.get_index(),"Draw above the print and every pin"): return false
	var point: Vector2 = panel.get_global_transform_with_canvas()*panel.cursor
	if not check(aim.get_global_transform_with_canvas().origin.distance_to(point)<.1 and panel.aperture.get_global_rect().has_point(point),"Visible ring tracks the pin position"): return false
	return check(game.documents.cursor.distance_to(goal)<12,"Move the marker cursor to a landmark")

func mark_paper(uv: Vector2) -> bool:
	if pad:
		if not await steer_pin(uv): return false
		await use()
	else:
		var paper: Rect2 = game.documents.sheet.get_global_rect()
		await click(paper.position+paper.size*uv)
		if not check(not game.documents.reticle.is_visible_in_tree(),"Use only the mouse cursor when clicking a print"): return false
	return true

func inspect_map() -> void:
	if not await interact("map"): return
	if not check(game.modal=="map","Map opens from station"): return
	await capture("map")
	await inspect_transcript()
	if pad:
		await press(JOY_BUTTON_RIGHT_SHOULDER)
		check(game.documents.zoom_factor > 1.0,"Right bumper zooms map")
		var before: Vector2 = game.documents.sheet.position
		axis(JOY_AXIS_RIGHT_X,1)
		await frames(6)
		axis(JOY_AXIS_RIGHT_X,0)
		check(game.documents.sheet.position.x < before.x,"Map pans with right stick")
		await press(JOY_BUTTON_LEFT_SHOULDER)
		if not await steer_pin(Vector2(.64,.38)): return
		await use()
	else:
		var paper: Rect2 = game.documents.sheet.get_global_rect()
		var point: Vector2 = paper.position + paper.size * Vector2(.64,.38)
		await click(point,MOUSE_BUTTON_WHEEL_UP)
		check(game.documents.zoom_factor > 1.0,"Scroll wheel zoom")
		var before: Vector2 = game.documents.sheet.position
		mouse(point,MOUSE_BUTTON_LEFT,true)
		await frames()
		var drag := Vector2(-38,-25)
		motion(point + drag,drag,MOUSE_BUTTON_MASK_LEFT)
		await frames()
		mouse(point + drag,MOUSE_BUTTON_LEFT,false)
		await frames()
		check(game.documents.sheet.position.distance_to(before)>25,"Drag pans map")
		check(game.items.markers.is_empty(),"Dragging does not pin")
		paper = game.documents.sheet.get_global_rect()
		await click(paper.position+paper.size*Vector2(.64,.38))
	check(game.items.markers.size()==1 and game.shift.state.pin=="Pine","Pine Rest pin")
	await capture("pin")
	var pan: Vector2 = game.documents.sheet.position
	var zoom: float = game.documents.zoom_factor
	await quicksave()
	await dismiss()
	await load_manual()
	check(game.modal=="map" and game.documents.zoom_factor==zoom and game.documents.sheet.position.is_equal_approx(pan),"Restore physical map camera")
	check(game.items.markers.size()==1 and game.shift.state.pin=="Pine","Restore Pine marker")
	await dismiss()
	check(game.modal=="","Map closed")

func clock_card(late: bool) -> bool:
	var id := "timecard_late" if late else "timecard"
	await glance(Vector3(.82,1.438,6.98)-game.player.camera.global_position)
	if not check(game.player.target=="timecard","Reach the hall recorder"): return false
	await frames(20)
	await use()
	await frames(19)
	if not check(game.documents.active==id,"Examine "+id): return false
	var paper: Rect2 = game.documents.sheet.get_global_rect()
	check(absf(paper.size.x/paper.size.y-2./3.)<.006,"Preserve the portrait card proportions")
	await capture(id)
	if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
	else: await click(paper.get_center(),MOUSE_BUTTON_WHEEL_UP)
	check(game.documents.zoom_factor>1 and game.documents.sheet.get_global_rect().has_point(paper.get_center()),"Zoom toward the card in the rack")
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	if not check(game.documents.reading,"Read the time punch in plain text"): return false
	var words: String = game.documents.reader.get_child(0).get_child(0).text
	check("11:47 PM" in words and ("11:56 PM" in words)==late,"Show the second IN impression only on the later card")
	await capture(id+"-text")
	if late:
		if not check(game.profile.earned.has("PAYROLL"),"Notice that the card changed after the arrival"): return false
		for target in ["timecard","timecard_late"]:
			if not await select_action("card_copy|"+target): return false
			if not check(game.documents.reading and game.documents.active==target,"Compare both impressions in text mode"): return false
			words = game.documents.reader.get_child(0).get_child(0).text
			check(("11:56 PM" in words)==(target==id),"Only the second card has the second ink impression")
	else:
		check(control("card_copy|timecard_late")==null,"No preview of a later stamp")
	await dismiss()
	return check(game.modal=="","Return the timecard")

func tour() -> void:
	print("Walk between physical stations")
	await walk(2.07,1.29)
	await inspect_map()
	if await interact("breaker"):
		var power: bool = game.shift.power
		await use()
		check(game.shift.power!=power,"Breaker changes power")
	await walk(2.18,2.08)
	if await interact("cabinet"):
		check(game.modal=="cabinet" and game.items.cabinet,"Cabinet opens")
		if pad: await activate("act|archive")
		else: await choose("act|archive")
		check(game.modal=="archive","Archive reachable from cabinet")
		await capture("archive")
		await dismiss()
	await frames(28)
	if await interact("cabinet"):
		check(game.modal=="" and not game.items.cabinet,"Cabinet closes")
	if await interact("archive"):
		check(game.modal=="archive","Direct file inspection")
		await dismiss()
	await walk(.04,2.57)
	if await interact("switch"):
		check(not game.items.lights,"Wall switch turns lights off")
		await use()
		check(game.items.lights,"Wall switch turns lights on")
	await walk(0,6.75)
	if await interact("door"):
		check(game.modal=="","Front door locked during handover")
	if await interact("peephole"):
		check(game.modal=="peephole" and game.player.cinematic,"Look through peephole")
		await frames(35)
		await capture("peephole")
		var expected: Vector3 = game.player.camera.global_position
		await quicksave()
		await dismiss()
		await load_manual()
		await frames(15)
		check(game.modal=="peephole" and game.player.cinematic and expected.distance_to(game.player.camera.global_position)<.1,"Restore door lens")
		await use()
		check(game.modal=="" and not game.player.cinematic,"Exit peephole")
	# Start with a positive yaw. A turn aimed beyond PI can otherwise spin
	# indefinitely on cameras that normalize yaw after every physics tick.
	await glance(Vector3(-1,0,0))
	for n in 4:
		var prior: float = game.player.rotation.y
		if pad: await press(JOY_BUTTON_RIGHT_STICK)
		else: await tap(KEY_R)
		await frames(30)
		check(absf(wrapf(game.player.rotation.y-prior-PI,-PI,PI)) < .05 and not game.player.turning,"Repeated quick turn "+str(n+1))
	await walk(0,1.28)
	await walk(-2.57,1.24)
	if await interact("window"):
		check(game.modal=="window","Side window")
		await frames(34)
		await capture("window")
		await dismiss()
		check(game.modal=="","Return from window")
	await walk(0,1.24)
	check(steps>=20,"Traversed the station")
	await capture("back-at-desk")

func select_action(id: String) -> bool:
	if not await select_control(id): return false
	if id not in ["act|advance","act|skip_accept"]: return true
	return await listen_through_standby()

func listen_through_standby() -> bool:
	if not game.standing_by: return true
	# The player can leave the terminal, but any interaction would interrupt
	# automatic standby. Let each result play in full on the way to the call.
	for _i in 7200:
		if not game.standing_by: break
		await frames(1)
	return check(not game.standing_by,"Standby releases after intermediate reports")

func select_control(id: String) -> bool:
	# Choose only visible widgets. Controller navigation follows the displayed
	# positions via D-pad taps, including commands inside scrolling lists.
	var b := control(id)
	if not check(is_instance_valid(b),"Offered "+id): return false
	if pad:
		for _i in 28:
			if focus()==id: break
			var origin := root.gui_get_focus_owner()
			if origin == null: break
			var d := b.get_global_rect().get_center()-origin.get_global_rect().get_center()
			if absf(d.y) > 15:
				await press(JOY_BUTTON_DPAD_DOWN if d.y>0 else JOY_BUTTON_DPAD_UP)
			else:
				await press(JOY_BUTTON_DPAD_RIGHT if d.x>0 else JOY_BUTTON_DPAD_LEFT)
		return await activate(id)
	var ancestor: Node = b.get_parent()
	while ancestor:
		if ancestor is ScrollContainer:
			for _i in 28:
				var target := b.get_global_rect().get_center()
				var bounds: Rect2 = ancestor.get_global_rect()
				if bounds.has_point(target): break
				await click(bounds.get_center(), MOUSE_BUTTON_WHEEL_DOWN if target.y>=bounds.end.y else MOUSE_BUTTON_WHEEL_UP)
			if not check(ancestor.get_global_rect().has_point(b.get_global_rect().get_center()),"Scroll to "+id): return false
		ancestor = ancestor.get_parent()
	await click(b.get_global_rect().get_center())
	return true

func turn_radio(n: int) -> void:
	if pad:
		var from := FREQUENCIES.find(game.items.frequency)
		await navigate(JOY_BUTTON_RIGHT_SHOULDER,posmod(n-from,4))
	else:
		await tap(KEY_1+n)

func enter_digits(number: String, spacing: int) -> void:
	var index := 4 # The 5 key carries the tactile locator.
	for k in number:
		if pad:
			var target := "123456789*0#".find(k)
			var delta := Vector2i(target%3,target/3)-Vector2i(index%3,index/3)
			await navigate(JOY_BUTTON_DPAD_RIGHT if delta.x>0 else JOY_BUTTON_DPAD_LEFT,absi(delta.x))
			await navigate(JOY_BUTTON_DPAD_DOWN if delta.y>0 else JOY_BUTTON_DPAD_UP,absi(delta.y))
			index=target
			await use()
		else:
			await tap(KEY_0+int(k))
		await frames(spacing)

func place_call() -> void:
	if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
	else: await tap(KEY_ENTER)

func dial_desk(number: String, edit: bool) -> bool:
	await frames(23)
	if edit:
		if pad: await use()
		else: await tap(KEY_5)
		await place_call()
		if pad: await press(JOY_BUTTON_LEFT_SHOULDER)
		else: await tap(KEY_BACKSPACE)
		check(game.modal=="dial" and game.console.digits=="","Physical phone rejects a short number and accepts a correction")
	await enter_digits(number,4)
	if not check(game.console.digits==number,"Physical keys entered "+number): return false
	await capture("number-"+number)
	await place_call()
	return check(game.modal=="call" and game.items.number==number,"Connected "+number)

func dial(number: String, edit: bool = false) -> bool:
	if not await interact("beige"): return false
	if not check(game.modal=="dial","Beige keypad opens"): return false
	if default_controls():
		if not check(game.equipment_view=="dial","Physical phone in hand"): return false
		return await dial_desk(number,edit)
	if edit:
		if pad:
			await select_action("digit|9")
			await select_action("digit|CALL")
			await select_action("digit|DEL")
		else:
			await tap(KEY_KP_9)
			await tap(KEY_KP_ENTER)
			await tap(KEY_BACKSPACE)
		check(game.modal=="dial" and game.console.digits=="","Reject short number and delete")
	for digit in number:
		if pad or number=="6211":
			if not await select_action("digit|"+digit): return false
		else:
			await tap(KEY_0 + int(digit))
	if not check(game.console.digits==number,"Dialed "+number): return false
	await capture("number-"+number)
	if pad or number=="6211": await select_action("digit|CALL")
	else: await tap(KEY_ENTER)
	return check(game.modal=="call" and game.items.number==number,"Connected "+number)

func finish_line() -> void:
	if pad: await press(JOY_BUTTON_X)
	else: await tap(KEY_SPACE)

func skip_speech() -> void:
	for _i in 20:
		if not game.dialogue.busy(): break
		if not game.dialogue.current.is_empty(): await finish_line()
		await frames(12)

func radio(frequency: String, action: String) -> bool:
	if not await interact("radio"): return false
	if not check(game.modal=="radio","Radio opens"): return false
	if default_controls():
		if not check(game.equipment_view=="radio","Physical radio controls"): return false
		await turn_radio(FREQUENCIES.find(frequency))
		await frames(16)
	elif not await select_action("tune|"+frequency): return false
	if not check(game.items.frequency==frequency,"Tune "+frequency): return false
	await capture("radio-"+frequency)
	if not await select_action("act|"+action): return false
	await dismiss()
	return check(game.modal=="","Close radio")

func quicksave() -> void:
	if pad:
		await press(JOY_BUTTON_START)
		await select_action("save")
	else:
		await tap(KEY_F5)
	check(game.mode=="play" and not game.record.read(save_prefix+"manual").is_empty(),"Manual save")

func load_manual(cancel: bool = false) -> void:
	if pad:
		await press(JOY_BUTTON_START)
		await select_action("load")
	else:
		await tap(KEY_F9)
	if not check(game.menu.active=="confirm","Load asks before replacing session"): return
	if cancel:
		await dismiss()
		check(game.mode=="pause","Cancel load returns to pause")
		await dismiss()
	else:
		await select_action("yes|load")
	check(game.mode=="play","Resume after load prompt")

func watch_cameras() -> void:
	var previous: Vector3 = game.player.camera.global_position
	if not await select_action("act|feeds"): return
	if not check(game.modal=="feeds" and game.player.cinematic and game.feed.visible,"Cameras take over"): return
	check(game.feed.channel==0 and focus()=="view|0","Motor pool camera")
	if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
	else: await tap(KEY_2)
	await frames(25)
	check(game.feed.channel==1 and game.feed.camera_name.text.contains("SOUTH ENTRY"),"Entry camera")
	check(game.player.camera.global_position.distance_to(previous)>5.0,"Lens at physical camera")
	if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
	else: await choose("view|2")
	await frames(25)
	check(game.feed.channel==2,"Switch to dispatch")
	await capture("dispatch-cam")
	await quicksave()
	await dismiss()
	await load_manual()
	check(game.modal=="feeds" and game.feed.channel==2 and focus()=="view|2","Restore surveillance channel and focus")
	if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
	else: await tap(KEY_1)
	check(game.feed.channel==0,"Cycle back to first camera")
	await dismiss()
	await frames(25)
	check(game.modal=="crt" and game.player.cinematic==default_controls() and not game.feed.visible,"Return to terminal")
	if default_controls(): check(game.equipment_view=="crt","Camera restored to the physical terminal")
	check(game.player.camera.global_position.distance_to(previous)<.05,"Camera restored to player")

func partial_dial() -> void:
	if not await interact("beige"): return
	if not check(game.modal=="dial","Start partial number"): return
	await select_action("digit|2")
	await select_action("digit|1")
	check(game.console.digits=="21","Typed two digits")
	await quicksave()
	await dismiss()
	await load_manual()
	check(game.modal=="dial","Restored halfway dial")
	check(game.console.digits=="21","Restore in-progress digits")
	check(focus().begins_with("digit|"),"Restore keypad focus")
	await dismiss()
	await interact("red")
	check(game.items.receiver=="red" and game.modal=="","Red in hand, free movement")
	await quicksave()
	await dismiss()
	await load_manual()
	check(game.items.receiver=="red" and game.modal=="","Restore free movement on red line")
	await use()
	check(game.items.receiver=="","Hang up red line with use")
	if game.items.receiver!="": await dismiss()

func continue_shift() -> void:
	if not await interact("radio"): return
	await select_action("tune|150.9")
	await quicksave()
	await dismiss()
	await load_manual()
	check(game.modal=="radio" and game.items.frequency=="150.9" and focus()=="tune|150.9","Restore auxiliary radio and selected control")
	await dismiss()
	if not await interact("directory"): return
	if pad: await press(JOY_BUTTON_START)
	else: await tap(KEY_P)
	await select_action("title")
	check(game.mode=="title" and focus()=="continue","Continue focused after ending shift")
	await select_action("new")
	check(game.menu.active=="confirm","Warn before replacing an existing shift")
	await dismiss()
	await select_action("continue")
	check(game.modal=="directory" and game.mode=="play","Automatic restore to directory")
	await dismiss()

func prepare_shift() -> bool:
	print("Shift handover and equipment")
	if not await interact("tape"): return false
	if not check(game.dialogue.current.get("id","")=="handover_0","Play tape"): return false
	await finish_line()
	await frames(13)
	check(game.dialogue.current.get("id","")=="handover_1","Skip exactly one line")
	# The cassette should continue while a player consults the directory.
	if not await interact("directory"): return false
	check(game.modal=="directory" and game.dialogue.busy(),"Consult directory while listening")
	await capture("directory")
	await dismiss()
	await skip_speech()
	if not await radio("155.7","checkin"): return false
	check(game.shift.state.seen.has("checkin"),"Sheriff acknowledges check-in")
	await skip_speech()
	if not await dial("6211",true): return false
	check(game.shift.state.seen.has("motel"),"Motel contact")
	check(control("act|motel_patient")==null,"No personal follow-up before it is mentioned")
	await skip_speech()
	if not await select_action("act|motel_patient"): return false
	check(str(game.dialogue.current.get("id","")).begins_with("motel_patient"),"Branching conversation with Ora")
	await dismiss()
	if not await interact("crt"): return false
	await watch_cameras()
	if not await select_action("act|file_count"): return false
	if not await select_action("act|file:4"): return false
	check(not game.shift.state.warmup and control("act|file")!=null,"An occupied suite cannot be filed as a spare room")
	if not await select_action("act|file_back"): return false
	if not await select_action("act|file_count"): return false
	if not await select_action("act|file"): return false
	if not check(game.shift.state.warmup,"File room count"): return false
	await capture("filed")
	if not await select_action("act|advance"): return false
	return check(game.shift.ringing=="red" and game.modal=="","Standby to 00:03")

## Somebody who came out of it well rings, now or shortly. Answer and hang up.
func answer_back(id: String, limit: int = 60) -> bool:
	for _i in limit:
		if game.shift.called_back==id: break
		await frames(1)
	var phone := "beige" if id.is_valid_int() else "red"
	if not check(game.shift.called_back==id and game.shift.ringing==phone,"Ring-back from "+id): return false
	await frames(8)
	check(game.hud.bell.is_visible_in_tree() and phone.to_upper()+" PHONE" in game.hud.bell.text,"See which phone "+id+" is on")
	check(not "telephone" in game.hud.objective.text.to_lower() or not game.hud.objective.visible,"Nobody orders an answer to "+id)
	if not await pick_up(phone): return false
	if not check(game.items.receiver==phone and game.shift.ringing=="" and (phone=="red" or game.items.number==id),"Lift the "+phone+" set for "+id): return false
	var words: String = THANKS[id] if THANKS.has(id) else game.shift.state.records[id]
	check(game.dialogue.current.get("id","").begins_with(words),"Hear "+words+" from "+id)
	await capture("back-"+id)
	if not await hear_out(): return false
	await dismiss()
	rang_back.append(id)
	return check(game.items.receiver=="" and game.modal=="","Hang up on "+id)

func pick_up(phone: String) -> bool:
	if not await interact(phone): return false
	await frames(24)
	return true

func hear_out() -> bool:
	await skip_speech()
	return check(not game.dialogue.busy(),"Let them finish")

## The west booth only rings somebody who has heard both tapes of the bus.
func only_cal() -> bool:
	return check(rang_back==["medic","2174"] and not game.shift.state.seen.has("heard:bus_saved_1"),"No bell from the booth without a comparison: "+str(rang_back))

func answer_red(id: String) -> bool:
	if not await interact("red"): return false
	if not check(game.items.receiver=="red" and game.shift.state.read.has(id),"Answer future "+id): return false
	await frames(42)
	check(game.dialogue.busy(),"Incoming speech for "+id)
	await capture("line-"+id)
	if id=="self":
		for _i in 720:
			if game.shift.horror>=5: break
			await frames(1)
		check(game.shift.horror==5,"Self call followed by three knocks")
	else:
		await skip_speech()
	await dismiss()
	return check(game.items.receiver=="" and game.modal=="","Hang up red")

func warn_cal(correction: bool=false) -> bool:
	if not check(control("act|bus_warn")==null,"Cal needs a location before he reroutes"): return false
	if not await select_action("act|bus_hazard"): return false
	for place in ["Cider","Quarry","Ridge"]:
		check(control("act|crossing:"+place)!=null,"Offer "+place+" as a crossing")
	await capture("crossings")
	if correction:
		if not await select_action("act|crossing:Quarry"): return false
		check(game.shift.state.records.bus=="bus_river","Quarry does not prevent the collapse")
		await capture("crossing-disputed")
		await skip_speech()
		if control("act|crossing:Cider")==null:
			if not await select_action("act|bus_back"): return false
		if control("act|crossing:Cider")==null:
			if not await select_action("act|bus_hazard"): return false
	if not await select_action("act|crossing:Cider"): return false
	check(game.shift.state.records.bus=="bus_river","Identifying the site is separate from dispatch")
	if correction:
		await capture("crossing-confirm")
		await quicksave()
		await dismiss()
		await load_manual()
		check(game.modal=="call" and game.items.number=="2174" and control("act|bus_warn")!=null,"Recover a pending crossing readback")
	return await select_action("act|bus_warn")

func trace_incident() -> bool:
	print("Bus call, replay, checkpoint and recovery")
	if not await answer_red("bus"): return false
	if not await interact("clock"): return false
	await walk(2.0,1.28)
	if not await interact("map"): return false
	var crossing := Vector2(.537,.5)
	if pad:
		var initial: Vector2 = (game.documents.cursor-game.documents.sheet.position)/game.documents.sheet.size
		check(not game.MAP_PIN_AREAS.Cider.has_point(initial),"Neutral map cursor does not reveal Cider")
	if not await mark_paper(crossing): return false
	check(game.shift.state.pin=="Cider","Mark threatened bridge")
	await dismiss()
	await walk(0,1.24)
	if not await interact("directory"): return false
	await dismiss()
	if not await dial("2174"): return false
	if not await select_action("act|bus_clue"): return false
	await capture("cal")
	if not await warn_cal(true): return false
	check(game.shift.state.records.bus=="bus_saved","Warn Cal changes the future")
	await quicksave()
	await dismiss()
	await load_manual(true)
	check(game.items.receiver=="","Cancel keeps handset down")
	await load_manual()
	if not check(game.items.receiver=="beige" and game.modal=="call" and game.items.number=="2174","Restore active phone"): return false
	check(game.shift.state.records.bus=="bus_saved" and game.items.markers.size()==2,"Restore revised recording and map")
	if not pad: check(game.items.notes=="pine rest 6","Restore notes")
	check(root.gui_get_focus_owner()!=null,"Restore call navigation focus")
	await dismiss()
	if pad: await press(JOY_BUTTON_START)
	else: await tap(KEY_P)
	await select_action("retry")
	await select_action("yes|retry")
	check(game.items.receiver=="" and game.shift.ringing=="red" and game.shift.state.records.bus=="bus_river","Retry before bus warning")
	await load_manual()
	await dismiss()
	if not await interact("crt"): return false
	if not await select_action("act|earlier:bus:0"): return false
	check(game.dialogue.current.get("id","")=="bus_river_0","Original emergency tape plays")
	if not await select_action("act|replay:bus"): return false
	check(game.dialogue.current.get("id","")=="bus_saved_0","Revised tape plays")
	await capture("revised")
	await skip_speech()
	if not await select_action("act|advance"): return false
	return check(game.shift.ringing=="red" and game.shift.state.records.get("medic")=="medic_blocked","Ambulance consequences")

## Waits at the terminal for the next forecast. Whoever rings back ends a wait
## first, in the order given here, and nobody else does.
func advance(id: String, callers: Array = []) -> bool:
	for who in callers:
		if not await interact("crt"): return false
		if not await select_action("act|advance"): return false
		if not check(game.modal=="","The desk is free again for "+who): return false
		if not await answer_back(who): return false
	if not await interact("crt"): return false
	if not await select_action("act|advance"): return false
	return check(game.modal=="" and game.shift.ringing=="red" and game.shift.called_back=="" and
		game.shift.state.records.has(id) and not id in game.shift.state.read,"Next incoming call is "+id)

func interrupt_standby() -> bool:
	if not await interact("crt"): return false
	if not await select_control("act|advance"): return false
	await frames(65)
	if not check(game.standing_by and game.modal=="" and game.dialogue.current.get("id")=="bus_confirm_0","Cal reports from the road at his original stamp"): return false
	check(game.hud.hook.visible and "End standby" in game.hud.hook.text,"Offer a way out of standby")
	await capture("standby")
	await quicksave()
	await dismiss()
	check(not game.standing_by and game.mode=="play","Interrupt standby without pausing")
	await skip_speech()
	await frames(72)
	if not check(game.shift.time<1560 and game.shift.ringing=="","Remain at the desk after ending standby"): return false
	if not await interact("crt"): return false
	if not await select_action("act|debrief:bus"): return false
	check(game.dialogue.current.get("id")=="bus_confirm_0","Replay the road report from the log")
	await capture("replay-report")
	await dismiss()
	await load_manual()
	await frames(20)
	if not check(game.standing_by and game.dialogue.current.get("id")=="bus_confirm_0","Restore interrupted report with standby still active"): return false
	if not await listen_through_standby(): return false
	return check(game.modal=="" and game.shift.called_back=="2174" and absf(game.shift.time-1575.)<.2 and game.shift.state.voice_log.keys()==["bus"],"Continue past the finished report as far as Cal's bell")

func sit_out_the_stamp() -> bool:
	# Back to the chair with the ordinary controls. The night may hurry
	# there, but it has to reach the stamp by itself.
	const STAMP := 3000.
	if not check(game.modal=="" and game.mode=="play" and game.shift.ending=="","A held door leaves the night running"): return false
	check(not game.station._footprints.visible,"Nothing has come in yet")
	if not await walk(0,1.55): return false
	if pad: await press(JOY_BUTTON_DPAD_DOWN)
	else: await tap(KEY_C)
	await frames(40)
	if not check(game.player.seated and absf(game.player.rotation.y)<.01,"In the chair with the hall behind"): return false
	var from: float = game.shift.time
	var waited := 0
	while waited<9000 and game.shift.ending=="":
		await frames(1)
		waited += 1
		if game.shift.time>=STAMP-.05: break
		if game.modal!="" or not game.player.seated or game.player.cinematic:
			return check(false,"The wait took a control or the camera away")
	while waited<9000 and game.shift.ending=="":
		await frames(1)
		waited += 1
	check(game.station._footprints.visible and game.director.last.data.next==5,"Every sound found her with her back to the door")
	var seconds := waited/60.
	check(seconds>70. and seconds<150.,"%.0f seconds of the night in %.0f at the desk" % [STAMP-from,seconds])
	return check(game.shift.time==STAMP and game.shift.ending!="","Reach the stamp in the chair")

func wait_end_card(outcome: String) -> bool:
	var kind := "late_relief" if outcome=="relief" and game.full_shift else outcome
	var seen: Array[String] = []
	var skip := "--skip-epilogues" in OS.get_cmdline_user_args()
	var pressed := false
	# A film waits for the recording, which may take a while longer here.
	for _i in 1500:
		if game.mode=="ending": break
		await frames(1)
		var closing = game.closing
		if not closing.running: continue
		if closing.seconds>=1.5 and skip and not pressed:
			var key := "X" if pad else "Space"
			check(game.hud.hook.visible and game.hud.hook.text.begins_with(key),"Prompt the correct scene skip")
			pressed=true
			await finish_line()
			continue
		if closing.shot not in seen and closing.blend>.45:
			if not check(game.player.cinematic and game.player.camera.current and closing.kind==kind,"Watch "+kind+" / "+closing.shot): return false
			seen.append(closing.shot)
			await capture("epilogue-"+kind+"-"+closing.shot)
	if not check(game.mode=="ending" and game.shift.ending_id==outcome,"Reached "+outcome+" end card"): return false
	check(not game.closing.running and not game.dialogue.busy(),"Scene and speech released")
	if skip:
		check(pressed and game.closing.seconds<2.0,"Skip during opening shot")
	else:
		check(seen.size()==game.closing.cuts.size(),"See every shot in "+kind)
	# Whoever is still on the line is hung up on with the button that has put
	# the receiver down all night.
	var trouble:String = await ClosingReport.leave(game,frames.bind(6),func():
		await capture("open-line-"+kind)
		if pad: await dismiss()
		else: await use())
	return check(trouble=="","Leave the "+kind+" report. "+trouble)

func tag_exchange(correction: bool=false) -> bool:
	if not check(game.modal=="photo" and game.documents.active=="photo_late","The woman on the orchard steps is missing"): return false
	if not check(game.shift.state.approach=="none","Nobody has chosen the crew’s approach"): return false
	var map_pins: Array = game.items.markers.duplicate(true)
	if correction:
		if not await mark_paper(Vector2(.616,.462)): return false
		check(game.shift.state.approach=="meter" and game.documents.approach=="meter","Mark the service meter by the truck")
		check(game.hud.alert_timer>0. and game.hud.alert.text==game.Shift.METER_WARNING,"See the meter detour warning")
		if not await mark_paper(Vector2(.304,.568)): return false
		check(game.shift.state.approach=="orchard" and not game.hud.alert.visible,"A quick correction removes the obsolete detour warning")
		if not await mark_paper(Vector2(.616,.462)): return false
		await capture("meter")
		check(game.desk._mats.Photo.next_pass.route=="meter","Leave wax on the glass by the meter")
		if pad: await press(JOY_BUTTON_Y)
		else: await tap(KEY_T)
		if not check(game.documents.reading and control("aim|meter")!=null,"Accessible photo routes available"): return false
		await quicksave()
		await dismiss()
		await load_manual()
		if not check(game.modal=="photo" and game.documents.reading and game.documents.approach=="meter","Restore the marked exchange transcript"): return false
		await capture("meter-text")
		check(game.desk._mats.Photo.next_pass.route=="meter","Reload the same mark in the physical frame")
		if not await select_action("aim|none"): return false
		check(game.shift.state.approach=="none" and game.documents.approach=="none","Clear the unsafe approach")
		check(game.desk._mats.Photo.next_pass.route=="none","Remove the mark from the glass")
		if not await select_action("aim|orchard"): return false
		if pad: await press(JOY_BUTTON_Y)
		else: await tap(KEY_T)
	else:
		if not await mark_paper(Vector2(.304,.768)): return false
	check(game.shift.state.approach=="orchard" and game.documents.approach=="orchard","Tag the steps alongside the apple tree")
	check(game.items.markers==map_pins,"Photo marker leaves the town map unchanged")
	await capture("orchard")
	check(game.desk._mats.Photo.next_pass.route=="orchard","Pencil loop over orchard doors in the physical frame")
	await dismiss()
	return check(game.modal=="" and game.shift.state.relay_eta<=0,"Radio confirmation is still required")

func rescue() -> bool:
	print("Medic, exchange, self and door")
	if not await answer_red("medic"): return false
	if not await radio("154.3","fire_run"): return false
	if not check(game.shift.state.medic_route=="catwalk","Fire 2 dispatched"): return false
	await skip_speech()
	if not check("MEDIC 3 tape changed" in game.shift.history.back() and not (game.hud.alert.visible and "tape" in game.hud.alert.text),"The rescue is in the log and nowhere else"): return false
	if not await answer_back("medic",720): return false
	if not await interrupt_standby(): return false
	if not await answer_back("2174"): return false
	if not await advance("relay",["0188"]): return false
	if not check(game.shift.state.voice_log.keys()==["bus","medic"],"Both results, without duplicate reports"): return false
	if not await answer_red("relay"): return false
	if not await interact("photo"): return false
	if not await tag_exchange(true): return false
	if not await radio("155.7","relay_police"): return false
	if not check(game.shift.state.relay_eta > 0.0,"Sheriff dispatched"): return false
	await skip_speech()
	if not await interact("photo"): return false
	check(game.documents.active=="photo_late" and game.documents.approach=="orchard","The old photo keeps the chosen approach")
	await capture("photo-late")
	check(game.desk._mats.Photo.next_pass.route=="orchard","Preserve the dispatch mark after radio confirmation")
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	check(game.documents.reading and control("aim|meter")==null,"Cannot redirect a crew already in transit")
	await dismiss()
	if not await answer_back("relay",720): return false
	if not await advance("self"): return false
	if not check(rang_back==["medic","2174","0188","relay"],"Everybody rang back once: "+str(rang_back)): return false
	if not await answer_red("self"): return false
	await walk(0,6.8)
	if not await interact("peephole"): return false
	await frames(82)
	await capture("double")
	await dismiss()
	if not await interact("door"): return false
	if not await select_action("act|hold"): return false
	if not await sit_out_the_stamp(): return false
	if not await wait_end_card("nine_minutes"): return false
	await capture("ending")
	if not await select_action("retry"): return false
	if not check(game.mode=="play" and game.shift.ringing=="red" and not game.player.cinematic,"Return from ending to final call"): return false
	if not await answer_red("self"): return false
	await walk(0,6.8)
	if not await interact("door"): return false
	if not await select_action("act|open"): return false
	check(game.dialogue.busy(),"Last line plays before ending")
	if not await wait_end_card("relief"): return false
	await select_action("title")
	return check(game.mode=="title" and game.menu.active=="title","Back to main menu")

func default_controls() -> bool:
	return false

func run() -> void:
	var size := Vector2i(1280,720)
	for argument in OS.get_cmdline_user_args():
		if argument=="--verbose": verbose = true
		if argument=="--pad": pad = true
		if argument=="--native-pointer": native_pointer = DisplayServer.get_name()!="headless"
		if argument.begins_with("--capture="):
			captures = argument.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(captures)
		if argument.begins_with("--size="):
			var pair := argument.trim_prefix("--size=").split("x")
			size = Vector2i(int(pair[0]),int(pair[1]))
	root.size = size
	game = Game.instantiate()
	game.record.directory="user://qa-input-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_recursive_absolute(game.record.directory) != OK:
		push_error("Unable to isolate test saves")
		quit(1)
		return
	# The hand is played whether or not it is switched on by default. Otherwise
	# fresh-shift routes leave the production defaults untouched. Other paths
	# use the same scene and explicitly select the accessible flat controls.
	var chosen := {"hands":true}
	if not default_controls(): chosen.physical = false
	if not game.record.write("settings",chosen):
		push_error("Could not write isolated QA preferences")
		quit(1)
		return
	root.add_child(game)
	check(game.prefs.get("physical",false)==default_controls(),"Requested physical or flat controls")
	game.player.footfall.connect(func(): steps += 1)
	await frames(6)
	print("Input QA ", "controller" if pad else "mouse and keyboard", " / ", DisplayServer.get_name()," ",root.size)
	await exercise_scene()
	await finish()

func exercise_scene() -> void:
	var ready := false
	var complete := false
	if pad:
		ready = await pad_menus()
	elif await keyboard_menus():
		await keyboard_basics()
		ready = true
	if ready:
		await partial_dial()
		await tour()
		await continue_shift()
		if await prepare_shift() and await trace_incident():
			complete = await rescue()
	check(complete,"Complete shift and return to title")

func finish() -> void:
	print("Input events ",sent," / footsteps ",steps," / checks ",checks," / failures ",failures)
	for slot in ["casebook","manual","checkpoint","auto","settings","campaign_manual","campaign_checkpoint","campaign_auto"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	# Fixed-frame playback can outrun the mixer. Wait on its real clock.
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
