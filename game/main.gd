extends Node3D
## The station hosts a deterministic dispatch shift. UI, spatial sound and camera do not own outcomes.
const Shift = preload("res://sim/shift.gd")
const Record = preload("res://record.gd")
const Operator = preload("res://dispatcher.gd")
const Menu = preload("res://ui/menu.gd")
const Hud = preload("res://ui/hud.gd")
const Console = preload("res://ui/console.gd")
const Documents = preload("res://ui/documents.gd")
const Dialogue = preload("res://dialogue.gd")
const DEFAULTS := {
	"master":0.86,"speech":1.0,"ambience":0.82,"sensitivity":1.0,"invert":false,"look_speed":1.0,
	"field":63.0,"sway":0.72,"brightness":1.05,"subtitles":true,"caption_size":23,"guide":true,
	"flash_reduce":false,"grain":true,"fullscreen":false,"shadows":true,"msaa":true
}
const INITIAL := {"lamp":true,"fan":true,"drawer":false,"lights":true,"cabinet":false,
	"frequency":"162.4","receiver":"","markers":[],"notes":"","number":"","witnessed":false}
var prefs := DEFAULTS.duplicate()
var items := INITIAL.duplicate(true)
var record := Record.new()
var director := preload("res://director.gd").new()
var profile := preload("res://profile.gd").new()
var world := Node3D.new()
var environment := Environment.new()
var player := Operator.new()
var menu := Menu.new()
var hud := Hud.new()
var console := Console.new()
var documents := Documents.new()
var feed := preload("res://ui/surveillance.gd").new()
var dialogue := Dialogue.new()
var storm
var station
var desk
var sound
var shift
var vignette := ShaderMaterial.new()
var mode := "title"
var in_game := false
var modal := ""
var last_ringing := ""
var silence := 0.0
var autosave := 0.0
var last_second := -1
var curtain := 0.0
var gamepad := false

var quitting := false
var ui_ready := false
var lens_time := 0.0
var ending_delay := -1.0
var shadows := []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	if not InputMap.action_has_event("ui_accept",accept):
		InputMap.action_add_event("ui_accept",accept)
	get_tree().auto_accept_quit = false
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.name = "Station"
	add_child(world)
	_environment()
	world.add_child(player)
	station = preload("res://world/station.gd").new()
	world.add_child(station)
	storm = preload("res://storm/storm.gd").new()
	world.add_child(storm)
	desk = preload("res://desk/desk.gd").new()
	world.add_child(desk)
	sound = preload("res://sound/sound.gd").new()
	world.add_child(sound)
	if sound.has_signal("leak_impact") and station.has_method("leak_impact"):
		sound.connect("leak_impact",Callable(station,"leak_impact"))
	player.footfall.connect(_step)
	storm.thunder.connect(_effect.bind("thunder"))
	storm.witnessed.connect(func(): items.witnessed = true)
	_interface()
	dialogue.sound = sound
	dialogue.hud = hud
	dialogue.heard.connect(_heard)
	_bind_shift()
	for node in world.find_children("*","Light3D",true,false):
		if node.shadow_enabled: shadows.append(node)
	director.sound.connect(sound.fx)
	director.caption.connect(hud.message)
	profile.setup(record)
	profile.write_failed.connect(hud.message.bind("Case file could not be written."))
	prefs.merge(record.read("settings"),true)
	_apply()
	ui_ready = true
	_title()

func _environment() -> void:
	var sky := WorldEnvironment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("20394f")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("94acbb")
	environment.ambient_light_energy = 0.28
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.05
	environment.fog_enabled = true
	environment.fog_light_color = Color("274259")
	environment.fog_density = 0.015
	environment.fog_sky_affect = 0.3
	sky.environment = environment
	world.add_child(sky)

