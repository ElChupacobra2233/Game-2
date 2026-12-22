extends "outros.gd"
## The closing report on every real route. A caller left on the line stays there
## until the operator lets go. Nothing else on the page can do it for them.
const RADIO := ["nine_minutes","no_carrier","low_count"]
const PHONE := ["low_water","chorus","staffed","late_relief","long_book"]
const HANDS := ["use","left","enter","esc","a","right","keypad","b"]

func send(hand:String,down:=true,echo:=false) -> void:
	var event:InputEvent
	if hand in ["a","b","x"]:
		event = InputEventJoypadButton.new()
		event.button_index = {"a":JOY_BUTTON_A,"b":JOY_BUTTON_B,"x":JOY_BUTTON_X}[hand]
	elif hand in ["left","right"]:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT if hand=="left" else MOUSE_BUTTON_RIGHT
		event.position = Vector2(640,360)
	else:
		event = InputEventKey.new()
		event.physical_keycode = {"use":KEY_E,"enter":KEY_ENTER,"keypad":KEY_KP_ENTER,"esc":KEY_ESCAPE,"skip":KEY_SPACE}[hand]
		event.keycode = event.physical_keycode
		event.echo = echo
	event.pressed = down
	root.push_input(event)

func tap(hand:String) -> void:
	send(hand)
	send(hand,false)

func step(seconds:float) -> void:
	for i in roundi(seconds*20.): game._process(.05)

func offered() -> Array:
	return game.menu.actions.map(func(b): return b.get_meta("command")) if game.menu.active=="ending" else []

func shots_of(id:String) -> int:
	return game.sound.get_children().filter(func(p): return p.get_meta("transient","")==id and not p.is_queued_for_deletion()).size()

func thunders() -> int:
	return range(3).reduce(func(sum,i): return sum+shots_of("thunder"+str(i)),0)

func held() -> bool:
	var feeds:Array = game.sound._feeds.keys()
	return feeds.size()>0 and feeds.all(func(p): return p.playing and p.stream.loop)

func pointer(shown:bool,which:String) -> void:
	# The headless display server has no pointer to ask about.
	if capture: check(Input.mouse_mode==(Input.MOUSE_MODE_VISIBLE if shown else Input.MOUSE_MODE_HIDDEN),which)

func opening(kind:String) -> void:
	game.begin({},kind in LATE)
	# Something for Retry to go back to.
	game._checkpoint()
	prepare(kind)

func play_out() -> void:
	for i in 250:
		game._process(.1)
		if game.mode=="ending": return

## Ruth's last question, heard out in full. The name can be read back or not.
func attended(reads:bool) -> void:
	game.begin({},true)
	var F = load("res://tests/campaign_fixture.gd")
	var route = game.shift.get_script().new()
	F.opening(route)
	F.route(route,"warning")
	F.respond(route,"warning",["patch:1:3","on","patch:5:5","patch:6:6"])
	F.until(route,route.book.last.at)
	F.acts(route,["red","hangup"])
	F.until(route,route._deadline("warning"))
	route.act("replay:last")
	route.finish_take("c6_last_safe_2")
	game.shift.restore(route.dump())
	game.shift.act("ruth_readback" if reads else "advance")
	check(game.shift.Relief.attendance(game.shift)==("readback" if reads else "listened"),"answer Ruth / "+str(reads))

func alone(kind:String,line:String) -> void:
	var menu = game.menu
	check(game.mode=="ending" and menu.active=="ending" and game.sign_off.stage=="report",kind+" / report first")
	check(offered().is_empty() and root.gui_get_focus_owner()==null,kind+" / nothing to press")
	check(game.closing.open_line==line and game.sound._open==line and held()==(line!=""),kind+" / line "+line)
	check(menu.open_cue.text=={"phone":"[ Open line ]","radio":"[ Rain on an open radio. ]","":""}[line],kind+" / cue")
	pointer(false,kind+" / no pointer on a page without buttons")
	check(shots_of("disconnect")==int(kind in ["first_entry","lost_station"]),kind+" / dead line only where the line is dead")

