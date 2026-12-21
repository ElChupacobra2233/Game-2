extends SceneTree
## Use real title, confirmation, Continue and retry actions against isolated files.
const SLOTS := ["auto","manual","checkpoint"]
var game
var checks := 0
var failures := 0
var extended := false
var saved := {}
var other := {}

# Simulate the checkpoint being torn after both .new files passed their
# checks, then power going out before the failed install can roll back.
class Interrupted extends "res://record.gd":
	var interrupted := false

	func _install(prefix:String, present:Array, fresh:Dictionary) -> bool:
		var torn := FileAccess.open(path(prefix+"checkpoint")+".new",FileAccess.WRITE)
		torn.store_string("partial")
		torn.close()
		interrupted=true
		return super._install(prefix,present,fresh)

	func recover(prefix:String) -> bool:
		return false if interrupted else super.recover(prefix)

func _init() -> void:
	run.call_deferred()

func check(ok:bool, label:String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("Extended " if extended else "Demo ",label)
	return ok

func slot(name:String) -> String:
	return game._slot(name,extended)

func page() -> void:
	game._title()
	if extended: game._command("campaign_menu")

func offers(command:String) -> bool:
	for action in game.menu.actions:
		if action.get_meta("command","")==command: return true
	return false

func press(command:String) -> bool:
	for action in game.menu.actions:
		if action.get_meta("command","")==command:
			action.pressed.emit()
			return true
	return check(false,"missing "+command+" on "+game.menu.active)

func clear_slots() -> void:
	for name in SLOTS: game.record.erase(slot(name))

func snapshots() -> Dictionary:
	var result := {}
	for campaign in [true,false]:
		for name in SLOTS:
			var file:String = game.record.path(game._slot(name,campaign))
			for suffix in ["",".old"]:
				if FileAccess.file_exists(file+suffix):
					result[file+suffix] = FileAccess.get_file_as_bytes(file+suffix)
	return result

func corrupt(name:String, ext:String="") -> void:
	var file := FileAccess.open(game.record.path(slot(name))+ext,FileAccess.WRITE)
	file.store_string("truncated")
	file.close()

func seed_shift() -> Dictionary:
	game.begin({},extended)
	game.items.notes="first forecast"
	game.shift.tick(960.)
	game.items.notes="manual"
	game.shift.tick(.5)
	check(game._save("manual"),"manual fixture")
	game.items.notes="second forecast"
	game.shift.tick(360.)
	game.items.notes="auto"
	game.shift.tick(.75)
	check(game._save("auto"),"auto fixture")
	var result := {}
	for name in SLOTS:
		result[name]=game.record.read(slot(name))
	return result

func ask() -> bool:
	page()
	var key := "campaign_new" if extended else "new"
	if not press(key): return false
	return check(game.menu.active=="confirm" and offers("yes|"+key) and
		game.menu.actions.front().get_meta("command")=="back","replace requires confirmation, cancel first")

func recovery(name:String, damage:String) -> void:
	clear_slots()
	var label := name+" "+damage
	game.record.write(slot(name),saved[name])
	match damage:
		"corrupt":
			game.record.write(slot(name),saved[name])
			corrupt(name)
		"missing":
			var file:String=game.record.path(slot(name))
			DirAccess.rename_absolute(file,file+".old")
		"malformed":
			var bad:Dictionary=saved[name].duplicate(true)
			bad.shift.history = "wrong type"
			game.record.write(slot(name),bad)
		"bad_take","bad_log","bad_board","bad_key","bad_current","bad_trust","bad_gate","bad_active":
			# Bypass the normal producer, preserving the length and checksum.
			var broken:Dictionary=saved[name].duplicate(true)
			broken.items.notes="unreadable primary"
			match damage:
				"bad_take": broken.shift.state.originals.bus=17
				"bad_key": broken.shift.state.originals.erase("bus")
				"bad_current": broken.shift.state.records.bus="not_on_tape"
				"bad_trust": broken.shift.state.trust=0
				"bad_log": broken.items.log="lost"
				"bad_board": broken.shift.state.patch=[0,0]
				"bad_gate": broken.shift.state.panel.gate=9
				"bad_active": broken.shift.state.active=["missing_record"]
			game.record.write(slot(name),broken)
		"foreign":
			game.record.write(slot(name),other[name])
	if name!="auto" and damage!="primary":
		corrupt("auto")
		corrupt("auto",".old")
	var initial := snapshots()
	if not ask(): return
	press("back")
	game._command("yes|campaign_new" if extended else "yes|new")
	check(initial==snapshots(),label+" cancel preserves both editions byte for byte")
	check(game.menu.active==("campaign" if extended else "title"),label+" returns to edition menu")
	if not press("campaign_continue" if extended else "continue"): return
	var point:Dictionary = saved[name]
	check(game.mode=="play" and game.full_shift==extended and game.shift.time==point.shift.time and
		game.items.notes==point.items.notes,label+" restores same-edition progress")
	if damage in ["malformed","foreign"] or damage.begins_with("bad_"):
		check(game.record.read_path(game.record.path(slot(name))+".old")==point,label+" preserves valid backup")
	game._load_slot("checkpoint")
	var retry:Dictionary = point if name=="checkpoint" else point.retry
	check(game.full_shift==extended and game.shift.time==retry.shift.time and
		game.items.notes==retry.items.notes,label+" restores associated retry")

func both_survive() -> void:
	clear_slots()
	game.record.write(slot("checkpoint"),saved.checkpoint)
	game.record.write(slot("manual"),saved.manual)
	var before := snapshots()
	if not ask(): return
	press("back")
	check(snapshots()==before,"cancel preserves a manual and a newer retry with no autosaves")
	game.record.write(slot("auto"),saved.manual)
	game.record.write(slot("auto"),saved.auto)
	corrupt("auto")
	page()
	if not press("campaign_continue" if extended else "continue"): return
	check(game.shift.time==saved.checkpoint.shift.time,"later retry reachable despite an older automatic backup")
	game._pause()
	if not press("load") or not press("yes|load"): return
	check(game.shift.time==saved.manual.shift.time and game.items.notes=="manual","older manual slot independently reachable")
	game._pause()
	if not press("retry") or not press("yes|retry"): return
	check(game.shift.time==saved.manual.retry.shift.time,"older manual retry follows its own branch")
	game.shift.tick(.25)
	game.items.notes="newer manual"
	check(game._save("manual"),"write after retry")
	game.record.erase(slot("auto"))
	page()
	if not press("campaign_continue" if extended else "continue"): return
	check(game.items.notes=="newer manual","later manual chosen over earlier retry")
	# A pre-edition save has neither an embedded retry nor a mode bit.
	var legacy:Dictionary=saved.manual.duplicate(true)
	legacy.erase("full_shift")
	legacy.erase("retry")
	legacy.player.erase("seated")
	clear_slots()
	game.record.write(slot("manual"),legacy)
	page()
	if not press("campaign_continue" if extended else "continue"): return
	check(game.full_shift==extended and game.items.notes=="manual","legacy edition inferred from the simulation")
	check(not game._has("checkpoint"),"missing legacy retry does not borrow another branch")
	if not other.is_empty():
		clear_slots()
		legacy.retry=other.manual.retry
		game.record.write(slot("manual"),legacy)
		page()
		if not press("campaign_continue" if extended else "continue"): return
		check(game.full_shift==extended and not game._has("checkpoint"),"foreign embedded retry cannot cross editions")

func interrupted_incident() -> void:
	clear_slots()
	game.begin({},extended)
	game.shift.tick(960.)
	game.items.notes="before standby"
	check(game._save("manual") and game._save("auto"),"older shift before incident")
	var old:Dictionary=game.record.read(slot("auto"))
	var block:String=game.record.path(slot("auto"))+".new"
	check(DirAccess.make_dir_absolute(block)==OK,"block only the next autosave")
	game.items.notes="next ring"
	game.shift.tick(360.)
	var point:Dictionary=game.record.read(slot("checkpoint"))
	check(point.shift.time==1320. and game.record.read(slot("auto"))==old,"interrupt between incident writes")
	DirAccess.remove_absolute(block)
	page()
	if not press("campaign_continue" if extended else "continue"): return
	check(game.shift.time==1320. and game.items.notes=="next ring","torn pair recovers the newer incident")
	game._pause()
	if not press("load") or not press("yes|load"): return
	check(game.shift.time==960. and game.items.notes=="before standby","explicit manual restores the earlier branch")
	# Model a lost retry write on a deliberate load of an earlier branch.
	game.record.write(slot("checkpoint"),point)
	page()
	if not press("campaign_continue" if extended else "continue"): return
	check(game.shift.time==960. and game.items.notes=="before standby","a future retry cannot undo the deliberate restore")
	game.items.notes="manual on the same second"
	check(game._save("manual"),"save a new note before its matching auto")
	page()
	if not press("campaign_continue" if extended else "continue"): return
	check(game.shift.time==960. and game.items.notes=="manual on the same second","newest manual by write order, not office time")
	game.record.write(slot("checkpoint"),point)
	corrupt("auto")
	page()
	if not press("campaign_continue" if extended else "continue"): return
	check(game.shift.time==960. and game.items.notes=="manual on the same second","a fresh note survives a corrupt auto and stale future checkpoint")

func replacement() -> void:
	clear_slots()
	for name in SLOTS:
		for copy in 2:
			game.record.write(slot(name),saved[name])
	var initial:=snapshots()
	var interrupted := Interrupted.new()
	interrupted.directory=game.record.directory
	check(not interrupted.replace_shift(slot(""),saved.checkpoint) and interrupted.interrupted,
		"final readback rejects a torn checkpoint")
	page()
	check(initial==snapshots(),"next launch rolls back a partial restart")
	for name in ["auto","checkpoint"]:
		if not ask(): return
		var blocked:String=game.record.path(slot(name))+".new"
		check(DirAccess.make_dir_absolute(blocked)==OK,"block "+name)
		press("yes|campaign_new" if extended else "yes|new")
		check(not game.in_game and game.mode=="title" and is_instance_valid(game.menu.warning_banner)
			and game.menu.warning_banner.is_visible_in_tree(),name+" write failure stays on menu with explanation")
		check(initial==snapshots(),name+" failure preserves all committed files")
		DirAccess.remove_absolute(blocked)
	if not ask(): return
	press("yes|campaign_new" if extended else "yes|new")
	check(game.in_game and game.full_shift==extended and game.shift.time==0.,"confirmed replacement")
	check(game.record.read(slot("manual")).is_empty(),"prior manual save retired")
	for name in ["auto","checkpoint"]:
		var fresh:Dictionary=game.record.read(slot(name))
		check(fresh.shift.time==0. and fresh.full_shift==extended and fresh.items.notes=="",name+" fresh")
		corrupt(name)
		var backup:Dictionary=game.record.read(slot(name))
		check(backup.is_empty() or backup.shift.time==0.,name+" cannot revive the previous shift")
	for name in SLOTS:
		var file:String=game.record.path(game._slot(name,not extended))
		for suffix in ["",".old"]:
			if initial.has(file+suffix):
				check(FileAccess.get_file_as_bytes(file+suffix)==initial[file+suffix],"other edition unchanged")

func interrupted_quit() -> void:
	clear_slots()
	game.begin({},extended)
	for close_window in [false,true]:
		game.items.notes="previous save"
		check(game._save("manual") and game._save("auto"),"save before exit")
		var before:=snapshots()
		game.items.notes="new message from the driver"
		var block:String=game.record.path(slot("auto"))+".new"
		check(DirAccess.make_dir_absolute(block)==OK,"interrupt the closing write")
		if close_window: game._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		else:
			game._pause()
			press("quit")
		check(not game.quitting and game.mode=="pause" and paused and offers("yes|discard"),
			"failed close offers an explicit choice")
		check(game.menu.actions.front().get_meta("command")=="back","Cancel first on failed close")
		check(snapshots()==before,"a failed close preserves the previous saves")
		press("back")
		game._command("yes|discard")
		check(not game.quitting and game.menu.active=="pause","stale discard cannot close the game")
		check(DirAccess.remove_absolute(block)==OK,"unblock storage")
		press("save")
		check(game.mode=="play" and not paused and game.record.read(slot("auto")).items.notes==game.items.notes,
			"save the live note after canceling the exit")

func exercise() -> void:
	saved=seed_shift()
	if game._campaign_ready():
		extended=not extended
		other=seed_shift()
		extended=not extended
	for name in SLOTS:
		for damage in ["primary","missing","corrupt","malformed","foreign"]:
			if damage=="foreign" and other.is_empty(): continue
			recovery(name,damage)
	recovery("auto","bad_take")
	recovery("auto","bad_key")
	recovery("manual","bad_current")
	recovery("checkpoint","bad_trust")
	recovery("manual","bad_log")
	if extended:
		recovery("checkpoint","bad_board")
		recovery("auto","bad_gate")
		recovery("manual","bad_active")
	if not other.is_empty():
		clear_slots()
		for name in SLOTS: game.record.write(slot(name),other[name])
		page()
		check(not offers("campaign_continue" if extended else "continue"),"foreign saves never cross editions")
	both_survive()
	interrupted_incident()
	interrupted_quit()
	replacement()

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.record.directory="user://qa-recovery-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	await physics_frame
	exercise()
	if game._campaign_ready():
		extended=true
		exercise()
		var transfers=load("res://tests/campaign_transfer_save.gd").new()
		check(transfers.run(game),"all chapter transfers")
	for campaign in [true,false]:
		extended=campaign
		clear_slots()
	for name in ["casebook","settings"]: game.record.erase(name)
	check(DirAccess.remove_absolute(game.record.directory)==OK,"no abandoned staging files")
	print("Shift recovery: ",checks," checks, ",failures," failures")
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
