extends Node3D
## The station hosts a deterministic dispatch shift. UI, spatial sound and camera do not own outcomes.
const Shift = preload("res://sim/shift.gd")
const FULL_SHIFT := "res://campaign/campaign.gd"
const TICKET := "res://campaign/ticket.gd"
const FIELD_FEEDS := "res://storm/relay.gd"
const Record = preload("res://record.gd")
const Keys = preload("res://controls.gd")
const Operator = preload("res://dispatcher.gd")
const Menu = preload("res://ui/menu.gd")
const Hud = preload("res://ui/hud.gd")
const Console = preload("res://ui/console.gd")
const Documents = preload("res://ui/documents.gd")
const Dialogue = preload("res://dialogue.gd")
const Atmosphere = preload("res://world/atmosphere.gd")
const Room = preload("res://world/room.gd")
const Rehearsal = preload("res://world/rehearsal.gd")
const Focus = preload("res://storm/focus.gd")
const MAP_PIN_AREAS := Documents.MAP_PIN_AREAS
const MISSED_APPROACH := "Mark the steps or the office windows."
# A hurried frame stays shorter than any cue that has to be heard on time.
const LONGEST_STEP := .35
const LAST_WORD := 3.
const DEFAULTS := {
	"keys_map":Keys.STANDARD,"dead_zone":.16,"limit":0,"drawn":0,"contrast":false,"stay":false,
	"master":0.86,"speech":1.0,"ambience":0.82,"effects":1.0,"sensitivity":1.0,"invert":false,"look_speed":1.0,
	"field":63.0,"sway":0.72,"brightness":1.05,"subtitles":true,"caption_size":23,"guide":true,
	"flash_reduce":false,"reflections":true,"hq_glass":false,"physical":true,"hands":true,"grain":true,"after_hours":true,"fullscreen":false,"shadows":true,"msaa":true,"focus":true,"pace":true,"hold":true,
	"small":false	# She has made the window small again. Has no row in the settings.
}
const INITIAL := {"lamp":true,"fan":true,"drawer":false,"lights":true,"cabinet":false,
	"frequency":"162.4","receiver":"","field":{},"markers":[],"trace":"","notes":"","log":[],"number":"","witnessed":false,"audited":{},"tray":"records","files":{},"last_file":"carbon","photo_print":false,"cards":{},
	"dub":{"counter":0.0,"track":0,"marked":false,"read":0},"dub_notified":false}
var prefs := DEFAULTS.duplicate(true)
var items := INITIAL.duplicate(true)
var record := Record.new()
var director := preload("res://director.gd").new()
var stay := preload("res://incidents/stay.gd").new()
var profile := preload("res://profile.gd").new()
var world := Node3D.new()
var environment := Environment.new()
var player := Operator.new()
var menu := Menu.new()
var hud := Hud.new()
var console := Console.new()
var documents := Documents.new()
var field_view := preload("res://art/field_view.gd").new()
var feed := preload("res://ui/surveillance.gd").new()
var dialogue := Dialogue.new()
var storm
var station
var video:=preload("res://watch/monitor.gd").new()
var from_rack:=false
var desk
var papers:=preload("res://duty/desk_papers.gd").new()
var sound
var shift
var full_shift := false
var open_town := false	# The night that leaves the station. See town/host.gd.
var town := preload("res://town/town.gd").new()
var host := preload("res://town/host.gd").new()
var relay
var ticket
var checkpoint_data := {}
var save_sequence := 0
var last_sheet := "roster"
var reference_open := false
var equipment_view := ""
var under_log := {}
var reference_place := {}
var tail_space := 0.0
var vignette := ShaderMaterial.new()
var pressed := ColorRect.new()	# The south door's glass, a hand's breadth from the eye.
var front := preload("res://front.gd").new()
var mode := "title"
var in_game := false
var modal := ""
var last_ringing := ""
var silence := 0.0
var autosave := 0.0
var last_second := -1
var curtain := 0.0:
	set(value):
		curtain = value
		vignette.set_shader_parameter("fade",value)
var gamepad := false
var applied_limit := -1
var applied_full := -1
var last_acoustic := ""

var standing_by := false
var report_tail := 0.0
var quitting := false
var windowed := false	# A window of a player's own, not one of a tool.
var _notch := 0.	# What has come together of a notch of the wheel,
var _notch_way := 0
var _notch_at := 0
var _notch_through := true
var ui_ready := false
var lens_time := 0.0
# What the night runs above its usual rate, and how long it had a reason to.
var haste := 0.
var waited := 0.
# How long nothing has been said or shown in the room.
var hushed := 0.
# The glass in the front door shows the steps, not the room.
var porch := false
var leaning := false	# Somebody, against the other side of the door, for one flash.
var window_pane := "north"
var recaptured := -10
var paused_widget:WeakRef
var paused_command := ""
var pencil_time := -1000
var closing := preload("res://epilogue/epilogue.gd").new()
var sign_off := preload("res://epilogue/sign_off.gd").new()
var opened_by := KEY_NONE
var after := preload("res://afterhours.gd").new()
var after_ring := 0.
var after_line := 0.
var after_missed := false
var off_desk := preload("res://epilogue/off_desk.gd").new()
var shadows := []
var resolution := preload("res://world/resolution.gd").new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	if not InputMap.action_has_event("ui_accept",accept):
		InputMap.action_add_event("ui_accept",accept)
	get_tree().auto_accept_quit = false
	# Tools bring a tree of their own and choose the size of their window.
	windowed = DisplayServer.get_name()!="headless" and get_tree().get_script()==null
	player.smooth = windowed
	player.wary = windowed
	if windowed:
		# Between two ticks her eyes are where they would be by then. For that the clock
		# of the ticks must not be bent to the pictures.
		Engine.physics_jitter_fix = 0.
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.name = "Station"
	add_child(world)
	add_child(resolution)
	_environment()
	world.add_child(player)
	var ears := AudioListener3D.new()
	player.head.add_child(ears)
	ears.make_current()
	station = preload("res://world/station.gd").new()
	world.add_child(station)
	_answer()
	storm = preload("res://storm/storm.gd").new()
	world.add_child(storm)
	_answer()
	desk = preload("res://desk/desk.gd").new()
	world.add_child(desk)
	_answer()
	world.add_child(papers)
	world.add_child(video)
	video.commission(player.camera,station.operator_chair,desk,papers)
	storm.bind_return(video.view)
	sound = preload("res://sound/sound.gd").new()
	world.add_child(sound)
	_answer()
	station.replacement.follow_mixer(sound.visitor_elapsed)
	world.add_child(closing)
	world.add_child(town)
	host.bind(self)
	_answer()
	if desk.has_signal("dub_marked"): desk.connect("dub_marked",_dub_mark)
	if desk.has_signal("digit_requested"): desk.connect("digit_requested",_digit)
	if desk.has_signal("tune_requested"): desk.connect("tune_requested",_tune_requested)
	for controls in [station,desk]:
		if controls.has_signal("action_requested"): controls.connect("action_requested",_field_input)
		if controls.has_signal("feedback_requested"): controls.connect("feedback_requested",sound.fx)
		if controls.has_signal("close_requested"): controls.connect("close_requested",_close)
	if station.has_signal("punch_impact"): station.connect("punch_impact",_clock_strike)
	if sound.has_signal("leak_impact") and station.has_method("leak_impact"):
		sound.connect("leak_impact",Callable(station,"leak_impact"))
	sound.car_passing.connect(_hear_car)
	station.visitor_turned.connect(_chair_turned)
	player.footfall.connect(_step)
	player.chair_moved.connect(func(sitting:bool): sound.fx("sit" if sitting else "rise"))
	storm.thunder.connect(func():sound.thunder_at(storm.thunder_origin()))
	sound.signature_used.connect(_signature)
	sound.sound_caption.connect(_acoustic_caption)
	storm.witnessed.connect(func(): items.witnessed = true)
	_interface()
	dialogue.sound = sound
	dialogue.hud = hud
	dialogue.heard.connect(_heard)
	dialogue.started.connect(_speech_started)
	_bind_shift()
	for node in world.find_children("*","Light3D",true,false):
		if node.shadow_enabled: shadows.append(node)
		# The light in these rooms is traced. Only lamps that move, or that
		# have to cast a moving shadow, add to it, and only the torch reaches
		# from the dispatch room into the hall.
		if node!=player.torch: node.light_cull_mask&=~(station._hall.TRACED|Room.WING)
		if not node.is_in_group(Room.LIVE): node.light_cull_mask&=~Room.TRACED
		# A second camera draws the yard. It loses every surface that a lamp
		# it does not know of throws a shadow on, so none may reach out there.
		if not storm.is_ancestor_of(node): node.light_cull_mask&=~storm.focus.YARD
	desk.held.hall = station._hall
	preload("res://world/cart_shadow.gd").new().bind(video,shadows,storm._panes,desk,station)
	director.sound.connect(sound.fx)
	director.caption.connect(hud.message)
	director.last.cue.connect(_behind_her)
	director.stand_in.sound.connect(sound.from_desk)
	director.last.trail = station._track_bounds
	director.pair.filed.connect(_exception_logged)
	director.entry.strike.connect(_personal_tap)
	director.entry.reply.connect(_outside_tap)
	director.entry.text_arrived.connect(_entry_invitation)
	director.entry.matched.connect(profile.unlock.bind("CONTACT"))
	director.pair.compared.connect(profile.unlock.bind("IDLE_PAIR"))
	profile.setup(record)
	after.setup(record)
	profile.write_failed.connect(hud.message.bind("Case file could not be written."))
	_read_prefs(record.read("settings"))
	Input.joy_connection_changed.connect(_controller_status)
	var available:=Input.get_connected_joypads()
	if not available.is_empty(): _controller(available[0])
	_apply()
	# Not before all is built: until then the window only holds the splash picture.
	if windowed: _first_window()
	var rehearsal: CanvasLayer = null
	if Rehearsal.wanted(get_tree()):
		rehearsal = Rehearsal.new()
		add_child(rehearsal)
		await rehearsal.run(self)
		if rehearsal.closing:
			# The first picture of the station would only hold up the way out.
			RenderingServer.render_loop_enabled = false
			_shut()
			return
	ui_ready = true
	_title()
	if _campaign_ready() and ResourceLoader.exists("res://campaign/desk_art.gd"):
		add_child(load("res://campaign/desk_art.gd").new())
	if rehearsal: rehearsal.leave()

## The system asks a window every few seconds whether it still lives. While the
## station is built nobody answers, so this does it between two big pieces.
func _answer() -> void:
	if windowed: DisplayServer.force_process_and_drop_events()

## As large as the screen, unless she has made it small and left it so.
func _first_window() -> void:
	if prefs.fullscreen or prefs.small: return
	if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)

## What she has done to the window herself, with its own buttons.
func _note_window() -> void:
	if not windowed: return
	match DisplayServer.window_get_mode():
		DisplayServer.WINDOW_MODE_WINDOWED: prefs.small = true
		DisplayServer.WINDOW_MODE_MAXIMIZED: prefs.small = false

## F11, or Alt and Enter, as everywhere. A key that she uses for something keeps to that.
func _wants_window(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	if event.keycode in [KEY_ENTER,KEY_KP_ENTER]: return event.alt_pressed
	return event.keycode==KEY_F11 and prefs.keys_map.find_key(KEY_F11)==null and menu.capture_key==""

func _whole_screen() -> void:
	_note_window()
	prefs.fullscreen = not prefs.fullscreen
	_apply()
	record.write("settings",prefs)
	if menu.active=="settings": menu.settings(prefs,menu.category)

## Two fingers on a touchpad send many small parts of a notch. They are added up, and
## one whole one goes on. True for a part that is only kept.
func _part_of_notch(event: InputEvent) -> bool:
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]: return false
	if event.factor<=0. or event.factor>=1.: return false
	if not event.pressed: return not _notch_through
	var now := Time.get_ticks_msec()
	if event.button_index!=_notch_way or now-_notch_at>300: _notch = 0.
	_notch_way = event.button_index
	_notch_at = now
	_notch += event.factor
	_notch_through = _notch>=.999
	if not _notch_through: return true
	_notch -= 1.
	event.factor = 1.
	return false

func _environment() -> void:
	var sky := WorldEnvironment.new()
	Atmosphere.fill(environment)
	sky.environment = environment
	world.add_child(sky)

func _interface() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(pressed)
	pressed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pressed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pressed.visible = false
	pressed.material = ShaderMaterial.new()
	pressed.material.shader = preload("res://ui/pressed.gdshader")
	pressed.material.set_shader_parameter("film",preload("res://world/finishes/pane_runs.png"))
	pressed.material.set_shader_parameter("visitor",preload("res://world/finishes/visitor_body.png"))
	# What the lens takes in has to hold the glass that she looks through.
	var taken := BackBufferCopy.new()
	taken.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	layer.add_child(taken)
	var film := ColorRect.new()
	layer.add_child(film)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.shader = preload("res://ui/lens.gdshader")
	film.material = vignette
	layer.add_child(field_view)
	field_view.pin_at.connect(_pin)
	field_view.close_requested.connect(_close)
	field_view.request_page.connect(_index_sheet)
	field_view.cue.connect(sound.fx)
	var panels:=[console,documents,feed,hud,menu]
	if ResourceLoader.exists(TICKET):
		ticket=load(TICKET).new()
		ticket.feedback_requested.connect(sound.fx)
		panels.insert(3,ticket)
	for panel in panels:
		layer.add_child(panel)
		panel.command.connect(_command)
		panel.adjustment.connect(_adjust)
	feed.visibility_changed.connect(func():
		# The receiver takes the camera's picture as it is. No lens stands before that.
		film.visible = not feed.is_visible_in_tree()
		taken.visible = film.visible
		resolution.limit(feed.LINES if feed.is_visible_in_tree() else 0.))
	documents.pin_at.connect(_pin)
	documents.approach_at.connect(_approach)
	documents.changed_notes.connect(_write_note)
	documents.crossed.connect(func(id,share): shift.strike(id,share))
	documents.stroke.connect(func(speed): sound.stroke(speed))

func _write_note(text:String) -> void:
	if text==items.notes: return
	items.notes=text
	var now:=Time.get_ticks_msec()
	if text.strip_edges()!="" and now-pencil_time>=125:
		sound.fx("graphite")
		pencil_time=now

func _campaign_ready() -> bool:
	return ResourceLoader.exists(FULL_SHIFT) and ResourceLoader.exists(FIELD_FEEDS) and ResourceLoader.exists("res://art/roster.png") and desk.has_method("enter") and station.has_method("enter")

func _bind_shift() -> void:
	documents.open_town = open_town
	field_view.read_key = documents.read_key
	field_view.crossings = not open_town
	if open_town: shift = host.story()
	else: shift = load(FULL_SHIFT).new() if full_shift else Shift.new()
	shift.passes = prefs.pace
	if full_shift:
		shift.chapter_changed.connect(_chapter)
	shift.line.connect(dialogue.enqueue)
	shift.effect.connect(_effect)
	shift.trace.connect(_trace)
	dialogue.speaker_name=host.who if open_town else shift.speaker_label
	shift.alert.connect(_notice)
	shift.checkpoint.connect(_checkpoint)

## The other end of an open line has the caption to itself.
func _notice(text:String) -> void:
	if open_town or not stay.holds(shift,text): hud.message(text)

