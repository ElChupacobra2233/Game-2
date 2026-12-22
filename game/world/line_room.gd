extends "res://world/fixtures.gd"
## Campaign-only service wing. The feed on the east rack is independent of mains.
##
## station.gd loads this file when the first extended shift begins. The light
## in here was traced (world/wing.gd), so there are no lamps among the nodes.
## Walls, doorway, ladder and lamps are modelled by tools/station/wing_set.py.

const BOARD = preload("res://world/patch_board.gd")
const Wing := preload("res://world/wing.gd")
const Goods := preload("res://world/wing_stock.gd")
## Nothing on this layer takes light from any lamp but the torch.
const LAYER := Wing.LAYER
const SHELL := ["shell","skirting","frame","door","stop","beams","services","switch","ladder","striplight","hood","emergency","mats","webs","pencils","traces","flies"]
var panel: BOARD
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
	_finish("safety_yellow","b98c3a",.74)
	_finish("copper","b46a39",.55,.4)
	_finish("coil","373532",.54,.13)
	for title in SHELL: _fixture(self,title)
	_solid()
	_racks()
	_wiring()
	_battery()
	_batch_static()
	add_child(preload("res://world/wing_desk_copy.gd").new())
	if _hall: _trim()
	panel = _board()
	panel.name = "TieLines"
	panel._mat = _mat.duplicate()
	panel._surface = _surface
	panel._bevels = _bevels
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
	_hit(_at(self,Vector3(1.48,0,6.149),180.),Vector3(0,1.071,0),Vector3(.92,2.142,.082))

## The side of the doorway that faces the hall.
func _trim() -> void:
	var casing := preload("res://world/wing_casing.gd").new()
	casing.name = "Casing"
	casing._hall = _hall
	casing._models = _models
	add_child(casing)

func _racks() -> void:
	var rack := _at(self,Vector3(4.75,0,6.01),-90.)
	_shade(rack,Vector3(0,1.461,.061),Vector2(2.93,2.09),true,true)
	for side in [-1.,1.]:
		_b(rack,Vector3(1.176*side,1.192,.175),Vector3(.109,2.381,.331),"iron")
		_b(rack,Vector3(1.172*side,1.156,.347),Vector3(.076,2.308,.017),"grille")
		for k in 13:
			_c(rack,Vector3(1.172*side,.139+.169*k,.357),.009,.008,"steel",true)
	_b(rack,Vector3(0,.38,.16),Vector3(2.343,.756,.307),"grille")
	_hit(rack,Vector3(0,.379,.171),Vector3(2.416,.758,.389))
	_b(rack,Vector3(0,.76,.213),Vector3(2.412,.057,.427),"oak")
	_b(rack,Vector3(0,2.197,.162),Vector3(2.335,.139,.311),"iron")
	for i in 4:
		var x := -.834+i*.556
		_b(rack,Vector3(x,.415,.322),Vector3(.532,.533,.033),"arch")
		_card(rack,Vector3(x,.331,.34),Vector2(.391,.241),"vent")
		_insert(rack,Vector3(x,.558,.341),Vector2(.205,.045),16+i)
		for k in [-1.,1.]:
			_c(rack,Vector3(x+k*.193,.565,.347),.021,.039,"iron",true)
	_shade(rack,Vector3(0,.003,.201),Vector2(3.14,1.148),false,true)
	# Spare tie pairs are stored by jacket colour over the kick panels.
	for i in 14:
		var x := -.997+i*.153
		_c(rack,Vector3(x,2.363,.16),.018,.231,"coil" if i%3 else "wine")
		_c(rack,Vector3(x,2.331,.16),.021,.039,"steel")
		_c(rack,Vector3(x,2.459,.23),.017,.15,"coil",true)
	# An abandoned steel meter cabinet sits against the north wall.
	var box := _at(self,Vector3(3.803,0,4.17))
	_b(box,Vector3(0,.981,.161),Vector3(.842,1.956,.315),"grille")
	_hit(box,Vector3(0,.981,.161),Vector3(.842,1.956,.32))
	for i in 3:
		var n := _at(box,Vector3(0,.433+i*.559,.324))
		_b(n,Vector3.ZERO,Vector3(.798,.532,.022),"arch")
		_card(n,Vector3(0,0,.013),Vector2(.741,.465),"archive" if i==0 else "cabinet_b")
		_card(n,Vector3(.134,-.043,.017),Vector2(.313,.206),"vent")
		_b(n,Vector3(-.234,-.039,.027),Vector3(.05,.19,.044),"iron")
		_insert(n,Vector3(.127,.136,.019),Vector2(.247,.058),i+16)
	for i in 3:
		_c(box,Vector3(-.311+i*.285,2.313,.128),.038,.706,"grille")
	_shade(box,Vector3(0,.002,.272),Vector2(1.13,.93))

