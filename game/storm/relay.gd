extends Node3D
## Four analog feeds share a single render camera. The inactive sets are hidden,
## never processed or shadow-casting. A set is built only on its first selection.

const SITES := [
	preload("res://storm/relay/spur.gd"),
	preload("res://storm/relay/dam.gd"),
	preload("res://storm/relay/grange.gd"),
	preload("res://storm/relay/tower.gd"),
]
const NAMES := ["Freight spur","Hydro dam","Grange Hall","Radio tower"]

var reduced_flashes := false
var channel := 0
var _sites := {}
var _active
var _age := 0.

func _ready() -> void:
	position = Vector3(480.,0.,0.)
	off()

func tune(cam: Camera3D, feed: int, state: Dictionary) -> void:
	if not cam or feed < 1 or feed > SITES.size():
		off()
		return
	if channel != feed:
		off()
	if not _sites.has(feed):
		var location: Node3D = SITES[feed-1].new()
		location.name = NAMES[feed-1]
		_sites[feed] = location
		add_child(location)
	channel = feed
	_active = _sites[channel]
	_active.visible = true
	visible = true
	cam.global_position = _active.to_global(_active.eye)
	cam.look_at(_active.to_global(_active.aim))
	cam.fov = _active.fov
	sync(state)
	set_process(true)

func sync(state: Dictionary) -> void:
	if _active:
		_active.weather(state)
		_active.conditions(state)
		_active.pulse(_age,reduced_flashes)

func _process(delta: float) -> void:
	_age += delta
	if _active:
		_active.pulse(_age,reduced_flashes)

func off() -> void:
	visible = false
	if _active:
		_active.visible = false
	_active = null
	channel = 0
	set_process(false)
