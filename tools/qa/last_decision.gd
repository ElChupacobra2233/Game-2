extends "outros.gd"
## A night that has ended has nothing left to continue. The title offers a new
## one first and, in the place of Continue, the last decision: the moment that
## the end card goes back to. A second process finds it all on disk.
const OPEN := "open"
const OVER := "over"
const CLOSED := "closed"
const NONE := ""

func slot(name_:String,extended:bool) -> String: return ("campaign_" if extended else "")+name_

func play_out() -> void:
	for i in 250:
		game._process(.1)
		if game.mode=="ending": return

func front(extended:bool) -> Array:
	# Nothing is saved on this way to the title.
	if game.mode=="title": game._front_menu()
	else: game._title()
	if extended: game._campaign_menu()
	return game.menu.actions.filter(func(b): return b.get_meta("command") in ["new","continue","campaign_new","campaign_continue"])

func wording(extended:bool,night:String) -> Array:
	var saved := _saved(extended)
	if extended:
		var row := "Continue   /   Chapter %d"%(1 if saved.is_empty() else int(saved.shift.state.chapter))
		return {NONE:["Begin extended shift"],OPEN:[row,"Begin extended shift"],OVER:["Begin extended shift","Last decision"],CLOSED:["Begin extended shift"]}[night]
	if game._campaign_ready():
		return {NONE:["Play demo"],OPEN:["Continue demo","New demo"],OVER:["New demo","Last decision"],CLOSED:["New demo"]}[night]
	return {NONE:["Begin night shift"],OPEN:["Continue","New shift"],OVER:["New shift","Last decision"],CLOSED:["New shift"]}[night]

func _saved(extended:bool) -> Dictionary: return game._progress(extended)

## What the title shows for this edition, and what has the focus.
func shows(extended:bool,night:String,which:String) -> void:
	var rows := front(extended)
	var words := rows.map(func(b): return b.text)
	check(words==wording(extended,night),"%s / title %s"%[which,words])
	check(rows[0].has_focus(),which+" / the first of them has the focus")

func press(words:String,extended:bool) -> void:
	for b in front(extended).duplicate():
		if b.text==words:
			b.pressed.emit()
			return
	check(false,"nothing on the title says "+words)

## Everything that decides where the operator stands. The clock of the file does not.
func place() -> Dictionary:
	return {"shift":game.shift.dump(),"items":game.items.duplicate(true),"player":game.player.store(),"director":game.director.memory.duplicate(true)}

func same(a:Dictionary,b:Dictionary,which:String) -> void:
	for id in b: check(a.get(id)==b[id],which+" / "+id)

func night(extended:bool) -> void:
	game.begin({},extended)
	game.shift.tick(30.)
	game.player.position.x += .4
	game._checkpoint()

func end_of(extended:bool,kind:String) -> void:
	prepare(kind)
	check(game.shift.ending!="",kind+" / over")
	game._process(.02)

func written(extended:bool) -> Dictionary: return game.record.read_path(game.record.path(slot("auto",extended)))

func again() -> void:
	# A new process with nothing in memory.
	for extended in [false,true] if game._campaign_ready() else [false]:
		var which := "restart / "+("extended" if extended else "demo")
		shows(extended,OVER,which)
		press("Last decision",extended)
		check(game.mode=="play" and game.full_shift==extended,which+" / back at work")
		game.record.write("found"+str(int(extended)),place())
		shows(extended,OPEN,which+" / going on clears the mark")
	print("Second process checks: ",checks," errors: ",errors)

func restart() -> void:
	var token:String = game.record.directory.trim_prefix("user://qa-decision-")
	var output := []
	var result := OS.execute(OS.get_executable_path(),["--headless","--fixed-fps","60","--path",ProjectSettings.globalize_path("res://"),
		"-s",ProjectSettings.globalize_path(get_script().resource_path),"--","--again="+token],output,true)
	var log := "".join(output)
	print(log.strip_edges())
	check(result==0 and "Second process" in log and not "ERROR:" in log,"a second process")

func damaged(extended:bool) -> void:
	var which := "damaged / "+("extended" if extended else "demo")
	var file:String = game.record.path(slot("auto",extended))
	var whole := FileAccess.get_file_as_bytes(file)
	var data := written(extended)
	check(data.over==true,which+" / the mark")
	for value in [1,"true",null,[],{}]:
		var other := data.duplicate(true)
		other.over = value
		game.record.write(slot("auto",extended),other)
		shows(extended,OPEN,which+" / mark "+str(value))
	var foreign := data.duplicate(true)
	foreign.shift.state.campaign = not extended
	for value in [7,{},{"shift":{}},[data.retry],foreign,null]:
		var other := data.duplicate(true)
		other.retry = value
		game.record.write(slot("auto",extended),other)
		shows(extended,CLOSED,which+" / decision "+str(value).left(24))
	# A torn file. The one before it is the last autosave of the night, and the
	# title offers that as it always has.
	for bytes in [whole.slice(0,whole.size()/2),PackedByteArray()]:
		var live := data.duplicate(true)
		live.erase("over")
		game.record.erase(slot("auto",extended))
		game.record.write(slot("auto",extended),live)
		game.record.write(slot("auto",extended),data)
		var f := FileAccess.open(file,FileAccess.WRITE)
		f.store_buffer(bytes)
		f.close()
		shows(extended,OPEN,which+" / torn file")
	game.record.erase(slot("auto",extended))
	game.record.write(slot("auto",extended),data)
	shows(extended,OVER,which+" / put right")