func _chapter(number:int,heading:String) -> void:
	hud.chapter(number,heading,clock_text())

func _read_prefs(saved:Dictionary) -> void:
	# Keep existing user values through upgrades and reject invalid control ranges.
	prefs=DEFAULTS.duplicate(true)
	prefs.keys_map=Keys.validate(saved.get("keys_map",{}))
	for group in Menu.ROWS:
		for row in group:
			var id:String=row[0]
			if not saved.has(id): continue
			var v:Variant=saved[id]
			if row.size()==2 and v is bool: prefs[id]=v
			if row.size()==3 and v is int and v>=0 and v<row[2].size(): prefs[id]=v
			if row.size()==5 and (v is float or v is int) and is_finite(v):
				prefs[id]=clampf(float(v),row[2],row[3])
				if id=="caption_size": prefs[id]=roundi(prefs[id])
	if saved.get("small") is bool: prefs.small=saved.small

func _controller(id:int) -> void:
	player.device=id
	documents.device=id
	console.device=id

func _controller_status(id:int,plugged:bool) -> void:
	if not ui_ready or quitting: return
	if plugged:
		if Input.get_connected_joypads().size()==1: _controller(id)
	elif player.device==id:
		if mode=="play" and gamepad and shift.ending=="":
			_pause()
		var list:=Input.get_connected_joypads()
		_controller(0 if list.is_empty() else list[0])

func _apply() -> void:
	player.keys=prefs.keys_map
	player.dead_zone=prefs.dead_zone
	documents.dead_zone=prefs.dead_zone
	documents.plain=prefs.contrast
	documents.film=.021 if prefs.grain else 0.
	documents.holds=prefs.hold
	player.holds=prefs.hold
	menu.holds=prefs.hold
	documents.use_key=prefs.keys_map.use
	menu.plain=prefs.contrast
	menu.film=documents.film
	console.dead_zone=prefs.dead_zone
	console.plain=prefs.contrast
	console.steady=prefs.flash_reduce
	hud.controls(Keys.names(prefs.keys_map),prefs.contrast,prefs.stay,int(prefs.caption_size))

	player.sensitivity = prefs.sensitivity
	player.invert = prefs.invert
	player.look_speed = prefs.look_speed
	player.sway = prefs.sway
	player.torch.sway = prefs.sway/.72
	player.field = prefs.field
	dialogue.prefs = prefs
	director.vigil.on = prefs.pace
	director.mirrors = prefs.reflections
	shift.passes = prefs.pace
	environment.tonemap_exposure = prefs.brightness*Atmosphere.EXPOSURE
	town.expose(environment.tonemap_exposure)
	town.calm = prefs.flash_reduce
	town.mirrors = prefs.reflections
	town.casts = prefs.shadows
	sound.levels(prefs.master,prefs.ambience,prefs.speech,prefs.effects)
	vignette.set_shader_parameter("amount",0.021 if prefs.grain else 0.0)
	vignette.set_shader_parameter("soft",0. if prefs.contrast else 1.)
	if is_instance_valid(feed):
		feed.material_fx.set_shader_parameter("reduced",prefs.flash_reduce)
		feed.material_fx.set_shader_parameter("film",documents.film)
	if is_instance_valid(relay): relay.reduced_flashes=prefs.flash_reduce
	for light in shadows:
		if light==player.torch: light.casts(prefs.shadows)
		else:
			light.shadow_enabled = prefs.shadows
			light.light_specular = Room.SHADOWED if prefs.shadows else .5
	get_viewport().msaa_3d = Viewport.MSAA_4X if prefs.msaa else Viewport.MSAA_DISABLED
	resolution.choose(Menu.DRAWN[prefs.drawn])
	if applied_limit!=prefs.limit:
		if applied_limit!=-1 or prefs.limit>0: Engine.max_fps=Menu.FPS[prefs.limit]
		applied_limit=prefs.limit
	if DisplayServer.get_name()!="headless":
		var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		# The system has a button for this, too. Only a change of the option counts.
		var asked:bool = applied_full!=int(prefs.fullscreen)
		applied_full = int(prefs.fullscreen)
		if asked and prefs.fullscreen != full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if prefs.fullscreen else
				DisplayServer.WINDOW_MODE_MAXIMIZED if windowed and not prefs.small else DisplayServer.WINDOW_MODE_WINDOWED)
	if not dialogue.current.is_empty(): dialogue.refresh_caption()
	# The desk at the title is synchronized once. What is chosen there counts at once.
	if ui_ready and mode=="title": _sync()

func _adjust(id:String,value:float) -> void:
	prefs[id] = value
	if id=="caption_size": prefs[id]=roundi(value)
	_apply()

func _sync(dt:=0.) -> void:
	var state := items.duplicate()
	var cue:String = dialogue.current.get("id","")
	var tape:bool = sound.is_tape(cue) if sound.has_method("is_tape") else cue.begins_with("handover_")
	state.campaign = full_shift or open_town
	state.dub_available = _dub_ready()
	state.hands = prefs.hands
	state.field_view = modal=="atlas"
	state.writing = state.field_view and prefs.hands and desk.has_method("write")
	state.sway = prefs.sway
	hud.left_receiver = prefs.hands and items.receiver=="beige"
	state.reflections = prefs.reflections
	state.focus = prefs.focus
	state.reflection_quality = int(prefs.hq_glass)
	state.operator_chair = station.operator_chair.global_position + Vector3.UP*.43
	# Use the same water line as the wheels and the exterior concrete.
	state.flood = inverse_lerp(-.446,-.019,storm._lot_height({"context":shift.state},shift.time))
	state.lightning = storm.flash_strength() if storm.has_method("flash_strength") else 0.
	state.dazzled = storm.dazzled() if storm.has_method("dazzled") else 0.
	state.threshold_age = -1.
	if open_town: pass
	elif not full_shift:
		state.threshold_age = director.last.glass(shift)
		state.breath = director.last.breath
	elif shift.state.seen.has("knocked") and shift.state.get("door_reply","")=="" and shift.ending=="":
		state.threshold_age=maxf(0.,shift.time-float(shift.state.knock_eta))
	state.boots = 0. if closing.running else director.boots
	state.fingers = 0. if closing.running else director.fingers
	state.behind = 0. if closing.running or mode=="title" else director.behind
	hud.company = director.last.shows(state.threshold_age) and director.last.faced(player.camera)
	state.hurried = haste>1.
	state.clock_heard = director.vigil.ran
	state.chapter = shift.state.get("chapter",1)
	state.context = shift.state
	state.names = shift.names()
	# A forecast can change before a vehicle physically reaches Ridge Cut.
	state.vehicles = shift.town.get("vehicles",{})
	state.director_memory = director.memory
	state.reserve_window = director.window.active() and not closing.running
	state.window_cue = director.window.cue() if state.reserve_window else {}
	state.audio_quiet = state.reserve_window
	state.visitor_has_turned=director.memory.has("visitor")
	state.background_clear=_background_clear()
	state.visitor_allowed=state.background_clear and not state.visitor_has_turned and modal==""
	state.echo_digits = director.pair.digits
	state.echo_press = director.pair.key
	state.panel = shift.state.get("panel",{})
	state.patch = shift.state.get("patch",[])
	state.revisions = int(shift.state.get("changed",0))
	state.pending_red = shift.pending_red
	# A forecast on a covered desk can wait, so its bell slows down. Whoever
	# rings back has seven bursts and no more.
	state.covered = shift.standby_ready and shift.called_back==""
	state.ring_age = shift.time-float(shift.state.rings[shift.called_back]) if shift.called_back!="" else 0.
	state.ring_once = shift.knell!=""
	if state.ring_once:
		state.ring_age = shift.time-float(shift.state.knells[shift.knell])
		state.caller = shift.incoming_number
	hud.single = shift.incoming_number if state.ring_once else ""
	state.dead_air = shift.state.get("ticking","")!="" and items.receiver=="beige"
	state.danger = clampf(0.08*shift.horror+0.24*shift.state.get("active",[]).size()+(0.24 if shift.ringing=="red" else 0.0),0.0,1.0)
	state.ending_id = shift.ending_id
	state.listener_position = player.head.global_position
	state.seat_blend=player.seat_blend
	state.lap_allowed=(prefs.hands and player.seated and player.seat_blend>.99 and mode=="play" and
		modal=="" and not player.cinematic and not closing.running and items.receiver=="")
	state.operator_position=player.global_position
	state.operator_heading=player.rotation.y
	state.tape_playing = tape
	hud.handover_playing = cue.begins_with("handover_") or (cue=="" and not dialogue.queue.is_empty() and str(dialogue.queue[0].id).begins_with("handover_"))
	state.kit_playing = hud.handover_playing
	state.kit_cue = cue
	state.radio_playing = dialogue.busy() and items.receiver=="" and not tape and cue!=dialogue.OUTSIDE
	state.payphone = _west_booth()
	state.double = modal=="peephole" and shift.horror>=5 and not porch
	state.enlarged = modal=="feeds" and feed.channel==2 and mode=="play" and not closing.running
	state.occupied = _camera_signal()
	state.acted = .53
	if state.occupied and shift.horror<4 and not state.reserve_window:
		state.merge(director.routine.screen(),true)
	state.afterimage = shift.state.get("seen",{}).has("double") and modal!="peephole"
	state.double_time = lens_time
	if state.double and not closing.running: state.through_door = _mouthpiece(cue)
	state.merge({"time":shift.time,"power":shift.power,"rain":shift.rain,"screen":shift.screen,
		"ringing":shift.ringing if items.receiver!=shift.ringing else "","horror":shift.horror,
		"title":mode=="title","watching":mode=="play" and modal in ["","window"],"silent":silence>0,"silence":silence>0,"reduced_flashes":prefs.flash_reduce,"flicker":not prefs.flash_reduce})
	if shift.ending!="":
		state.silence = false
		state.silent = false
		state.ringing = ""
	if modal=="atlas" and not open_town:
		var latest:Dictionary=shift.latest_forecast()
		var stamp:String=latest.time.left(5) if not latest.is_empty() else "  —  "
		state.screen="LOCAL TIME   "+clock_text().left(5)+"\nCALL LOG     "+stamp
	if equipment_view=="crt":
		state.screen = ""
		console.frame_terminal(player.camera)
	if closing.running: closing.overlay(state)
	if modal=="remote" and is_instance_valid(relay): relay.sync(shift.state.merged({"time":shift.time},true))
	if mode=="title": front.stage(state)
	player.tether = items.receiver!=""
	player.lets_go = not open_town
	player.lead = player.LONG if items.receiver=="red" else player.SHORT
	if open_town: host.state(state)
	# From the yard one looks into the room. Out in the town nobody does.
	var seen:bool = not town.away() or town.place.grounds()
	if seen: station.sync(state)
	storm.sync(state)
	if seen:
		desk.sync(state)
		papers.sync(state)
	state.watching=mode=="play" and modal in ["","watch"] and not closing.running
	if not town.away(): video.sync(state,player.camera,dt)
	sound.sync(state)

func _mouthpiece(cue:String)->float:
	if cue=="behind_0":
		var mixed:float=sound.visitor_elapsed()
		# A missing recording still has a full accessible caption.
		return mixed if mixed>=0. else maxf(0.,dialogue._duration-dialogue.remaining)
	for row in dialogue.queue:
		if row.id=="behind_0": return 0.
	# A second visit gives no second reading, even if the player looked
	# away during the first half of the line or skipped it outright.
	return 4.21

func _mouse() -> void:
	var free := mode=="play" and modal==""
	player.walking = free
	var capture := free or (mode=="play" and modal in ["peephole","window","strike","watch"])
	if capture and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		# A recentering event can arrive one frame after closing a dialog.
		recaptured=Engine.get_process_frames()
	# No pointer over a report that has nothing on it to point at.
	var bare:bool = mode=="leaving" or (mode=="ending" and sign_off.stage!="free")
	var rest := Input.MOUSE_MODE_HIDDEN if bare else Input.MOUSE_MODE_VISIBLE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else rest
	menu.visible = mode!="play"
	console.visible = mode=="play" and console.active!="" and equipment_view!="dial"
	documents.visible = mode=="play" and documents.active!=""
	field_view.visible = mode=="play" and modal=="atlas"
	hud.visible = mode=="play"
	feed.visible = mode=="play" and modal in ["feeds","remote"]
	if ticket: ticket.visible=mode=="play" and modal=="ticket"

func _title() -> void:
	get_tree().paused = false
	_remember()
	after_ring = 0.
	after_line = 0.
	after_missed = false
	if menu.has_meta("due"): menu.remove_meta("due")
	mode = "title"
	director.restore()
	full_shift = false
	open_town = false
	town.clear()
	host.show(false)
	in_game = false
	dialogue.clear()
	_reset_views()
	player.reset()
	player.cinematic = true
	player.title_camera(0)
	items = INITIAL.duplicate(true)
	_bind_shift()
	silence = 0
	front.open(self)
	_sync()
	_mouse()
	_front_menu()

func _reset_views() -> void:
	if desk.has_method("kit_reset"): desk.kit_reset()
	from_rack=false
	storm.reset_timeline()
	sound.reset_timeline()
	last_acoustic=""
	if modal=="strike": desk.knock_leave()
	hud.plate.visible=false
	_leave_device()
	reference_open = false
	standing_by = false
	report_tail = 0.
	under_log = {}
	reference_place = {}
	tail_space = 0
	console.reserve(0)
	documents.reserve(0)
	console.exit()
	documents.close()
	if ticket: ticket.close()
	menu.clear()
	modal = ""
	curtain = 0
	haste = 0.
	waited = 0.
	hushed = 0.
	pressed.visible = false
	stay.reset()
	closing.close(self)

func begin(data:Dictionary={},extended:bool=false) -> void:
	if data.get("open_town",false):
		begin_night(data)
		return
	var requested:bool = data.get("full_shift",data.get("shift",{}).get("state",{}).get("campaign",extended))
	if requested and not _campaign_ready():
		hud.message("Extended shift files are missing.")
		return
	get_tree().paused = false
	dialogue.clear()
	_reset_views()
	town.clear()
	host.show(false)
	open_town = false
	full_shift = requested
	checkpoint_data = {}
	save_sequence = 0
	last_sheet = data.get("last_sheet","roster")
	_bind_shift()
	front.close()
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
		player.take_seat(true)
		hud.opening()
		curtain = 1
	else:
		# A deliberate load of an earlier branch must sort after the
		# incident it replaces, even if the retry file cannot be updated.
		save_sequence = _sequence(data)
		for slot in ["auto","checkpoint","manual"]:
			var prior := record.read(_slot(slot),_valid_save.bind(full_shift))
			save_sequence = maxi(save_sequence,_sequence(prior))
		shift.restore(data.shift)
		if data.get("journal_size") is int: documents.journal_size=clampi(data.journal_size,18,32)
		items.merge(data.items.duplicate(true),true)
		if not data.items.has("tray") and shift.state.seen.has("archive"): items.tray="archive"
		player.restore(data.player)
		dialogue.queue = shift.restored_speech(data.get("queue",[]),items.log)
		# Before chapter briefings were saved, clean retry points and
		# their autosaves had an empty view and discarded every line.
		# A normal save (including one after hanging up) owns its queue.
		if full_shift and data.get("view") is Dictionary and data.view.is_empty():
			if dialogue.queue.is_empty(): dialogue.queue = shift.checkpoint_briefing()
			if not dialogue.queue.is_empty(): _chapter(shift.chapter,shift.chapter_title)
		shift.resume_whisper(dialogue.queue)
		if not full_shift: director.last.resume(shift,dialogue.queue)
		director.window.reconcile(shift,items,dialogue)
		silence = data.get("silence",0.0)
		# Keep retry on the restored branch even if another playthrough progressed further.
		if data.get("checkpoint",false):
			checkpoint_data = data.duplicate(true)
		else:
			var retry:Variant = data.get("retry")
			if not retry is Dictionary or not _valid_save(retry,full_shift) or retry.shift.time>shift.time:
				retry = record.read(_slot("checkpoint"),_valid_save.bind(full_shift))
			if not retry.is_empty() and retry.shift.time<=shift.time:
				checkpoint_data = retry
		var retry_saved := checkpoint_data.is_empty() or record.write(_slot("checkpoint"),checkpoint_data,_valid_save.bind(full_shift))
		_sync()
		_restore_view(data.get("view",{}))
		standing_by = data.get("standby",false) and modal=="" and shift.ringing==""
		report_tail = .9
		hud.message("Shift restored   /   "+clock_text() if retry_saved else "Shift restored. Could not write the retry point.")
	last_ringing = shift.ringing
	_sync()
	_mouse()
	if data.is_empty():
		checkpoint_data = _snapshot(true)
		checkpoint_data.checkpoint = true
		if not _valid_save(checkpoint_data,full_shift) or not record.replace_shift(_slot(""),checkpoint_data):
			_title()
			if requested: _campaign_menu()
			menu.storage_notice("Could not start a new shift. Check save storage and try again.")
	else:
		_save("auto")