# Minutes of arc on a 43 inch television 2.5 m away. A capital in these faces is
# seven tenths of the type size. Sixteen can be read, twenty is comfortable.
func capital(points:float) -> float:
	var metres := .7*points*43.*.0254*.8716/1280.
	return rad_to_deg(atan(metres/2.5))*60.

func points(node:Label) -> float:
	return node.get_theme_font_size("font_size")

func type(kind:String) -> void:
	# Containers settle on the next frame.
	await process_frame
	var menu = game.menu
	if menu.plain:
		var words:Label = menu.page.find_children("*","Label",true,false).back()
		var frame:Control = words.get_parent().get_parent()
		check(menu.report==null and words.get_line_count()==words.text.count("\n")+1,kind+" / the report keeps its own lines")
		check(words.get_parent().size.y<=frame.size.y and frame.get_rect().end.y<=menu.open_cue.position.y,kind+" / nothing to scroll, nothing covered")
		check(capital(points(words))>=18.,kind+" / the report is readable from a sofa")
	else: sheet(kind)
	for words in [menu.open_cue,menu.open_prompt]:
		check(capital(points(words))>=19.9,kind+" / readable from a sofa %.1f"%capital(points(words)))
		check(words.position.y+words.size.y<=720.,kind+" / the prompt is on the screen")

## The same words, struck on the county's form.
func sheet(kind:String) -> void:
	var page = game.menu.report
	var words:String = game.shift.ending.substr(game.shift.ending.find("\n")+1).strip_edges()
	var rows:PackedStringArray = page.rows(words)
	check(rows.size()<=page.ROWS,kind+" / %d lines on the form"%rows.size())
	check(" ".join(rows)==" ".join(words.split("\n",false)),kind+" / every word of the report")
	# A line of the report never begins in the middle of a line on the form.
	for line in words.split("\n",false): check(Array(rows).any(func(row): return line.begins_with(row)),kind+" / new line / "+line)
	var struck := {}
	for hit in page.typed.hits:
		var box := Rect2(hit.at-Vector2(0.,hit.size*.72),Vector2(hit.size*page.PITCH,hit.size*.94))
		check(box.position.x>=page.MARGIN-4. and box.end.x<=942. and box.end.y<=page.PLACE.size.y-20.,kind+" / off the form / "+hit.mark)
		if hit.size==page.SIZE:
			var row:int = roundi((hit.at.y-page.NARRATIVE)/page.LINE)
			struck[row] = struck.get(row,"")+hit.mark
	for i in rows.size(): check(struck.get(i,"")==rows[i].replace(" ",""),kind+" / struck / "+rows[i])
	check(capital(page.SIZE)>=18.,kind+" / the report is readable from a sofa")
	check(game.menu.open_cue.position.y>=page.PLACE.end.y,kind+" / the cue lies below the sheet")
	# Nine minutes, from the desk's own clock.
	var stamp:String = page.stamp.hits.reduce(func(sum,hit): return sum+hit.mark,"")
	var closed:float = game.shift.time
	check(stamp.ends_with(game.shift._clock(closed-540.)) and stamp.begins_with("15NOV97" if closed-540.<780. else "16NOV97"),kind+" / received "+stamp)

func buttons(kind:String) -> void:
	check(offered()==["title","casebook","new","retry"],kind+" / leave first, second thoughts last "+str(offered()))
	var focus := root.gui_get_focus_owner()
	check(focus!=null and focus.get_meta("command","")=="title",kind+" / Main menu has the focus")
	pointer(true,kind+" / a pointer for the buttons")
	check(not game.menu.open_cue.visible and not game.menu.open_prompt.visible,kind+" / the line is gone from the page")
	for b in game.menu.actions:
		for state in ["normal","hover","pressed","focus"]:
			var style:StyleBoxFlat = b.get_theme_stylebox(state)
			for tint in [style.bg_color,style.border_color]:
				check(tint.a<.2 or tint.s<.5 or (tint.h>.05 and tint.h<.95),kind+" / no red on "+b.text)