func edition(extended:bool,kind:String) -> void:
	var which := "extended" if extended else "demo"
	shows(extended,NONE,which+" / nothing on file")
	night(extended)
	shows(extended,OPEN,which+" / a night that goes on")
	press(wording(extended,OPEN)[0],extended)
	check(game.mode=="play" and game.full_shift==extended and absf(game.shift.time-30.)<1.,which+" / Continue as ever")
	# The last file of the night lies some way before its end.
	game.shift.tick(11.)
	game._save("manual")
	game.shift.tick(2.)
	game._save("auto")
	var order:int = written(extended).write_order
	check(not written(extended).has("over"),which+" / no mark on a live night")
	var decision:Dictionary = game.checkpoint_data.duplicate(true)
	end_of(extended,kind)
	var data := written(extended)
	check(data.get("over") is bool and data.over and data.write_order>order and not data.has("checkpoint"),which+" / marked with the first frame of the ending")
	check(data.retry==decision and game.checkpoint_data==decision,which+" / with the decision of the end card")
	check(game.record.read_path(game.record.path(slot("auto",extended))+".old").write_order==order,which+" / the last autosave behind it")
	# Closing the window on the ending changes nothing any more.
	check(not game._save("auto") and written(extended)==data,which+" / nothing left to save")
	play_out()
	shows(extended,OVER,which+" / over")

func run() -> void:
	var folder := str(OS.get_process_id())
	var second := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--again="):
			folder = arg.trim_prefix("--again=")
			second = true
			if not folder.is_valid_int():
				push_error("Invalid isolated QA folder")
				quit(1)
				return
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-decision-"+folder
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.set_process(false)
	await physics_frame
	if second:
		again()
		game.quitting = true
		await game.sound.drain()
		game.queue_free()
		await process_frame
		quit(int(errors>0))
		return
	var editions := {false:"carbon"}
	if game._campaign_ready(): editions[true] = "late_relief"
	for extended in editions: edition(extended,editions[extended])
	# The other edition has its own night.
	for extended in editions: shows(extended,OVER,"both over")
	restart()
	for extended in editions:
		var which := "extended" if extended else "demo"
		check(not written(extended).has("over"),which+" / playing on has cleared the mark on disk")
		var found:Dictionary = game.record.read("found"+str(int(extended)))
		# The same night once more, and the button on the end card.
		var decision:Dictionary = game.record.read(slot("checkpoint",extended))
		game.begin(decision)
		end_of(extended,editions[extended])
		play_out()
		check(game.mode=="ending" and written(extended).over==true,which+" / ended again")
		game._command("retry")
		same(place(),found,which+" / title and end card go back to the same moment")
		check(not written(extended).has("over"),which+" / the end card clears the mark too")

		# A window closed during the ending, then the title of the next evening.
		end_of(extended,editions[extended])
		shows(extended,OVER,which+" / window closed in the first second")
		damaged(extended)
		# An older branch from the pause menu, saved by hand before the end.
		game._load_slot("manual",extended)
		check(game.mode=="play" and not written(extended).has("over"),which+" / the manual save is a night that goes on")
		shows(extended,OPEN,which+" / loaded by hand")
		# No decision to go back to.
		game.begin(decision)
		game.checkpoint_data = {}
		end_of(extended,editions[extended])
		shows(extended,CLOSED,which+" / no checkpoint")
		game._load_slot("auto",extended)
		check(game.mode=="title" and written(extended).over==true,which+" / nothing to load")
		# A new night asks first, as before, and starts with a clean file.
		press(wording(extended,CLOSED)[0],extended)
		check(game.menu.active=="confirm",which+" / it still replaces the files")
		# Only a title that offers both shifts has to say which of them it means.
		var asked := " ".join(game.menu.find_children("*","Label",true,false).map(func(l): return l.text))
		check("Start over?" in asked and ("replaces the "+which+" " in asked)==game._campaign_ready(),which+" / the question names a shift the title offers")
		game._command("yes|campaign_new" if extended else "yes|new")
		check(game.mode=="play" and game.shift.time<1. and not written(extended).has("over"),which+" / a new night")
		shows(extended,OPEN,which+" / a new night is open")
		if editions.size()>1: shows(not extended,OPEN,which+" / the other edition")
		# A save folder that has gone away takes the mark with it, not the ending.
		var home:String = game.record.directory
		game.begin(game.record.read(slot("checkpoint",extended)))
		game.record.directory = home+"/gone"
		end_of(extended,editions[extended])
		play_out()
		check(game.mode=="ending" and game.menu.active=="ending",which+" / no disk")
		game.record.directory = home
	for id in ["casebook","settings","found0","found1","afterhours"]: game.record.erase(id)
	for extended in [false,true]:
		for id in ["manual","auto","checkpoint","restart"]: game.record.erase(slot(id,extended))
	DirAccess.remove_absolute(game.record.directory)
	print("Last decision checks: ",checks," errors: ",errors)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(errors>0))
