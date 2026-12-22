extends Control
## The second sheet of the closing report. The county asks for the page from the
## desk, so it is stapled on: tonight's names as they were left. Beside it there
## is room for remarks, in type.
##
## The blank comes from tools/duty/report.py, which holds the same places.
const Entry := preload("res://duty/entry.gd")
const RELIEF := preload("res://ui/paper_relief.png")
const STOCK := preload("res://ui/paper.gdshader")
const LAMP := preload("res://ui/page_light.gdshader")
const TYPE := preload("res://ui/typed.gdshader")
const WAX := preload("res://duty/wax.gdshader")
const BLANK := "res://art/report_2.png"	# Only wanted at the end of a night.
const COLUMN := 468.	# Where a remark starts, and where the first one stands.
const REMARK := 144.
const COLUMNS := 30
const ROOM := 12	# Lines of type. Four remarks of three lines.
# The leaf in the pixels of the sheet. It sticks out a little to the left.
const LEAF := Rect2(-25,20,446,574)
const TURN := -.9	# Degrees.
const FIRST := 84.
const PITCH := 64.
const SIZE := 46
const NARROW := .80
const MARGIN := 27.
const PAPER := Color("dccba9")
const RULE := Color("b5a487")

var film := 0.
var names := []
var typed:Control
var leaf := Control.new()
var _sheet := TextureRect.new()
var _light := ColorRect.new()
var _page := Rect2()
var _lead := Control.new()
var _wax := Control.new()

func fill_in(rows:Array,remarks:Control,page:Rect2) -> void:
	names = rows.slice(-8).duplicate(true)
	typed = remarks
	_page = page
	size = page.size
	mouse_filter = MOUSE_FILTER_IGNORE
	_sheet.texture = load(BLANK)
	_sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paper(_sheet,1.15)
	_lay(self,_sheet,Rect2(Vector2.ZERO,size))
	typed.material = _material(TYPE)
	_lay(self,typed,Rect2(Vector2.ZERO,size))
	_lamp(self,_light,size)
	if names.is_empty(): return

	_lay(self,leaf,LEAF)
	leaf.pivot_offset = Vector2(LEAF.size.x*.4,0.)
	leaf.rotation_degrees = TURN
	var shade := Panel.new()
	var soft := StyleBoxFlat.new()
	soft.bg_color = Color.TRANSPARENT
	soft.draw_center = false
	soft.shadow_color = Color(.05,.03,.02,.36)
	soft.shadow_size = 9
	soft.shadow_offset = Vector2(-3.,4.)
	shade.add_theme_stylebox_override("panel",soft)
	_lay(leaf,shade,Rect2(Vector2(3,3),LEAF.size-Vector2(6,6)))
	var stock := TextureRect.new()
	stock.texture = _ruled()
	stock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paper(stock,.9)
	stock.material.set_shader_parameter("rest",LEAF.size)
	_lay(leaf,stock,Rect2(Vector2.ZERO,LEAF.size))
	_lead.material = _material(TYPE)
	_lead.material.set_shader_parameter("creep",.55)
	_lead.material.set_shader_parameter("dry",.55)
	_lead.draw.connect(func(): _each(_lead,func(row,points): Entry.write(_lead,row,points)))
	_lay(leaf,_lead,Rect2(Vector2.ZERO,LEAF.size))
	_wax.material = _material(WAX)
	_wax.draw.connect(func(): _each(_wax,func(row,points): Entry.cross(_wax,row,points,row.share)))
	_lay(leaf,_wax,Rect2(Vector2.ZERO,LEAF.size))
	var staple := Control.new()
	staple.draw.connect(_staple.bind(staple))
	_lay(leaf,staple,Rect2(Vector2.ZERO,LEAF.size))
	_lamp(leaf,ColorRect.new(),LEAF.size)
	moved(Vector2.ZERO)

## The lamp stays where it is when the sheet moves.
func moved(by:Vector2) -> void:
	var here := Rect2(_page.position+by,_page.size)
	_place(_light,here)
	_sheet.material.set_shader_parameter("page",_corners(here))
	if names.is_empty(): return
	var part := Rect2(here.position+LEAF.position,LEAF.size)
	_place(leaf.get_child(-1),part)
	leaf.get_child(1).material.set_shader_parameter("page",_corners(part))

## Every row a little off its rule, the same way each time it is read.
func _each(on:Control,mark:Callable) -> void:
	for i in names.size():
		var row:Dictionary = names[i]
		var points := Entry.fit(row,SIZE,(LEAF.size.x-2.*MARGIN)/NARROW)
		var place := Vector2(MARGIN+2.4*cos(2.32*i),FIRST+PITCH*i+1.1*sin(2.32*i))
		on.draw_set_transform_matrix(Transform2D(.006*sin(1.33*i-.41),Vector2(NARROW,1.),0.,place))
		mark.call(row,points)

func _staple(on:Control) -> void:
	on.draw_set_transform(Vector2(LEAF.size.x*.40,17.),deg_to_rad(4.),Vector2.ONE)
	on.draw_line(Vector2(1.,2.6),Vector2(35.,2.6),Color(.06,.04,.03,.5),3.2,true)
	on.draw_line(Vector2.ZERO,Vector2(34.,0.),Color("6f6b61"),3.4,true)
	on.draw_line(Vector2(1.,-.6),Vector2(33.,-.6),Color("d8d2c0"),1.2,true)
	for x in [0.,34.]: on.draw_circle(Vector2(x,.4),1.9,Color("3b3831"),true,-1.,true)

static func _ruled() -> ImageTexture:
	var deep := roundi(LEAF.size.y*2.)
	var image := Image.create_empty(4,deep,false,Image.FORMAT_RGB8)
	image.fill(PAPER)
	for i in 8:
		image.fill_rect(Rect2i(0,roundi((FIRST+9.+PITCH*i)*2.),4,2),RULE)
	return ImageTexture.create_from_image(image)

func _lamp(on:Control,light:ColorRect,wide:Vector2) -> void:
	light.material = _material(LAMP)
	light.material.set_shader_parameter("steady",1.)
	light.material.set_shader_parameter("film",film)
	_lay(on,light,Rect2(Vector2.ZERO,wide))

static func _place(light:ColorRect,box:Rect2) -> void:
	light.material.set_shader_parameter("field",_corners(box))
	light.material.set_shader_parameter("page",_corners(box))

func _paper(sheet:TextureRect,limp:float) -> void:
	sheet.material = _material(STOCK)
	sheet.material.set_shader_parameter("rest",_page.size)
	sheet.material.set_shader_parameter("limp",limp)

static func _lay(on:Control,node:Control,box:Rect2) -> void:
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