func _interface() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var film := ColorRect.new()
	layer.add_child(film)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.shader = preload("res://ui/surface.gdshader")
	film.material = vignette
	for panel in [console,documents,feed,hud,menu]:
		layer.add_child(panel)
		panel.command.connect(_command)
		panel.adjustment.connect(_adjust)
	documents.pin_at.connect(_pin)
	documents.changed_notes.connect(func(text:String): items.notes = text)

func _bind_shift() -> void:
	shift = Shift.new()
	shift.line.connect(dialogue.enqueue)
	shift.effect.connect(_effect)
	shift.alert.connect(hud.message)
	shift.checkpoint.connect(_checkpoint)

func _apply() -> void:
	player.sensitivity = prefs.sensitivity
	player.invert = prefs.invert
	player.look_speed = prefs.look_speed
	player.sway = prefs.sway
	player.field = prefs.field
	dialogue.prefs = prefs
	environment.tonemap_exposure = prefs.brightness
	sound.levels(prefs.master,prefs.ambience,prefs.speech)
	vignette.set_shader_parameter("amount",0.021 if prefs.grain else 0.0)
	for light in shadows:
		light.shadow_enabled = prefs.shadows
	get_viewport().msaa_3d = Viewport.MSAA_2X if prefs.msaa else Viewport.MSAA_DISABLED
	if DisplayServer.get_name()!="headless":
		var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		if prefs.fullscreen != full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if prefs.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	if not dialogue.current.is_empty():
		var line:Dictionary = dialogue.current
		hud.caption(line.speaker,line.text if prefs.subtitles or line.speaker.is_empty() else "",prefs.caption_size)

func _adjust(id:String,value:float) -> void:
	prefs[id] = value
	_apply()

func _sync() -> void:
	var state := items.duplicate()
	var tape:bool = str(dialogue.current.get("id","")).begins_with("handover_")
	state.tape_playing = tape
	state.radio_playing = dialogue.busy() and items.receiver=="" and not tape
	state.payphone = items.receiver=="beige" and items.number=="0188"
	state.double = (modal=="peephole" and shift.horror>=5) or _camera_echo()
	state.afterimage = shift.state.seen.has("double") and modal!="peephole"
	state.double_time = minf(1.23,feed.age) if modal=="feeds" else lens_time
	state.merge({"time":shift.time,"power":shift.power,"rain":shift.rain,"screen":shift.screen,
		"ringing":shift.ringing if items.receiver!=shift.ringing else "","horror":shift.horror,
		"title":mode=="title","watching":mode=="play" and modal in ["","window"],"silent":silence>0,"silence":silence>0,"reduced_flashes":prefs.flash_reduce,"flicker":not prefs.flash_reduce})
	player.tether = items.receiver!=""
	station.sync(state)
	storm.sync(state)
	desk.sync(state)
	sound.sync(state)

func _mouse() -> void:
	var free := mode=="play" and modal==""
	player.walking = free
	var capture := free or (mode=="play" and modal in ["peephole","window"])
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
	menu.visible = mode!="play"
	console.visible = mode=="play" and console.active!=""
	documents.visible = mode=="play" and documents.active!=""
	hud.visible = mode=="play"
	feed.visible = mode=="play" and modal=="feeds"

func _title() -> void:
	get_tree().paused = false
	mode = "title"
	in_game = false
	dialogue.clear()
	_reset_views()
	player.reset()
	player.cinematic = true
	player.title_camera(0)
	items = INITIAL.duplicate(true)
	_bind_shift()
	silence = 0
	_sync()
	_mouse()
	menu.front(_has("auto"),not profile.earned.is_empty())

func _reset_views() -> void:
	console.exit()
	documents.close()
	menu.clear()
	modal = ""
	curtain = 0
	vignette.set_shader_parameter("fade",0.0)
	vignette.set_shader_parameter("aperture",0.0)
	ending_delay = -1

