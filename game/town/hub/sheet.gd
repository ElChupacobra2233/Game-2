extends Node3D
## The night sheet under the lamp: a typed county form of six lines. The date,
## the names and at the very end the last column stand in the player's own hand.
const HAND := preload("res://desk/DeskPencil.ttf")
const HIS := preload("res://ui/fonts/Caveat.ttf")	# He writes in one word only.
const SIZE := Vector2i(990,1281)
## The same shares of the page as in tools/town/hub/papers.py.
const COLUMNS := [.060,.115,.400,.640,.745,.945]
const FIRST := .3600
const PITCH := .0720
const PLACE := Vector3(.020,.7605,.150)
const TURN := .085
const CELL := Rect2(4./2048.,4./2048.,990./2048.,1281./2048.)
const DATE := "Nov 15, 1997"
var _view := SubViewport.new()
var _paper := Node2D.new()
var _rows := []
var _dated := false
var _over := false
var _told := ""

func build(hub) -> void:
	name = "NightSheet"
	position = PLACE
	rotation.y = TURN
	_view.size = SIZE
	_view.disable_3d = true
	_view.transparent_bg = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_view.add_child(_paper)
	_paper.draw.connect(_write)
	hub.put(self,"sheet",Vector3.ZERO,0.,false,"sheet")
	hub.ground(self,"sheet",Vector3.ZERO,0.,false,.7,.0004)
	var page: ShaderMaterial = hub.stuff(hub.PAPER,false,"sheet")
	page.set_shader_parameter("pencil",_view.get_texture())
	page.set_shader_parameter("field",Vector4(CELL.position.x,CELL.position.y,CELL.size.x,CELL.size.y))
	if hub._things.has("pencil"): hub.put(self,"pencil",Vector3(.052,.0012,.098),.42)
	hub.touch(self,"sheet",Vector3(0,.006,0),Vector3(.225,.016,.29))

func sync(state: Dictionary) -> void:
	var told := var_to_str([state.get("sheet_date",false),state.get("sheet",[]),state.get("handed",false)])
	if told==_told: return
	_told = told
	_dated = state.get("sheet_date",false)
	_rows = state.get("sheet",[]).duplicate(true)
	_over = state.get("handed",false)
	_paper.queue_redraw()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _write() -> void:
	if _dated:
		_word(DATE,Vector2(.150,.2235),46,.31,0)
		_word("1",Vector2(.688,.2235),46,.05,1)
		_word("1",Vector2(.868,.2235),46,.05,2)
	for i in mini(6,_rows.size()):
		var y := FIRST+PITCH*(i+.70)
		var row: Dictionary = _rows[i]
		_word(str(row.get("name","")),Vector2(COLUMNS[1]+.014,y),45,COLUMNS[2]-COLUMNS[1]-.024,10+i)
		_word(str(row.get("from","")),Vector2(COLUMNS[2]+.012,y),38,COLUMNS[3]-COLUMNS[2]-.020,20+i)
		_word(str(row.get("time","")),Vector2(COLUMNS[3]+.012,y),40,COLUMNS[4]-COLUMNS[3]-.018,30+i)
		if row.get("lost",false): _word("me",Vector2(COLUMNS[4]+.046,y+.004),92,COLUMNS[5]-COLUMNS[4]-.080,50+i,HIS)
		elif _over: _word("somebody",Vector2(COLUMNS[4]+.014,y),44,COLUMNS[5]-COLUMNS[4]-.026,40+i)

## One entry at its place, never wider than its column, never quite level.
func _word(text: String, at: Vector2, size: int, room: float, seed: int, hand: Font = HAND) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7919*seed+17
	var wide := hand.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var k := minf(1.,room*SIZE.x/maxf(wide,1.))
	var foot := at*Vector2(SIZE)+Vector2(dice.randf_range(-4.,5.),dice.randf_range(-5.,5.))
	_paper.draw_set_transform(foot,dice.randf_range(-.022,.014),Vector2(k,lerpf(1.,k,.6)))
	# Twice, a hair apart: this pencil is blunt.
	# He presses harder.
	for step in [Vector2.ZERO,Vector2(1.1,.5)] if hand==HAND else [Vector2.ZERO,Vector2(1.6,.4),Vector2(.6,1.3)]:
		_paper.draw_string(hand,step,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(1,1,1,.62))
	_paper.draw_set_transform(Vector2.ZERO)