## The night that leaves the station. Data is a save of it, or empty.
func begin_night(data:Dictionary={}) -> void:
	get_tree().paused = false
	dialogue.clear()
	_reset_views()
	town.clear()
	open_town = true
	full_shift = false
	checkpoint_data = {}
	save_sequence = 0
	last_sheet = "roster"
	items = INITIAL.duplicate(true)
	director.restore(data.get("director",{}))
	_bind_shift()
	front.close()
	host.show(true)
	player.reset()
	in_game = true
	mode = "play"
	autosave = 0
	silence = 0
	last_second = -1
	hud.alert_timer = 0
	hud.intro_timer = 0
	hud.help_timer = 0
	hud.shown_task = ""
	curtain = 1
	if data.is_empty():
		_mouse()
		host.open()
		checkpoint_data = _snapshot(true)
		checkpoint_data.checkpoint = true
		if not _valid_save(checkpoint_data,"town") or not record.replace_shift(_slot(""),checkpoint_data):
			_title()
			menu.storage_notice("Could not start a new night. Check save storage and try again.")
			return
	else:
		save_sequence = _sequence(data)
		for slot in ["auto","checkpoint","manual"]:
			save_sequence = maxi(save_sequence,_sequence(record.read(_slot(slot),_valid_save.bind("town"))))
		shift.restore(data.shift)
		if data.get("journal_size") is int: documents.journal_size=clampi(data.journal_size,18,32)
		items.merge(data.items.duplicate(true),true)
		# Whatever she held is back on its hook. The step she was in begins again.
		items.receiver = ""
		items.number = ""
		if not town.restore(data.place): player.restore(data.player)
		if data.get("checkpoint",false): checkpoint_data = data.duplicate(true)
		else:
			var retry:Variant = data.get("retry")
			if retry is Dictionary and _valid_save(retry,"town"): checkpoint_data = retry
		if not checkpoint_data.is_empty(): record.write(_slot("checkpoint"),checkpoint_data,_valid_save.bind("town"))
		_mouse()
		host.resume(data.get("queue",[]))
		_save("auto")
	last_ringing = shift.ringing
	_sync()

func _restore_view(view:Dictionary) -> void:
	modal = view.get("modal","")
	reference_open = view.get("reference",false)
	under_log = view.get("under",{})
	reference_place = view.journal if reference_open and view.get("journal") is Dictionary else {}
	if modal!="notes" and not reference_open and not (items.receiver=="red" and modal in ["atlas","map"]):
		if items.receiver=="red": modal = ""
		if items.receiver=="beige": modal = "dial" if items.number.is_empty() else ("call" if Shift.Stayed.live(shift.state)=="" else "")
	_mouse()
	match modal:
		"dial":
			_open_dial(view.get("digits",""))
			if console.digits.is_empty(): sound.fx("dial")
		"radio":
			_radio_focus()
			_refresh_panel(true)
		"crt","units","pair","entry":
			_terminal_focus()
			_refresh_panel(true)
		"call","cabinet","door": _refresh_panel(true)
		"feeds":
			from_rack=view.get("from_rack",false)==true
			_feed(int(view.get("channel",0)),false)
		"remote": _remote(int(view.get("channel",0)),false)
		"atlas": _atlas()
		"dub": _county_dub()
		"ticket": _claim(view.get("ticket",{}).get("origin","ticket"),view.get("ticket",{}))
		"telemetry","patch": _control(modal,false)
		"window","peephole","strike","watch":
			if modal=="window": window_pane=view.get("window_pane","west" if player.position.x< -2.28 else "north")
			_lens(true)
			lens_time = view.get("lens",0.0)
		"notes":
			documents.visible = true
			documents.names = shift.names()
			documents.journal(items.notes,shift.history,_goal(),clock_text(),false,_references(),items.log,view.get("voices",false),view)
		_ when modal in Documents.SHEETS:
			documents.visible = true
			var path:String = "photo_late" if modal=="photo" and shift.horror>=2 else modal
			if modal=="map" and view.get("sheet")=="crossings":
				path="crossings"
				documents.map_view=view.get("map_view",{})
			if modal=="photo" and view.get("sheet") in Documents.PRINTS: path=view.sheet
			if modal=="timecard" and view.get("sheet") in Documents.CARDS: path=view.sheet
			_inspect_paper(path)
			documents.change_zoom(view.get("zoom",1.0))
			documents.sheet.position = view.get("pan",documents.sheet.position)
			documents.confine()
			documents.restore_reader(view)
			if view.get("reading",false):
				documents.toggle_read()
				documents.reader.set_deferred("scroll_vertical",int(view.get("scroll",0)))
		_: modal = ""

func _store_view() -> Dictionary:
	var view := {"modal":modal,"digits":console.digits,"channel":feed.channel,"lens":lens_time,"reference":reference_open}
	if not under_log.is_empty(): view.under = under_log
	if modal=="window": view.window_pane=window_pane
	if modal=="feeds": view.from_rack=from_rack
	if modal=="ticket" and ticket: view.ticket=ticket.dump()
	if modal=="notes": view.merge(documents.journal_place())
	if reference_open: view.journal=reference_place.duplicate(true)
	if modal in Documents.SHEETS and is_instance_valid(documents.sheet):
		view.sheet = documents.active
		if view.sheet=="crossings": view.map_view=documents.map_view
		view.zoom = documents.zoom_factor
		view.pan = documents.sheet.position
		view.transcript_scale = documents.transcript_scale
		if documents.reticle: view.paper_cursor = documents.cursor
		view.reading = documents.reading
		view.scroll = documents.reader.scroll_vertical
	return view

## Which night a file belongs to: false the short one, true the extended one,
## "town" the one that leaves the station.
## Which night the saves belong to. On the title it is the one that is offered.
func _edition() -> Variant: return "town" if open_town or (not in_game and host.leads()) else full_shift

func _slot(slot:String,extended:Variant=null) -> String:
	var which:Variant = _edition() if extended==null else extended
	if which is String: return which+"_"+slot
	return ("campaign_" if which else "")+slot

func _finite_number(value:Variant) -> bool:
	return (value is float or value is int) and is_finite(value)

func _valid_save(data:Dictionary,extended:Variant) -> bool:
	if extended is String: return host.valid(data)
	if data.has("open_town"): return false
	# The original demo predates the full_shift field. Never reinterpret
	# campaign data in the demo, even if a file was copied into its slot.
	if not data.get("shift") is Dictionary or not data.get("items") is Dictionary or not data.get("player") is Dictionary:
		return false
	var snapshot:Dictionary = data.shift
	if not snapshot.get("state") is Dictionary or not snapshot.get("history") is Array or not _finite_number(snapshot.get("time")):
		return false
	var state:Dictionary = snapshot.state
	if not state.get("campaign",false) is bool or not data.get("full_shift",extended) is bool: return false
	if state.get("campaign",false)!=extended or data.get("full_shift",extended)!=extended: return false
	for key in ["seen","records","originals","read"]:
		if not state.get(key) is Dictionary: return false
	# A complete file can still have an unreadable payload. Validate the
	# collections used on the first frame before they can hide a good backup.
	# Absent fields in older saves are populated by begin() and restore().
	for versions in state.originals.values():
		if not versions is Array or versions.is_empty(): return false
		for take in versions:
			if not take is String: return false
	for incident in state.records:
		if not incident is String or not state.originals.has(incident): return false
		if not state.records[incident] in state.originals[incident]: return false
	if state.has("trust"):
		if not state.trust is Dictionary: return false
		for caller in Shift.DEFAULTS.trust:
			if not _finite_number(state.trust.get(caller)): return false
	for field in ["rings","struck","knells"]:
		if not state.has(field): continue
		if not state[field] is Dictionary: return false
		for at in state[field].values():
			if not _finite_number(at): return false
	if state.has("held") and not Shift.Stayed.valid(state.held): return false
	if state.has("penned") and not state.penned is int: return false
	if state.has("ticking") and not state.ticking is String: return false
	if state.has("choices") and not state.choices is Array: return false
	if state.has("voice_log") and not state.voice_log is Dictionary: return false
	for field in ["log","markers"]:
		if data.items.has(field) and not data.items[field] is Array: return false
	if extended:
		if not state.get("chapter") is int or state.chapter<1 or state.chapter>6: return false
		for field in ["results","orders","flags","units","messages","checkins","panel","people","incoming","traffic"]:
			if state.has(field) and not state[field] is Dictionary: return false
		if state.has("active"):
			if not state.active is Array: return false
			for id in state.active:
				if not id is String or not state.records.has(id): return false
		if state.has("panel"):
			var panel:Dictionary = state.panel
			if not panel.get("gate") is int or panel.gate<0 or panel.gate>3: return false
			if not _finite_number(panel.get("since",0.)): return false
		if state.has("patch"):
			if not state.patch is Array or state.patch.size()!=6: return false
			for output in state.patch:
				if not output is int or output<0 or output>6: return false
	var pose:Dictionary = data.player
	if not pose.get("at") is Vector3 or not pose.at.is_finite() or not pose.get("torch") is bool:
		return false
	if not _finite_number(pose.get("pitch")) or not _finite_number(pose.get("yaw")): return false
	if not data.get("view",{}) is Dictionary or not data.get("director",{}) is Dictionary or not data.get("queue",[]) is Array:
		return false
	for row in data.get("queue",[]):
		if not row is Dictionary or not row.get("id") is String or not row.get("speaker") is String or not row.get("text") is String:
			return false
	return true

func _read_slot(slot:String,extended:Variant=null) -> Dictionary:
	var campaign:Variant = _edition() if extended==null else extended
	# The retry bundled with a loaded branch is authoritative even when
	# a disk write failed or an unrelated checkpoint exists further ahead.
	if slot=="checkpoint" and in_game and is_same(_edition(),campaign):
		return checkpoint_data
	return record.read(_slot(slot,campaign),_valid_save.bind(campaign))

func _has(slot:String,extended:Variant=null) -> bool:
	return not _read_slot(slot,extended).is_empty()

func _sequence(data:Dictionary) -> int:
	# Original shifts had no write order. Zero keeps their auto-first rule.
	# Ignore impossible values before advancing the counter on the next save.
	var value:Variant = data.get("write_order")
	return value if value is int and value>0 and value<(1<<60) else 0

func _progress(extended:Variant) -> Dictionary:
	var prefix := _slot("",extended)
	if not record.recover(prefix): return {}
	var path := record.path(prefix+"auto")
	var saved := record.read_path(path)
	var primary := _valid_save(saved,extended)
	if not primary:
		saved = record.read_path(path+".old")
		if not _valid_save(saved,extended): saved={}
	# A manual save or incident writes its own slot before updating auto.
	# If that update failed, the previous shift can be a whole call behind.
	# For older undated files keep a working primary, otherwise use the
	# furthest surviving moment. Manual Load still selects its own branch.
	for name in ["manual","checkpoint"]:
		var point := record.read(prefix+name,_valid_save.bind(extended))
		if point.is_empty(): continue
		if saved.is_empty() or _sequence(point)>_sequence(saved):
			saved = point
		elif not primary and _sequence(point)==_sequence(saved) and point.shift.time>saved.shift.time:
			saved = point
	return saved

## How the newest shift on file stands. See the title page.
func _night(saved:Dictionary) -> String:
	if not (saved.get("over") is bool and saved.over): return "open"
	return "closed" if _decision(saved).is_empty() else "over"

## The same moment that the end card goes back to.
func _decision(saved:Dictionary) -> Dictionary:
	# An ending of the open town is one. There is no way back in front of it.
	if saved.has("open_town"): return {}
	var point:Variant = saved.get("retry")
	return point if point is Dictionary and _valid_save(point,saved.shift.state.get("campaign",false)) else {}

# A finished night has nothing left to save, and the last file written for it
# lies up to 45 seconds before its end. That file says from now on that the
# night is over. The next save of this edition no longer does.
func _close_night() -> void:
	var last := _progress(_edition())
	if last.is_empty(): return
	last.erase("checkpoint")
	last.over = true
	last.ended = shift.ending_id
	last.retry = checkpoint_data
	save_sequence = maxi(save_sequence,_sequence(last))+1
	last.write_order = save_sequence
	record.write(_slot("auto"),last,_valid_save.bind(_edition()))

func _snapshot(clean:bool) -> Dictionary:
	var data := {"full_shift":full_shift,"last_sheet":last_sheet,"director":director.memory.duplicate(true),
		"view":{} if clean else _store_view(),"shift":shift.dump(),"items":items.duplicate(true),
		"player":player.store(),"queue":[] if clean else dialogue.dump(),"silence":silence}
	data.standby = standing_by and not clean
	data.journal_size = documents.journal_size
	if open_town:
		data.open_town = true
		data.place = town.dump()
		data.view = {}
		if clean: data.queue = []
	elif clean:
		data.items.receiver = ""
		data.items.number = ""
		data.shift.state.contact = ""
		data.shift.state.skip = false
		data.shift.state.filing = false
		data.shift.state.bus_readback = ""
		stay.settle(data.shift.state,shift)
		data.queue = shift.checkpoint_briefing() if full_shift else []
	return data

func _save(slot:String, clean:bool=false) -> bool:
	if not in_game or shift.ending!="": return false
	var data := _snapshot(clean)
	save_sequence += 1
	data.write_order = save_sequence
	if slot=="checkpoint":
		data.checkpoint = true
		checkpoint_data = data.duplicate(true)
	else:
		data.retry = checkpoint_data
	var ok := record.write(_slot(slot),data,_valid_save.bind(_edition()))
	if not ok:
		var warning := "The night could not be saved. Check the free space on your disk." if open_town else "Unable to save shift. Check available disk space."
		hud.message(warning)
		if mode=="pause": menu.storage_notice(warning)
	return ok

