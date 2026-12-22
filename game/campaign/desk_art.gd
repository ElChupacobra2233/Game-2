extends Node
## Decode the spillway panel, service room sheets and timecard stock while
## the first title menu is open. Play still uses the ordinary resource loads.
const FILES := [
	"res://world/finishes/wing_console.png",
	"res://world/finishes/wing_board.png",
	"res://world/finishes/manual.png",
	"res://art/ticket.png",
	"res://art/coat_ticket.png"
]

var _first_frame := true
var _started := false
var _pending := {}
var _held: Array[Texture2D] = []

func _request(path: String) -> Error:
	if not ResourceLoader.exists(path):
		return ERR_FILE_NOT_FOUND
	return ResourceLoader.load_threaded_request(path,"Texture2D")

func _process(_delta: float) -> void:
	if _first_frame:
		_first_frame = false
		return
	var title: bool = get_parent().mode=="title"
	if title and not _started:
		_started = true
		for path in FILES:
			if not ResourceLoader.has_cached(path) and _request(path)==OK:
				_pending[path] = true
		return
	if not title:
		_held.clear()
	if not _pending.is_empty():
		for path in _pending.keys():
			if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				continue
			var texture := ResourceLoader.load_threaded_get(path)
			if title and texture is Texture2D: _held.append(texture)
			_pending.erase(path)
	if not title and _pending.is_empty():
		queue_free()

func _exit_tree() -> void:
	# Godot needs every accepted request collected, even on an immediate quit.
	for path in _pending:
		ResourceLoader.load_threaded_get(path)