func begin(data:Dictionary={}) -> void:
	get_tree().paused = false
	dialogue.clear()
	_reset_views()
	_bind_shift()
	player.reset()
	items = INITIAL.duplicate(true)
	director.restore(data.get("director",{}))
	in_game = true
	mode = "play"
	autosave = 0
	silence = 0
	last_second = -1
	hud.alert_timer = 0
	hud.intro_timer = 0
	hud.help_timer = 0
	hud.shown_task = ""
	if data.is_empty():
		record.erase("checkpoint")
		record.erase("manual")
		hud.opening()
		curtain = 1
	else:
		shift.restore(data.shift)
		items.merge(data.items.duplicate(true),true)
		player.restore(data.player)
		dialogue.queue = data.get("queue",[]).duplicate(true)
		silence = data.get("silence",0.0)
		_restore_view(data.get("view",{}))
		hud.message("Shift restored   /   "+clock_text())
	last_ringing = shift.ringing
	_sync()
	_mouse()
	if data.is_empty():
		_checkpoint()
	else:
		_save("auto")

func _restore_view(view:Dictionary) -> void:
	modal = view.get("modal","")
	if items.receiver=="red": modal = ""
	if items.receiver=="beige": modal = "dial" if items.number.is_empty() else "call"
	_mouse()
	match modal:
		"dial":
			console.dial()
			console.digits = view.get("digits","")
			console.update_digits()
			console.focus_first.call_deferred()
			if console.digits.is_empty(): sound.fx("dial")
		"crt","radio","call","cabinet","door","units": _refresh_panel(true)
		"feeds": _feed(int(view.get("channel",0)))
		"window","peephole":
			_lens(true)
			lens_time = view.get("lens",0.0)
		"notes":
			documents.visible = true
			documents.journal(items.notes,shift.history,shift.objective,clock_text(),false)
		"map","photo","archive","directory":
			documents.visible = true
			var path := "photo_late" if modal=="photo" and shift.horror>=2 else modal
			documents.document(path,items.markers)
			documents.change_zoom(view.get("zoom",1.0))
			documents.sheet.position = view.get("pan",documents.sheet.position)
			documents.confine()
			if view.get("reading",false):
				documents.toggle_read()
				documents.reader.set_deferred("scroll_vertical",int(view.get("scroll",0)))
		_: modal = ""

func _store_view() -> Dictionary:
	var view := {"modal":modal,"digits":console.digits,"channel":feed.channel,"lens":lens_time}
	if modal in ["map","photo","directory","archive"] and is_instance_valid(documents.sheet):
		view.zoom = documents.zoom_factor
		view.pan = documents.sheet.position
		view.reading = documents.reading
		view.scroll = documents.reader.scroll_vertical
	return view

func _has(slot:String) -> bool:
	var data := record.read(slot)
	return data.has_all(["shift","player","items"]) and data.shift is Dictionary and data.shift.has_all(["time","state","history"]) and data.items is Dictionary and data.player is Dictionary and data.player.has_all(["at","yaw","pitch","torch"])

func _save(slot:String, clean:bool=false) -> bool:
	if not in_game or shift.ending!="": return false
	var data := {"director":director.memory.duplicate(),"view":{} if clean else _store_view(),"shift":shift.dump(),"items":items.duplicate(true),"player":player.store(),"queue":dialogue.dump(),"silence":silence}
	if clean:
		data.items.receiver = ""
		data.items.number = ""
		data.shift.state.contact = ""
		data.shift.state.skip = false
		data.queue = []
	var ok := record.write(slot,data)
	if not ok: hud.message("Unable to save shift. Check available disk space.")
	return ok

func _checkpoint() -> void:
	_save("checkpoint",true)
	_save("auto",true)
	autosave = 0

func _load_slot(slot:String) -> void:
	if _has(slot):
		begin(record.read(slot))
	else:
		hud.message("No readable save in that slot.")

func _pause() -> void:
	mode = "pause"
	get_tree().paused = true
	_mouse()
	menu.pause_menu(_has("manual"),_has("checkpoint"),clock_text(),shift.objective)

