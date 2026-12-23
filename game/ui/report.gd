extends Control
## The closing report on the paper it was typed on: the desk's copy of a county
## form, under the lamp, with the desk behind it out of focus.
##
## The night ended at the time in the box marked CLOSED. The stamp beside it is
## nine minutes older. Nothing in the game says so.
##
## Under it lies the second sheet with the names from the clipboard. The first
## goes aside for it as far as the edge of the lamp, and comes back.
##
## The blank comes from tools/duty/report.py, which holds the same places.
const BLANK := preload("res://art/report.png")
const Names := preload("res://ui/report_names.gd")
const RELIEF := preload("res://ui/paper_relief.png")
const STOCK := preload("res://ui/paper.gdshader")
const LAMP := preload("res://ui/page_light.gdshader")
const DEPTH := preload("res://ui/depth.gdshader")
const TYPE := preload("res://ui/typed.gdshader")
const FACE := preload("res://ui/fonts/IBMPlexMono-Medium.ttf")	# Of the rubber stamp.
## The type of the machine on the night desk, see tools/duty/typebars.py.
const BARS := preload("res://art/typebars.png")
const ORDER := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789.,:;!?-–—_/\\()+=’‘'“”\"•·°%&#*$ºáéíóúÁÉ"
const CELL := Vector2(72,96)
const COLUMNS_OF_BARS := 16
const ROUND := Rect2(-.15,-.9,.9,1.2)	# What a cell shows of a letter, in sizes from where its line begins.
const PLACE := Rect2(135,8,1010,610)
const FOLDS := Vector3(.334,.669,-9.)
const RIBBON := Color("2b2844")
const RUBBER := Color("a5281d")
const LEAD := 540.	# What the stamp is ahead by.
const MIDNIGHT := 780.
const SIZE := 26
const LINE := 38.
const ROWS := 7
const COLUMNS := 55
const PITCH := .6	# Every type is this wide, in sizes. The font rounds it.
const MARGIN := 78.
const NARRATIVE := 334.	# Where the first line of type stands.
# From above the chair, straight down on the work it has been all night.
const ASIDE := Vector2(-1074,14)
const LEAN := -2.1	# Degrees.
const LIES := .62	# Neither of them was put down square to the desk.
const UNDER := Vector2(-27,6)	# How the second sheet lies below the first.
const SLANT := -.7
const TURN := .46	# Seconds for a hand to move a sheet of paper.
const CORNER := {"curl":Vector3(1.,1.,34.),"bend":Vector2(.55,.9)}	# Where it was pulled out of the machine.
const EYE := Vector3(.03,1.86,.30)
const AIM := Vector3(.03,.76,-.06)

## One pass of the machine, or one blow with the stamp.
class Struck extends Control:
	var hits := []
	var edge := Rect2()
	func _init() -> void: texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	func _draw() -> void:
		if edge.has_area(): draw_rect(edge,RUBBER,false,2.4)
		for hit in hits:
			var bar := -1 if edge.has_area() else ORDER.find(hit.mark)
			if bar<0:
				# The stamp has one type for the letter and the nought.
				draw_char(hit.font,hit.at,"O" if hit.mark=="0" else hit.mark,hit.size,hit.ink)
				continue
			draw_texture_rect_region(BARS,Rect2(hit.at+ROUND.position*hit.size,ROUND.size*hit.size),
				Rect2(CELL*Vector2(bar%COLUMNS_OF_BARS,bar/COLUMNS_OF_BARS),CELL),hit.ink)

var both := Control.new()	# The sheets, crooked. What is behind them is not.
var top := Control.new()
var under:Names
var turned := false
var typed := Struck.new()
var stamp := Struck.new()
var view:SubViewport
var ground:Control
var blur:ColorRect
var _face:FontFile
var _dice := RandomNumberGenerator.new()
var film := 0.	# Grain, see film.gdshaderinc.
var _frames := 0
var _way := 0.	# 1 once the first sheet is out of the way.
var _sheet := TextureRect.new()
var _light := ColorRect.new()