## Nothing may offer a way out over somebody's reading. Four words a second is
## quick for a page nobody has seen before.
func reading(kind:String) -> float:
	var words:int = game.shift.ending.replace("\n"," ").split(" ",false).size()
	check(game.sign_off._read>=words/4. and game.sign_off._read<=words/3.+1.5,kind+" / %.1f s for %d words"%[game.sign_off._read,words])
	return game.sign_off._read

## The way an impatient player gets to the prompt.
func hurry() -> void:
	step(.6)
	tap("use")
	check(game.sign_off.stage=="asked" and held(),"a press brings the prompt up")
	step(.6)

func hang_up(kind:String,hand:String,line:String) -> void:
	var menu = game.menu
	var page = game.sign_off
	var glyph := "B    " if hand in ["a","b"] else "E    "
	var words:String = glyph+("Sign off" if line=="radio" else "Hang up")
	# The key that skipped the scene is still on its way.
	step(.2)
	tap(hand)
	check(page.stage=="report",kind+" / too early for "+hand)
	step(reading(kind)-.4)
	check(page.stage=="report" and menu.open_cue.is_visible_in_tree() and menu.open_cue.modulate.a==1. and menu.open_prompt.text=="",kind+" / the sound is named before the prompt")
	step(.3)
	check(page.stage=="asked" and menu.open_prompt.is_visible_in_tree() and menu.open_prompt.text==words,kind+" / prompt "+menu.open_prompt.text)
	tap(hand)
	check(page.stage=="asked",kind+" / a press already under way")
	# Ten minutes. Nobody hangs up for the player.
	for i in 600: game._process(1.)
	check(page.stage=="asked" and game.mode=="ending" and offered().is_empty() and held(),kind+" / no time limit")
	for other in ["skip","x"]: tap(other)
	check(page.stage=="asked",kind+" / skipping is not hanging up")
	tap(hand)
	check(page.stage=="closed" and game.mode=="ending" and menu.active=="ending",kind+" / "+hand+" hangs up and stays on the page")
	check(shots_of("hangup")==int(line=="phone") and shots_of("clear")==int(line=="radio"),kind+" / the right switch")
	check(not menu.open_cue.visible and not menu.open_prompt.visible,kind+" / nothing left to do")
	for i in 5: game.sound._process(.05)
	check(game.sound._feeds.is_empty(),kind+" / line out")
	step(1.3)
	for key in HANDS: tap(key)
	check(page.stage=="closed" and offered().is_empty() and game.mode=="ending",kind+" / silence cannot be hurried")
	step(.25)
	check(page.stage=="free",kind+" / then a way out")
	for key in ["enter","a","esc","b"]: tap(key)
	check(game.mode=="ending" and menu.active=="ending",kind+" / a late press does not leave the page")
	step(.5)
	buttons(kind)

## What is left of the rain on the roof by the time it reaches the ear.
func rain() -> float:
	var mix = game.sound
	return mix._tracks.roof.volume_linear/((.28-.105*mix._hall)*mix._rain)*AudioServer.get_bus_volume_linear(mix._index("weather"))/mix._vol_weather

func room() -> void:
	# The weather falls back behind the line, stops with it, then returns.
	opening("low_water")
	for i in 20: game.sound._process(.1)
	play_out()
	var levels := []
	for i in 160:
		game.sound._process(.05)
		if i>60: levels.append(linear_to_db(game.sound._feeds.keys()[0].volume_linear))
	check(absf(rain()-.07)<.01,"room behind the line %.3f"%rain())
	check(levels.max()-levels.min()>1.5 and levels.max()-levels.min()<4.,"the line keeps moving %.2f dB"%[levels.max()-levels.min()])
	game.sound.thunder_at(Vector3(0,4,-12))
	check(thunders()==0,"no thunder over it")
	hurry()
	tap("use")
	for i in 20: game.sound._process(.05)
	check(rain()<.001,"nothing at all after the click")
	for i in 200: game.sound._process(.05)
	check(rain()>.9,"the room comes back %.2f"%rain())
	game.sound.thunder_at(Vector3(0,4,-12))
	check(thunders()==1,"and the storm with it")
	# Without a line it falls back all the same, and returns with the buttons.
	opening("carbon")
	for i in 20: game.sound._process(.1)
	play_out()
	for i in 160: game.sound._process(.05)
	check(absf(rain()-.07)<.01 and game.sound._feeds.is_empty(),"room behind the report %.3f"%rain())
	step(reading("carbon")+.1)
	check(shots_of("hangup")==0 and shots_of("clear")==0,"nothing to put down")
	for i in 10: game.sound._process(.05)
	check(rain()<.3,"no hurry %.2f"%rain())
	for i in 200: game.sound._process(.05)
	check(rain()>.9,"the room is back behind the buttons %.2f"%rain())
	# Thunder already on its way over goes with the rest of the weather.
	game.sound.thunder_at(Vector3(0,4,-12))
	game.sound.hold_line("",true)
	for i in 120: game.sound._process(.05)
	check(game.sound._rumble.playing and game.sound._rumble.volume_linear<.07,"the thunder rolls off %.2f"%game.sound._rumble.volume_linear)

