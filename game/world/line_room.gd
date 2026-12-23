extends "res://world/fixtures.gd"
## Campaign-only service wing. The feed on the east rack is independent of mains.
##
## station.gd loads this file when the first extended shift begins. The light
## in here was traced (world/wing.gd), so there are no lamps among the nodes.
## Walls, doorway, ladder and lamps are modelled by tools/station/wing_set.py,
## the racks, the battery and the terminal frames by wing_gear.py beside it.

const BOARD = preload("res://world/patch_board.gd")
const Wing := preload("res://world/wing.gd")
const Goods := preload("res://world/wing_stock.gd")
## Nothing on this layer takes light from any lamp but the torch.
const LAYER := Wing.LAYER
const SHELL := ["shell","skirting","frame","stop","beams","services","switch","ladder","striplight","hood","emergency","mats","webs","pencils","traces","flies"]
const GEAR := ["rack","meters","battery","terminals","spares","stool","board"]
## The pins the door turns in, how far it reaches from them, how far its inner face
## stands in front of them, and the angle at which it stands open.
const PIN := Vector2(1.076,6.1115)
const LEAF := Vector2(.899,.064)
const OPEN := 97.
## Whoever works the board sees it from here, in the glass and out of it.
const EYE := Vector2(5.889,6.01)
const JAMB := Vector2(1.056,6.08)
## So much further closed it leaves half of the doorway.
const AJAR := 31.5
var panel: BOARD
var _leaf: Node3D
var _leant := -1.
var _bodies: Array[Node] = []
var _maps := {}

func _ready() -> void:
	_layer = LAYER
	_traced = true
	_weathered = true
	_open()
	if _mat.is_empty():
		_palette()
	Goods.fill(self)
	_hardware = Goods.hardware()
	_finish("coil","373532",.54,.13)
	for title in SHELL+GEAR: _fixture(self,title)
	_leaf = _at(self,Vector3.ZERO,0.,true)
	_leaf.name = "Leaf"
	_fixture(_leaf,"door")
	_solid()
	_racks()
	_batch_static()
	_batch_unit(_leaf)
	add_child(preload("res://world/wing_desk_copy.gd").new())
	if _hall: _trim()
	panel = _board()
	panel.name = "TieLines"
	panel._mat = _mat.duplicate()
	panel._surface = _surface
	panel._bevels = _bevels
	panel._models = _models
	panel._hardware = _hardware
	panel._layer = LAYER
	panel.position = Vector3(4.466,1.46,6.01)
	panel.rotation.y = -PI/2.
	add_child(panel)
	_bodies = find_children("*","StaticBody3D",true,false)
	for part: GeometryInstance3D in panel.find_children("*","GeometryInstance3D",true,false):
		if part.layers==1: part.layers = LAYER

func _exit_tree() -> void:
	if not _maps.is_empty(): Wing.close()

func _open() -> void:
	_maps = Wing.open()

func _board() -> BOARD:
	return BOARD.new()

func _lit(path: String) -> Shader:
	return Wing.shader(path)

## The tubes burn on the wall switch of the station, with its ballasts.
func light(tubes: float, mains: bool) -> void:
	Wing.drive(tubes,mains)

## How bright a white screen in the doorway is, for the hall next door, and
## what burns there.
func spill() -> float:
	return Wing.spill()

func beside(sources: Vector4) -> void:
	Wing.beside(sources)

func enable(value: bool) -> void:
	visible = value
	for body in _bodies:
		body.collision_layer = 1 if value else 0
	if not value:
		panel.leave()

func sync(state: Dictionary) -> void:
	# In the new night the host says how far, see town/host.gd.
	lean(state.get("wing_lean",AJAR if state.get("director_memory",{}).has("ajar") else 0.))
	panel.sync(state.get("patch",[0,0,0,0,0,0]))
	panel.tower_check(state.get("context",{}).get("lamp",{}),state.get("reduced_flashes",false))

func _kit() -> String:
	return "res://world/wing_set.glb"

func _stuff(stock: StandardMaterial3D) -> float:
	return Goods.stuff(stock)

func _is_hardware(mat: StandardMaterial3D) -> bool:
	return not Goods.laid(mat) and super(mat)

func _solid() -> void:
	for wall in [_at(self,Vector3(2.89,0,4.156)),_at(self,Vector3(2.89,0,7.97),180.),_at(self,Vector3(4.75,0,6.063),-90.)]:
		_hit(wall,Vector3(0,1.425,-.046),Vector3(3.845,2.85,.092))
	_hit(_at(_leaf,Vector3(1.525,0,6.124),90.-OPEN),Vector3(0,1.071,0),Vector3(.92,2.142,.06))

## The door comes to stand this many degrees further closed, with the box that a
## shoulder meets. The director sees to it that nobody is looking.
func lean(degrees: float) -> void:
	if degrees==_leant: return
	_leant = degrees
	var turn := Basis(Vector3.UP,deg_to_rad(degrees))
	var pin := Vector3(PIN.x,0.,PIN.y)
	_leaf.transform = Transform3D(turn,pin-turn*pin)
	var way := Vector2.from_angle(deg_to_rad(OPEN-degrees))
	var edge := JAMB.y
	for reach: float in [0.,LEAF.x]:
		var corner := PIN+Vector2(way.y,-way.x)*reach-way*LEAF.y
		edge = minf(edge,EYE.y+(corner.y-EYE.y)*(EYE.x-JAMB.x)/(EYE.x-corner.x))
	panel.behind(edge)

## The side of the doorway that faces the hall.
func _trim() -> void:
	var casing := preload("res://world/wing_casing.gd").new()
	casing.name = "Casing"
	casing._hall = _hall
	casing._models = _models
	add_child(casing)

## What a hand or a shoe can meet. The things themselves are among the fixtures.
func _racks() -> void:
	_hit(_at(self,Vector3(4.75,0,6.01),-90.),Vector3(0,.379,.171),Vector3(2.416,.758,.389))
	_hit(_at(self,Vector3(3.803,0,4.17)),Vector3(0,.981,.161),Vector3(.842,1.956,.32))
	_hit(_at(self,Vector3(2.773,0,7.858),180.),Vector3(0,.472,.276),Vector3(2.076,.948,.592))