func _checkpoint() -> void:
	_save("checkpoint",true)
	_save("auto",true)
	autosave = 0

func _load_slot(slot:String,extended:Variant=null) -> void:
	var data := _progress(_edition() if extended==null else extended) if slot=="auto" else _read_slot(slot,extended)
	if slot=="auto" and _night(data)!="open": data = _decision(data)
	if not data.is_empty():
		begin(data)
	else:
		var warning := "There is no saved night that can be read." if host.leads() else "No readable save in that slot."
		hud.message(warning)
		if mode!="play": menu.storage_notice(warning)

func _pause() -> void:
	# Opening Settings or Controls again from pause must not overwrite the
	# operator's choice. Hiding a Control releases Godot's native focus.
	if mode=="play":
		var held := get_viewport().gui_get_focus_owner()
		paused_widget = weakref(held) if held else null
		paused_command = str(held.get_meta("command","")) if held else ""
	mode = "pause"
	get_tree().paused = true
	_mouse()
	menu.pause_menu(_has("manual"),_has("checkpoint"),clock_text(),_goal())

func _resume() -> void:
	mode = "play"
	get_tree().paused = false
	menu.clear()
	if modal=="strike":
		_sync()
		desk.knock_leave()
		desk.knock_enter(player.camera)
	if modal=="atlas" and not prefs.physical: _index_sheet("map")
	# A page is made for one kind of contrast. Lay it out again for the other.
	elif documents.active!="" and bool(prefs.contrast)==(documents.light!=null): _restore_view(_store_view())
	if modal in ["dial","radio","crt","units","pair","entry"] and bool(prefs.physical)!=(equipment_view!=""):
		_leave_device()
		if modal=="dial": _open_dial(console.digits)
		else:
			if modal=="radio": _radio_focus()
			else: _terminal_focus()
			_refresh_panel(true)
	_mouse()
	if modal=="call": _refresh_panel(true)
	_resume_focus()

func _resume_focus() -> void:
	var held:Control = paused_widget.get_ref() if paused_widget else null
	paused_widget = null
	if held and held.is_visible_in_tree() and held.focus_mode!=Control.FOCUS_NONE:
		held.grab_focus()
		return
	# Live call panels are rebuilt for the selected hand and equipment
	# layout. Restore by action identity, never by a now-stale row index.
	if console.visible:
		for choice in console.actions:
			if choice.get_meta("command","")==paused_command and choice.is_visible_in_tree() and not choice.disabled:
				choice.grab_focus()
				return
		console.focus_first()
	elif modal in ["feeds","remote"]: feed.actions[feed.channel].grab_focus()
	elif documents.reading: documents.paper_toggle.grab_focus()
	elif modal=="notes": documents.focus_first()
	elif modal=="ticket" and ticket: ticket.focus_first()

func _back_menu() -> void:
	var unsaved := menu.active=="settings" and not record.write("settings",prefs)
	if mode=="pause":
		_pause()
	elif mode=="ending": sign_off.resume(self)
	elif menu.active=="confirm" and menu.confirm_origin=="campaign":
		_campaign_menu()
	else:
		_front_menu()
	if unsaved: menu.storage_notice("Settings apply for now. Could not save them to disk.")

func _front_menu() -> void:
	front.choose()
	menu.in_hall = front.hall
	if host.leads():
		menu.open_town = true
		menu.night(_open_night(),_lost_night(),_kept_night())
		return
	var saved := _progress(false)
	menu.front(not saved.is_empty(),profile.has_file(_campaign_ready()),_campaign_ready(),_night(saved))
	if prefs.after_hours and after.expected():
		if after_ring>0.: menu.incoming()
		elif after.waiting()<=0.: menu.message_lamp(after.stamp(after.book.due))
		else: menu.next_call(after.stamp(after.book.due))

func _open_night() -> bool:
	var saved := _progress("town")
	return not saved.is_empty() and _night(saved)=="open"

## She died in it for the third time. There is a way back in front of that.
func _lost_night() -> bool:
	var saved := _progress("town")
	return saved.get("ended","")=="lost" and saved.get("over",false)==true and _has("checkpoint","town")

## Something she has saved by hand before the end of the last night.
func _kept_night() -> bool: return not _open_night() and _has("manual","town")

func _remember() -> void:
	if in_game and not open_town: after.remember(shift,items,director.memory.get("habits",{}))

## The title desk is the real desk, so the red set rings where it stands.
func _title_line(dt:float) -> void:
	if not prefs.after_hours or host.leads() or not after.expected():
		if after_ring>0.:
			after_ring = 0.
			_title_bell("")
		return
	if after_line>0.:
		# The other end breathes once. Then it waits, the way she does.
		if after_line>4. and after_line-dt<=4.:
			sound.fx("breath")
			menu.open_line("[ Open line. A breath, very close. ]")
		after_line -= dt
		if after_line<=0.:
			_apply()
			sound.fx("hangup")
			_message(false,true)
		return
	if after_ring>0.:
		after_ring -= dt
		if after_ring<=0.:
			after_missed = true
			_title_bell("")
			if menu.active=="title": _front_menu()
		return
	# Only a clock that runs out in front of the operator can ring the bell.
	if menu.has_meta("due") and after.waiting()<=0.:
		menu.remove_meta("due")
		if menu.active=="title":
			after_ring = after.RINGS
			_title_bell("red")
			_front_menu()

func _title_bell(line:String) -> void:
	shift.ringing = line
	_sync()

func _message(present:=false,answered:=false) -> void:
	var slip:Dictionary = after.message(present,answered)
	after.read(slip.id)
	sound.fx("paper")
	menu.message_slip(slip)

func _campaign_menu() -> void:
	var saved := _progress(true)
	menu.campaign(not saved.is_empty(),1 if saved.is_empty() else saved.shift.state.chapter,_night(saved))

