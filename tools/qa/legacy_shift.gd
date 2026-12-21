extends SceneTree
## Run this same file first against an old Extended checkout with "write"
## and then against each candidate with "read" and the same fixture directory.
const Game = preload("res://main.tscn")
var game
var folder := ""
var checks := 0
var failed := 0

func _init() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> bool:
	checks+=1
	if not ok:
		failed+=1
		push_error(what)
	return ok

func copy(a: String, b: String) -> bool:
	return check(DirAccess.copy_absolute(a,b)==OK and FileAccess.get_file_as_bytes(a)==FileAccess.get_file_as_bytes(b), "Copy "+a.get_file())

func slots_clear() -> void:
	for prefix in ["","campaign_"]:
		for slot in ["auto","manual","checkpoint"]:
			game.record.erase(prefix+slot)

func snapshot() -> void:
	if not check(not DirAccess.dir_exists_absolute(folder) and DirAccess.make_dir_absolute(folder)==OK, "Use a new fixture directory"): return
	for extended in [false,true]:
		game.begin({},extended)
		game.shift.tick(960.)
		game.dialogue.clear()
		game.items.notes="Cal called before midnight — desk copy"
		game.use("red")
		game.dialogue.tick(.1)
		game.dialogue.skip()
		game.dialogue.tick(.20)
		var clip:String=game.dialogue.current.get("id","")
		check(clip=="bus_river_1" and game.items.receiver=="red","Earlier shift mid-sentence")
		check(game._save("manual"), "Write earlier manual")
		var slot:String=game._slot("manual",extended)
		copy(game.record.path(slot),folder.path_join(slot+".hwh"))
	var fixture=load("res://tests/campaign_fixture.gd")
	changed_calls(fixture)
	for saved in [true,false]:
		game.begin({},true)
		if saved: fixture.opening(game.shift)
		for chapter in range(2,7):
			if chapter==2 and saved:
				check(game.shift.chapter==2,"Earlier rescue carries into the next chapter")
			else:
				fixture.until(game.shift,game.shift.TRANSITIONS[chapter-1]-.125)
				game.dialogue.clear()
				game.shift.tick(.125)
			var point:Dictionary=game.record.read("campaign_auto")
			check(point.shift.time==game.shift.TRANSITIONS[chapter-1] and point.shift.state.chapter==chapter,"Earlier chapter edge")
			check(point.queue.is_empty() and point.retry.queue.is_empty(),"Source exhibits an empty handover")
			for slot in ["auto","checkpoint"]:
				copy(game.record.path("campaign_"+slot),folder.path_join("%s-%d-%s.hwh" % [str(saved),chapter,slot]))

func resume_slot(extended: bool) -> void:
	game._title()
	if extended: game._command("campaign_menu")
	game._command("campaign_continue" if extended else "continue")
	check(game.mode=="play" and game.full_shift==extended,"Continue into correct edition")

func read_call(extended: bool) -> void:
	slots_clear()
	var slot:String=game._slot("manual",extended)
	if not copy(folder.path_join(slot+".hwh"),game.record.path(slot)+".old"): return
	resume_slot(extended)
	check(game.shift.time==960. and game.items.receiver=="red","Original call and clock")
	check(game.items.notes=="Cal called before midnight — desk copy","Original notes")
	check(game.dialogue.queue.size()==7 and game.dialogue.queue[0].id=="bus_river_1","Resume at the start of the interrupted sentence")
	var count:int=game.items.log.size()
	game.dialogue.tick(.1)
	check(game.dialogue.current.get("id","")=="bus_river_1" and game.items.log.size()==count,"Replay sentence without duplicating the first log")
	check(game._save("manual"), "Resave earlier manual")
	game._load_slot("manual")
	check(game.items.log.size()==count and game.shift.state.records.bus=="bus_river","Load migrated manual once more")

func verify_edge(saved: bool, chapter: int, slot: String) -> void:
	slots_clear()
	var file:String=folder.path_join("%s-%d-%s.hwh" % [str(saved),chapter,slot])
	var point:Dictionary=game.record.read_path(file)
	if not check(not point.is_empty(),"Earlier "+file.get_file()): return
	if not copy(file,game.record.path("campaign_"+slot)): return
	resume_slot(true)
	var next: Array=[]
	for i in game.shift._clips["c%d_transfer" % chapter].size():
		next.append("c%d_transfer_%d" % [chapter,i])
	if chapter==2 and not saved:
		for i in game.shift._clips.c2_transfer_loss.size():
			next.append("c2_transfer_loss_%d" % i)
	for retry in [false,true]:
		if retry:
			# A failed Retry must be distinguishable from a successful Continue.
			game.dialogue.clear()
			game.shift.tick(.75)
			game._pause()
			game._command("retry")
			game._command("yes|retry")
			check(game.mode=="play" and not paused,"Confirmed Retry returns to play")
		var tag: String="%s, retry %s" % [file.get_file(),str(retry)]
		check(game.shift.time==point.shift.time and game.shift.chapter==chapter,tag+" preserves deadline")
		check(game.dialogue.queue.map(func(row): return row.id)==next,tag+" restores exact incoming speech")
		check(game.shift.history==point.shift.history,tag+" preserves history")
		for key in ["records","results","casualties","orders","patch"]:
			check(game.shift.state[key]==point.shift.state[key],tag+" preserves "+key)

