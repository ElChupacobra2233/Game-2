extends RefCounted
## Binary Variants preserve typed numbers and positions. Object deserialization stays disabled.
const FORMAT := 1
var directory := "user://"
const MAGIC := "HWH-SHIFT"

func path(slot:String) -> String:
	return directory.path_join(slot+".hwh")

func write(slot:String, data:Dictionary) -> bool:
	if data.is_empty():
		return false
	var file_path := path(slot)
	var file := FileAccess.open(file_path+".new",FileAccess.WRITE)
	if not file:
		return false
	var bytes := var_to_bytes(data)
	file.store_pascal_string(MAGIC)
	file.store_32(FORMAT)
	file.store_32(bytes.size())
	file.store_32(hash(bytes))
	file.store_buffer(bytes)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or read_path(file_path+".new").is_empty():
		return false
	if FileAccess.file_exists(file_path) and not read_path(file_path).is_empty():
		if DirAccess.rename_absolute(file_path,file_path+".old") != OK:
			return false
	return DirAccess.rename_absolute(file_path+".new",file_path) == OK

func read_path(file_path:String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var file := FileAccess.open(file_path, FileAccess.READ)
	if not file or file.get_length() < 25 or file.get_length() > 16777216:
		return {}
	if file.get_32() != MAGIC.length() or file.get_buffer(MAGIC.length()).get_string_from_ascii() != MAGIC:
		return {}
	if file.get_32() != FORMAT:
		return {}
	var count := file.get_32()
	var digest := file.get_32()
	if file.get_length()-file.get_position() != count:
		return {}
	var bytes := file.get_buffer(count)
	if hash(bytes) != digest:
		return {}
	var result = bytes_to_var(bytes)
	return result if result is Dictionary else {}

func read(slot:String) -> Dictionary:
	var data := read_path(path(slot))
	if data.is_empty():
		data = read_path(path(slot)+".old")
	return data

func erase(slot:String) -> void:
	for ext in ["",".old",".new"]:
		var p := path(slot)+str(ext)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