func _notification(what:int) -> void:
	if not ui_ready or quitting: return
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT and mode=="play":
		_pause()
	elif mode=="ending" and what in [NOTIFICATION_WM_WINDOW_FOCUS_IN,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		sign_off.attention(what==NOTIFICATION_WM_WINDOW_FOCUS_IN)

func _quit(discard_changes:=false,card:=false) -> void:
	if quitting: return
	if mode=="leaving":
		_shut()
		return
	# Window close and Quit to desktop must offer the same way back.
	# An ending has no live shift to save.
	if not discard_changes and in_game and shift.ending=="" and not _save("auto"):
		if mode=="play": _pause()
		menu.confirm("discard","The night could not be saved. Quit anyway? What you did since the last save is lost." if open_town else "Could not save this shift. Quit and lose the changes since your last save?","Quit anyway")
		return
	_remember()
	# A closing window leaves at once. Only the menu turns to the last page.
	var booked:bool = prefs.after_hours and not host.leads() and after.leave()
	if booked and card:
		profile.flush()
		record.write("settings",prefs)
		off_desk.begin(self)
		mode = "leaving"
		_mouse()
		return
	_shut()

func _shut() -> void:
	if quitting: return
	quitting = true
	# Print and sound go in the same frame. The mixer takes another quarter of
	# a second to let go of the device.
	if mode=="leaving": menu.off_desk_end()
	_note_window()
	profile.flush()
	record.write("settings",prefs)
	await sound.drain()
	get_tree().quit()

func _confirming(id:String) -> bool:
	# Ignore stale input after cancellation or an edition change.
	if menu.active!="confirm": return false
	for action in menu.actions:
		if action.get_meta("command","")==id: return true
	return false

func _command(id:String) -> void:
	if quitting: return
	if mode=="play":
		_panel_command(id)
		return
	if mode!="pause": sound.fx("click")
	if menu.active=="casebook" and menu.files.command(menu,id): return
	if id.begins_with("help_page|"):
		menu.help(hud.keys,int(id.get_slice("|",1)))
		return
	if menu.active=="settings":
		var arg:=id.get_slice("|",1)
		match id.get_slice("|",0):
			"tab":
				menu.settings(prefs,int(arg))
				return
			"bind":
				menu.start_capture(arg)
				return
			"assign":
				var swapped:=Keys.assign(prefs.keys_map,menu.capture_key,int(arg))
				_apply()
				menu.finish_capture(swapped)
				return
			"cancel_bind":
				menu.finish_capture()
				return
			"toggle","cycle":
				if not menu.widgets.has(arg): return
				menu.next_choice(arg)
				menu.update_choice(arg)
				_apply()
				return
			"defaults":
				if menu.category==Menu.KEY_PAGE: prefs.keys_map=Keys.STANDARD.duplicate()
				for row in Menu.ROWS[menu.category]: prefs[row[0]]=DEFAULTS[row[0]]
				_apply()
				menu.settings(prefs,menu.category)
				return
	match id:
		"back": _back_menu()
		"settings": menu.settings(prefs)
		"help": menu.help(hud.keys)
		"credits": menu.credits()
		"casebook": menu.files.open(menu,profile,_campaign_ready(),full_shift)
		"campaign_menu": _campaign_menu()
		"campaign_continue": _load_slot("auto",true)
		"campaign_new","new":
			var extended:bool = id=="campaign_new" or (mode=="ending" and full_shift)
			if not record.recover(_slot("",extended)):
				menu.storage_notice("Could not recover the previous shift. Check save storage and try again.")
				return
			if not _progress(extended).is_empty():
				var which := "extended shift " if extended else ("demo " if _campaign_ready() else "")
				menu.confirm("campaign_new" if extended else "new","Start over? This replaces the "+which+"autosave, manual save and retry point.","Begin new shift")
			else: begin({},extended)
		"night_continue": _load_slot("auto","town")
		"night_back": _load_slot("checkpoint","town")
		"night_kept": _load_slot("manual","town")
		"night":
			if not record.recover(_slot("","town")):
				menu.storage_notice("The saved night could not be read. Check your disk and try again.")
			elif _open_night(): menu.confirm("night","Start over? The night you are in is lost.","Begin the night")
			elif _lost_night() or _kept_night(): menu.confirm("night","Start over? The saved night is lost.","Begin the night")
			else: begin_night()
		"yes|night":
			if _confirming(id): begin_night()
		"yes|campaign_new","yes|new":
			if _confirming(id): begin({},id=="yes|campaign_new")
		"continue": _load_slot("auto")
		"resume": _resume()
		"save":
			if shift.ending!="":
				menu.storage_notice("The night is over. There is nothing left to save." if open_town else "This shift has ended. There is nothing left to save.")
			elif _save("manual"):
				_save("auto")
				_resume()
				hud.message("The night is saved." if open_town else "Shift saved   /   "+clock_text())
		"load":
			if open_town: menu.confirm("load","Load the saved night? What you did since then is lost.","Load")
			else: menu.confirm("load","Load the saved shift and leave the current moment?","Load shift")
		"yes|load": _load_slot("manual")
		"retry":
			if mode=="ending": _load_slot("checkpoint")
			elif open_town: menu.confirm("retry","Go back to the last call? What you did since then is lost.","Go back")
			else: menu.confirm("retry","Return to the most recent incoming incident?","Retry")
		"yes|retry": _load_slot("checkpoint")
		"title":
			if in_game and shift.ending=="" and not _save("auto"): return
			_title()
		"quit": _quit(false,true)
		"message": _message(after_missed)
		"answer":
			after_ring = 0.
			after_line = after.OPEN_LINE
			_title_bell("")
			sound.fx("pickup","red")
			sound.levels(prefs.master,0.,prefs.speech,prefs.effects)
			menu.open_line()
		"yes|discard":
			if mode=="pause" and _confirming(id): _quit(true)

func clock_text() -> String:
	var t := (int(shift.time)+85620)%86400
	return "%02d:%02d:%02d" % [t/3600,(t/60)%60,t%60]

func _step() -> void:
	if open_town:
		host.step()
		return
	sound.fx("step")
	director.footfall(shift,player.position)

func _chair_turned()->void:
	# The station checks the actual camera frustum. A load restores just the
	# position of the chair. Never replay the sound from a discarded timeline.
	if director.memory.has("visitor"): return
	director.memory.visitor=true
	director.postpone(39.)
	sound.fx("turn")
	hud.message("[ A short squeak across the room. ]",2.9)

func _hear_car()->void:
	if mode=="play" and modal in ["","window"] and not dialogue.busy() and hud.alert_timer<=0 and not standing_by:
		hud.message("[ Wet tires. A patrol car passes from west to east. ]",4.7)

func _entry_invitation()->void:
	director.quiet = 0.
	hud.message("[ Text terminal chimes. A service message from L. Fitch. ]")
	sound.fx("teletype")

func _personal_tap(index:int)->void:
	station.strike_hit()
	desk.knock_tap()
	sound.fx("strike_"+str(index))

func _outside_tap(index:int)->void:
	station.strike_hit()
	sound.fx("reply_"+str(index))
	var text:="One tap on the outside plate."
	if index==2: text="A second tap outside."
	if index==3: text="A third knock outside."
	hud.message("[ "+text+" ]",4.2)

func _goal()->String:
	return hud.with_keys(host.goal()) if open_town else director.entry.task(shift.objective)

func _acoustic_caption(text:String)->void:
	if mode!="play" or dialogue.busy() or standing_by or shift.ringing!="" or not shift.ending.is_empty(): return
	if hud.alert_timer>0. and hud.alert.text!=last_acoustic: return
	last_acoustic=text
	hud.message(text,2.35)

func _signature(id:String)->void:
	if mode=="play" and in_game and not open_town and not standing_by and shift.ending.is_empty():
		director.record_gesture(shift,id)

func _background_clear()->bool:
	return (mode=="play" and not standing_by and not closing.running and shift.ending.is_empty() and
		shift.horror<4 and silence<=0. and not dialogue.busy() and items.receiver=="" and shift.ringing=="" and
		not director.window.active() and not director.window.armed() and not director.routine.showing() and
		not director.pair.playing and not sound.memory_playing() and director.memory.hold<=0. and
		director.echo<0. and hud.alert_timer<=0. and director.quiet>4.)

func _trace(id:String)->void:
	if open_town:
		sound.fx(id)
		return
	if not _background_clear(): return
	if director.reserve_trace(shift):
		_effect(id)
		if id=="breath": _acoustic_caption("[ A breath, very close. ]")

func _effect(id:String) -> void:
	if open_town and host.effect(id): return
	if id in ["creak","buzz"] and (standing_by or shift._waiting or silence>0. or dialogue.busy() or shift.ringing!="" or items.receiver!=""): return
	if id=="silence": silence = 7.0
	if id=="knock":
		# At the very end of the self-call window the sound still lands
		# three seconds later. There is no new visitor or door choice.
		if not shift.state.seen.has("late_knock") and director.entry.return_signal(shift): return
		hud.message("[ Three knocks at the front door. ]")
	if id=="wet_step": hud.message("[ A wet footstep in the hall. ]",2.6)
	sound.fx(id)

func _speech_started(id:String,who:String,words:String) -> void:
	if id=="window_warning_0" and hud.alert.text=="[ Open line ]": hud.alert_timer=0.
	# Avoid printing the measured delay in the log before it is played.
	if id in dialogue.PENCIL: return
	_append_transcript(id,who,words)
	if open_town: host.begins(id)

func _append_transcript(id:String,who:String,words:String) -> void:
	if not in_game: return
	items.log.append({"at":clock_text(),"who":"Sound" if who.is_empty() else host.who(who,id) if open_town else shift.speaker_label(who),"words":words,"cue":id})
	if items.log.size()>250: items.log.pop_front()
	if documents.active=="notes" and documents.log_voices: documents.refresh_log()

func _heard(id:String) -> void:
	if open_town:
		shift.finish_take(id)
		if shift.listens_for(id): shift.act("heard:"+id)
		return
	director.window.heard(id)
	shift.finish_take(id)
	if id in dialogue.PENCIL:
		var scene := id.left(id.rfind("_"))
		_append_transcript(id,"",shift._clips[scene][0].text)
	if id in ["self_0","c5_lights_danger_2","c5_lights_danger_3","c5_lights_isolate_0"]:
		shift.act("heard:"+id)
	if shift.listens_for(id):
		shift.act("heard:"+id)
		# Caption skips can occur between clock updates.
		_refresh_traffic()
	if id=="motel_1":
		shift.act("heard:motel_1")
		if modal=="call": _refresh_panel()
	if id=="booth_1": profile.unlock("PARTY_LINE")

func _input(event:InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed and player: player.pressed_on[event.device] = true
	if not ui_ready or quitting: return
	if windowed and _wants_window(event):
		_whole_screen()
		get_viewport().set_input_as_handled()
		return
	if mode=="play" and _part_of_notch(event):
		get_viewport().set_input_as_handled()
		return
	director.vigil.touch(event,prefs.dead_zone)
	stay.touch(event,prefs.dead_zone)
	if mode=="leaving" or after_line>0.:
		var pressed:bool = event.is_pressed() and not event.is_echo()
		if mode=="leaving" and off_desk.ends(event): _shut()
		if pressed: get_viewport().set_input_as_handled()
		return
	if mode=="title" and front.woken(event):
		get_viewport().set_input_as_handled()
		return
	if mode=="play" and event is InputEventMouseMotion and modal=="":
		if Engine.get_process_frames()<=recaptured+1: return
		# Canvas stretch rescales relative motion at 1080p. Use the physical
		# sweep, with a canvas fallback for synthetic events.
		var sweep:Vector2 = event.screen_relative if event.screen_relative!=Vector2.ZERO else event.relative
		player.mouse_moved()
		player.look(sweep)
		# A resting mouse can drift. Keep showing the controller commands
		# until there is a deliberate turn or an actual click.
		if not gamepad or sweep.length_squared()<=4.: return
		gamepad = false
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value)>maxf(.32,prefs.dead_zone) and player.trusts(event.device)):
		if player.device!=event.device: _controller(event.device)
		gamepad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		gamepad = false
	hud.use_pad = gamepad
	documents.use_pad = gamepad
	if ticket: ticket.use_pad=gamepad
	if mode!="play" and menu.intercept(event):
		get_viewport().set_input_as_handled()
		return
	if mode=="play" and event is InputEventMouseMotion and modal=="":
		return
	if mode=="play" and open_town and shift.ending=="" and host.over(event):
		get_viewport().set_input_as_handled()
		return
	if mode=="play" and shift.ending=="" and modal=="notes" and documents.note_input(event):
		get_viewport().set_input_as_handled()
		return
	if mode=="play" and shift.ending=="" and modal=="atlas" and field_view.handle(event):
		get_viewport().set_input_as_handled()
		return
	if mode=="play" and shift.ending=="" and modal=="ticket" and ticket and ticket.handle(event):
		get_viewport().set_input_as_handled()
		return
	if mode=="play" and shift.ending=="" and modal=="dub" and desk.dub_handle(event):
		get_viewport().set_input_as_handled()
		return
	if mode=="play" and shift.ending=="" and equipment_view in ["radio","dial"]:
		var handled:bool = desk.dial_handle(event) if equipment_view=="dial" else desk.radio_handle(event)
		if handled:
			get_viewport().set_input_as_handled()
			return
	if mode=="play" and shift.ending=="" and modal in ["patch","telemetry"]:
		var equipment = station if modal=="patch" else desk
		if not (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT) and equipment.handle(event):
			get_viewport().set_input_as_handled()
			return
	# Holding Use to pick up the pencil must not type that letter in the notes.
	if event is InputEventKey and opened_by!=KEY_NONE and Keys.physical(event)==opened_by:
		if event.is_echo():
			get_viewport().set_input_as_handled()
			return
		opened_by=KEY_NONE
	if not event.is_pressed() or event.is_echo(): return
	var key := KEY_NONE
	var number := KEY_NONE
	var pad := -1
	var mouse := 0
	if event is InputEventKey:
		key = event.keycode
		if key==KEY_NONE: key = event.physical_keycode
		number = Keys.digit(event)
	if event is InputEventJoypadButton: pad = event.button_index
	if event is InputEventMouseButton: mouse = event.button_index
	var action:Variant=prefs.keys_map.find_key(Keys.physical(event)) if event is InputEventKey else null
	if modal=="map" and not open_town and key in [KEY_Q,KEY_LEFT,KEY_RIGHT]: action=null
	if modal in Documents.SHEETS and (key==documents.read_key or (key in [KEY_LEFT,KEY_RIGHT,KEY_Q,KEY_X] and (modal in Documents.BINDER or modal in Documents.EVIDENCE))):
		action=null
	var cancel := key==KEY_ESCAPE or pad==JOY_BUTTON_B
	var pause:bool = pad==JOY_BUTTON_START or action=="pause"
	if mode=="play" and shift.ending!="":
		if not open_town and (action=="skip" or pad==JOY_BUTTON_X):
			closing.skip()
		get_viewport().set_input_as_handled()
		return
	if mode!="play":
		if mode=="ending" and (sign_off.turns(self,event) or sign_off.takes(self,cancel or action=="use" or pad==JOY_BUTTON_A or
				key in [KEY_ENTER,KEY_KP_ENTER] or mouse in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT])):
			get_viewport().set_input_as_handled()
		elif cancel or (pause and mode=="pause"):
			if menu.active=="pause": _resume()
			elif menu.active=="ending": _title()
			elif menu.active!="title": _back_menu()
			get_viewport().set_input_as_handled()
		return
	if standing_by and (cancel or mouse==MOUSE_BUTTON_RIGHT):
		standing_by = false
		get_viewport().set_input_as_handled()
		return
	var typing:bool = modal=="notes" and is_instance_valid(documents.editor) and documents.editor.has_focus()
	# In the night that leaves the station the right button looks closer, also with a
	# receiver at the ear. It puts papers away, and never hangs up on anybody.
	if cancel or (mouse==MOUSE_BUTTON_RIGHT and (modal!="" or (items.receiver!="" and not open_town))):
		if modal!="" or items.receiver!="": _close()
		elif open_town and host.lets_go(): pass
		else: _pause()
	elif modal=="notes" and pad in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		documents.journal_zoom(2 if pad==JOY_BUTTON_RIGHT_SHOULDER else -2)
	elif modal=="notes" and event is InputEventKey and event.is_command_or_control_pressed() and key in [KEY_EQUAL,KEY_PLUS,KEY_KP_ADD,KEY_MINUS,KEY_KP_SUBTRACT]:
		documents.journal_zoom(-2 if key in [KEY_MINUS,KEY_KP_SUBTRACT] else 2)
	elif typing and ((event is InputEventKey and key==KEY_TAB and event.shift_pressed) or
			pad in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]):
		documents.journal_write.grab_focus()
	elif pad==JOY_BUTTON_START or (not typing and action=="pause"):
		_pause()
	elif open_town and host.input(action,key,number,pad,mouse): pass
	elif (not typing and action=="log") or (typing and key==KEY_TAB) or pad==JOY_BUTTON_BACK:
		if modal=="notes" or reference_open: _close()
		elif modal in ["","call","dial","radio","crt","units","pair","entry"]:
			under_log = _store_view()
			if equipment_view!="": _leave_device()
			console.exit()
			use("notes",false)
	elif typing: return
	elif action=="skip" or pad==JOY_BUTTON_X:
		if open_town and host.keeps_on(): pass
		elif dialogue.busy(): dialogue.skip()
		# Space is also Godot's ui_accept. A second tap between lines
		# must not sign a readback or send the desk into standby.
		elif not event.is_action("ui_accept"): return
	elif action=="save":
		if _save("manual"):
			_save("auto")
			hud.message("The night is saved." if open_town else "Shift saved   /   "+clock_text())
	elif action=="load":
		if _has("manual"):
			_pause()
			_command("load")
		else: hud.message("Nothing is saved yet. %s saves the night." % Keys.name_of(prefs.keys_map.save) if open_town else "No manual save.")
	elif modal=="dial" and equipment_view=="" and pad in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		_digit("DEL" if pad==JOY_BUTTON_LEFT_SHOULDER else "CALL")
	elif modal=="radio" and equipment_view=="":
		if number>=KEY_1 and number<=KEY_4: _tune_requested(Console.CHANNELS[number-KEY_1])
		elif pad in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
			var step := -1 if pad==JOY_BUTTON_LEFT_SHOULDER else 1
			_tune_requested(Console.CHANNELS[posmod(Console.CHANNELS.find(items.frequency)+step,Console.CHANNELS.size())])
		else: return
	elif modal=="dial" and key!=KEY_NONE:
		if number>=KEY_0 and number<=KEY_9: _digit(str(number-KEY_0))
		elif key>=KEY_KP_0 and key<=KEY_KP_9: _digit(str(key-KEY_KP_0))
		elif key==KEY_BACKSPACE: _digit("DEL")
		elif key in [KEY_ENTER,KEY_KP_ENTER] and not console.digits.is_empty(): _digit("CALL")
		else: return
	elif modal in Documents.SHEETS:
		# A layout can print the zoom signs on the number row. They win here.
		if key in [KEY_EQUAL,KEY_PLUS,KEY_MINUS]: number=key
		if modal=="map" and documents.county_input(number,pad): pass
		elif modal in Documents.EVIDENCE and (key in [KEY_Q,KEY_LEFT,KEY_X,KEY_RIGHT] or pad in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]):
			var by:=-1 if key in [KEY_Q,KEY_LEFT] or pad==JOY_BUTTON_DPAD_LEFT else 1
			var i:=Documents.INDEX.find(Documents.original(modal))
			_supplement(Documents.INDEX[posmod(i+by,Documents.INDEX.size())])
		elif modal in Documents.EVIDENCE and number>=KEY_1 and number<=KEY_4: _supplement(Documents.INDEX[number-KEY_1])
		elif modal in Documents.BINDER and (key in [KEY_Q,KEY_LEFT] or pad==JOY_BUTTON_DPAD_LEFT):
			_sheet(Documents.BINDER[posmod(Documents.BINDER.find(modal)-1,Documents.BINDER.size())])
		elif modal in Documents.BINDER and (key in [KEY_X,KEY_RIGHT] or pad==JOY_BUTTON_DPAD_RIGHT):
			_sheet(Documents.BINDER[posmod(Documents.BINDER.find(modal)+1,Documents.BINDER.size())])
		elif modal in Documents.BINDER and number>=KEY_1 and number<=KEY_6: _sheet(Documents.BINDER[number-KEY_1])
		elif key==documents.read_key or pad==JOY_BUTTON_Y: documents.toggle_read()
		elif key in [KEY_EQUAL,KEY_PLUS] or pad==JOY_BUTTON_RIGHT_SHOULDER: documents.change_zoom(1.25,documents.cursor)
		elif key==KEY_MINUS or pad==JOY_BUTTON_LEFT_SHOULDER: documents.change_zoom(0.8,documents.cursor)
		elif pad==JOY_BUTTON_A and not documents.reading and (documents.active=="map" or documents.routing):
			documents.map_pin(documents.cursor)
		elif action=="use": _close()
		else: return
	elif modal in ["feeds","remote"]:
		if number in [KEY_1,KEY_2,KEY_3] or (modal=="remote" and number==KEY_4): _view(number-KEY_1)
		elif pad==JOY_BUTTON_LEFT_SHOULDER: _view(feed.channel-1)
		elif pad==JOY_BUTTON_RIGHT_SHOULDER: _view(feed.channel+1)
		else: return
	elif modal=="strike":
		if action=="use" or mouse==MOUSE_BUTTON_LEFT or pad==JOY_BUTTON_A:
			if director.entry.data.stage=="armed": director.entry.tap(shift)
			else: _close()
		elif action=="light" or pad==JOY_BUTTON_Y: director.entry.tap(shift,true)
		else: return
	elif modal=="watch":
		if action=="use" or mouse==MOUSE_BUTTON_LEFT or pad==JOY_BUTTON_A:
			from_rack=true
			video.select()
			_feed(2)
		else: return
	elif modal in ["peephole","window"]:
		if action=="use" or mouse==MOUSE_BUTTON_LEFT or pad==JOY_BUTTON_A: _close()
		else: return
	elif modal!="": return
	elif player.target=="tape" and items.receiver=="" and hud.handover_playing and (key==KEY_BACKSPACE or pad==JOY_BUTTON_RIGHT_SHOULDER):
		_stop_tape()
	elif action=="use" or pad==JOY_BUTTON_A or mouse==MOUSE_BUTTON_LEFT:
		if items.receiver=="red" and player.target=="atlas":
			use("atlas")
		elif items.receiver!="":
			if not stay.guarded(): _close()
		else:
			use(player.target)
			if event is InputEventKey and modal=="notes": opened_by=Keys.physical(event)
	elif action=="light" or pad==JOY_BUTTON_Y:
		player.torch.visible = not player.torch.visible
		sound.fx("switch")
	elif action=="seat" or pad==JOY_BUTTON_DPAD_DOWN:
		if player.seated: player.get_up()
		elif not player.take_seat(): hud.message("Move behind the dispatch desk to sit.",2.3)
	elif action=="turn" or pad==JOY_BUTTON_RIGHT_STICK:
		player.turn_back()
	else: return
	get_viewport().set_input_as_handled()

func _stop_tape(rewinding:=false)->void:
	# Eject just the county handover. An incoming line queued behind Kit
	# should still sound, including a call received during a tape restore.
	var keep:=dialogue.queue.filter(func(row):return not str(row.id).begins_with("handover_"))
	if str(dialogue.current.get("id","")).begins_with("handover_"):
		dialogue.clear()
	dialogue.queue=keep
	if dialogue.current.is_empty(): dialogue.gap=.0
	if not rewinding or not keep.is_empty():
		hud.handover_playing=false
		sound.fx("cassette_stop")
		_sync()

