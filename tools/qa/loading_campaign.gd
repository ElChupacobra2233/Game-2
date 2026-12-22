extends SceneTree
## Run each mode in a fresh process from the Extended project.
const Art := preload("res://campaign/desk_art.gd")

class Title extends Node:
	var mode := "title"

class Refused extends "res://campaign/desk_art.gd":
	func _request(path: String) -> Error:
		if path==FILES[0]: return ERR_BUSY
		return super._request(path)

var failed := false

func _init() -> void:
	Engine.max_fps = 120
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)

func finish(mode: String) -> void:
	print("Campaign loading ",mode,"  failures=",failed)
	quit(int(failed))

func wait_for_art(art: Node) -> void:
	var timeout := Time.get_ticks_msec()+180000
	while is_instance_valid(art) and not art._pending.is_empty() and Time.get_ticks_msec()<timeout:
		await process_frame
	check(not is_instance_valid(art) or art._pending.is_empty(),"Loading timeout")

func check_released(art: Node) -> void:
	await wait_for_art(art)
	await process_frame
	check(not is_instance_valid(art),"Loader survived clock-in")
	for path in Art.FILES:
		check(not ResourceLoader.has_cached(path),"Retained unused "+path)

func demo() -> void:
	var game = load("res://main.tscn").instantiate()
	game.record.directory = "user://qa-art-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(game.record.directory)!=OK:
		check(false,"Cannot create a private profile")
		game.free()
		return
	root.add_child(game)
	var art: Art
	for child in game.get_children():
		if child.get_script()==Art: art=child
	check(game._campaign_ready() and is_instance_valid(art),"Missing Extended title hook")
	if art:
		for frame in 4:
			if art._started: break
			await process_frame
		check(art._pending.size()==Art.FILES.size(),"Demo must start with all requests pending")
		game.begin({},false)
		await check_released(art)
		check(game.mode=="play" and not game.full_shift and game.player.seated and game.shift.time>0.,"Demo did not start")
	game.quitting = true
	await game.sound.drain()
	for key in ["auto","manual","checkpoint","settings","casebook"]:
		game.record.erase(key)
	check(DirAccess.remove_absolute(game.record.directory)==OK,"Could not remove temporary profile")
	game.queue_free()
	await process_frame

func menu_input(menu: Control) -> void:
	check(root.gui_get_focus_owner()==menu.first,"Missing initial menu focus")
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_DOWN
		event.physical_keycode = KEY_DOWN
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
	check(root.gui_get_focus_owner()==menu.actions[1],"Title navigation blocked by failed request")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or args[0] not in ["ready","immediate","skip","dispose","quit","refused","demo"]:
		check(false,"Select ready, immediate, skip, dispose, quit, refused or demo")
		finish("unknown")
		return
	var mode := args[0]
	if mode=="demo":
		await demo()
		finish(mode)
		return
	var title := Title.new()
	root.add_child(title)
	var art: Art = Refused.new() if mode=="refused" else Art.new()
	var menu
	if mode=="refused":
		menu = load("res://ui/menu.gd").new()
		title.add_child(menu)
		menu.front(false,false,true)
	title.add_child(art)
	if mode=="skip": title.mode = "play"
	for frame in 3:
		if not art._first_frame: break
		await process_frame
	check(not art._first_frame and not art._started,"Work began before first presentation")
	if mode=="skip":
		await check_released(art)
		finish(mode)
		return
	await process_frame
	check(art._pending.size()==Art.FILES.size()-int(mode=="refused"),"Unexpected request count")
	if mode=="quit":
		finish(mode)
		return
	if mode=="refused": await menu_input(menu)
	if mode=="ready":
		await wait_for_art(art)
		check(art._held.size()==Art.FILES.size(),"Incomplete title cache")
	if mode in ["ready","immediate"]:
		# The real telemetry script preloads the sheet of its face when first loaded.
		var telemetry = load("res://desk/telemetry.gd")
		var used := [telemetry.PRINT]
		for path in Art.FILES:
			used.append(load(path))
		await wait_for_art(art)
		for texture in used:
			check(texture is Texture2D and art._held.has(texture),"Loaded a duplicate or missing texture")
		title.mode = "play"
		await process_frame
		check(not is_instance_valid(art),"Loader survived clock-in")
	else:
		title.mode = "play"
		await check_released(art)
	finish(mode)