func _resume() -> void:
	mode = "play"
	get_tree().paused = false
	menu.clear()
	_mouse()
	if console.active!="": console.focus_first()
	if modal=="feeds": feed.actions[feed.channel].grab_focus()
	if documents.reading: documents.paper_toggle.grab_focus()
	elif modal=="notes": documents.focus_first()

func _back_menu() -> void:
	if menu.active=="settings":
		record.write("settings",prefs)
	if mode=="pause":
		_pause()
	elif mode=="ending":
		menu.end_card(shift.ending,_has("checkpoint"))
	else:
		menu.front(_has("auto"),not profile.earned.is_empty())

func _notification(what:int) -> void:
	if not ui_ready or quitting: return
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT and mode=="play":
		_pause()

func _quit() -> void:
	if quitting: return
	quitting = true
	profile.flush()
	if in_game: _save("auto")
	record.write("settings",prefs)
	sound.shutdown()
	await get_tree().create_timer(0.32).timeout
	get_tree().quit()

func _command(id:String) -> void:
	if mode=="play":
		_panel_command(id)
		return
	if mode!="pause": sound.fx("click")
	if id.begins_with("report|"):
		menu.casebook(profile,id.get_slice("|",1))
		return
	if id.begins_with("toggle|"):
		var key := id.get_slice("|",1)
		prefs[key] = not prefs[key]
		for b in menu.actions:
			if b.get_meta("pref","")==key:
				b.text = "On" if prefs[key] else "Off"
		_apply()
		return
	match id:
		"back": _back_menu()
		"defaults":
			prefs = DEFAULTS.duplicate()
			_apply()
			menu.settings(prefs)
		"settings": menu.settings(prefs)
		"help": menu.help()
		"credits": menu.credits()
		"casebook": menu.casebook(profile)
		"new":
			if _has("auto"):
				menu.confirm("new","Start over? This replaces the saved shift and its checkpoints.","Begin new shift")
			else: begin()
		"yes|new": begin()
		"continue": _load_slot("auto")
		"resume": _resume()
		"save":
			if _save("manual"):
				_save("auto")
				_resume()
				hud.message("Shift saved   /   "+clock_text())
		"load": menu.confirm("load","Load the saved shift and leave the current moment?","Load shift")
		"yes|load": _load_slot("manual")
		"retry":
			if mode=="ending": _load_slot("checkpoint")
			else: menu.confirm("retry","Return to the most recent incoming incident?","Retry")
		"yes|retry": _load_slot("checkpoint")
		"title":
			if in_game and shift.ending=="" and not _save("auto"): return
			_title()
		"quit": _quit()

func clock_text() -> String:
	var t := (int(shift.time)+85620)%86400
	return "%02d:%02d:%02d" % [t/3600,(t/60)%60,t%60]

func _step() -> void:
	sound.fx("step")
	director.footfall(shift,player.position)

func _effect(id:String) -> void:
	if id=="silence": silence = 7.0
	if id=="knock":
		hud.message("[ Three knocks at the front door ]")
	if id=="wet_step": hud.message("[ A wet footstep in the hall ]",2.6)
	sound.fx(id)

func _heard(id:String) -> void:
	if id=="self_0": shift.act("heard:self_0")
	if id=="booth_1": profile.unlock("PARTY_LINE")