func score() -> void:
	opening("chorus")
	play_out()
	for i in 200: game.sound._process(.05)
	check(not game.sound._score._score.playing and game.sound._score.ending=="chorus","the score waits for the receiver")
	hurry()
	tap("a")
	for i in 40: game.sound._process(.05)
	check(not game.sound._score._score.playing,"silence first")
	for i in 60: game.sound._process(.05)
	check(game.sound._score._score.playing,"then the closing cue")
	# With nobody to wait for it starts on the last picture and has it alone.
	opening("county_line")
	play_out()
	for i in 200: game.sound._process(.05)
	var cue:AudioStreamPlayer = game.sound._score._score
	check(cue.playing and cue.volume_linear*AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(cue.bus))>.4*game.sound._vol_weather and rain()<.08,"the closing cue without the rain %.2f %.2f"%[cue.volume_linear,rain()])

func run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-sign-off-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.set_process(false)
	game.sound.set_process(false)
	await physics_frame
	var open := []
	var shut := 0
	for kind in game.closing.CUTS:
		if kind in LATE and not game._campaign_ready(): continue
		var line:String = "radio" if kind in RADIO else ("phone" if kind in PHONE else "")
		# The bracketed text is a sound cue. Speech captions are not its switch.
		game.prefs.subtitles = open.size()%2==0
		opening(kind)
		play_out()
		alone(kind,line)
		await type(kind)
		if kind=="low_water": check(game.closing.cuts.back()[0]=="attendance","the last picture is the count")
		if line!="":
			hang_up(kind,HANDS[open.size()%HANDS.size()],line)
			open.append(kind)
			continue
		step(.4)
		for hand in HANDS: tap(hand)
		check(game.sign_off.stage=="report",kind+" / the key that skipped the scene")
		step(reading(kind)-.6)
		for hand in ["skip","x"]: tap(hand)
		check(game.sign_off.stage=="report" and offered().is_empty() and game.mode=="ending",kind+" / the report alone")
		# Whoever has read it can ask for the rest. That press chooses nothing.
		if shut%2==0: tap(HANDS[shut%HANDS.size()])
		else: step(.3)
		check(game.sign_off.stage=="free",kind+" / then a way out")
		for hand in HANDS: tap(hand)
		check(game.mode=="ending" and game.menu.active=="ending",kind+" / nobody leaves by accident")
		step(.55)
		buttons(kind)
		shut += 1
	check(open.size()==(8 if game._campaign_ready() else 3),"open endings "+str(open))
	# The longest report of all. Nobody can scroll it while the line is open.
	# High contrast keeps it white on black.
	for contrast in [false,true]:
		game.prefs.contrast = contrast
		game._apply()
		opening("low_water")
		game.shift.ending = game.shift.ending.replace("\n\n","\n\nPine Rest became a clinic. No dry beds remain.\n\n")
		play_out()
		check((game.menu.report==null)==contrast,"the sheet and high contrast")
		await type("low_water, clinic"+(", plain" if contrast else ""))
		reading("low_water, clinic")
	game.prefs.contrast = false
	game._apply()
	game.prefs.subtitles = true
	# Every hand on every edition, whichever endings it ships with.
	for i in range(open.size(),HANDS.size()):
		opening("nine_minutes")
		play_out()
		hang_up("nine_minutes",HANDS[i],"radio")
	if game._campaign_ready():
		for reads in [false,true]:
			attended(reads)
			play_out()
			alone("long_book","" if reads else "phone")
		score()
	room()

	# An early press asks. It does not answer. The glyph follows the hand.
	opening("nine_minutes")
	play_out()
	step(.8)
	tap("b")
	check(game.sign_off.stage=="asked" and game.menu.open_prompt.text=="B    Sign off" and held(),"a press brings the prompt up")
	step(.1)
	tap("b")
	check(game.sign_off.stage=="asked","a double press hangs up on nobody")
	game.prefs.keys_map.use = KEY_G
	game._apply()
	send("skip")
	step(.6)
	check(game.menu.open_prompt.text==game.hud.keys.use+"    Sign off" and game.hud.keys.use=="G","the remapped key is on the prompt")
	tap("use")
	check(game.sign_off.stage=="asked","the old key does nothing")
	game.prefs.keys_map.use = KEY_E
	game._apply()
	# Somebody looks something up in another window, then clicks on this one.
	# The desktop may report the return before the click, after it or never.
	for told in ["before","after","never"]:
		game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		step(90.)
		if told=="before": game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
		tap("left")
		if told=="after": game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
		tap("left")
		check(game.sign_off.stage=="asked" and held(),"fetching the window back is not an answer / told "+told)
		step(.6)
	# Another page and back. Nobody is put on the line again.
	tap("use")
	check(game.sign_off.stage=="closed","the next press is")
	step(1.)
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	step(1.6)
	tap("left")
	step(.2)
	tap("enter")
	check(game.mode=="ending" and game.menu.active=="ending","nor is it meant for a button")
	step(.4)
	for page in ["casebook","new"]:
		game._command(page)
		check(game.menu.active==("casebook" if page=="casebook" else "confirm"),"leave the report for "+page)
		step(3.)
		tap("esc" if page=="casebook" else "b")
		buttons("Back from "+page)
		check(game.sign_off.stage=="free" and game.sound._open=="" and game.menu.choices.modulate.a==1.,"straight back to the buttons from "+page)
	tap("esc")
	check(game.mode=="title","Esc leaves once the line is closed")

	# Holding the skip key through the end of the scene.
	for key in ["skip","use"]:
		opening("low_water")
		step(2.)
		send(key)
		for i in 200:
			if key=="use" and game.closing.seconds>10.: break
			game._process(.05)
			send(key,true,true)
		if key=="use":
			check(game.mode=="play","Use does not skip the scene")
			send("skip")
			for i in 200:
				game._process(.05)
				send(key,true,true)
		check(game.mode=="ending" and game.sign_off.stage=="asked" and held(),"holding "+key+" does not hang up")
		send(key,false)
	# Retry with the caller still there, and after.
	for closed in [false,true]:
		if closed:
			opening("low_water")
			play_out()
			hurry()
			tap("left")
			step(2.2)
		check((game.sound._open=="")==closed,"retry / line")
		game._command("retry")
		check(game.mode=="play" and game.shift.ending=="" and game.sound._open=="" and game.sound._feeds.is_empty(),"nobody follows the player back")
		check(not game.sound._alone and game.sound._recovery==.68,"ordinary room after a retry")
	# An old save can arrive without a checkpoint to go back to.
	opening("carbon")
	game.checkpoint_data = {}
	play_out()
	step(reading("carbon")+.1)
	check(offered()==["title","casebook","new"],"no empty offer")

	# Close the window on the caller.
	opening("nine_minutes")
	play_out()
	hurry()
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint","afterhours"]:
		game.record.erase(slot)
	game._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(game.quitting and game.sound._feeds.is_empty(),"a closing window drops the line")
	check(game.sound.get_children().all(func(p): return not (p is AudioStreamPlayer or p is AudioStreamPlayer3D) or not p.playing),"no sound left running")
	print("Sign off checks: ",checks," errors: ",errors)
	# The ordinary shutdown ends the run.
	if errors>0: quit(1)
