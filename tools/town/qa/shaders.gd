extends SceneTree
## Compiles every shader of the game without a display and says which one does not:
##	godot --headless --path game -s ../tools/town/qa/shaders.gd
## The renderer that shows nothing reads and checks them all the same. A shader that two
## branches have changed can be right in both of them and wrong together.
var _seen := 0
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	for path in _under("res://"):
		var it: Shader = load(path)
		if not it:
			push_error("cannot load "+path)
			continue
		_seen += 1
		print("shader ",path)
		RenderingServer.get_shader_parameter_list(it.get_rid())
	print("%d shaders" % _seen)
	quit()
func _under(folder: String) -> Array:
	var found := []
	if FileAccess.file_exists(folder.path_join(".gdignore")): return found
	for each in DirAccess.get_files_at(folder):
		if each.ends_with(".gdshader"): found.append(folder.path_join(each))
	for each in DirAccess.get_directories_at(folder):
		if not each.begins_with("."): found.append_array(_under(folder.path_join(each)))
	return found
