extends SceneTree
## Calls booked on the player's own clock, through the real title and save folder.
const After := preload("res://afterhours.gd")
var game
var clock := 1890000000
var checks := 0
var errors := 0
var out := ""
var route := "pause"

func _init() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func frames(n: int) -> void:
	for i in n: await process_frame

func snap(id: String) -> void:
	if out=="": return
	await frames(3)
	RenderingServer.force_draw(true)
	root.get_texture().get_image().save_png(out.path_join(id+".png"))

func offers(id: String) -> bool:
	return game.menu.actions.any(func(b): return is_instance_valid(b) and b.get_meta("command","")==id)

func returned() -> void:
	# Read the book back from disk, as a new launch would.
	game.after.setup(game.record)
	game.in_game = false
	game._title()

func leave() -> void:
	game.after.remember(game.shift,game.items,game.director.memory.get("habits",{}))
	check(game.after.leave(),"book the next call")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--from-title": route = "title"
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-after-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	game.after.now = func(): return clock
	game.after.bias = func(): return -8*3600
	root.add_child(game)
	for i in 600:
		if game.ui_ready: break
		await process_frame

	check(not game.after.expected() and not offers("message"),"a first launch owes nobody a call")
	check(not game.after.leave(),"opening the menu books nothing")

	game.begin({},false)
	await frames(4)
	game.items.number = "6211"
	game.items.notes = "check the bell\nask who is on the ridge"
	game.director.memory.habits.used = {"door":1,"peephole":2}
	leave()
	check(game.after.book.due-game.after.book.left==540,"nine minutes")
	check(game.after.stamp(clock)=="16:00","local time, got "+game.after.stamp(clock))

	clock += 200
	returned()
	check(not offers("message") and not offers("answer") and game.menu.has_meta("due"),"early return shows when")
	await snap("early")
	clock += 340
	await frames(3)
	check(offers("answer") and game.shift.ringing=="red","the red set rings in front of the operator")
	await snap("ringing")
	game._command("answer")
	check(game.shift.ringing=="" and game.menu.active=="line","picking up stops the bell")
	await frames(int(game.after.OPEN_LINE*60)+20)
	check(game.menu.active=="slip" and not game.after.expected(),"open line leaves a slip")
	await snap("answered")
	game._command("back")
	check(game.menu.active=="title" and not offers("message"),"one call, one slip")

	# Missed calls. Every fact used once, then the same caller for good.
	var seen := []
	for i in 7:
		game.begin({},false)
		await frames(2)
		game.items.number = "6211"
		game.items.notes = "check the bell\nask who is on the ridge"
		game.director.memory.habits.used = {"door":1,"peephole":2}
		leave()
		clock += 90000
		returned()
		check(offers("message") and game.shift.ringing=="","an old call waits as a message")
		if i==0: await snap("message")
		var slip: Dictionary = game.after.message()
		seen.append(slip.id)
		check(slip.time==game.after.stamp(game.after.book.left+540),"the slip keeps the time of the call")
		if slip.id=="door": check("3 times" in slip.words,"count the looks through the door")
		if slip.id=="words": check("ask who is on the ridge" in slip.words and "check the bell" not in slip.words,"quote the last note")
		game._command("message")
		await snap("slip_"+slip.id+("" if i<6 else "_again"))
		game._command("back")
	check(seen==["desk","door","number","words","reading","same","same"],"order "+str(seen))

	# Unanswered while present.
	game.begin({},false)
	leave()
	clock += 539
	returned()
	clock += 1
	await frames(int(game.after.RINGS*60)+20)
	check(offers("message") and game.shift.ringing=="","it stops on its own")
	game._command("message")
	check("present" in game.after.book.told,"she knows you were there")
	game._command("back")

	# A clock set backwards, a damaged book and the setting.
	game.begin({},false)
	leave()
	clock -= 86400
	returned()
	check(offers("message"),"a clock moved backwards still delivers")
	game.prefs.after_hours = false
	game._title()
	check(not offers("message") and not game.menu.has_meta("due"),"the setting removes every trace from the title")
	game.prefs.after_hours = true
	game.record.write("afterhours",{"due":"soon","left":-4,"told":[3,"desk"],"facts":{"door":"many","words":7}})
	game.after.setup(game.record)
	check(not game.after.expected() and game.after.book.told==["desk"] and game.after.book.facts.is_empty(),"ignore a damaged book")

	# Leave from the menu. The card holds, shows the second line, then closes.
	game.begin({},false)
	await frames(40)
	if route=="title":
		game._pause()
		game._command("title")
	else: game._pause()
	await frames(2)
	check(offers("quit"),"quit is offered from "+route)
	game._command("quit")
	check(game.mode=="leaving" and not game.quitting,"show the next call before closing")
	check(game.menu.is_visible_in_tree() and game.menu.active=="leaving","the card is on screen from "+route)
	await frames(60)
	check(game.menu.second_line.modulate.a==0.,"the second line arrives late")
	await frames(80)
	check(game.menu.second_line.modulate.a==1.,"next call shown")
	await snap("leaving")
	for slot in ["casebook","settings","manual","auto","checkpoint","afterhours"]: game.record.erase(slot)
	print("After hours • %d checks • %d failures" % [checks,errors])
	# Any key ends it early, through the ordinary shutdown.
	if errors==0:
		var event := InputEventKey.new()
		event.keycode = KEY_SPACE
		event.physical_keycode = KEY_SPACE
		event.pressed = true
		root.push_input(event)
		if not game.quitting: quit(1)
		return
	game.quitting = true
	quit(1)
