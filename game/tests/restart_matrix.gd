extends SceneTree
## Recreate disk states at each interruption boundary around a restart.
## Use distinguishable raw contents so rollback must preserve damaged files,
## backups and missing slots exactly. The host suite also tears a real write.
const Store := preload("res://record.gd")
var store := Store.new()
var checks := 0
var failures := 0
var points := 0

func check(condition:bool, label:String) -> void:
	checks += 1
	if not condition:
		failures += 1
		if failures<10: printerr("Failed ",label)

func put(file:String, text:String) -> void:
	var stream := FileAccess.open(file,FileAccess.WRITE)
	stream.store_string(text)
	stream.close()

func interrupt(prefix:String, files:Array[String], originals:Dictionary, moves:int, undone:int) -> void:
	var label := "%s %s at %d after %d rollbacks" % [prefix,originals.keys(),moves,undone]
	var present := originals.keys().map(func(file):return file.get_file())
	check(store.write(prefix+"restart",{"present":present}),label+" marker")
	# One rename per previous file, then one per new file.
	var staged := 0
	for file in originals:
		if staged==moves: break
		check(DirAccess.rename_absolute(file,file+".prior")==OK,label+" rename")
		staged += 1
	if moves>originals.size(): put(store.path(prefix+"auto"),"uncommitted auto")
	if moves>originals.size()+1: put(store.path(prefix+"checkpoint"),"uncommitted checkpoint")
	# A second interruption can happen during recovery itself.
	for i in undone:
		var file := files[i]
		if file in originals:
			check(DirAccess.rename_absolute(file+".prior",file)==OK,label+" partial undo")
		elif FileAccess.file_exists(file):
			check(DirAccess.remove_absolute(file)==OK,label+" partial cleanup")
	var other := Store.new()
	other.directory=store.directory
	check(other.recover(prefix),label+" restore interrupted restart")
	check(other.recover(prefix),label+" restore twice")
	for file in files:
		check(not FileAccess.file_exists(file+".prior"),label+" no prior leftovers")
		if file in originals:
			check(FileAccess.get_file_as_string(file)==originals[file],label+" preserved bytes")
		else:
			check(not FileAccess.file_exists(file),label+" no mixed branch")
	check(FileAccess.get_file_as_string(store.path("settings"))=="unchanged",label+" settings")
	check(not FileAccess.file_exists(store.path(prefix+"restart")),label+" marker gone")
	points += 1

func all_layouts(prefix:String) -> void:
	var files := store._progress_paths(prefix)
	for mask in range(1 << files.size()):
		var originals := {}
		for i in files.size():
			if mask & (1<<i):
				originals[files[i]]="original "+files[i]
				put(files[i],originals[files[i]])
		for moves in range(0,originals.size()+3):
			interrupt(prefix,files,originals,moves,0)
		for undone in range(1,files.size()+1):
			interrupt(prefix,files,originals,originals.size()+2,undone)
		for file in originals:
			check(DirAccess.remove_absolute(file)==OK,"remove fixture")
	# After the commit point only cleanup remains. Leftover prior files
	# must never replace the player's successfully started new night.
	for file in files: put(file+".prior","old")
	var auto := store.path(prefix+"auto")
	put(auto,"committed")
	check(store.recover(prefix) and FileAccess.get_file_as_string(auto)=="committed","committed primary stable")
	put(store.path(prefix+"restart"),"torn marker")
	check(not store.recover(prefix) and not store.replace_shift(prefix,{"checkpoint":true}),"invalid marker stops replacement")
	check(FileAccess.get_file_as_string(auto)=="committed","invalid marker never discards progress")
	store.erase(prefix+"restart")
	check(store.replace_shift(prefix,{"checkpoint":true,"value":"fresh"}),"clean restart after stale prior")
	check(store.read(prefix+"auto").retry==store.read(prefix+"checkpoint"),"paired state")
	for file in files: check(not FileAccess.file_exists(file+".prior"),"no retired copies")
	for key in ["auto","manual","checkpoint"]: store.erase(prefix+key)

func _init() -> void:
	store.directory="user://qa-restart-matrix-%d"%OS.get_process_id()
	check(DirAccess.make_dir_recursive_absolute(store.directory)==OK,"create scratch")
	put(store.path("settings"),"unchanged")
	for prefix in ["","campaign_"]: all_layouts(prefix)
	store.erase("settings")
	check(DirAccess.remove_absolute(store.directory)==OK,"nothing left")
	print("Restart journal: ",points," simulated interruptions, ",checks," checks, ",failures," failures")
	quit(int(failures>0))