func use(id:String,typing:bool=true,ordinary:bool=false) -> void:
	if id=="": return
	if open_town and host.use(id): return
	var by_name := id=="names"
	if by_name:
		id = "notes"
		typing = false
	if not (id=="tape" and dialogue.busy() and not hud.handover_playing):
		director.routine.use(id)
	player.oriented=true
	standing_by=false
	var stage:String=shift.state.get("coat",{}).get("stage","")
	if not ordinary and stage=="paired" and (id=="window" or (id=="lamp" and items.lamp and shift.power)):
		_claim(id)
		return
	match id:
		"red","beige":
			dialogue.clear()
			items.receiver = id
			items.number = ""
			sound.fx("pickup",id)
			if id=="beige" and shift.ringing!=id:
				if not stay.still_there(self):
					_open_dial("")
					sound.fx("dial")
			else:
				var incoming:bool = shift.ringing==id
				var incoming_code:String = shift.incoming_number
				shift.act(id)
				# The first word and its caption land at the pickup click.
				# Claim the circuit immediately, even at the last second.
				if incoming and dialogue.busy():
					dialogue.gap = 1. / preload("res://desk/desk.gd").REACH_SPEED
				if id=="beige":
					items.number = incoming_code
					modal = "call"
				elif not incoming and not dialogue.busy():
					hud.message("[ Open line ]",1.9)
					director.window.request(shift,"red")
		"tape":
			var seeking:=hud.handover_playing
			if seeking:
				_stop_tape(true)
				# Do not rewind over the top of a new caller.
				if dialogue.busy(): return
				if desk.has_method("kit_rewind"): desk.kit_rewind()
			elif dialogue.busy():
				hud.message("Line in use",1.6)
				return
			sound.fx("rewind" if seeking else "cassette")
			if seeking: dialogue.gap=preload("res://desk/kit.gd").REVERSE
			shift.act(id)
		"crt","radio":
			modal = id
			sound.fx("key" if id=="crt" else "static")
			if id=="radio":
				shift.act("radio:"+items.frequency)
				_radio_focus()
			else: _terminal_focus()
		"notes":
			sound.fx("paper")
			shift.act(id)
			shift.pen()
			modal = id
			documents.visible = true
			documents.names = shift.names()
			documents.journal(items.notes,shift.history,_goal(),clock_text(),typing and not gamepad,_references(),items.log,reference_place.get("voices",false),reference_place)
			reference_place={}
			if by_name: documents.to_names()
		"dub": _county_dub()
		"ticket": _claim("ticket")
		"timecard":
			_timecard("timecard_late" if director.memory.has("punched") else "timecard")
		"manual":
			if full_shift: _sheet(last_sheet)
		"telemetry","patch":
			if full_shift: _control(id)
		"atlas":
			sound.fx("paper")
			shift.act("map")
			_atlas()
		"directory","photo","map","archive":
			sound.fx("paper")
			shift.act(id)
			modal = id
			if id=="photo": items.photo_print=true
			if id=="archive" and not reference_open:
				if items.cabinet and items.tray=="records": sound.fx("file_drawer")
				items.tray="archive"
				items.cabinet=true
			var path := id
			if id=="photo" and shift.horror>=2 and ResourceLoader.exists("res://art/photo_late.png"):
				path = "photo_late"
			documents.visible = true
			_inspect_paper(path)
		"drawer","cabinet","lamp","fan","switch":
			var item := "lights" if id=="switch" else id
			items[item] = not items[item]
			if id=="cabinet":
				if items.cabinet:
					items.tray="records"
					modal=id
				if items.tray=="records": sound.fx("file_drawer")
			elif id=="lamp": sound.fx("lamp")
			else: sound.fx("desk_drawer" if id=="drawer" else "switch")
			shift.act(id)
			if id=="drawer" and items.drawer and stage in ["cut","taken","matched","kept","sent","filed","kit","other"]:
				_claim("drawer")
		"breaker": shift.act(id)
		"clock":
			shift.act(id)
			hud.message(clock_text()+"    /    "+("15 NOV 1997" if shift.time<780 else "16 NOV 1997"))
		"door":
			shift.act(id)
			if not shift.options("door").is_empty(): modal = id
		"watch":
			if prefs.physical:
				modal="watch"
				_lens(true)
			else:
				from_rack=true
				_feed(2)
		"window","peephole","strike":
			shift.act(id)
			modal = id
			if id=="window": window_pane=station.window_side(player.camera)
			_lens(true)
			if id=="window": shift.act("window:"+window_pane)
		_: shift.act(id)
	_mouse()
	_refresh_panel(true)
	_sync()

func _atlas()->void:
	if not prefs.physical:
		modal="map"
		_inspect_paper("map")
		return
	modal="atlas"
	player.cinematic=true
	player.velocity=Vector3.ZERO
	var hand:=Callable(desk,"write") if desk.has_method("write") else Callable()
	field_view.enter(player.camera,papers.survey,hand,items,gamepad,prefs)

func _index_sheet(page:String)->void:
	if modal!="atlas": return
	_leave_device()
	modal="map"
	documents.visible=true
	_inspect_paper("map")
	if page=="crossings": documents.county_input(KEY_Q,-1)
	elif page=="text": documents.toggle_read()
	if page!="crossings": sound.fx("paper")
	_mouse()
	_sync()

func _open_dial(digits:String) -> void:
	modal = "dial"
	console.dial()
	console.digits = digits
	console.update_digits()
	if prefs.physical and desk.has_method("dial_enter"):
		equipment_view = "dial"
		player.cinematic = true
		player.velocity = Vector3.ZERO
		desk.dial_enter(player.camera,digits,gamepad)
	else: console.focus_first.call_deferred()
	_mouse()

func _terminal_focus() -> void:
	if prefs.physical:
		equipment_view = "crt"
		player.cinematic = true
		player.velocity = Vector3.ZERO
		console.frame_terminal(player.camera)

func _radio_focus() -> void:
	if prefs.physical and desk.has_method("radio_enter"):
		equipment_view = "radio"
		player.cinematic = true
		player.velocity = Vector3.ZERO
		desk.radio_enter(player.camera,items.frequency,gamepad)

func _tune_requested(value:String) -> void:
	if modal=="radio" and value in Console.CHANNELS:
		_panel_command("tune|"+value)

func _references() -> Array:
	var available := []
	var seen:Dictionary = shift.state.seen
	if full_shift and seen.has(last_sheet): available.append("roster")
	for id in ["archive","map","directory"]:
		if seen.has(id): available.append(id)
	if items.photo_print: available.append("photo")
	if full_shift and not items.files.is_empty(): available.append("evidence")
	if not items.cards.is_empty(): available.append("timecard")
	return available

func _supplement(id:String,exact:bool=false) -> void:
	if not full_shift or id not in Documents.EVIDENCE: return
	var path:=id if exact else Documents.latest(id,shift.state.flags)
	var clean:bool=documents.reading
	var base:=Documents.original(path)
	if clean and path!=base and items.files.has(base) and not items.files.has(path):
		hud.message("Earlier copy on file.",2.9)
	if not items.files.has(path): items.files[path]=clock_text()
	items.last_file=base
	modal=path
	sound.fx("paper")
	console.exit()
	documents.visible=true
	_inspect_paper(path)
	if clean: documents.toggle_read()
	_mouse()
	_sync()

func _sheet(id:String) -> void:
	if id not in Documents.BINDER or not full_shift: return
	var read:bool = documents.reading
	sound.fx("paper")
	shift.act(id)
	last_sheet = id
	modal = id
	documents.visible = true
	documents.document(id,items.markers)
	if read: documents.toggle_read()
	_mouse()
	_sync()

func _clock_strike() -> void:
	# The mechanism can reach bottom just as a caller comes on the line.
	# Its paper persists even if the sound would interfere with the call.
	if not _background_clear() or modal!="": return
	director.postpone(18.)
	sound.fx("punch")
	_acoustic_caption("[ A metallic clack down the hall. ]")

## The clock on the wall slowed down and there was no call. The payroll clock
## may be what it slowed down for, as long as nobody watches it.
func _nobody() -> void:
	var strikes:bool = shift.state.chapter==3 if full_shift else not director.memory.has("punched")
	if not strikes or modal!="" or director.at_card(player): return
	# A whole run of the clock without a sound is rest enough after the last.
	director.memory.hold = 0.
	if not _background_clear(): return
	waited = 0.
	if full_shift: station.punch()
	else: director.memory.punched = true

## She is on her feet, everybody is covered and it will be a while until
## anything happens. Somebody else sees to the desk.
func _stand_in(dt:float) -> void:
	var other = director.stand_in
	var waited:bool = other.frame(dt,player,modal,director.quiet,hud.alert_timer>0.)
	if other.too_quiet(director.quiet): sound.stir()
	if not waited or shift.horror<1 or shift.state.get("chapter",1)>1 or not shift.at_rest(): return
	var chair:Vector3 = station.operator_chair.global_position
	var row:Dictionary = other.due(dt,director.quiet,shift.time,director.next_moment(shift),player,modal,chair)
	if row.is_empty() or not _background_clear() or not director.undisturbed(shift): return
	other.work(row,chair)
	director.postpone(other.HUSH)

func _timecard(path:String) -> void:
	if path not in Documents.CARDS: return
	var clean:bool=documents.reading
	if path=="timecard_late" and not director.memory.has("punched"): return
	if not items.cards.has(path): items.cards[path]=clock_text()
	if items.cards.size()>1: profile.unlock("PAYROLL")
	sound.fx("paper")
	modal="timecard"
	documents.visible=true
	_inspect_paper(path)
	if clean: documents.toggle_read()

func _claim(origin:String,saved:Dictionary={}) -> void:
	if not ticket or not full_shift or not shift.state.has("coat"):
		modal=""
		_mouse()
		return
	standing_by=false
	modal="ticket"
	sound.fx("paper")
	ticket.use_pad=gamepad
	ticket.present(shift,origin,saved)
	_mouse()
	_sync()

func _dub_ready() -> bool:
	return full_shift and desk.has_method("dub_enter") and shift.state.results.has("carbon") and shift.state.seen.has("archive")

func _county_dub() -> void:
	if not _dub_ready() or not shift.ringing.is_empty() or dialogue.busy() or items.receiver!="":
		if _dub_ready(): hud.message("C–2   /   Wait for a clear line.")
		if modal=="dub":
			modal=""
			_mouse()
		return
	modal="dub"
	player.cinematic=true
	player.velocity=Vector3.ZERO
	items.dub_notified=true
	items.dub.marked=bool(shift.state.flags.get("dub_matched",false))
	_sync()
	_mouse()
	desk.dub_enter(player.camera,items.dub,gamepad,prefs.merged({"speech_bus":sound._buses.speech},true))
	sound.fx("key")

func _dub_mark() -> void:
	if mode!="play" or modal!="dub" or not _dub_ready() or not items.dub.marked: return
	shift.act("dub:matched")
	if shift.state.flags.get("dub_matched",false):
		profile.unlock("C2")

func _county_frame(dt:float) -> void:
	if modal=="dub":
		if shift.ringing!="" or dialogue.busy() or not _dub_ready():
			_close()
		else:
			desk.dub_update(dt)
	elif not items.dub_notified and _dub_ready() and modal=="" and items.receiver=="" and not dialogue.busy() and shift.ringing=="" and hud.alert_timer<=0 and hud.intro_timer<=0:
		items.dub_notified=true
		hud.message("Exhibit C–2   /   Review the county cassette beside the lamp.",6.0)

func _control(id:String,observe:bool=true) -> void:
	if not full_shift: return
	if observe: shift.act(id)
	modal = id
	player.cinematic = true
	player.velocity = Vector3.ZERO
	_sync()
	_mouse()
	if id=="patch": station.enter(player.camera)
	else: desk.enter(player.camera,gamepad)

func _field_input(id:String) -> void:
	if mode!="play" or not full_shift or modal not in ["patch","telemetry"]: return
	shift.act(id)
	_sync()

func _leave_device() -> void:
	if modal=="atlas": field_view.leave()
	if equipment_view=="dial": desk.dial_leave()
	if equipment_view=="radio": desk.radio_leave()
	if equipment_view=="crt":
		player.camera.transform=Transform3D.IDENTITY
		player.camera.fov=player.resting_fov()
	equipment_view = ""
	if modal=="dub": desk.dub_leave()
	elif modal=="telemetry": desk.leave()
	elif modal=="patch": station.leave()
	elif modal=="remote" and is_instance_valid(relay): relay.off()
	player.cinematic = false

func _view(index:int) -> void:
	if modal=="remote": _remote(index)
	else: _feed(index)

func _remote(index:int,observe:bool=true) -> void:
	if not full_shift: return
	if equipment_view=="crt": _leave_device()
	if not is_instance_valid(relay):
		relay = load(FIELD_FEEDS).new()
		world.add_child(relay)
	sound.fx("static")
	console.exit()
	modal = "remote"
	player.cinematic = true
	player.velocity = Vector3.ZERO
	feed.link(index,prefs.flash_reduce)
	if observe: shift.act("camera:"+str(feed.channel+1))
	relay.reduced_flashes = prefs.flash_reduce
	relay.tune(player.camera,feed.channel+1,shift.state.merged({"time":shift.time},true))
	feed.update_frame(0,shift,false)
	_mouse()

func _camera_signal() -> bool:
	return mode=="play" and shift.ending=="" and shift.power and shift.horror>=2 and shift.state.changed>0

func _camera_echo() -> bool:
	return modal=="feeds" and feed.channel==2 and _camera_signal()

func _feed(index:int,select:=true) -> void:
	if equipment_view=="crt": _leave_device()
	if select: sound.fx("static")
	console.exit()
	modal = "feeds"
	player.cinematic = true
	player.velocity = Vector3.ZERO
	feed.tune(player.camera,index,prefs.flash_reduce)
	feed.actions[4].text="Step back" if from_rack else "Terminal"
	_sync()
	feed.update_frame(0,shift,_camera_echo())
	_mouse()

func _return_terminal() -> void:
	if from_rack:
		from_rack=false
		feed.visible=false
		_lens(false)
		modal=""
		_mouse()
		_sync()
		return
	_leave_device()
	_lens(false)
	modal = "crt"
	_terminal_focus()
	feed.visible = false
	_mouse()
	_refresh_panel(true)

func _close() -> void:
	if modal in ["units","pair","entry"]:
		if modal=="pair": director.pair.stop()
		modal = "crt"
		_refresh_panel(true)
		return
	if modal in ["feeds","remote"]:
		_return_terminal()
		return
	# Nobody saw the desk while the log lay open.
	if modal=="notes": shift.pen()
	if modal=="notes" and not under_log.is_empty():
		var back := under_log
		under_log = {}
		documents.close()
		sound.fx("page_down")
		_restore_view(back)
		_mouse()
		_sync()
		return
	if modal in ["patch","telemetry","dub","atlas"] or equipment_view!="": _leave_device()
	if modal=="ticket" and ticket: ticket.close()
	if modal in ["window","peephole","strike","watch"]: hud.alert_timer = 0
	if items.receiver!="" and not reference_open and modal not in ["atlas","map"]: _hang_up()
	elif modal in ["peephole","window","strike","watch"]:
		_lens(false)
	elif documents.active!="":
		sound.fx("page_down")
	elif modal=="crt":
		shift.act("skip_cancel")
	else:
		sound.fx("click")
	modal = ""
	documents.close()
	console.exit()
	if reference_open:
		reference_open = false
		use("notes",false)
		return
	_mouse()
	_sync()

func _hang_up() -> void:
	if items.receiver=="red":
		hud.shown_task=""
		if hud.alert.text=="[ Open line ]": hud.alert_timer=0
	if open_town:
		host.put_down()
		return
	stay.put_down(self)
	items.receiver = ""
	items.number = ""
	dialogue.clear()
	sound.fx("hangup")
	shift.act("hangup")

## The other end has hung up, and there is nobody on her receiver. She may be
## reading the log with it.
func line_dead() -> void:
	if modal=="":
		_close()
		return
	_hang_up()
	if under_log.get("modal","")=="call": under_log.modal = ""
	_sync()

func _terminal(screen:String,choices:Dictionary,heading:String="CALL RECORDS") -> void:
	if equipment_view=="crt": console.on_glass(screen,shift.history,choices,heading)
	else: console.terminal(screen,shift.history,choices,heading)
	console.current_time.text = clock_text()

