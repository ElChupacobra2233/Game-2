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
	check(game.shift.time==at,"No elapsed shift while paused at "+label)
	await press(JOY_BUTTON_START)
	check(game.mode=="play","Resume "+label)
	check(focus()==choice and choice!="(none)","Retain "+label+" "+choice)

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
