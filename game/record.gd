extends RefCounted
## Binary Variants preserve typed numbers and positions. Object deserialization stays disabled.
const FORMAT := 1
var directory := "user://"
const MAGIC := "HWH-SHIFT"

func path(slot:String) -> String:
	return directory.path_join(slot+".hwh")

func _stage(file_path:String, data:Dictionary) -> bool:
	if data.is_empty():
		return false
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
	return error==OK and read_path(file_path+".new")==data

func write(slot:String, data:Dictionary, valid:Callable=Callable()) -> bool:
	var file_path := path(slot)
	if not _stage(file_path,data):
		return false
	# A well-formed but unusable primary must never overwrite the last playable backup.
	var current := read_path(file_path)
	if not current.is_empty() and (not valid.is_valid() or valid.call(current)):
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

func read(slot:String, valid:Callable=Callable()) -> Dictionary:
	for suffix in ["",".old"]:
		var data := read_path(path(slot)+suffix)
		if not data.is_empty() and (not valid.is_valid() or valid.call(data)):
			return data
	return {}

func erase(slot:String) -> void:
	for ext in ["",".old",".new"]:
		var p := path(slot)+str(ext)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

func _progress_paths(prefix:String) -> Array[String]:
	var files:Array[String]=[]
	for slot in ["auto","checkpoint","manual"]:
		var primary := path(prefix+slot)
		files.append(primary)
		files.append(primary+".old")
	return files

# An absent name authorizes deletion. Check every entry and the complete
# rollback set before moving the first file. Legacy markers lack a prefix.
func _valid_restart(prefix:String, journal:Dictionary, files:Array[String]) -> bool:
	var owner:Variant = journal.get("prefix",prefix)
	if not owner is String or owner!=prefix: return false
	if not journal.get("present") is Array or journal.present.size()>files.size(): return false
	var absent := {}
	for file in files: absent[file.get_file()] = true
	for name in journal.present:
		if not name is String or not absent.erase(name): return false
	for file in files:
		var prior := FileAccess.file_exists(file+".prior")
		if absent.has(file.get_file()):
			# Only fresh auto and checkpoint files can appear during install.
			if prior: return false
			if file!=path(prefix+"auto") and file!=path(prefix+"checkpoint") and FileAccess.file_exists(file):
				return false
		elif not prior and not FileAccess.file_exists(file):
			return false
	return true

# A restart spans six names. While this marker exists the previous night
# still owns the desk. A crash during rename or rollback is recoverable
# by replaying the same steps against only this edition's known filenames.
func recover(prefix:String) -> bool:
	var marker := path(prefix+"restart")
	if not FileAccess.file_exists(marker): return true
	var journal := read_path(marker)
	var files := _progress_paths(prefix)
	if not _valid_restart(prefix,journal,files): return false
	for file in files:
		if file.get_file() in journal.present:
			if FileAccess.file_exists(file+".prior"):
				if DirAccess.rename_absolute(file+".prior",file)!=OK: return false
			elif not FileAccess.file_exists(file):
				return false
		elif FileAccess.file_exists(file) and DirAccess.remove_absolute(file)!=OK:
			return false
	return DirAccess.remove_absolute(marker)==OK

func _install(prefix:String, present:Array, fresh:Dictionary) -> bool:
	for file in _progress_paths(prefix):
		if file.get_file() in present and DirAccess.rename_absolute(file,file+".prior")!=OK:
			return false
	for file in fresh:
		if DirAccess.rename_absolute(file+".new",file)!=OK or read_path(file)!=fresh[file]:
			return false
	return DirAccess.remove_absolute(path(prefix+"restart"))==OK

func replace_shift(prefix:String, checkpoint:Dictionary) -> bool:
	if not recover(prefix): return false
	var auto := checkpoint.duplicate()
	auto.erase("checkpoint")
	auto.retry=checkpoint
	var fresh := {path(prefix+"auto"):auto,path(prefix+"checkpoint"):checkpoint}
	var present := []
	var files := _progress_paths(prefix)
	for file in files:
		if DirAccess.dir_exists_absolute(file): return false
		if FileAccess.file_exists(file): present.append(file.get_file())
		if FileAccess.file_exists(file+".prior") and DirAccess.remove_absolute(file+".prior")!=OK:
			return false
	for file in fresh:
		if not _stage(file,fresh[file]): return false
	if not write(prefix+"restart",{"prefix":prefix,"present":present}): return false
	if not _install(prefix,present,fresh):
		recover(prefix)
		return false
	for file in files:
		if FileAccess.file_exists(file+".prior"): DirAccess.remove_absolute(file+".prior")
	return true