func _wiring() -> void:
	var wall := _at(self,Vector3(2.813,0,7.945),180.)
	for i in 2:
		_c(wall,Vector3(0,.621+.11*i,.073),.041,3.422,"grille").rotation.z=PI/2.
		for k in 7:
			_c(wall,Vector3(-1.51+.502*k,.621+.11*i,.073),.048,.044,"iron").rotation.z=PI/2.
	# Ceramic terminal strips and soft copper jumpers.
	var frame := _at(wall,Vector3(0,1.678,.116))
	_b(frame,Vector3.ZERO,Vector3(1.894,1.121,.116),"iron")
	_shade(wall,Vector3(0,1.624,.049),Vector2(2.316,1.459),true,true)
	for i in 4:
		var x := -.689+i*.456
		_b(frame,Vector3(x,0,.058),Vector3(.413,1.024,.057),"grille")
		_insert(frame,Vector3(x,.417,.093),Vector2(.269,.069),16+i)
		for j in 5:
			var y := .271-j*.147
			_b(frame,Vector3(x,y,.093),Vector3(.32,.087,.052),"ivory")
			for k in 5:
				_c(frame,Vector3(x-.118+k*.059,y,.127),.012,.043,"brass",true)
			_c(frame,Vector3(x-.118,y-.074,.154),.007,.142,"copper")
	# Conduit tags stay legible under the red battery light.
	_card(wall,Vector3(0,1.006,.044),Vector2(.465,.089),"keep_clear")

func _battery() -> void:
	var rack := _at(self,Vector3(2.773,0,7.858),180.)
	for i in 3:
		_b(rack,Vector3(0,.127+i*.407,.281),Vector3(2.079,.033,.578),"grille")
	for k in [-1.,1.]:
		_b(rack,Vector3(.999*k,.533,.525),Vector3(.047,1.046,.054),"iron")
		_b(rack,Vector3(.999*k,.533,.042),Vector3(.047,1.046,.054),"iron")
	_hit(rack,Vector3(0,.472,.276),Vector3(2.076,.948,.592))
	for j in 2:
		for i in 4:
			var cell := _at(rack,Vector3(-.724+i*.484,.149+j*.407,.347))
			_b(cell,Vector3(0,.132,0),Vector3(.413,.256,.293),"seal")
			_b(cell,Vector3(0,.257,0),Vector3(.423,.034,.312),"grille")
			for k in [-1.,1.]:
				_c(cell,Vector3(.135*k,.296,0),.027,.054,"red" if k>0 else "iron")
				_b(cell,Vector3(.135*k,.326,-.044),Vector3(.027,.012,.124),"copper")
			_card(cell,Vector3(0,.131,.149),Vector2(.286,.063),"battery")
			_b(cell,Vector3(0,.073,.151),Vector3(.398,.022,.004),"safety_yellow")
	_shade(rack,Vector3(0,.003,.424),Vector2(2.73,1.16),false,true)
