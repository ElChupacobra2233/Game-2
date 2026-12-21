extends SceneTree
## Time the normal scene load and game clock in a fresh process, without
## preloading the scene from this script. Use a private desktop for GPU runs.
## From game/ run godot --headless --fixed-fps 60 -s ../tools/qa/loading.gd
## Optional game arguments after -- include --frames=240, --extended and
## --papers. The latter times three real interactions after sampling.
## Linux provides main-thread scheduler time and process ticks as well.
## A headless frame never measures rendering throughput.
var game
var last := {}
var total := {}
var include_frames := 120
var extended := false
var papers := false

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a=="--extended": extended=true
		if a=="--papers": papers=true
		if a.begins_with("--frames="): include_frames = clampi(a.get_slice("=",1).to_int(),1,10000)
	call_deferred("run")

func fields(path:String) -> PackedStringArray:
	var f := FileAccess.open(path, FileAccess.READ)
	if f:
		var result := f.get_line().split(" ",false)
		f.close()
		return result
	return []

func counters() -> Dictionary:
	var data := {
		"elapsed_ms":Time.get_ticks_usec()*.001,
		"static_mib":OS.get_static_memory_usage()/1048576.,
		"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
	}
	if OS.get_name()=="Linux":
		# Names can contain spaces. Index fields from the closing ')'.
		var proc := fields("/proc/self/stat")
		if proc.size()>16:
			var end := 1
			while end<proc.size() and not proc[end].ends_with(")"): end+=1
			if end+13<proc.size(): data.process_ticks=int(proc[end+12])+int(proc[end+13])
		var mem:=FileAccess.open("/proc/self/status",FileAccess.READ)
		if mem:
			while not mem.eof_reached():
				var line:=mem.get_line()
				if line.begins_with("VmRSS:") or line.begins_with("VmHWM:"):
					var value:=line.split(":",false)[1].strip_edges().split(" ",false)[0].to_float()
					data["rss_mib" if line.begins_with("VmRSS:") else "peak_rss_mib"]=value/1024.
				if line.begins_with("VmData:"): break
			mem.close()
		var cpu := fields("/proc/self/schedstat")
		if cpu.size()>=2:
			data.main_cpu_ms=float(cpu[0])*.000001
			data.ready_wait_ms=float(cpu[1])*.000001
	return data

func report(key:String, start:Dictionary, stop:Dictionary) -> void:
	var row := {}
	for k in start:
		if k in stop:
			row[k] = snappedf(stop[k]-start[k],.01)
	print(key,"  ",JSON.stringify(row))

func mark(key:String) -> void:
	var current := counters()
	report(key,last,current)
	last=current

func added(node:Node) -> void:
	if node.get_parent()==game.world and node.get_script():
		var id:String=node.get_script().resource_path.get_file()
		mark("create "+id)
		node.ready.connect(mark.bind("ready "+id),CONNECT_ONE_SHOT)

func batch(description:String) -> void:
	var frames := PackedFloat64Array()
	var before := Time.get_ticks_usec()
	for i in include_frames:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append(.001*(now-before))
		before=now
	mark(description)
	frames.sort()
	print("%s wall ms  count %d  p50 %.3f  p95 %.3f  worst %.3f" % [description,frames.size(),frames[frames.size()/2],frames[floori((frames.size()-1)*.95)],frames[-1]])

func run() -> void:
	print("Engine ",Engine.get_version_info().string," on ",OS.get_name()," / ",DisplayServer.get_name())
	last=counters()
	total=last
	print("Before load  ",JSON.stringify(last))
	var scene:PackedScene = load("res://main.tscn")
	if not scene:
		quit(1)
		return
	mark("load")
	game=scene.instantiate()
	mark("instance")
	game.record.directory="user://qa-load-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(game.record.directory)!=OK:
		push_error("Cannot create a private profile for this run.")
		game.free()
		quit(1)
		return
	node_added.connect(added)
	root.add_child(game)
	node_added.disconnect(added)
	mark("title")
	report("Total through ready",total,last)
	print("After ready  ",JSON.stringify(last))
	await process_frame
	mark("first title frame")
	await batch("title frames")
	game.begin({},extended)
	mark("clock in")
	await process_frame
	mark("first seated frame")
	await batch("seated frames")
	print("After sample  ",JSON.stringify(last))
	var ok:bool = game.mode=="play" and game.player.seated and game.shift.time>0. and game.full_shift==extended
	if papers and ok:
		game.use("directory")
		mark("open directory")
		ok = ok and game.documents.active=="directory"
		game._close()
		await process_frame
		mark("put down")
		game.use("map")
		mark("open map")
		ok = ok and game.documents.active=="map"
		game.documents.county_input(KEY_Q,-1)
		mark("crossings")
		ok = ok and game.documents.active=="crossings"
		print("After papers  ",JSON.stringify(last))
		game._close()
	if not ok: push_error("Loading probe failed to reach one or more selected views.")
	game.quitting=true
	await game.sound.drain()
	for key in ["auto","manual","checkpoint","campaign_auto","campaign_manual","campaign_checkpoint","settings","casebook"]: game.record.erase(key)
	if DirAccess.remove_absolute(game.record.directory)!=OK:
		push_error("Could not remove the temporary profile "+game.record.directory)
		ok=false
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)