func _prioritize_tapes(choices:Dictionary) -> Dictionary:
	if choices.has("file_back") or choices.has("mail_back"): return choices
	var sorted := {}
	# Prompt the listener to compare versions before dispatching another case.
	# Keep the records and the latest instructions close to the top on every page.
	var latest:Dictionary = shift.state.records
	if not latest.is_empty():
		var newest:String = latest.keys().back()
		var key := "replay:"+newest
		var versions:Array = shift.state.originals[newest]
		if choices.has(key) and not items.audited.has(latest[newest]):
			sorted[key]=choices[key]
		for i in versions.size():
			var earlier:="earlier:%s:%d"%[newest,i]
			if choices.has(earlier) and not items.audited.has(versions[i]):
				sorted[earlier]=choices[earlier]
	if director.entry.data.stage in ["invited","armed","local"] and shift.ringing=="": sorted.entry=director.entry.brief()
	for key in ["file_count","sample:kitchen","sample:stockyard","june_handover","ruth_readback","advance","sit"]:
		if choices.has(key): sorted[key]=choices[key]
	if full_shift and choices.has("mailbox"): sorted.mailbox=choices.mailbox
	if full_shift and choices.has("followups"): sorted.followups=choices.followups
	var controls := {"feeds":"Security monitors   /   CCTV","units":"Roads, units and call deadlines"}
	if full_shift:
		controls["remote"]="County video links   /   4 cameras"
		sorted.merge(controls)
	for id in choices:
		if id!="skip_request": sorted[id]=choices[id]
	if not full_shift: sorted.merge(controls)
	if director.entry.available(): sorted.entry=director.entry.brief()
	if director.pair.shown:
		sorted["pair"]="Line 1   /   Review an exception"
	if choices.has("skip_request"): sorted.skip_request=choices.skip_request
	return sorted

func _refresh_traffic() -> void:
	if modal in ["crt","units","pair","entry"] and not shift.history.is_empty() and console.last_log!=str(shift.history.back()):
		console.add_traffic(shift.history,equipment_view=="crt")

func _refresh_panel(force:bool=false) -> void:
	_refresh_traffic()
	if modal=="entry" and not director.entry.available(): modal="crt"
	if modal=="entry":
		var responses:Dictionary=director.entry.options()
		if force or console.active!="entry" or console.current_options!=responses:
			_terminal(director.entry.page(shift),responses,"ENTRY CONTACT")
			console.active="entry"
			console.visible=mode=="play"
			console.focus_first()
		else: console.screen_text.text=director.entry.page(shift)
		return
	if modal=="pair" and not director.pair.shown: modal="crt"
	if modal=="pair":
		if force or console.active!="pair":
			_terminal(director.pair.page(shift),{"set":"Play the outgoing keys","repeat":"Play the second set of keys","back_log":"[ Return to call records ]"},"LINE TEST")
			console.active="pair"
			console.visible=mode=="play"
			console.focus_first()
		return
	if modal=="units":
		var board:Dictionary = console.field_options(shift)
		if force or not console.active=="units" or board.keys()!=console.current_options.keys():
			_terminal(console.dispatch_summary(shift),board,"FIELD STATUS")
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
	if modal=="cabinet" and full_shift:
		choices["effects"]="Personal effects and supplemental records"
	if modal=="crt" and not shift.state.skip:
		choices = _prioritize_tapes(choices)
	if not force and console.active==modal and choices==console.current_options:
		if modal!="crt": return
		# Dictionary equality ignores order. An unheard copy can move to
		# the top even when every tape still has exactly the same label.
		if choices.keys()==console.current_options.keys():
			console.screen_text.text = shift.screen
			return
	match modal:
		"radio":
			if equipment_view=="radio": console.radiogram(items.frequency,choices)
			else: console.radio(items.frequency,choices)
		"crt": _terminal(shift.screen,choices)
		"door": console.decisions(modal,choices,"EXTERIOR   /   BOLTED")
		"cabinet": console.decisions(modal,choices,"ARCHIVE   /   B–64")
		"call": console.telephone(items.receiver,choices,items.number,prefs.hands)
	console.visible = mode=="play"
	console.focus_first()

func _panel_command(id:String) -> void:
	var arg := id.get_slice("|",1)
	match id.get_slice("|",0):
		"close": _close()
		"use":
			if modal=="ticket" and arg in ["lamp","window"]:
				_close()
				use(arg,true,true)
		"road_card":
			if modal=="map":
				sound.fx("paper")
				documents.flip_card()
		"road":
			if modal=="map" and documents.active=="map" and arg in Documents.TRACES:
				items.trace=arg
				documents.choose_trace(arg)
				sound.fx("click")
		"card_copy":
			if modal=="timecard" and items.cards.has(arg): _timecard(arg)
		"view": _view(int(arg))
		"page": _sheet(arg)
		"supplement":
			if modal in Documents.EVIDENCE: _supplement(arg)
		"revision":
			if modal in Documents.EVIDENCE and Documents.original(arg)==Documents.original(modal) and items.files.has(arg):
				_supplement(arg,true)
				profile.unlock("DUPLICATE")
		"review":
			if modal!="notes" or (arg!="duty" and arg not in _references()): return
			reference_place=documents.journal_place(id)
			reference_open = true
			if arg=="duty":
				# The duplicate is already tucked into the notebook. No new
				# station visit or clue is recorded when reading it.
				sound.fx("paper")
				modal=arg
				_inspect_paper(arg)
			elif arg=="evidence": _supplement(items.last_file)
			else: use("manual" if arg=="roster" else arg)
		"return_crt": _return_terminal()
		"aim": _approach(arg)
		"read": documents.toggle_read()
		"write_notes":
			if modal=="notes": documents.write_notes(gamepad)
		"listen_log": documents.toggle_log()
		"notes_smaller": documents.journal_zoom(-2)
		"notes_larger": documents.journal_zoom(2)
		"pin":
			if modal!="map" or not documents.reading or documents.active!="map": return
			var index:=documents.pin_index(arg)
			if index>=0:
				_lift_pin(index)
			elif documents.spots.has(arg):
				var count:int=items.markers.size()
				_pin(documents.spots[arg])
				if items.markers.size()==count: return # Preserve the empty tin notice.
			else: return
			documents.draw_marks()
			var latest:=_pin_area()
			hud.message("No pins on the map." if latest=="none" else "Last marker   /   "+Shift.MAP_POINTS.merged(Documents.TOWN_NAMES)[latest],1.8)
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
			if modal=="entry" and arg.begins_with("entry:"):
				sound.fx("key")
				if arg=="entry:go":
					modal="crt"
					_close()
				else:
					director.entry.select(arg,shift)
					_refresh_panel(true)
				return
			if modal=="pair" and arg in ["set","repeat"]:
				if shift.ringing!="" or dialogue.busy():
					hud.message("Test deferred   /   Line in use.")
					return
				director.pair.audition(shift.time,arg=="repeat")
				return
			if arg in ["units","pair","entry","back_log"]:
				director.pair.stop()
				modal = "crt" if arg=="back_log" else arg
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
			if arg=="remote":
				_remote(int(shift.state.feed)-1)
				return
			if arg=="feeds":
				_feed(0)
				return
			if arg=="effects" and full_shift:
				_supplement(items.last_file)
				return
			if arg=="archive":
				_close()
				use("archive")
				return
			sound.fx("key")
			if arg.begins_with("replay:"):
				items.audited[shift.state.records[arg.get_slice(":",1)]]=true
			elif arg.begins_with("earlier:"):
				items.audited[shift.state.originals[arg.get_slice(":",1)][int(arg.get_slice(":",2))]]=true
			if arg=="sit":
				_close()
				if not player.seated and not player.take_seat(): hud.message("Move behind the dispatch desk to sit.",2.3)
				return
			if arg not in ["file","file_count","file:4","file_back","skip_request","skip_cancel"]:
				dialogue.clear()
			if modal=="call": stay.asked(arg)
			if arg in ["advance","skip_accept","ruth_readback"]:
				_watch(arg)
				_close()
				return
			shift.act(arg)
			if modal=="crt" and arg.begins_with("replay:") and dialogue.busy():
				director.window.request(shift,"tape",arg.get_slice(":",1))
			if modal=="door" and (arg=="hold" or (full_shift and arg in ["open","readback"])):
				_close()
			elif shift.ending=="":
				# Leave the cursor on the tape the operator just played.
				# New records, priorities and page changes still rebuild the list.
				# Leave the operator on the selected return between listens.
				_refresh_panel(modal!="crt" and not arg.begins_with("sample:") and not arg.begins_with("order:return:"))
	_sync()

func _watch(command:String) -> void:
	# Let the caller finish a field report before jumping to a new ring.
	# An unresolved decision, chapter change, urgent callback or terminal
	# handover always hands control back to the player.
	var state:Dictionary = shift.state
	var reports:int = state.voice_log.size()
	var chapter:int = state.get("chapter",1)
	var alerts:int = state.records.size()
	var final_test:bool = "last" in state.get("active",[])
	standing_by = false
	shift.act(command)
	curtain = 1.0
	if final_test or shift.ringing!="" or shift.ending!="": return
	if chapter!=state.get("chapter",1) or alerts!=state.records.size(): return
	standing_by = state.voice_log.size()>reports and shift.options("crt").has("advance")
	report_tail = .95

func _standby_frame(dt:float) -> void:
	if not standing_by: return
	if shift.ringing!="" or shift.ending!="" or modal!="" or player.velocity.length()>.3:
		standing_by=false
		return
	if dialogue.busy(): return
	report_tail-=dt
	if report_tail>0: return
	standing_by=false
	if shift.options("crt").has("advance"): _watch("advance")

func _exception_logged(number:String,at:float) -> void:
	items.log.append({"at":shift._clock(at,true),"who":"Line 1","words":"[ "+number+" dialed. Receiver in cradle. See CRT line test. ]","cue":"line_exception"})
	if items.log.size()>250: items.log.pop_front()
	if documents.active=="notes" and documents.log_voices: documents.refresh_log()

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
		if open_town:
			_leave_device()
			console.exit()
			modal = ""
			sound.fx("click")
			_mouse()
			shift.act("dial:"+items.number)
			return
		director.pair.submit(items.number,shift.time)
		if equipment_view!="": _leave_device()
		modal = "call"
		sound.fx("click")
		shift.act("dial:"+items.number)
		_refresh_panel(true)
		return
	elif console.digits.length()<4:
		director.pair.key_time(console.digits.length(),shift.time)
		console.digits += digit
		sound.fx("dial_"+digit)
	console.update_digits()
	if equipment_view=="dial": desk.dial_update(console.digits)

func _inspect_paper(path:String) -> void:
	if path in Documents.COUNTY:
		documents.trace=items.trace if items.trace in Documents.TRACES else ""
		if path=="map": documents.map_view={}
	if path in Documents.PRINTS:
		documents.document(path,items.markers,shift.options("photo"),shift.state.get("approach","none"))
	else:
		documents.document(path,items.markers)
		if path in Documents.EVIDENCE: documents.add_file_tabs(shift.state.flags,items.files)
		if path in Documents.CARDS and items.cards.size()>1: documents.card_copy()

func _approach(route:String) -> void:
	if modal!="photo" or not documents.routing: return
	if route=="miss":
		hud.message(MISSED_APPROACH,2.1)
		return
	if not shift.options("photo").has("approach:"+route): return
	# A fast correction invalidates the last approach prompt. A save
	# failure or another independent notice must remain on the page.
	if hud.alert.text==MISSED_APPROACH or (route!="meter" and hud.alert.text==Shift.METER_WARNING):
		hud.alert_timer=.0
	shift.act("approach:"+route)
	sound.fx("paper")
	documents.update_approach(shift.state.approach,not shift.options("photo").is_empty())
	_sync()

func _record_pin() -> void: shift.act("pin:"+_pin_area())

## Where the last pin stands.
func _pin_area() -> String:
	if items.markers.is_empty(): return "none"
	var point = items.markers.back()
	for site in documents.areas:
		if documents.areas[site].has_point(Vector2(point[0],point[1])): return site
	return "other"

func _lift_pin(index:int) -> void:
	sound.fx("click")
	items.markers.remove_at(index)
	_record_pin()
	_sync()

func _pin(uv:Vector2) -> void:
	# Zooming back out can put two marks in reach. Lift the nearest one.
	var scale:float = field_view.zoom if modal=="atlas" else documents.zoom_factor
	var radius:=0.023/scale
	var index:=-1
	for i in items.markers.size():
		var point=items.markers[i]
		var distance:=Vector2(point[0],point[1]).distance_to(uv)
		if distance<radius:
			index=i
			radius=distance
	if index>=0:
		_lift_pin(index)
		return
	if modal!="atlas": sound.fx("click")
	if items.markers.size()>=24:
		if modal=="atlas": sound.fx("click")
		hud.message("Pin tin empty. Lift a pin to reuse it.")
		return
	items.markers.append([uv.x,uv.y])
	_record_pin()
	_sync()

func _pane_frame(dt:float) -> void:
	if leaning and not storm.flashing(): leaning = false
	var busy:bool = dialogue.busy() or shift.ringing!="" or silence>0. or storm.flashing() or hud.alert_timer>0.
	if director.beside(dt,shift,modal=="peephole" and porch and lens_time>1.9,busy):
		leaning = true
		storm.strike()

## With her forehead against the door, her breath settles below the eye and
## dries again. She holds it when the room out there is her own.
func _at_the_glass() -> void:
	var cycle := fmod(lens_time+2.6,4.7)
	var breath := smoothstep(0.,1.3,cycle)*exp(-maxf(0.,cycle-1.3)*.75)
	if not porch: breath *= 1.-smoothstep(.8,2.2,lens_time)
	# The drops shine where a lamp is behind them: at the gate and over the
	# step, or over the papers on the desk and out over its lot.
	var lamps := [Vector3(-.79,3.6,16.408),Vector3(0.,2.58,9.859)] if porch else [Vector3(.37,.87,-.13),storm.LAMP]
	var frame := get_viewport().get_visible_rect().size
	var glass:ShaderMaterial = pressed.material
	glass.set_shader_parameter("lamps",PackedVector2Array(lamps.map(func(at): return player.camera.unproject_position(at)/frame)))
	glass.set_shader_parameter("breath",breath)
	glass.set_shader_parameter("seconds",lens_time+40.)
	glass.set_shader_parameter("close",1. if porch else .8)
	glass.set_shader_parameter("detail",log(Focus.pixels(get_viewport()).y/900.)/log(2.))
	# The eye rests on the wet pane first and then looks through it.
	glass.set_shader_parameter("focus",smoothstep(.55,1.9,lens_time) if prefs.focus else 1.)
	glass.set_shader_parameter("beside",1. if leaning and storm.flashing() else 0.)

