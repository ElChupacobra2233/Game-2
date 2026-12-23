extends RefCounted
## Whoever is at her desk while she stands outside, seen through her own window.
## The room behind the glass is the real one (world/station.gd). Her chair there
## is moved, never replaced, and only gives way to the one that somebody sits in.

const Relief := preload("res://world/relief.gd")
const AT := Vector3(-.115,0.,.9)	# Where the dispatcher of world/station.gd sits.
const LEFT := Vector2(-.13,.96)	# The chair as she finds it from the call box.
const TURN := 2.3	# Radians a second, when somebody has just got up from it.

const Roller := preload("res://world/roller.gd")
const NORTH := Vector3(0.,0.,-1.7)	# The wall it hangs on (world/station.gd).

var place
var _blinds: Node3D
var figure: Node3D
var gone := false	# She has looked away once, and the chair was empty after that.
var _chair: Node3D	# Hers, in the real room. None without the station.
var _mode := ""
var _seen := 0.
var _away := 0.
var _clock := 0.
var _spin := 0.

func build(owner) -> void: place = owner

## Mode: "chair" it faces the window, "sits", "rings" with a hand at the ear, "".
func show(mode: String) -> void:
	_find()
	if mode==_mode: return
	_mode = mode
	_clock = 0.
	_seen = 0.
	_away = 0.
	var there := mode in ["sits","rings"]
	if there and not figure:
		figure = Relief.new()
		place.add_child(figure)
		figure.position = AT
	if figure:
		figure.visible = there
		# She has turned to the map. From the west it is the back of the chair and a shoulder.
		figure.rotation.y = -1.22
		_empty(gone and mode=="sits")
		figure.visitor(0.)
	if mode=="chair": _stand(LEFT,PI*.5)
	_hide(there)
	_draw_blinds(there)

func _find() -> void:
	if not _chair and place.is_inside_tree(): _chair = place.get_tree().root.find_child("OperatorChair",true,false)

func _stand(at: Vector2, yaw: float) -> void:
	if not _chair or not _chair._initialized: return
	_chair._loose = at
	_chair._speed = Vector2.ZERO
	_chair._spin = 0.
	_chair._yaw = yaw
	_chair._place(0.)

## Down over the north window, so that the lamp is all there is behind her.
func _draw_blinds(on: bool) -> void:
	if on==(_blinds!=null): return
	if not on:
		_blinds.queue_free()
		_blinds = null
		return
	var rooms: Node = _chair
	while rooms and not (rooms.get("LINTEL")!=null and "_mat" in rooms): rooms = rooms.get_parent()
	if not rooms: return
	_blinds = Node3D.new()
	rooms.add_child(_blinds)
	_blinds.transform = Transform3D(Basis.IDENTITY,NORTH)
	for i in 3:
		var from: float = rooms.NORTH_POSTS[i]
		var to: float = rooms.NORTH_POSTS[i+1]
		Roller.hang(rooms,_blinds,(from+to)*.5,to-from,[1.31,1.22,1.34][i],[.006,-.022,.004][i],i+3)

func _hide(on: bool) -> void:
	if not _chair: return
	for part: MeshInstance3D in _chair.find_children("*","MeshInstance3D",true,false):
		if on and not part.has_meta("yard"):
			part.set_meta("yard",part.layers)
			part.layers = 0
		elif not on and part.has_meta("yard"):
			part.layers = part.get_meta("yard")
			part.remove_meta("yard")

func _empty(on: bool) -> void:
	figure.model.visible = not on
	for part in figure.get_children():
		if part is MeshInstance3D: part.visible = not on	# The lead of the headset.

## Looking is whether her eyes are on the place where it sits.
func frame(dt: float, looking: bool) -> void:
	if _mode not in ["sits","rings"] or not figure: return
	if _mode=="rings":
		if looking or _clock>0.: _clock += dt
		figure.visitor(minf(_clock*.7,4.2))
		return
	_seen += dt if looking else 0.
	_away = 0. if looking else _away+dt
	if not gone and _seen>1. and _away>.45:
		gone = true
		_spin = TURN
		_empty(true)
	if gone and _spin>0. :
		# It waits for her to look before it slows down.
		if looking: _spin = maxf(0.,_spin-(.05+.16*_spin)*dt)
		figure.rotation.y = wrapf(figure.rotation.y+_spin*dt,-PI,PI)

func turning() -> bool: return gone and _spin>.02 and _mode=="sits"

func leave() -> void:
	_hide(false)
	_draw_blinds(false)
	# She finds it turned to the window.
	if gone or _mode=="chair": _stand(LEFT,PI*.5)
