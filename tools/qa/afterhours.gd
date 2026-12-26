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

func printed(words: String) -> bool:
	return game.menu.find_children("*","Label",true,false).any(func(l): return l.text==words and l.is_visible_in_tree())

## The county's form, as it comes off the pad or in plain type.
func form() -> bool:
	if game.menu.plain: return printed("TELEPHONE MESSAGE")
	return game.menu.find_children("*","TextureRect",true,false).any(func(t): return t.texture==preload("res://art/slip.png") and t.is_visible_in_tree())

## Which name it is. The last one she crossed out, whenever that was, before the
## last one she left.
func names() -> void:
	var s = game.shift.get_script()
	for turn in [[[],{}],[["medic"],{"name":"Amos Bell","struck":true}],[["medic","bus"],{"name":"Cal Mercer + 9","struck":true}],
			[["bus","medic"],{"name":"Amos Bell","struck":true}],[["half"],{"name":"Tess","struck":false}]]:
		var night = s.new()
		for id in ["bus","medic","relay"]: night.state[id+"_result"] = "" if turn[1].is_empty() else ("saved" if id=="relay" and turn[0]!=["half"] else "lost")
		for i in turn[0].size():
			night.time = 1900.+60.*i
			if turn[0][i]=="half": night.strike("bus",.6)
			else: night.strike(turn[0][i],1.)
		game.after.remember(night,{},{})
		var kept:Dictionary = game.after.facts
		check(kept.name==turn[1].get("name","") and kept.struck==turn[1].get("struck",false),"the name for %s is %s"%[turn[0],[kept.name,kept.struck]])
	# Nobody is asked for after a night without a loss.
	var quiet = s.new()
	for id in ["bus","medic","relay"]: quiet.state[id+"_result"] = "saved"
	game.after.remember(quiet,{},{})
	check(game.after.facts.name=="" and not game.after.facts.struck,"nobody is missing")
	# The longest name still fits the four lines of the slip.
	game.menu.message_slip({"date":"11 / 16 / 97","time":"00:37","words":"Asked for Three families below the dam.\nI said there’s a line through that one."})
	var words:Label = game.menu.find_children("*","Label",true,false).filter(func(l): return "Three families" in l.text)[0]
	check(words.get_line_count()<=4 and words.get_line_count()*36<=148,"the longest name on a slip, %d lines"%words.get_line_count())
	game._title()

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
	check(printed("STAMPED") and printed("16:09") and not printed("NEXT CALL"),"the title repeats the stamp of the log")
	await snap("early")
	clock += 340
	await frames(3)
	check(offers("answer") and game.shift.ringing=="red","the red set rings in front of the operator")
	await snap("ringing")
	game._command("answer")
	check(game.shift.ringing=="" and game.menu.active=="line","picking up stops the bell")
	var breath := [0,0]
	for i in int(game.after.OPEN_LINE*60)+20:
		await process_frame
		if game.menu.active=="line" and printed("[ Open line. A breath, very close. ]"): breath[0] += 1
		if game.sound.get_children().any(func(p): return p.get_meta("transient","")=="breath" and p.playing): breath[1] += 1
		elif breath[1]==0: check(breath[0]==0,"no breath in print before there is one")
	check(breath[1]>0 and breath[0]>=120,"the breath on the line is in print, %d frames"%breath[0])
	check(game.menu.active=="slip" and not game.after.expected(),"open line leaves a slip")
	await snap("answered")
	game._command("back")
	check(game.menu.active=="title" and not offers("message"),"one call, one slip")

	# Missed calls. Every fact used once, then the same caller for good. The
	# last name on the clipboard comes first, crossed out or not.
	var seen := []
	for i in 9:
		game.begin({},false)
		await frames(2)
		game.shift.state.bus_result = "lost"
		game.shift.state.medic_result = "lost"
		if i!=1:
			game.shift.strike("medic",1.)
			game.shift.strike("bus",1. if i==0 else .9)
		game.items.number = "6211"
		game.items.notes = "check the bell\nask who is on the ridge"
		game.director.memory.habits.used = {"door":1,"peephole":2}
		leave()
		clock += 90000
		returned()
		check(offers("message") and game.shift.ringing=="","an old call waits as a message")
		check(printed(game.after.stamp(game.after.book.left+540)+"   ON THE DESK"),"somebody signed on at the stamp")
		if i==0: await snap("message")
		var slip: Dictionary = game.after.message()
		seen.append(slip.id)
		check(slip.time==game.after.stamp(game.after.book.left+540),"the slip keeps the time of the call")
		if slip.id=="struck": check(slip.words.begins_with("Asked for Amos Bell.") or slip.words.begins_with("Asked for Cal Mercer + 9."),"a name from the clipboard: "+slip.words)
		if slip.id=="unstruck": check(slip.words=="Asked for Amos Bell.\nI said that one is still open.","the last one she left: "+slip.words)
		if slip.id=="door": check("3 times" in slip.words,"count the looks through the door")
		if slip.id=="words": check("ask who is on the ridge" in slip.words and "check the bell" not in slip.words,"quote the last note")
		game._command("message")
		check(form() and printed("BW-02"),"the slip is still signed from this desk")
		await snap("slip_"+slip.id+("" if i<8 else "_again"))
		game._command("back")
	check(seen==["struck","unstruck","desk","door","number","words","reading","same","same"],"order "+str(seen))
	names()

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

	# The stamp was on the title, but its minute passed during a shift.
	game.begin({},false)
	leave()
	clock += 60
	returned()
	check(game.menu.has_meta("due"),"a stamp before the next shift")
	game.begin({},false)
	await frames(2)
	clock += 1200
	game._pause()
	game._command("title")
	await frames(3)
	check(game.mode=="title" and offers("message") and not offers("answer") and game.shift.ringing=="","a call due during a shift waits as a message")
	game._command("message")
	game._command("back")

	# The setting silences a bell that is already ringing.
	game.begin({},false)
	leave()
	clock += 539
	returned()
	clock += 1
	await frames(3)
	check(game.shift.ringing=="red","it rings before the setting is reached")
	game._command("settings")
	game._command("tab|3")
	game.menu.widgets.after_hours.pressed.emit()
	await frames(3)
	check(not game.prefs.after_hours and game.shift.ringing=="" and game.after_ring<=0.,"switching the calls off stops the bell")
	game._command("back")
	await frames(3)
	check(game.shift.ringing=="" and not offers("answer") and not offers("message"),"no bell without a way to answer it")
	game.prefs.after_hours = true
	game._title()
	check(offers("message"),"the call it cut short still leaves its message")
	game._command("message")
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
	game.record.write("afterhours",{"due":"soon","left":-4,"told":[3,"desk"],"rung":"often","relieved":1,"facts":{"door":"many","words":7,"let_in":1,"name":["Tess"],"struck":"yes"}})
	game.after.setup(game.record)
	check(not game.after.expected() and game.after.book.told==["desk"] and game.after.book.facts.is_empty(),"ignore a damaged book")
	for key in ["rung","relieved"]: check(game.after.book[key] is bool and not game.after.book[key],"nobody has picked up in a damaged book / "+key)
	# A book from before anybody could pick up, and one from after.
	for told in [{},{"rung":true,"relieved":true}]:
		var book := {"left":clock-60,"due":clock+480,"slips":2,"told":["desk"],"facts":{"open":true,"let_in":true}}
		book.merge(told)
		game.record.write("afterhours",book)
		game.after.setup(game.record)
		check(game.after.book.rung==not told.is_empty() and game.after.book.relieved==game.after.book.rung,"who has picked up "+str(told))
		check(game.after.expected() and game.after.book.slips==2,"book on file "+str(told))
		check(game.after.book.facts=={"open":true,"let_in":true},"facts on file")
	game.record.erase("afterhours")
	game.after.setup(game.record)

	# Leave from the menu. The log signs off, the red line is stamped ahead.
	clock = 1890000010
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
	check(game.menu.is_visible_in_tree() and game.menu.active=="leaving","the page is on screen from "+route)
	check(printed("16:00:10   OFF THE DESK"),"the first row "+game.after.entry(clock))
	await frames(60)
	check(game.menu.second_line.modulate.a==0.,"the second line arrives late")
	await frames(80)
	check(game.menu.second_line.modulate.a==1.,"red call shown")
	check(printed("16:00:10   RED   /   DISPATCH   /   stamped 16:09:10"),"rung now, stamped nine minutes ahead")
	check(is_instance_valid(game.sound._ringer) and game.sound._ringer.playing and paused,"the bell rings over a stopped night")
	check(not game.after.book.rung,"nobody has picked up yet")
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
