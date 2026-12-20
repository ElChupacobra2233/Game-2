extends "play.gd"
## Exercise real menu navigation before and during a shift. A non-directory
## temporary save path simulates a read-only profile without changing any files
## outside this test's isolated directory.
func default_controls() -> bool:
	return true

func _pause_cycle(label:String) -> void:
	var choice := focus()
	await press(JOY_BUTTON_START)
	check(game.menu.active=="pause" and focus()=="resume","Pause "+label)
	var at:float=game.shift.time
	await frames(8)
	if label=="terminal row":
		if not await select_action("settings"): return
		await press(JOY_BUTTON_RIGHT_SHOULDER)
		await dismiss()
		check(game.menu.active=="pause","Return to pause from Picture")
	check(game.shift.time==at,"No elapsed shift while paused at "+label)
	await press(JOY_BUTTON_START)
	check(game.mode=="play","Resume "+label)
	check(focus()==choice and choice!="(none)","Retain "+label+" "+choice)

func _focus_ink(b:Button) -> void:
	var style:StyleBoxFlat=b.get_theme_stylebox("focus")
	var text:=b.get_theme_color("font_focus_color").srgb_to_linear().get_luminance()
	var bg:=style.bg_color.srgb_to_linear().get_luminance()
	var ratio:=(maxf(text,bg)+.05)/(minf(text,bg)+.05)
	check(ratio>=4.5 and style.border_width_left>=3,"Legible text and distinct controller focus for "+str(b.get_meta("command")))

func _long_keys() -> void:
	# Try both punctuation and the longest printed names the player can
	# assign. Keep this separate fixture out of the stored preferences.
	var keys:=preload("res://controls.gd")
	var m:=preload("res://ui/menu.gd").new()
	var h:=preload("res://ui/hud.gd").new()
	root.add_child(m)
	root.add_child(h)
	for row in [[KEY_PAGEDOWN,KEY_PAGEUP,KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_APOSTROPHE,KEY_SEMICOLON,KEY_INSERT,KEY_PERIOD],
			[KEY_INSERT,KEY_SHIFT,KEY_SPACE,KEY_RIGHT,KEY_PAGEDOWN,KEY_PAGEUP,KEY_LEFT,KEY_HOME]]:
		var layout:=keys.STANDARD.duplicate()
		var actions:=["forward","left","backward","right","use","light","log","seat"]
		for index in actions.size(): keys.assign(layout,actions[index],row[index])
		var names:Dictionary=keys.names(layout)
		m.help(names)
		h.controls(names,true,true)
		h.frame(.1,"radio","","","",true,true)
		await frames(3)
		check(h.hint.text.contains(names.walk) and root.get_visible_rect().encloses(h.hint.get_global_rect()),"First-use hint fits "+names.walk)
		var headings:={}
		for l in m.find_children("*","Label",true,false): headings[l.text]=l.get_global_rect()
		check(headings[names.walk].end.x<headings["Left stick"].position.x,"Key legends stay clear of controller instructions")
	h.queue_free()
	m.queue_free()
	await frames()

func _fresh() -> void:
	var m=game.menu
	check(focus()=="new","First launch")
	await press(JOY_BUTTON_DPAD_DOWN)
	if not await activate("settings"): return
	await press(JOY_BUTTON_LEFT_SHOULDER)
	check(m.category==4,"Wrap to keyboard settings")
	await press(JOY_BUTTON_A)
	check(m.capture_key=="forward" and focus()=="cancel_bind","Focus Cancel in a keyboard capture")
	await press(JOY_BUTTON_A)
	check(m.capture_key=="" and focus()=="bind|forward","Activate the visible Cancel using A")
	if m.capture_key!="": await press(JOY_BUTTON_B)
	await press(JOY_BUTTON_LEFT_SHOULDER)
	check(m.category==3,"Accessibility from keyboard")
	_focus_ink(m.widgets.flash_reduce)
	_focus_ink(m.done_button)
	await press(JOY_BUTTON_A)
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	await navigate(JOY_BUTTON_DPAD_DOWN,3)
	await press(JOY_BUTTON_A)
	await navigate(JOY_BUTTON_DPAD_DOWN,2)
	await navigate(JOY_BUTTON_DPAD_RIGHT,11)
	check(game.prefs.contrast and game.prefs.flash_reduce and not game.prefs.physical,"Accessible controls set")
	check(game.prefs.caption_size==34,"Maximum captions set")
	await dismiss()
	var prefs:Dictionary=game.record.read("settings")
	check(prefs==game.prefs,"All preferences stored outside the shift")
	if not await select_action("settings"): return
	var path:String=game.record.directory
	game.record.directory=game.record.path("settings")
	await dismiss()
	check(is_instance_valid(m.warning_banner) and m.warning_banner.is_visible_in_tree(),"Unreadable settings path warns at title")
	check(focus()=="new","Warning does not take input focus")
	game.record.directory=path
	if not await select_action("help"): return
	check(m.active=="help","Open control legend")
	await press(JOY_BUTTON_DPAD_UP)
	await activate("help_page|1")
	check(m.active=="help" and m.help_page==1,"Reach desk shortcuts")
	await dismiss()

