extends "res://world/fixtures.gd"
## Campaign-only service wing. The feed on the east rack is independent of mains.

const BOARD = preload("res://world/patch_board.gd")
## The wing has lamps of its own. They must not shine through the wall.
const LAYER := 512
var panel: BOARD
var _main: OmniLight3D
var _worklight: OmniLight3D
var _alarm: OmniLight3D
var _powered := true
var _bodies: Array[Node] = []

# Keep office-facing placards separate from remote annex hardware.
func _part_zone(point: Vector3) -> int:
	return int(point.z>4.09)

func _ready() -> void:
	_layer = LAYER
	if _mat.is_empty():
		_palette()
	_finish("blocks","ffffff",.88,0.,"blockwall",1.72)
	_finish("blueblocks","92aaa8",.81,0.,"blockwall",1.72)
	_finish("traction","ffffff",.74,0.,"runner",.78)
	_finish("safety_yellow","d1a24d",.74,.09)
	_finish("copper","b46a39",.55,.4)
	_finish("coil","373532",.54,.13)
	_glow("power_tool","b7e8da",2.1)
	_glow("backup","ffbc78",1.54)
	_glow("buffer","90e5ad",1.39)
	_structure()
	_entrance()
	_racks()
	_wiring()
	_battery()
	_lights()
	_manual()
	_supplemental_labels()
	_batch_static()
	panel = BOARD.new()
	panel.name = "TieLines"
	panel._mat = _mat.duplicate()
	panel._surface = _surface
	panel._bevels = _bevels
	panel._layer = LAYER
	panel.position = Vector3(4.466,1.46,6.01)
	panel.rotation.y = -PI/2.
	add_child(panel)
	_bodies = find_children("*","StaticBody3D",true,false)
	for part: GeometryInstance3D in find_children("*","GeometryInstance3D",true,false):
		if part.layers==1: part.layers = LAYER
	for lamp: Light3D in find_children("*","Light3D",true,false):
		lamp.light_cull_mask = LAYER

func enable(value: bool) -> void:
	visible = value
	for body in _bodies:
		body.collision_layer = 1 if value else 0
	if not value:
		panel.leave()

func sync(state: Dictionary) -> void:
	var powered: bool = state.get("power",true)
	_set_field(powered and state.get("lights",true))
	if _powered!=powered:
		_powered = powered
		_main.light_energy = .78 if _powered else .22
		_alarm.light_energy = .11 if _powered else .44
		_worklight.light_energy = .84 if _powered else .69
		_mat.power_tool.emission_energy_multiplier = 2.1 if _powered else .08
	panel._set_field(_light_field)
	panel.sync(state.get("patch",[0,0,0,0,0,0]))
	panel.tower_check(state.get("context",{}).get("lamp",{}),state.get("reduced_flashes",false))

func _structure() -> void:
	_b(self,Vector3(2.82,-.07,6.066),Vector3(3.86,.14,3.87),"lino")
	_b(self,Vector3(2.82,2.91,6.066),Vector3(3.86,.12,3.87),"acoustic")
	_b(self,Vector3(3.652,.005,6.046),Vector3(.957,.01,2.39),"traction")
	for side in [-1.,1.]:
		_b(self,Vector3(3.652+side*.457,.011,6.046),Vector3(.018,.003,2.39),"safety_yellow")
	_b(self,Vector3(2.18,.005,5.188),Vector3(1.391,.01,.84),"traction")
	var north := _at(self,Vector3(2.89,0,4.156))
	var south := _at(self,Vector3(2.89,0,7.97),180.)
	var east := _at(self,Vector3(4.75,0,6.063),-90.)
	for side in [north,south,east]:
		_panel_wall(side,0.,3.845)
	var west := _at(self,Vector3(1.056,0,6.063),90.)
	_panel_wall(west,1.405,1.004,false)
	_panel_wall(west,-.972,1.87,false)
	_b(west,Vector3(.4325,2.52,-.016),Vector3(.955,.66,.03),"blocks")
	# Unpainted service ceiling with suspended cable ladder, conduit and shutoffs.
	for j in 4:
		_b(self,Vector3(2.89,2.787,4.68+j*.886),Vector3(3.764,.106,.084),"iron")
		_b(self,Vector3(2.89,2.722,4.68+j*.886),Vector3(3.769,.024,.153),"grille")
	for side in [-1.,1.]:
		_b(self,Vector3(4.077+.202*side,2.513,6.073),Vector3(.024,.083,3.783),"steel")
		for j in 4:
			_c(self,Vector3(4.077+.168*side,2.669,4.61+j*.874),.009,.34,"grille")
	for n in 17:
		_b(self,Vector3(4.077,2.484,4.246+.222*n),Vector3(.422,.026,.026),"steel")
	for n in 9:
		_c(self,Vector3(3.926+.036*n,2.521,6.063),.016,3.766,"coil" if n%3 else "wine",true)
	for n in 3:
		_c(self,Vector3(1.18+.127*n,2.535,6.065),.049,3.803,"iron",true)
		for z in [4.78,6.08,7.51]:
			_c(self,Vector3(1.18+.127*n,2.535,z),.057,.088,"grille",true)

func _panel_wall(side: Node3D, x: float, size: float, collision := true) -> void:
	_b(side,Vector3(x,1.87,-.027),Vector3(size,1.96,.054),"blocks")
	_b(side,Vector3(x,.449,-.027),Vector3(size,.898,.054),"blueblocks")
	if collision:
		_hit(side,Vector3(x,1.425,-.046),Vector3(size,2.85,.092))
	_b(side,Vector3(x,.05,.011),Vector3(size,.1,.028),"iron")
	_b(side,Vector3(x,.893,.014),Vector3(size,.057,.034),"grille")
	_b(side,Vector3(x,2.399,.019),Vector3(size,.138,.04),"wainscot")
	_shade(side,Vector3(x,.002,.125),Vector2(size*1.133,.776),false,true)
	_shade(side,Vector3(x,.139,.034),Vector2(size*1.11,.533),true,true)
	_shade(side,Vector3(x,2.764,.01),Vector2(size*1.14,.676),true,true)

