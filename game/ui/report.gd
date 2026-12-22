extends Control
## The closing report on the paper it was typed on: the desk's copy of a county
## form, under the lamp, with the desk behind it out of focus.
##
## The night ended at the time in the box marked CLOSED. The stamp beside it is
## nine minutes older. Nothing in the game says so.
##
## The blank comes from tools/duty/report.py, which holds the same places.
const BLANK := preload("res://art/report.png")
const RELIEF := preload("res://ui/paper_relief.png")
const STOCK := preload("res://ui/paper.gdshader")
const LAMP := preload("res://ui/page_light.gdshader")
const DEPTH := preload("res://ui/depth.gdshader")
const TYPE := preload("res://ui/typed.gdshader")
const FACE := preload("res://ui/fonts/IBMPlexMono-Medium.ttf")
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
const EYE := Vector3(.03,1.86,.30)
const AIM := Vector3(.03,.76,-.06)

## One pass of the machine, or one blow with the stamp.
class Struck extends Control:
	var hits := []
	var edge := Rect2()
	func _draw() -> void:
		if edge.has_area(): draw_rect(edge,RUBBER,false,2.4)
		for hit in hits: draw_char(hit.font,hit.at,hit.mark,hit.size,hit.ink)

var typed := Struck.new()
var stamp := Struck.new()
var view:SubViewport
var ground:Control
var _face:FontFile
var _dice := RandomNumberGenerator.new()
var _frames := 0

func fill_in(subject:String,narrative:String,shift) -> void:
	var closed:float = shift.time
	_dice.seed = hash(narrative)
	_face = FACE.duplicate()
	_face.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER
	var sheet := TextureRect.new()
	sheet.texture = BLANK
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.material = _material(STOCK)
	for pair in [["rest",PLACE.size],["page",_corners(PLACE)],["down",FOLDS],["limp",1.15]]:
		sheet.material.set_shader_parameter(pair[0],pair[1])
	_lay(sheet,PLACE)
	typed.material = _material(TYPE)
	_lay(typed,PLACE)
	stamp.material = _material(TYPE)
	stamp.material.set_shader_parameter("worn",1.)
	stamp.material.set_shader_parameter("creep",1.1)
	_lay(stamp,Rect2(PLACE.position+Vector2(676,173),Vector2(262,44)))
	stamp.pivot_offset = stamp.size*.5
	stamp.rotation = deg_to_rad(-2.6)
	var light := ColorRect.new()
	light.material = _material(LAMP)
	light.material.set_shader_parameter("field",_corners(PLACE))
	light.material.set_shader_parameter("page",_corners(PLACE))
	light.material.set_shader_parameter("steady",1.)
	_lay(light,PLACE)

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

static func _day(time:float) -> int:
	return 15 if time<MIDNIGHT else 16

## The lines of a report as the carriage breaks them.
static func rows(text:String) -> PackedStringArray:
	var found := PackedStringArray()
	for line in text.split("\n"):
		if line.strip_edges()=="": continue
		var row := ""
		for word in line.split(" ",false):
			if row!="" and row.length()+1+word.length()>COLUMNS:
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
	var blur := ColorRect.new()
	blur.material = ShaderMaterial.new()
	blur.material.shader = DEPTH
	blur.material.set_shader_parameter("page",_corners(PLACE))
	blur.material.set_shader_parameter("level",1.05)
	_lay(blur,Rect2(-2500,-1600,6400,4000))
	move_child(blur,1)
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

func _lay(node:Control,box:Rect2) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)
	node.position = box.position
	node.size = box.size

static func _corners(box:Rect2) -> Vector4:
	return Vector4(box.position.x,box.position.y,box.size.x,box.size.y)

static func _material(shader:Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("relief",RELIEF)
	return mat