func _input(event:InputEvent) -> void:
	if not ui_ready or quitting: return
	if event is InputEventJoypadButton:
		gamepad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		gamepad = false
	hud.use_pad = gamepad
	documents.use_pad = gamepad
	if mode=="play" and event is InputEventMouseMotion and modal=="":
		player.look(event.relative)
		return
	if not event.is_pressed() or event.is_echo(): return
	var key := KEY_NONE
	var pad := -1
	var mouse := 0
	if event is InputEventKey:
		key = event.keycode
		if key==KEY_NONE: key = event.physical_keycode
	if event is InputEventJoypadButton: pad = event.button_index
	if event is InputEventMouseButton: mouse = event.button_index
	var cancel := key==KEY_ESCAPE or pad==JOY_BUTTON_B
	var pause := pad==JOY_BUTTON_START or key==KEY_P
	if mode=="play" and shift.ending!="":
		if key==KEY_SPACE or pad==JOY_BUTTON_X:
			dialogue.skip()
		get_viewport().set_input_as_handled()
		return
	if mode!="play":
		if cancel or (pause and mode=="pause"):
			if menu.active=="pause": _resume()
			elif menu.active=="ending": _title()
			elif menu.active!="title": _back_menu()
			get_viewport().set_input_as_handled()
		return
	var typing:bool = modal=="notes" and is_instance_valid(documents.editor) and documents.editor.has_focus()
	if cancel or (mouse==MOUSE_BUTTON_RIGHT and (modal!="" or items.receiver!="")):
		if modal!="" or items.receiver!="": _close()
		else: _pause()
	elif pad==JOY_BUTTON_START or (not typing and key==KEY_P):
		_pause()
	elif key==KEY_TAB or pad==JOY_BUTTON_BACK:
		if modal=="notes": _close()
		elif modal=="" and items.receiver=="": use("notes",false)
	elif typing: return
	elif key==KEY_SPACE or pad==JOY_BUTTON_X:
		if dialogue.busy(): dialogue.skip()
		else: return
	elif key==KEY_F5:
		if _save("manual"):
			_save("auto")
			hud.message("Shift saved   /   "+clock_text())
	elif key==KEY_F9:
		if _has("manual"):
			_pause()
			_command("load")
		else: hud.message("No manual save.")
	elif modal=="dial" and key!=KEY_NONE:
		if key>=KEY_0 and key<=KEY_9: _digit(str(key-KEY_0))
		elif key>=KEY_KP_0 and key<=KEY_KP_9: _digit(str(key-KEY_KP_0))
		elif key==KEY_BACKSPACE: _digit("DEL")
		elif key in [KEY_ENTER,KEY_KP_ENTER] and not console.digits.is_empty(): _digit("CALL")
		else: return
	elif modal in ["directory","archive","map","photo"]:
		if key==KEY_T or pad==JOY_BUTTON_Y: documents.toggle_read()
		elif key in [KEY_EQUAL,KEY_PLUS] or pad==JOY_BUTTON_RIGHT_SHOULDER: documents.change_zoom(1.25,documents.cursor)
		elif key==KEY_MINUS or pad==JOY_BUTTON_LEFT_SHOULDER: documents.change_zoom(0.8,documents.cursor)
		elif pad==JOY_BUTTON_A and not documents.reading: documents.map_pin(documents.cursor)
		elif key==KEY_E: _close()
		else: return
	elif modal=="feeds":
		if key in [KEY_1,KEY_2,KEY_3]: _feed(key-KEY_1)
		elif pad==JOY_BUTTON_LEFT_SHOULDER: _feed(feed.channel-1)
		elif pad==JOY_BUTTON_RIGHT_SHOULDER: _feed(feed.channel+1)
		else: return
	elif modal in ["peephole","window"]:
		if key==KEY_E or mouse==MOUSE_BUTTON_LEFT or pad==JOY_BUTTON_A: _close()
		else: return
	elif modal!="": return
	elif key==KEY_E or pad==JOY_BUTTON_A or mouse==MOUSE_BUTTON_LEFT:
		if items.receiver!="": _close()
		else: use(player.target)
	elif key==KEY_F or pad==JOY_BUTTON_Y:
		player.torch.visible = not player.torch.visible
		sound.fx("switch")
	elif key==KEY_R or pad==JOY_BUTTON_RIGHT_STICK:
		player.turn_back()
	else: return
	get_viewport().set_input_as_handled()