func fill_in(subject:String,narrative:String,shift) -> void:
	var closed:float = shift.time
	_dice.seed = hash(narrative)
	_lay(both,Rect2(0,0,1280,720))
	both.pivot_offset = PLACE.get_center()
	both.rotation_degrees = LIES
	_face = FACE.duplicate()
	_face.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER
	_lay(top,PLACE,both)
	top.pivot_offset = PLACE.size*.5
	var whole := Rect2(Vector2.ZERO,PLACE.size)
	_sheet.texture = BLANK
	_sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sheet.material = _material(STOCK)
	for pair in [["rest",PLACE.size],["page",_corners(PLACE)],["down",FOLDS],["limp",1.15]]:
		_sheet.material.set_shader_parameter(pair[0],pair[1])
	_lay(_sheet,whole,top)
	typed.material = _material(TYPE)
	_lay(typed,whole,top)
	stamp.material = _material(TYPE)
	stamp.material.set_shader_parameter("worn",1.)
	stamp.material.set_shader_parameter("creep",1.1)
	_lay(stamp,Rect2(676,173,262,44),top)
	stamp.pivot_offset = stamp.size*.5
	stamp.rotation = deg_to_rad(-2.6)
	_light.material = _material(LAMP)
	_light.material.set_shader_parameter("field",_corners(PLACE))
	_light.material.set_shader_parameter("page",_corners(PLACE))
	_light.material.set_shader_parameter("steady",1.)
	_light.material.set_shader_parameter("film",film)
	_lay(_light,whole,top)
	for part in CORNER:
		for one in [_sheet,_light]: one.material.set_shader_parameter(part,CORNER[part])

	_strike("11 %d 97"%_day(closed),Vector2(MARGIN-2.,207),23)
	_strike("BW-02",Vector2(222,207),23)
	_strike(shift._clock(0.)+"-"+shift._clock(closed),Vector2(340,207),23)
	_strike(shift._clock(closed),Vector2(543,207),23)
	_strike(subject,Vector2(MARGIN,264),27)
	var at := NARRATIVE
	for row in rows(narrative):
		_strike(row,Vector2(MARGIN,at),SIZE)
		at += LINE
	var words := "%d NOV 97  %s"%[_day(closed-LEAD),shift._clock(closed-LEAD)]
	stamp.edge = Rect2(4,4,254,37)
	_strike(words,Vector2(131.-words.length()*25*PITCH*.5,31),25,stamp,RUBBER)

## The names from the clipboard and whatever there is to remark, up to four
## lines. Without either there is no second sheet.
func attach(names:Array,remarks:=[]) -> void:
	if names.is_empty() and remarks.is_empty(): return
	var type := Struck.new()
	var at := Names.REMARK
	var left := Names.ROOM
	for remark in remarks.slice(0,4):
		for row in rows(remark,Names.COLUMNS):
			if left<=0: break
			_strike(row,Vector2(Names.COLUMN,at),SIZE,type)
			at += LINE
			left -= 1
	under = Names.new()
	under.film = film
	_lay(under,PLACE,both)
	both.move_child(under,0)
	under.pivot_offset = PLACE.size*.5
	under.fill_in(names,type,PLACE)
	# What the upper sheet keeps from the lower one.
	var shade := Panel.new()
	var soft := StyleBoxFlat.new()
	soft.draw_center = false
	soft.shadow_color = Color(.04,.02,.01,.42)
	soft.shadow_size = 11
	soft.shadow_offset = Vector2(-4,5)
	shade.add_theme_stylebox_override("panel",soft)
	_lay(shade,Rect2(Vector2(4,4),PLACE.size-Vector2(8,8)),top)
	top.move_child(shade,0)
	_move()

func turn(names:bool,at_once:=false) -> void:
	turned = names and under!=null
	if at_once: _way = float(turned)
	_move()

func _process(dt:float) -> void:
	if _way==float(turned): return
	_way = move_toward(_way,float(turned),dt/TURN)
	_move()

func _move() -> void:
	if not under: return
	var far := smoothstep(0.,1.,_way)
	# Lifted off first, then drawn across.
	var by := ASIDE*far+Vector2(0.,-13.*sin(PI*_way))
	top.position = PLACE.position+by
	top.rotation_degrees = LEAN*far
	var here := _corners(Rect2(PLACE.position+by,PLACE.size))
	_sheet.material.set_shader_parameter("page",here)
	for part in ["field","page"]: _light.material.set_shader_parameter(part,here)
	var back := UNDER*(1.-far)
	under.position = PLACE.position+back
	under.rotation_degrees = SLANT*(1.-far)
	under.moved(back)

