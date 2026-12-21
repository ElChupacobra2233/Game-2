extends "../qa/player/field.gd"
## Mix devices on the physical desk with a muted shift and large captions.
## Use --fixed-fps 24 or 40 to exercise batched input and sparse display ticks.
var rate := 60.

func seconds(duration: float) -> void:
	await frames(ceili(duration*rate))

func check_look() -> void:
	var yaw: float = game.player.rotation.y
	var stick := Vector2(.1,.08)
	axis(JOY_AXIS_RIGHT_X,stick.x)
	axis(JOY_AXIS_RIGHT_Y,stick.y)
	await seconds(.25)
	axis(JOY_AXIS_RIGHT_X,.0)
	axis(JOY_AXIS_RIGHT_Y,.0)
	check(is_equal_approx(yaw,game.player.rotation.y),"Controller drift leaves the dispatcher's gaze still")
	mouse_look(Vector2(2,0))
	await frames(1)
	check(game.gamepad and game.hud.use_pad,"Two pixels of pointer drift leave controller prompts in place")
	mouse_look(Vector2(-2,0))
	await frames(1)
	# Supply raw window coordinates independently of the aiming helpers.
	# At 1080p a 90 px sweep becomes only 60 px on the design canvas.
	var expected: float = 90.*game.player.sensitivity*.00175*game.player.camera.fov/63.
	var sweep := InputEventMouseMotion.new()
	sweep.position = root.get_final_transform()*root.get_visible_rect().get_center()
	sweep.global_position = sweep.position
	sweep.relative = Vector2(90,0)
	sweep.screen_relative = sweep.relative
	send(sweep)
	await frames(1)
	var moved: float = yaw-game.player.rotation.y
	print("Mouse yaw for 90 display pixels / %.3f degrees" % rad_to_deg(moved))
	check(absf(moved-expected)<.0001,"Captured sensitivity is independent of canvas scaling")
	check(not game.gamepad and not game.hud.use_pad,"A captured mouse sweep changes the prompts before a click")
	var reverse := InputEventMouseMotion.new()
	reverse.position = sweep.position
	reverse.global_position = reverse.position
	reverse.relative = root.get_final_transform().basis_xform(Vector2(-90,0))
	send(reverse)
	await frames(1)
	check(absf(yaw-game.player.rotation.y)<.0001,"Fallback motion works without screen_relative")

func radio_input() -> bool:
	pad = false
	if not await look_at_object("lamp"): return false
	# Turn and click before the next physics step. The previous ray hit
	# the lamp. The new one should open the radio without switching it off.
	var goal: Vector3 = POINTS.radio-game.player.camera.global_position
	var yaw := atan2(-goal.x,-goal.z)
	var pitch := atan2(goal.y,Vector2(goal.x,goal.z).length())
	var center := root.get_visible_rect().get_center()
	var sensitivity: float = game.player.sensitivity*.00175*game.player.camera.fov/63.
	mouse_look(Vector2(game.player.rotation.y-yaw,game.player.pitch-pitch)/sensitivity)
	mouse(center,MOUSE_BUTTON_LEFT,true)
	mouse(center,MOUSE_BUTTON_LEFT,false)
	await frames(2)
	if not check(game.modal=="radio","Click acts on the last mouse delta in the same frame"):
		if not await look_at_object("radio"): return false
		await click(center)
	await seconds(.4)
	var radio = game.desk._vhf
	if not check(game.modal=="radio" and radio.focused,"Mouse reaches the physical radio"): return false
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.items.frequency==FREQUENCIES[3],"Right shoulder tunes one detent")
	await press(JOY_BUTTON_LEFT_SHOULDER)
	check(game.items.frequency==FREQUENCIES[2],"Left shoulder reverses one detent")
	await click(radio._camera.unproject_position(radio._keys[0].global_position))
	check(game.items.frequency==FREQUENCIES[0],"Switch directly from shoulder buttons to a mouse preset")
	var knob: Vector2 = radio._camera.unproject_position(radio.to_global(radio.ORIGIN+radio._axes*radio.WHEEL))
	mouse(knob,MOUSE_BUTTON_LEFT,true)
	motion(knob+Vector2(100,0),Vector2(100,0),MOUSE_BUTTON_MASK_LEFT)
	mouse(knob+Vector2(100,0),MOUSE_BUTTON_LEFT,false)
	await frames(2)
	check(game.items.frequency==FREQUENCIES[3],"Drag through three detents between frames")
	mouse(knob,MOUSE_BUTTON_LEFT,true)
	mouse(knob+Vector2(0,66),MOUSE_BUTTON_LEFT,false)
	await frames(2)
	check(game.items.frequency==FREQUENCIES[1],"Two reverse detents without a motion sample")
	await tap(KEY_3)
	check(game.items.frequency==FREQUENCIES[2],"Keyboard takes back the preset bank")
	button(JOY_BUTTON_B,true)
	var original: float = game.player.rotation.y
	for i in 2:
		mouse_look(Vector2(120,0))
		check(game.gamepad and game.hud.use_pad and is_equal_approx(original,game.player.rotation.y),"Recentering preserves aim and controller prompts at frame "+str(i))
		await frames(1)
	button(JOY_BUTTON_B,false)
	await frames(2)
	return check(game.modal=="" and not radio.focused,"Leave the radio")