func use(id:String,typing:bool=true) -> void:
	if id=="": return
	match id:
		"red","beige":
			dialogue.clear()
			items.receiver = id
			items.number = ""
			sound.fx("pickup")
			if id=="beige" and shift.ringing!=id:
				modal = "dial"
				console.dial()
				console.focus_first.call_deferred()
				sound.fx("dial")
			else:
				var incoming:bool = shift.ringing==id
				shift.act(id)
				if id=="beige":
					items.number = "6211"
					modal = "call"
				elif not incoming and not dialogue.busy(): hud.message("[ Open line ]")
		"tape":
			dialogue.clear()
			sound.fx("key")
			shift.act(id)
		"crt","radio":
			modal = id
			sound.fx("key" if id=="crt" else "static")
			if id=="radio": shift.act("radio:"+items.frequency)
		"notes":
			sound.fx("paper")
			shift.act(id)
			modal = id
			documents.visible = true
			documents.journal(items.notes,shift.history,shift.objective,clock_text(),typing and not gamepad)
		"directory","photo","map","archive":
			sound.fx("paper")
			shift.act(id)
			modal = id
			if id=="archive": items.cabinet = true
			var path := id
			if id=="photo" and shift.horror>=2 and ResourceLoader.exists("res://art/photo_late.png"):
				path = "photo_late"
			documents.visible = true
			documents.document(path,items.markers)
		"drawer","cabinet","lamp","fan","switch":
			var item := "lights" if id=="switch" else id
			items[item] = not items[item]
			sound.fx("drawer" if id in ["drawer","cabinet"] else "switch")
			shift.act(id)
			if id=="cabinet" and items.cabinet: modal = id
		"breaker": shift.act(id)
		"clock":
			shift.act(id)
			hud.message(clock_text()+"    /    "+("15 NOV 1997" if shift.time<780 else "16 NOV 1997"))
		"door":
			shift.act(id)
			if not shift.options("door").is_empty(): modal = id
		"window","peephole":
			shift.act(id)
			modal = id
			_lens(true)
		_: shift.act(id)
	_mouse()
	_refresh_panel(true)
	_sync()

func _camera_echo() -> bool:
	return modal=="feeds" and feed.channel==2 and shift.power and shift.horror>=2 and shift.state.changed>0

func _feed(index:int) -> void:
	sound.fx("static")
	console.exit()
	modal = "feeds"
	player.cinematic = true
	player.velocity = Vector3.ZERO
	feed.tune(player.camera,index,prefs.flash_reduce)
	feed.update_frame(0,shift,_camera_echo())
	_mouse()

func _return_terminal() -> void:
	_lens(false)
	modal = "crt"
	feed.visible = false
	_mouse()
	_refresh_panel(true)

func _close() -> void:
	if modal=="units":
		modal = "crt"
		_refresh_panel(true)
		return
	if modal=="feeds":
		_return_terminal()
		return
	if modal in ["window","peephole"]: hud.alert_timer = 0
	if items.receiver!="":
		items.receiver = ""
		items.number = ""
		dialogue.clear()
		sound.fx("hangup")
		shift.act("hangup")
	elif modal in ["peephole","window"]:
		_lens(false)
	elif documents.active!="":
		sound.fx("paper")
	elif modal=="crt":
		shift.act("skip_cancel")
	else:
		sound.fx("click")
	modal = ""
	documents.close()
	console.exit()
	_mouse()
	_sync()