## The sheet that is not being read, as far as it can be seen and touched. The
## page from the desk sticks out of the second one.
func aside(at:Vector2) -> bool:
	var other:Control = top if turned else under
	at = both.get_transform().affine_inverse()*at
	if other==null or PLACE.has_point(at): return false
	return Rect2(Vector2.ZERO,PLACE.size).expand(Names.LEAF.position).grow(4.).has_point(other.get_transform().affine_inverse()*at)

static func _day(time:float) -> int:
	return 15 if time<MIDNIGHT else 16

## The lines of a report as the carriage breaks them.
static func rows(text:String,columns:=COLUMNS) -> PackedStringArray:
	var found := PackedStringArray()
	for line in text.split("\n"):
		if line.strip_edges()=="": continue
		var row := ""
		for word in line.split(" ",false):
			if row!="" and row.length()+1+word.length()>columns:
				found.append(row)
				row = word
			else: row += word if row=="" else " "+word
		found.append(row)
	return found

func _strike(words:String,at:Vector2,size_of:int,on:Struck=typed,ink:Color=RIBBON) -> void:
	var step := size_of*PITCH
	for i in words.length():
		var mark := words[i]
		if mark==" ": continue
		# Every type sits on its bar a little off, and always the same way.
		var bar := hash(mark)
		var off := Vector2((bar%7-3)*.10,(bar/7%7-3)*.17)
		var force := .90+.03*(bar/49%4)+_dice.randf_range(-.09,.05)
		on.hits.append({"font":_face,"mark":mark,"size":size_of,
			"at":at+Vector2(step*i,0.)+off,"ink":Color(ink,clampf(force,.6,1.))})
	on.queue_redraw()

## The desk as it was left, taken once. The room can go dark afterwards.
func look_down(game) -> void:
	# The page has come off the desk. It is back there with the next frame of
	# a night, whichever that is.
	if under: game.papers.names.hide()
	if DisplayServer.get_name()=="headless": return
	view = SubViewport.new()
	view.size = Vector2i(960,540)
	view.world_3d = game.get_viewport().world_3d
	view.canvas_cull_mask = 0
	view.gui_disable_input = true
	view.positional_shadow_atlas_size = 2048
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var eye := Camera3D.new()
	eye.cull_mask = game.player.camera.cull_mask
	eye.fov = 38.
	view.add_child(eye)
	eye.look_at_from_position(EYE,AIM,Vector3.FORWARD)
	eye.current = true
	ground = Control.new()
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground)
	move_child(ground,0)
	ground.draw.connect(_draw_ground)
	get_viewport().size_changed.connect(ground.queue_redraw,CONNECT_DEFERRED)
	# The lens took its picture of the screen before there was a desk on it.
	var taken := BackBufferCopy.new()
	taken.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(taken)
	move_child(taken,1)
	blur = ColorRect.new()
	blur.material = ShaderMaterial.new()
	blur.material.shader = DEPTH
	blur.material.set_shader_parameter("page",_corners(PLACE))
	blur.material.set_shader_parameter("level",1.05)
	blur.material.set_shader_parameter("film",film)
	_lay(blur,Rect2(-2500,-1600,6400,4000))
	move_child(blur,2)
	RenderingServer.frame_post_draw.connect(_drawn)

func _drawn() -> void:
	_frames += 1
	if _frames<4: return
	RenderingServer.frame_post_draw.disconnect(_drawn)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _draw_ground() -> void:
	var window := get_viewport_rect().size
	var wide := Vector2(960,540)*maxf(window.x/960.,window.y/540.)
	ground.draw_set_transform_matrix(ground.get_global_transform().affine_inverse())
	ground.draw_texture_rect(view.get_texture(),Rect2((window-wide)*.5,wide),false)
	var at := get_global_transform()
	blur.material.set_shader_parameter("origin",at.origin)
	blur.material.set_shader_parameter("size",at.x.x)
	blur.material.set_shader_parameter("frame",window)

func _lay(node:Control,box:Rect2,on:Control=self) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(node)
	node.position = box.position
	node.size = box.size

static func _corners(box:Rect2) -> Vector4:
	return Vector4(box.position.x,box.position.y,box.size.x,box.size.y)

static func _material(shader:Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("relief",RELIEF)
	return mat