func phone_input() -> bool:
	pad = true
	if not await interact("beige"): return false
	await seconds(.56)
	var dial = game.desk._dialer
	if not check(game.modal=="dial" and dial.focused,"Controller reaches the physical keypad"): return false
	await press(JOY_BUTTON_A)
	await press(JOY_BUTTON_DPAD_LEFT)
	await press(JOY_BUTTON_A)
	check(game.console.digits=="54","Controller tracks the adjacent key")
	await press(JOY_BUTTON_LEFT_SHOULDER)
	check(game.console.digits=="5","Controller erases one digit")
	for k in [1,6]:
		var pixel: Vector2 = dial._camera.unproject_position(dial._keytop(k))
		mouse(pixel,MOUSE_BUTTON_LEFT,true)
		mouse(pixel,MOUSE_BUTTON_LEFT,false)
	await frames(1)
	check(game.console.digits=="527","Keep two fast, distinct clicks between frames without hover")
	await tap(KEY_KP_1)
	check(game.console.digits=="5271","Number pad appends a digit without changing devices first")
	await dismiss()
	await seconds(.55)
	return check(game.modal=="" and game.items.receiver=="" and not dial.focused,"Cancel the number and replace the receiver")

func survey_input() -> void:
	# The single fixture change advances the incident clock to Bus 7.
	game.shift.tick(960.-game.shift.time)
	pad = false
	if not await look_at_object("red"): return
	await click(root.get_visible_rect().get_center())
	await seconds(.6)
	if not check(game.items.receiver=="red" and game.dialogue.busy(),"Pick up the live distress call"): return
	var hud = game.hud
	check(hud.caption_bg.visible and hud.speech.get_theme_font_size("font_size")==34,"Muted forecast opens with maximum-size captions")
	check(root.get_visible_rect().encloses(hud.caption_bg.get_global_rect()),"The first caption fits the viewport")
	await capture("large-answer")
	pad = true
	if not await aim_field("Cider"): return
	await use()
	if not check(game.modal=="atlas" and game.items.receiver=="red","Use the folded survey without hanging up"): return
	var view = game.field_view
	var cursor: Vector2 = view.cursor
	axis(JOY_AXIS_LEFT_X,.1)
	axis(JOY_AXIS_LEFT_Y,.08)
	await seconds(.25)
	check(cursor.is_equal_approx(view.cursor),"Stick drift leaves the pencil still")
	axis(JOY_AXIS_LEFT_X,-.65)
	axis(JOY_AXIS_LEFT_Y,.25)
	await seconds(.25)
	axis(JOY_AXIS_LEFT_X,.0)
	axis(JOY_AXIS_LEFT_Y,.0)
	check(cursor.x-view.cursor.x>.03 and view.cursor.y-cursor.y>.015,"Guide the pencil diagonally with the left stick")
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(is_equal_approx(view.zoom,1.15),"Zoom into the survey")
	var bus: Vector2 = game.papers.survey.bus_at
	await press(JOY_BUTTON_X)
	check(view.held,"Pick up the model bus")
	axis(JOY_AXIS_LEFT_X,.72)
	await seconds(.25)
	axis(JOY_AXIS_LEFT_X,.0)
	await press(JOY_BUTTON_X)
	check(not view.held and game.papers.survey.bus_at.x>bus.x+.04 and game.items.markers.is_empty(),"Move the bus without making a mark")
	pad = false
	if not await mark_field("Cider") or not await reconcile(["Cider"]): return
	await capture("large-survey")
	pad = true
	await press(JOY_BUTTON_Y)
	var docs = game.documents
	if not check(game.modal=="map" and docs.reading,"Consult the accessible county index"): return
	await navigate(JOY_BUTTON_RIGHT_SHOULDER,7)
	check(docs.transcript_scale==36,"Enlarge the text to its maximum")
	axis(JOY_AXIS_RIGHT_Y,1.)
	await seconds(.25)
	axis(JOY_AXIS_RIGHT_Y,.0)
	check(docs.reader.scroll_vertical>50,"Scroll the enlarged index with the right stick")
	await capture("large-index")
	await dismiss()
	check(game.modal=="" and game.items.receiver=="red" and game.dialogue.busy(),"Return from the index and keep listening")
	await dismiss()
	check(game.items.receiver=="" and game.shift.state.pin=="Cider","Hang up deliberately and retain the crossing")

func exercise_scene() -> void:
	rate = 1./game.get_process_delta_time()
	print("Simulated display rate / %.1f Hz" % rate)
	game.prefs.caption_size = 34
	game.prefs.master = .0
	game.prefs.flash_reduce = true
	game.prefs.stay = true
	game._apply()
	var extended := "--extended" in OS.get_cmdline_user_args()
	pad = true
	if extended:
		if not await select_action("campaign_menu"): return
		if not await select_action("campaign_new"): return
	else:
		await press(JOY_BUTTON_A)
	await seconds(3.)
	if not check(game.mode=="play" and game.full_shift==extended and game.player.seated,"Start the requested edition at the chair"): return
	await check_look()
	if not await radio_input(): return
	if not await phone_input(): return
	await survey_input()
