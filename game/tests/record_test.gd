extends SceneTree
var cache = preload("res://record.gd").new()
var failures := 0

func check(condition:bool, msg:String) -> void:
	if not condition:
		push_error(msg)
		failures += 1

func _init() -> void:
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
	print("Record integrity failures: ",failures)
	quit(failures)