func run() -> void:
	var args=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0] not in ["read","write"] or not args[1].is_absolute_path():
		push_error("Pass write or read and an absolute fixture directory")
		quit(2)
		return
	folder=args[1]
	game=Game.instantiate()
	game.record.directory="user://legacy-qa-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_recursive_absolute(game.record.directory)!=OK:
		quit(2)
		return
	root.add_child(game)
	if args[0]=="write":
		if check(game._campaign_ready(),"Write from an old Extended checkout"): snapshot()
	else:
		read_changes()
		read_call(false)
		if game._campaign_ready():
			read_call(true)
			for saved in [true,false]:
				for chapter in range(2,7):
					for slot in ["auto","checkpoint"]: verify_edge(saved,chapter,slot)
	game.quitting=true
	await game.sound.drain()
	slots_clear()
	for slot in ["casebook","settings"]: game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.queue_free()
	await process_frame
	print("Legacy saves ",args[0],"  ",checks," checks, ",failed," failures")
	quit(int(failed>0))

func save_sentence(name: String, cue: String) -> void:
	for i in 50:
		game.dialogue.tick(.2)
		if game.dialogue.current.get("id")==cue: break
		if game.dialogue.current.is_empty(): break
		game.dialogue.skip()
	if not check(game.dialogue.current.get("id")==cue, "Original dialogue reached "+cue): return
	var slot:String=game._slot("manual")
	check(game._save("manual"),"Save original "+cue)
	copy(game.record.path(slot),folder.path_join(name+".hwh"))

func changed_calls(fixture) -> void:
	# These old calls have either a rewritten sentence or a newly recorded tail.
	for extended in [false,true]:
		game.begin({},extended)
		fixture.until(game.shift,960)
		fixture.acts(game.shift,["red","hangup"])
		fixture.acts(game.shift,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
		game.dialogue.clear()
		game.use("crt")
		game._panel_command("act|replay:bus")
		save_sentence("bus-"+str(extended),"bus_saved_2")
	game.begin({},true)
	fixture.opening(game.shift)
	fixture.route(game.shift,"return")
	game.dialogue.clear()
	game.use("red")
	save_sentence("june","c4_return_danger_2")
	game._close()
	game.dialogue.clear()
	fixture.acts(game.shift,["dial:4820","order:return:yellow"])
	save_sentence("yellow","c4_return_yellow_0")
	game.begin({},true)
	fixture.opening(game.shift)
	fixture.route(game.shift,"hush")
	fixture.receive(game.shift)
	fixture.acts(game.shift,["dial:3103"])
	game.dialogue.clear()
	game.shift.act("personal:c4_check_lenora")
	save_sentence("pike","c4_check_lenora_0_0")

func read_change(name: String, extended: bool, cues: Array) -> void:
	slots_clear()
	var slot:String=game._slot("manual",extended)
	if not copy(folder.path_join(name+".hwh"),game.record.path(slot)): return
	var original:Dictionary=game.record.read(slot)
	resume_slot(extended)
	check(game.shift.time==original.shift.time,"Preserve "+name+" stamp")
	check(game.dialogue.queue.map(func(row):return row.id)==cues,"Cues in order for "+name)
	var before:int=original.items.log.size()
	check(game.items.log.size()==before and game.items.log.back().cue==cues.front(),"Keep original transcript position for "+name)
	for row in game.dialogue.queue:
		var scene:String=row.id.left(row.id.rfind("_"))
		var line:Dictionary=game.shift._clips[scene][row.id.get_slice("_",row.id.count("_")).to_int()]
		check(row.speaker==line.speaker and row.text==line.text,"Current words and speaker for "+row.id)
	game.dialogue.tick(.1)
	if not check(game.dialogue.current.get("id")==cues.front(),"Repeat interrupted line from "+name): return
	var prefix:String=cues[0].left(cues[0].rfind("_"))
	var first:Dictionary=game.shift._clips[prefix][int(cues[0].right(1))]
	check(game.items.log.size()==before and game.items.log.back().words==first.text and game.items.log.back().at==original.items.log.back().at,"One correct transcript for "+name)
	check(game._save("manual"),"Resave "+name)
	game._load_slot("manual")
	check(game.dialogue.queue.map(func(row):return row.id)==cues,"Second load preserves "+name+" without an extra tail")
	if name=="pike": check(not game.shift._flag("pike_van"),"No early lift van")
	for id in cues:
		game.dialogue.tick(.2)
		if not check(game.dialogue.current.get("id")==id,"Play "+id): break
		game.dialogue.skip()
	if name=="pike": check(game.shift._flag("pike_van"),"Hear the offer before routing the lift van")
	elif name.begins_with("bus-"):
		check(game.shift._seen("heard:bus_saved_3") and game.shift._seen("listened:bus:bus_saved"),"Hear the horn and finish the revised tape")

func read_changes() -> void:
	for extended in [false,true]:
		if extended and not game._campaign_ready(): continue
		read_change("bus-"+str(extended),extended,["bus_saved_2","bus_saved_3"])
	if game._campaign_ready():
		read_change("june",true,["c4_return_danger_2","c4_return_danger_3"])
		read_change("yellow",true,["c4_return_yellow_0"])
		read_change("pike",true,["c4_check_lenora_0_0","c4_check_lenora_0_1"])