func _refresh_panel(force:bool=false) -> void:
	if modal=="units":
		var board:Dictionary = console.field_options(shift)
		if force or not console.active=="units" or board.keys()!=console.current_options.keys():
			console.terminal(console.dispatch_summary(shift),shift.history,board,"FIELD STATUS")
			console.active = "units"
			console.visible = mode=="play"
			console.focus_first()
		else:
			console.current_options=board
			console.screen_text.text=console.dispatch_summary(shift)
			for b in console.actions:
				var key:String = b.get_meta("command","").trim_prefix("act|")
				if board.has(key): b.text = board[key]
		return
	if modal not in ["radio","crt","door","cabinet","call"]: return
	var context:String = "radio:"+items.frequency if modal=="radio" else modal
	var choices:Dictionary = shift.options(context)
	if modal=="crt" and not shift.state.skip:
		choices["feeds"] = "Security monitors   /   CCTV"
		choices["units"] = "Roads, units and call deadlines"
	if not force and console.active==modal and choices==console.current_options:
		if modal=="crt": console.screen_text.text = shift.screen
		return
	match modal:
		"radio": console.radio(items.frequency,choices)
		"crt": console.terminal(shift.screen,shift.history,choices)
		"door": console.decisions(modal,choices,"EXTERIOR   /   BOLTED")
		"cabinet": console.decisions(modal,choices,"ARCHIVE   /   B–64")
		"call": console.telephone(items.receiver,choices,items.number)
	console.visible = mode=="play"
	console.focus_first()

func _panel_command(id:String) -> void:
	var arg := id.get_slice("|",1)
	match id.get_slice("|",0):
		"close": _close()
		"view": _feed(int(arg))
		"return_crt": _return_terminal()
		"read": documents.toggle_read()
		"pin":
			if documents.PIN_SPOTS.has(arg):
				_pin(documents.PIN_SPOTS[arg])
				documents.draw_marks()
				hud.message("Last marker   /   "+str(shift.state.get("pin","none")),1.8)
		"zoom_in": documents.change_zoom(1.25)
		"zoom_out": documents.change_zoom(0.8)
		"digit": _digit(arg)
		"tune":
			sound.fx("static")
			items.frequency = arg
			shift.act("radio:"+arg)
			_refresh_panel(true)
		"act":
			if not console.current_options.has(arg): return
			if arg=="units" or arg=="back_log":
				modal = "units" if arg=="units" else "crt"
				sound.fx("key")
				_refresh_panel(true)
				return
			if arg=="staff":
				var available:Dictionary = shift.town.get("available",{})
				var summary := PackedStringArray()
				for unit in available: summary.append(str(unit).capitalize()+(" available" if available[unit] else " assigned"))
				hud.message("    /    ".join(summary))
				return
			if arg.begins_with("deadline:"):
				hud.message(shift.objective)
				return
			if arg=="feeds":
				_feed(0)
				return
			if arg=="archive":
				_close()
				use("archive")
				return
			sound.fx("key")
			if arg not in ["file","skip_request","skip_cancel"]:
				dialogue.clear()
			shift.act(arg)
			if arg in ["advance","skip_accept"]:
				curtain = 1
				_close()
			elif shift.ending=="":
				_refresh_panel(true)
	_sync()

func _digit(digit:String) -> void:
	if modal!="dial": return
	if digit=="DEL":
		console.digits = console.digits.left(-1)
		sound.fx("click")
	elif digit=="CALL":
		if console.digits.length()!=4:
			hud.message("Dial four digits.",2.5)
			return
		hud.alert_timer = 0
		items.number = console.digits
		modal = "call"
		sound.fx("click")
		shift.act("dial:"+items.number)
		_refresh_panel(true)
		return
	elif console.digits.length()<4:
		console.digits += digit
		sound.fx("dial_"+digit)
	console.update_digits()

func _record_pin() -> void:
	var area := "none"
	if not items.markers.is_empty():
		var point = items.markers.back()
		var uv := Vector2(point[0],point[1])
		area = "other"
		if Rect2(0.48,0.43,0.12,0.1).has_point(uv): area = "Cider"
		elif Rect2(0.49,0.69,0.15,0.11).has_point(uv): area = "Quarry"
		elif Rect2(0.42,0.145,0.29,0.155).has_point(uv): area = "Ridge"
		elif Rect2(0.61,0.30,0.14,0.11).has_point(uv): area = "Pine"
	shift.act("pin:"+area)