func _objects() -> void:
	if not await interact("directory"): return
	check(focus()=="read","The directory opens on its text shortcut")
	await press(JOY_BUTTON_Y)
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(focus()=="close","Select Put down")
	await _pause_cycle("printed transcript")
	await dismiss()
	await press(JOY_BUTTON_BACK)
	await press(JOY_BUTTON_DPAD_LEFT)
	check(focus()!="close","Select a log control")
	await _pause_cycle("log control")
	await click(game.documents.editor.get_global_rect().get_center())
	await type_text("lane")
	await _pause_cycle("typing")
	await type_text(" 1")
	check(game.items.notes=="lane 1","Keep the cursor inside the notebook across pause")
	await dismiss()
	if not await interact("crt"): return
	await press(JOY_BUTTON_DPAD_DOWN)
	await _pause_cycle("terminal row")
	await dismiss()
	if not await interact("radio"): return
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.items.frequency=="150.9","Large radio uses RB")
	await press(JOY_BUTTON_LEFT_SHOULDER)
	check(game.items.frequency=="162.4","Large radio uses LB")
	await tap(KEY_1)
	check(game.items.frequency=="155.7","Large radio uses keys 1 to 4")
	await press(JOY_BUTTON_DPAD_RIGHT)
	await _pause_cycle("radio channel")
	await dismiss()
	if not await interact("beige"): return
	await press(JOY_BUTTON_DPAD_RIGHT)
	await _pause_cycle("large keypad")
	await press(JOY_BUTTON_A)
	check(game.console.digits=="2","Selected key still enters the intended digit")
	await press(JOY_BUTTON_LEFT_SHOULDER)
	check(game.console.digits=="","Large keypad erases a digit with LB")
	if game.console.digits!="": await tap(KEY_BACKSPACE)
	for k in "6211":
		if not await select_action("digit|"+k): return
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.modal=="call" and game.items.number=="6211","Large keypad dials with RB")
	if game.modal=="dial": await tap(KEY_ENTER)
	if not check(game.modal=="call","Enter call"): return
	await frames(5)
	await press(JOY_BUTTON_DPAD_DOWN)
	await _pause_cycle("phone response")
	await dismiss()

func _archive() -> void:
	await press(JOY_BUTTON_START)
	var path:String=game.record.directory
	game.record.directory=game.record.path("settings")
	if not await select_action("save"):return
	check(game.mode=="pause" and is_instance_valid(game.menu.warning_banner) and game.menu.warning_banner.is_visible_in_tree(),"Save failure is visible while paused")
	game.record.directory=path
	await activate("save")
	check(game.mode=="play" and game._has("manual"),"Save retry succeeds without losing progress")
	if not game._campaign_ready(): return
	await press(JOY_BUTTON_START)
	if not await select_action("title"):return
	if not await select_action("campaign_menu"):return
	if not await select_action("campaign_new"):return
	await frames(18)
	await press(JOY_BUTTON_START)
	if not await select_action("title"):return
	if not await select_action("campaign_menu"):return
	if not await select_action("campaign_new"):return
	check(game.menu.active=="confirm" and focus()=="back","Default first choice preserves the campaign")
	await dismiss()
	check(game.menu.active=="campaign" and focus()=="campaign_continue","Cancel back to existing extended save")
	if game.menu.active=="campaign": await dismiss()

func exercise_scene() -> void:
	pad=true
	await _fresh()
	if not await select_action("new"): return
	await frames(115)
	await _objects()
	await _archive()
	await _long_keys()
