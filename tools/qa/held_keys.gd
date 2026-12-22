extends SceneTree
## Key repeat, shifted number rows and the closing pause through the real host.
const Keys := preload("res://controls.gd")
var game
var checks := 0
var errors := 0

func _init() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func key(position: Key, legend: Key, down: bool = true, echo: bool = false, letter: int = 0) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = position
	event.keycode = legend
	event.unicode = letter
	event.pressed = down
	event.echo = echo
	root.push_input(event)

func tap(position: Key, legend: Key) -> void:
	key(position,legend)
	key(position,legend,false)

func frames(n: int) -> void:
	for i in n: await process_frame

func run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-held-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	for i in 600:
		if game.ui_ready: break
		await process_frame
	game.begin({},false)
	await frames(30)
	game.dialogue.clear()

	game.player.target = "notes"
	key(KEY_E,KEY_E,true,false,101)
	var editor: TextEdit = game.documents.editor
	check(game.modal=="notes" and editor.has_focus(),"Use picks up the pencil")
	for i in 4: key(KEY_E,KEY_E,true,true,101)
	await frames(2)
	check(editor.text=="" and game.items.notes=="","holding Use leaves the page blank")
	key(KEY_E,KEY_E,false)
	key(KEY_E,KEY_E,true,false,101)
	for i in 2: key(KEY_E,KEY_E,true,true,101)
	key(KEY_E,KEY_E,false)
	await frames(2)
	check(editor.text=="eee" and game.items.notes=="eee","a fresh press writes and repeats normally")
	game._close()

	# AZERTY as X11 reports it. The row above the letters prints symbols.
	var event := InputEventKey.new()
	event.physical_keycode = KEY_1
	event.keycode = KEY_AMPERSAND
	check(Keys.digit(event)==KEY_1,"symbol legend reports its position")
	event.physical_keycode = KEY_NONE
	event.keycode = KEY_7
	check(Keys.digit(event)==KEY_7,"an event without a position keeps its legend")
	for flat in [false,true]:
		game.prefs.physical = not flat
		game.use("beige")
		game.dialogue.clear()
		await frames(3)
		check((game.equipment_view=="dial")!=flat,"open the "+("large" if flat else "desk")+" keypad")
		for pair in [[KEY_6,KEY_MINUS],[KEY_1,KEY_AMPERSAND],[KEY_8,KEY_UNDERSCORE]]: tap(pair[0],pair[1])
		await frames(3)
		check(game.console.digits=="618","number row dials on either keypad, got "+game.console.digits)
		game._close()
		game._close()
		await frames(2)

	game.shift.ending = "Test ending"
	await frames(5)
	check(game.closing.running,"closing shots start")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.menu.active=="pause","losing focus pauses the closing shots")
	game._command("save")
	check(is_instance_valid(game.menu.warning_banner) and "ended" in game.menu.warning_banner.text,"Save explains that the shift is over")
	game._resume()
	check(game.mode=="play","closing shots resume")
	print("Held keys • %d checks • %d failures" % [checks,errors])
	for slot in ["casebook","settings","manual","auto","checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(errors>0))