func _pin(uv:Vector2) -> void:
	sound.fx("click")
	for mark in items.markers:
		if Vector2(mark[0],mark[1]).distance_to(uv)<0.023/documents.zoom_factor:
			items.markers.erase(mark)
			_record_pin()
			_sync()
			return
	if items.markers.size()>=24:
		hud.message("Pin tin empty. Lift a pin to reuse it.")
		return
	items.markers.append([uv.x,uv.y])
	_record_pin()
	_sync()

func _lens(on:bool) -> void:
	lens_time = 0
	player.cinematic = on
	player.velocity = Vector3.ZERO
	var cam := player.camera
	if on:
		curtain = 0.75
		if modal=="peephole":
			vignette.set_shader_parameter("aperture",1.0)
			if shift.horror>=5:
				cam.global_position = Vector3(0,1.54,7.67)
				cam.look_at(Vector3(0,1.35,0))
				cam.fov = 41
			else:
				cam.global_position = Vector3(0,1.54,8.19)
				cam.look_at(Vector3(0,0.90,13.7))
				cam.fov = 78
		else:
			if player.position.x< -2.28:
				cam.global_position = Vector3(-3.31,1.58,1.01)
				cam.look_at(Vector3(-13,1,1))
			else:
				cam.global_position = Vector3(snappedf(clampf(player.position.x,-2.688,2.688),1.344),1.58,-1.29)
				cam.look_at(Vector3(-2,0.8,-12))
			cam.fov = 57
		hud.message("E   /   Step back",2.2)
	else:
		vignette.set_shader_parameter("aperture",0.0)
		cam.transform = Transform3D.IDENTITY
		cam.fov = player.field
		curtain = 0.48

func _process(dt:float) -> void:
	if not ui_ready or quitting: return
	vignette.set_shader_parameter("aspect",get_viewport().get_visible_rect().size.aspect())
	if mode=="title":
		player.title_camera(dt)
		return
	if mode!="play": return
	if shift.ending!="":
		if ending_delay<0:
			profile.observe(shift,items)
			ending_delay = 2.3
			console.exit()
			documents.close()
			player.walking = false
			feed.visible = false
			hud.frame(0,"","","","",false,false)
			hud.alert_timer = 0
		if dialogue.busy():
			dialogue.tick(dt)
			if dialogue.busy(): return
		if ending_delay==2.3:
			sound.fx("disconnect")
			hud.visible = false
		ending_delay -= dt
		vignette.set_shader_parameter("fade",clampf(2.3-ending_delay,0,1))
		if ending_delay<=0:
			mode = "ending"
			_mouse()
			menu.end_card(shift.ending,_has("checkpoint"))
		return
	var rate:float = 4.0 if shift.time < 960 else 1.0
	var step:float = minf(dt*rate,960-shift.time) if rate>1 else dt
	shift.tick(step)
	dialogue.tick(dt)
	director.frame(dt,shift,player,items,modal,dialogue.busy())
	autosave += dt
	silence = maxf(0,silence-dt)
	if modal in ["window","peephole"]:
		lens_time += dt
		if modal=="peephole" and shift.horror>=5:
			player.camera.fov = 41.0-14.0*smoothstep(0.4,5.4,lens_time)
	if autosave>=45:
		_save("auto")
		autosave = 0
	if last_second!=int(shift.time) or last_ringing!=shift.ringing:
		last_second = int(shift.time)
		profile.observe(shift,items)
		_refresh_panel()
		last_ringing = shift.ringing
	if modal in ["crt","units"]: console.current_time.text = clock_text()
	if modal=="feeds":
		feed.update_frame(dt,shift,_camera_echo())
		if _camera_echo() and feed.age>1.25: profile.unlock("MONITOR")
	_sync()
	hud.reading = documents.active!="" or modal in ["crt","units"]
	hud.frame(dt,player.target,items.receiver,shift.ringing,shift.objective,prefs.guide,modal=="")
	curtain = maxf(0,curtain-dt*1.4)
	vignette.set_shader_parameter("fade",curtain)