func _entrance() -> void:
	var frame := _at(self,Vector3(.92,0,5.63),-90.)
	for s in [-1.,1.]:
		_b(frame,Vector3(s*.483,1.101,-.032),Vector3(.063,2.202,.235),"iron")
		_b(frame,Vector3(s*.488,1.117,.092),Vector3(.072,2.234,.022),"steel")
	_b(frame,Vector3(0,2.183,-.032),Vector3(1.026,.062,.23),"iron")
	_b(frame,Vector3(0,.008,-.068),Vector3(.941,.016,.223),"steel")
	_b(frame,Vector3(0,2.348,.072),Vector3(.906,.172,.045),"iron")
	_card(frame,Vector3(0,2.348,.098),Vector2(.864,.121),"control")
	_card(frame,Vector3(-.674,1.509,.059),Vector2(.305,.066),"relay_room")
	var door := _at(self,Vector3(1.48,0,6.149),180.)
	_b(door,Vector3(0,1.071,0),Vector3(.902,2.129,.054),"arch")
	_hit(door,Vector3(0,1.071,0),Vector3(.92,2.142,.082))
	_card(door,Vector3(0,1.627,.032),Vector2(.549,.089),"store")
	_b(door,Vector3(0,.36,.031),Vector3(.569,.312,.029),"iron")
	for n in 9:
		_b(door,Vector3(0,.243+.029*n,.053),Vector3(.533,.021,.027),"arch")
	_c(door,Vector3(-.361,.998,.013),.037,.22,"steel",true)
	for k in [-1.,1.]:
		_ball(door, Vector3(-.361,.998,k*.108),Vector3(.063,.072,.087),"brass")
	_b(door,Vector3(-.327,.045,-.036),Vector3(.096,.09,.16),"strap")
	_shade(door,Vector3(0,.002,.031),Vector2(1.146,.521),false,true)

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

func _lights() -> void:
	_main = _bulb(self,Vector3(2.36,2.311,5.067),"c7e7e2",.78,3.08)
	_worklight = _bulb(self,Vector3(3.389,2.04,6.004),"ffe1af",.84,3.271)
	_alarm = _bulb(self,Vector3(2.534,1.97,7.165),"ff522a",.11,2.36)
	var troffer := _at(self,Vector3(2.653,2.529,5.223))
	_b(troffer,Vector3.ZERO,Vector3(1.461,.113,.327),"iron")
	for z in [-.086,.086]:
		_c(troffer,Vector3(0,-.066,z),.026,1.339,"power_tool").rotation.z=PI/2.
		_c(troffer,Vector3(0,.125,z),.011,.263,"grille")
	for z in [5.52,6.51]:
		_b(self,Vector3(4.267,2.234,z),Vector3(.37,.033,.039),"iron")
	_b(self,Vector3(4.107,2.231,6.01),Vector3(.136,.122,1.91),"iron")
	_b(self,Vector3(4.113,2.169,6.01),Vector3(.121,.017,1.762),"backup")
	_halo(_at(self,Vector3(4.047,2.135,6.013),-90.),Vector3.ZERO,Vector2(2.315,.84),"ffdb8f",.123)

func _manual() -> void:
	# The six-sheet desk copy stays accessible before entering the line room.
	var shelf := _at(self,Vector3(3.7,.874,1.99),-90.)
	_b(shelf,Vector3(0,0,.142),Vector3(.568,.034,.285),"oak")
	for k in [-1.,1.]:
		_b(shelf,Vector3(k*.197,-.106,.12),Vector3(.029,.263,.027),"steel").rotation.x=.649
		_b(shelf,Vector3(k*.197,-.123,.037),Vector3(.032,.254,.032),"grille")
	var book := _at(shelf,Vector3(0,.178,.156))
	book.rotation.x=-.401
	_b(book,Vector3(0,0,0),Vector3(.325,.348,.058),"strap")
	_b(book,Vector3(.009,0,.026),Vector3(.295,.334,.025),"paper")
	for i in 6:
		_b(book,Vector3(.152,.123-.05*i,.035),Vector3(.041,.041,.003),"ticket" if i%2 else "red")
	_card(book,Vector3(0,0,.043),Vector2(.286,.342),"manual")
	for y in [-.11,0.,.11]:
		_c(book,Vector3(-.148,y,.041),.013,.027,"steel",true)
	_hit(book,Vector3.ZERO,Vector3(.391,.372,.142),"manual")

func _supplemental_labels() -> void:
	# These two trays carry the optional evidence during an extended shift.
	# The original short shift has only the 1965 exhibit and no such labels.
	for i in 2:
		var plate := _at(self,Vector3(1.56+.65*i,1.57,3.327),180.)
		_b(plate,Vector3.ZERO,Vector3(.601,.112,.047),"iron")
		_b(plate,Vector3(0,0,.023),Vector3(.591,.101,.018),"steel")
		_printed(plate,Vector3(0,0,.034),Vector2(.563,.086),i,0.,0.,"case_cards",1,2)
		for k in [-1.,1.]:
			_c(plate,Vector3(k*.289,0,.034),.005,.009,"grille",true)
			_b(plate,Vector3(k*.219,-.044,-.051),Vector3(.028,.087,.097),"iron")
		_hit(plate,Vector3(0,0,.012),Vector3(.618,.134,.067),"cabinet")