func _lens(on:bool) -> void:
	lens_time = 0
	player.cinematic = on
	player.velocity = Vector3.ZERO
	var cam := player.camera
	if on:
		curtain = 0.75
		if modal=="watch":
			video.inspect(cam)
			if prefs.guide:
				hud.message("A  Enlarge     B  Step back" if gamepad else hud.keys.use+"  Enlarge     Esc  Step back",2.3)
			return
		if modal=="strike":
			station.strike_pose(cam)
			desk.knock_enter(cam)
			return
		if modal=="peephole":
			pressed.visible = true
			porch = shift.horror<5
			# Once the bolt has been kept on, the room is only out there
			# while somebody stands in front of the glass.
			if not full_shift and shift.state.seen.has("door_hold"): porch = not director.last.somebody(shift)
			if not porch:
				cam.global_position = Vector3(0,1.54,7.67)
				cam.look_at(Vector3(0,1.35,0))
				cam.fov = 26.5
			else:
				cam.global_position = Vector3(0,1.54,8.19)
				cam.look_at(Vector3(0,0.90,13.7))
				cam.fov = 78
		else:
			if window_pane=="west":
				cam.global_position = Vector3(-3.31,1.58,1.01)
				cam.look_at(Vector3(-13,1,1))
			else:
				cam.global_position = Vector3(station.pane_at_x(player.position.x),1.58,-1.29)
				cam.look_at(Vector3(-2,0.8,-12))
			cam.fov = 57
		hud.message("A   /   Step back" if gamepad else hud.keys.use+"   /   Step back",2.2)
	else:
		if modal=="strike":
			director.entry.leave_plate()
			desk.knock_leave()
			hud.plate.visible=false
		pressed.visible = false
		cam.transform = Transform3D.IDENTITY
		cam.fov = player.resting_fov()
		curtain = 0.48

func _watch_frame(dt:float)->void:
	var routine=director.routine
	if routine.data.seen: return
	var available:bool=_camera_signal() and shift.horror<4
	var at_tube:bool=modal=="watch" or (modal=="feeds" and feed.channel==2)
	if modal=="" and player.target=="watch" and player.oriented:
		at_tube=video.in_view(player.camera)
	var clear:bool=not standing_by and silence<=0. and not dialogue.busy() and items.receiver=="" and shift.ringing=="" and not director.pair.playing
	clear=clear and not director.window.active() and not director.window.armed() and not sound.memory_playing()
	clear=clear and director.memory.hold<=0. and director.echo<0. and (routine.showing() or director.quiet>2.7)
	if routine.watch(dt,available and at_tube,clear,shift.state):
		director.postpone(43.)

func _window_frame(dt:float)->void:
	var circuit=director.window
	if not circuit.active() and not circuit.armed(): return
	var in_progress:bool=circuit.active()
	var free:bool=not standing_by and silence<=0. and not director.pair.playing and not sound.memory_playing()
	var direct:bool=modal=="" or (modal=="window" and window_pane=="north")
	var view:bool=direct and storm.valley_view(player.camera)
	var clear:bool=storm.approach_clear({"context":shift.state,"time":shift.time,"power":shift.power,
		"payphone":_west_booth()})
	circuit.frame(dt,shift,items,dialogue,free,view,clear and (in_progress or director.memory.hold<=0.))
	if in_progress and not circuit.active(): director.postpone(51.)

func _lot_frame(dt:float)->void:
	var open:bool = shift.power and modal!="window" and not storm.patrol_passing()
	var there:bool = director.last.outside>=0.
	if director.last.waits_outside(dt,shift,open)==there: return
	if there: storm.release_witness(.8)
	else: storm.set_witness(true,storm.SIGHTING,2.)

func _behind_her(id:String)->void:
	match id:
		"handle":
			hud.message("[ The front door handle turns. The bolt holds. ]")
			sound.fx("handle")
		"step": _effect("wet_step")
		"breath":
			hud.message("[ A breath, very close. ]")
			sound.fx("breath")
		"hush":
			hud.message("[ The rain goes silent. ]",2.6)
			_effect("silence")
			# The storm must not fall back in over the last words.
			silence = maxf(silence,Shift.SELF+Shift.LEAD-shift.time)
		"whisper":
			dialogue.clear()
			dialogue.enqueue(dialogue.OUTSIDE,"Through the door",shift._clips.self[0].text)
		"flash": storm.sheet()

## Why the night may hurry just now. A reason names the rate, how long it has
## to last first, how long the clock takes to get there and the moment that
## must not be passed. An empty one lets the clock on the wall keep its time.
func _hurry(resting:bool,usual:float) -> Dictionary:
	if stay.on(): return stay.haste(self,usual)
	if _occupied() or shift.ringing!="" or dialogue.busy() or silence>0. or standing_by: return {}
	# Most of all with her back to the hall. Whoever looks round finds the
	# night moving at the speed of the rain, until she has settled there.
	var at_desk:bool = player.position.z<3.84 and absf(wrapf(player.rotation.y,-PI,PI))<=1.2
	var why := {} if full_shift else director.last.haste(shift,at_desk)
	if not why.is_empty() or not at_desk or modal!="" or items.receiver!="" or not resting or not _uneventful(): return why
	return director.vigil.haste(shift,director.next_in_sight(shift),usual,haste)

## Whatever she reads or holds keeps the clock at its own speed. After the last
## call the red line is only open air at her ear, and the window, the lens and
## the two answers at the door are more places to wait at.
func _occupied() -> bool:
	if not full_shift and shift.state.seen.has("knocked"): return modal not in ["","window","peephole","door"] or items.receiver=="beige"
	return modal!="" or items.receiver!=""

## Whether anything at all is going on. The night only passes by itself for
## somebody in the chair who has nothing to do, to read or to listen to.
func _uneventful() -> bool:
	if not player.seated or player.seat_blend<.99 or not shift.at_rest(): return false
	if curtain>0. or hud.intro_timer>0. or hud.alert_timer>0.: return false
	# A new task stays up for ten seconds. Leave her the time to read it.
	if hud.task_timer>0. and not hud.shown_task.begins_with("On watch"): return false
	return not _something_on()

## Anything in the room or in front of it that keeps its own time.
func _something_on() -> bool:
	return director.occupied() or sound.memory_playing() or storm.patrol_passing()

## The lamp over the west booth burns while its line is open or ringing.
func _west_booth() -> bool:
	if open_town: return shift.state.get("box","")=="ringing"
	return shift.called_back=="0188" or (items.receiver=="beige" and items.number=="0188")

## Whoever rings back waits for the last word in the room and a breath after.
## A dial tone in her hand is nothing the exchange knows about, so it counts.
func _overheard(dt:float) -> bool:
	hushed += dt
	if items.receiver!="" or dialogue.busy() or _something_on(): hushed = 0.
	return hushed<LAST_WORD

## Seconds of the night in this frame. The opening runs at four to one and
## everything after the first call at the speed of the room. Reasons to hurry
## push it past that one at a time, so there is never a second clock.
func _pace(dt:float) -> float:
	var usual := 4. if shift.time<Shift.BUS else 1.
	var step := dt*usual
	var stop:float = Shift.BUS if usual>1. else INF
	var why := _hurry(director.vigil.still(dt,player),usual)
	waited = 0. if why.is_empty() else waited+dt
	if not why.is_empty(): stop = minf(stop,why.until)
	if waited>0. and waited>=why.after:
		var above := maxf(0.,why.rate-usual)
		haste = minf(above,haste+dt*above/why.over)
	else: haste = move_toward(haste,0.,dt*60.)
	if haste>0.: step = maxf(step,minf(dt*(usual+haste),LONGEST_STEP))
	if shift.time+step<stop: return step
	haste = 0.
	return stop-shift.time

func _process(dt:float) -> void:
	if not ui_ready or quitting: return
	if mode=="leaving":
		if off_desk.frame(dt,self): _shut()
		return
	if mode=="title":
		front.advance(dt)
		_title_line(dt)
		return
	if mode=="ending": sign_off.frame(dt,self)
	if mode!="play": return
	if open_town:
		_night_frame(dt)
		return
	if shift.ending!="":
		_fade_out(dt)
		return
	var previous_town:Dictionary = shift.town
	shift.listening = _overheard(dt)
	shift.pair_repeats = director.pair.repeats_at()
	shift.tick(_pace(dt))
	dialogue.tick(dt)
	stay.frame(self,dt)
	_standby_frame(dt)
	if full_shift: _county_frame(dt)
	_window_frame(dt)
	var replay:=director.reprise.frame(shift,not director.window.active() and not standing_by and not dialogue.busy() and shift.ringing=="" and items.receiver=="" and not director.pair.playing and silence<=0. and modal in ["","notes","atlas","window","crt"])
	if not replay.is_empty() and sound.play_memory(replay,shift.state.get("door_reply","")=="open"):
		director.postpone(24.)
	director.frame(dt,shift,player,items,modal,dialogue.busy(),standing_by or sound.memory_playing(),silence>0.)
	documents.company=director.shoulder(dt,shift,"" if documents.reading else modal,dialogue.busy() or shift.ringing!="")
	if director.vigil.frame(shift,waited>0. and items.receiver==""): _nobody()
	_pane_frame(dt)
	_watch_frame(dt)
	_lot_frame(dt)
	_stand_in(dt)
	autosave += dt
	silence = maxf(0,silence-dt)
	if modal=="atlas": field_view.advance(dt)
	if modal in ["window","peephole","strike"]:
		lens_time += dt
		if modal=="peephole": _at_the_glass()
	if autosave>=45:
		_save("auto")
		autosave = 0
	# On a hurried clock everything read from it follows in larger steps.
	var second := int(shift.time)
	if haste>1.: second -= second%4
	if last_second!=second or last_ringing!=shift.ringing:
		last_second = second
		profile.observe(shift,items)
		_refresh_panel()
		# A bell cuts any small noise in the room short. Its caption goes too.
		if last_ringing=="" and shift.ringing!="" and hud.alert.text==last_acoustic: hud.alert_timer = 0.
		last_ringing = shift.ringing
		if modal=="photo" and documents.routing and shift.options("photo").is_empty():
			documents.update_approach(shift.state.get("approach","none"),false)
	elif not is_same(previous_town,shift.town) and modal in ["call","radio","crt","units"]:
		# A new town snapshot can land inside a second when a unit returns
		# or a last departure just expired. Keep unchanged controls in place.
		_refresh_panel()
	if modal in ["crt","units","pair","entry"]: console.current_time.text = clock_text()
	if modal=="pair": console.screen_text.text=director.pair.page(shift)
	if modal in ["feeds","remote"]:
		feed.update_frame(dt,shift,_camera_echo())
		if _camera_echo() and feed.age>1.25: profile.unlock("MONITOR")
	hud.instrument = "base" if equipment_view=="radio" else modal
	if hud.caption_bg.visible:
		tail_space = 0.45
	else:
		tail_space = maxf(0,tail_space-dt)
	# Reserve space throughout one conversation, including the short gaps between lines.
	var reserve := 62.0+2.5*int(prefs.caption_size) if tail_space>0 else 0.0
	# Caption changes must not move the target between pointer down and up.
	if modal=="ticket" and ticket and not ticket.dragging:
		ticket.reserve(reserve)
	if not documents.dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		documents.reserve(reserve if documents.active!="" else 0.0)
		console.reserve(maxf(0.0,reserve-99.0) if modal in ["crt","units","pair","entry"] else 0.0)
	# The last frame leaves the room as she saw it. The next one is black.
	if shift.ending=="":
		# Any other page lies between her and the clipboard, and so does the dark
		# in which a wait at the terminal goes by. The log would show it.
		if shift.unwritten and modal!="notes" and (documents.active!="" or curtain>.95 or papers.names.unseen(get_viewport().get_camera_3d())): shift.pen()
		_sync(dt)
	hud.reading = documents.active!="" or modal in ["atlas","crt","units","pair","entry","ticket"]
	hud.rested = hud.rested+dt if director.vigil.ran else 0.
	hud.seated = player.seated
	hud.waiting_at_crt = shift.standby_ready and shift.line_notice==""
	# The set in her hand cannot ring. Whoever is calling waits for the cradle.
	var notice:String = shift.line_notice if items.receiver!=shift.line_notice else ""
	hud.frame(dt,player.target if player.oriented and not player.turning else "",items.receiver,notice,_goal(),prefs.guide,modal=="",dialogue.busy() or standing_by or (director.window.active() and not hud.keep_task),player.target_shape)
	if documents.active=="notes": documents.journal_status(hud.shown_task,clock_text(),shift.history)
	if documents.active!="": hud.paper_notices(documents)
	hud.on_plate(director.entry,modal=="strike")
	# Nobody is told how to cut the voice at the door short.
	if dialogue.current.get("id","")==dialogue.OUTSIDE: hud.hook.text = ""
	if standing_by:
		hud.hook.text = "B  End standby     X  Skip line" if gamepad else "Esc  End standby     "+hud.keys.skip+"  Skip line"
	if curtain>0: curtain = maxf(0,curtain-dt*1.4)

## One frame of the night that leaves the station. Nothing in it hurries, waits
## or watches her: the story moves when she does.
func _night_frame(dt:float) -> void:
	if shift.ending!="":
		host.fade_out(dt)
		return
	host.frame(dt)
	if mode!="play" or shift.ending!="": return
	autosave += dt
	silence = maxf(0,silence-dt)
	if modal=="atlas": field_view.advance(dt)
	if modal in ["window","peephole"]:
		lens_time += dt
		if modal=="peephole": _at_the_glass()
	if autosave>=45 and not town.travelling:
		_save("auto")
		autosave = 0
	last_ringing = shift.ringing
	hud.instrument = modal
	tail_space = .45 if hud.caption_bg.visible else maxf(0,tail_space-dt)
	if not documents.dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		# Beside the map and the green book stands what she wants with them. They keep
		# their size while he speaks.
		var beside:bool = modal in ["map","directory"]
		var low := 62.+2.5*int(prefs.caption_size)
		documents.reserve(low if beside or (tail_space>0 and documents.active!="") else 0.,(640.-28.)*low/720.+10. if beside else 0.)
	_sync(dt)
	hud.reading = documents.active!="" or modal=="atlas"
	host.picture(dt)
	if documents.active=="notes": documents.journal_status(_goal(),clock_text(),shift.history)
	if documents.active!="": hud.paper_notices(documents)
	if curtain>0: curtain = maxf(0,curtain-dt*1.4)
	vignette.set_shader_parameter("fade",maxf(curtain,town.shade))

func _fade_out(dt:float) -> void:
	if not closing.running:
		# The stamp cuts off whatever she is listening to. An answer that ended
		# the night before it is still being spoken.
		if not full_shift and shift.time>=Shift.SELF+Shift.LEAD: dialogue.clear()
		if modal=="strike": desk.knock_leave()
		hud.plate.visible=false
		profile.observe(shift,items)
		_close_night()
		_leave_device()
		stay.put_down(self)
		modal = ""
		console.exit()
		documents.close()
		if ticket: ticket.close()
		feed.visible = false
		hud.alert_timer = 0
		hud.help_timer = 0
		hud.intro_timer = 0
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		storm.set_witness(false)
		closing.begin(self)
		# Nothing in the hand may fly home through the first picture.
		desk._timeline = {}
		desk.held.shown = 0.
	closing.advance(dt,self)
	director.last.after(dt)
	dialogue.tick(dt)
	_sync()
	hud.frame(dt,"","","","",false,false)
	hud.hook.text = "X   Skip scene" if gamepad else hud.keys.skip+"   Skip scene"
	hud.hook.visible = closing.seconds>1.3 and closing.seconds<4.3
	vignette.set_shader_parameter("fade",closing.fade)
	if closing.complete:
		closing.close(self)
		mode = "ending"
		sign_off.begin(self)
		_mouse()
