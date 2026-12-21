extends SceneTree

class Store extends "res://record.gd":
	var marker := {}

	func _install(prefix:String, present:Array, fresh:Dictionary) -> bool:
		marker = read_path(path(prefix+"restart"))
		return super._install(prefix,present,fresh)

var cache := Store.new()
var failures := 0

func check(condition:bool, msg:String) -> void:
	if not condition:
		push_error(msg)
		failures += 1

func rejected(prefix:String, marker:Dictionary, label:String, prior:bool=true) -> void:
	# Use real checksummed candidates. A bad final entry must not let
	# recovery consume the first .prior or discard an unlisted slot.
	var before := {}
	for edition in ["","campaign_"]:
		for slot in ["auto","checkpoint"]:
			var name:String = edition+slot
			check(cache.write(name,{"slot":name}),"Seed "+name)
			var file := cache.path(name)
			before[file] = FileAccess.get_file_as_bytes(file)
			if prior and slot=="auto":
				check(cache.write(name,{"slot":name,"replacement":true}),"Stage "+name)
				check(DirAccess.rename_absolute(file+".old",file+".prior")==OK,"Keep prior "+name)
				before[file+".prior"] = before[file]
				before[file] = FileAccess.get_file_as_bytes(file)
	var restart := prefix+"restart"
	check(cache.write(restart,marker),"Write "+label)
	check(not cache.recover(prefix),"Reject "+label)
	check(cache.read_path(cache.path(restart))==marker,"Keep marker "+label)
	for file in before:
		check(FileAccess.file_exists(file) and FileAccess.get_file_as_bytes(file)==before[file],
			"Preserve "+file+" after "+label)
		if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	cache.erase(restart)

func journals(prefix:String, other:String) -> void:
	var auto := prefix+"auto.hwh"
	rejected(prefix,{"present":[other+"auto.hwh"]},"foreign legacy marker")
	rejected(prefix,{"present":[auto,other+"checkpoint.hwh"]},"mixed editions")
	rejected(prefix,{"present":[auto,auto]},"duplicate slot")
	rejected(prefix,{"present":auto},"non-array list")
	rejected(prefix,{"present":[auto,7]},"non-string slot")
	rejected(prefix,{"present":[auto,"../"+auto]},"path in slot list")
	rejected(prefix,{"present":[auto,prefix+"manual.hwh"]},"missing original")
	rejected(prefix,{"present":[]},"unlisted prior")
	rejected(prefix,{"prefix":1,"present":[]},"invalid edition",false)
	# Empty first-night markers have no slot names to identify the edition.
	check(cache.replace_shift(other,{"checkpoint":true,"time":0.}),"Start empty edition")
	var marker := cache.marker
	check(marker=={"prefix":other,"present":[]},"New marker identifies the empty edition")
	for slot in ["auto","checkpoint"]: cache.erase(other+slot)
	rejected(prefix,marker,"misplaced empty marker",false)
	# Even an untagged first-night journal cannot explain a manual or backup.
	for slot in ["manual","manual.hwh.old"]:
		var file := cache.path(prefix+"manual")
		check(cache.write(prefix+"manual",{"keep":slot}),"Write "+slot)
		if slot.ends_with(".old"):
			check(DirAccess.rename_absolute(file,file+".old")==OK,"Move backup")
			file += ".old"
		rejected(prefix,{"present":[]},"unlisted "+slot,false)
		check(cache.read_path(file)=={"keep":slot},"Preserve "+slot)
		cache.erase(prefix+"manual")
	for valid in [{"present":[]},{"prefix":prefix,"present":[]}]:
		for slot in ["auto","checkpoint"]:
			check(cache.write(prefix+slot,{"pending":true}),"Write uncommitted slot")
		check(cache.write(prefix+"restart",valid),"Write empty-night marker")
		check(cache.recover(prefix),"Restore empty night")
		for slot in ["auto","checkpoint","restart"]:
			check(not FileAccess.file_exists(cache.path(prefix+slot)),"Remove uncommitted "+slot)

func _init() -> void:
	cache.directory = "user://qa-record-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(cache.directory)!=OK:
		push_error("Cannot create private record fixture")
		quit(1)
		return
	var slot := "test_"+str(OS.get_process_id())
	cache.erase(slot)
	check(cache.read(slot)=={}, "Empty slot")
	var data := {"time":1500.35,"at":Vector3(1,2,3),"calls":[1,"149",true],"name":"Tés"}
	check(cache.write(slot,data), "Write")
	check(cache.read(slot)==data, "Round trip")
	check(cache.write(slot,{"other":true}), "Replace")
	check(cache.write(slot,{"last":true}), "Replace existing backup")
	check(cache.read(slot)=={"last":true}, "Replacement")
	var f := FileAccess.open(cache.path(slot),FileAccess.READ_WRITE)
	f.seek_end(-3)
	f.store_8(213)
	f.close()
	check(cache.read(slot)=={"other":true},"Corruption fallback")
	check(cache.write(slot,data), "Replace damaged file")
	check(cache.read(slot)==data, "Replaced")
	cache.erase(slot)
	journals("","campaign_")
	journals("campaign_","")
	check(DirAccess.remove_absolute(cache.directory)==OK,"No record fixtures left")
	print("Record integrity failures: ",failures)
	quit(failures)
