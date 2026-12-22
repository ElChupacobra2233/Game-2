extends Control
## The slip about a call that came while nobody was here: the county's pink
## form, filled in and held in the hand under whatever lamps the room has on.
##
## The blank comes from tools/duty/slip.py, which holds the same places.
const BLANK := preload("res://art/slip.png")
const TICKS := preload("res://art/slip_ticks.png")
const RELIEF := preload("res://ui/paper_relief.png")
const STOCK := preload("res://ui/paper.gdshader")
const LAMP := preload("res://ui/page_light.gdshader")
const WRITTEN := preload("res://ui/typed.gdshader")
const THUMB := preload("res://ui/thumb.gdshader")
const FINGERS := preload("res://ui/thumb.png")
const HAND := preload("res://ui/fonts/Caveat.ttf")
const PEN := Color("24408a")
const PLACE := Rect2(360,40,560,580)
const LEAN := -.8	# Degrees in the hand.
# Where the thumb lies on the left margin, and how large its picture is.
const HOLD := Vector2(38,452)
const TIP := Vector2(.7814,.1756)
const WIDE := 578.
const RISE := .24		# Seconds for it to come up into the light.
const TO := [112.,153.,194.,235.]
const LINES := 316.
const PITCH := 36.
const SPACING := -3	# Brings writing at 31 px onto rulings 36 px apart.
const SIGNED := 514.
const BOXES := ["telephoned","came","wants","returned","call","again"]
const TICK := Vector2(30,26.7)
## Most calls get the first box and the last one.
const FOR := {"door":["telephoned","wants"],"number":["returned","again"],"coat":["telephoned","call"]}

var film := 0.
var _lit:Array[ShaderMaterial] = []
var _paper := Control.new()
var _clock := 0.

## Which of the printed boxes somebody ticked.
static func ticked(id:String) -> Array:
	return FOR.get(id,["telephoned","again"])

func fill_in(data:Dictionary) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lay(_paper,PLACE,self)
	_paper.pivot_offset = PLACE.size*.5
	_paper.rotation_degrees = LEAN
	var whole := Rect2(Vector2.ZERO,PLACE.size)
	var corners := Vector4(PLACE.position.x,PLACE.position.y,PLACE.size.x,PLACE.size.y)
	var sheet := TextureRect.new()
	sheet.texture = BLANK
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.material = _of(STOCK)
	# It was folded once to go under the telephone. The form is small, so it
	# gets a small piece of the dents that a whole page has.
	for pair in [["rest",PLACE.size],["page",corners],["across",Vector3(.487,-9.,-9.)],["limp",1.2],["laid",Vector4(.17,.31,.60,.62)]]:
		sheet.material.set_shader_parameter(pair[0],pair[1])
	_lay(sheet,whole,_paper)

	var ink := _of(WRITTEN)
	ink.set_shader_parameter("creep",.35)
	ink.set_shader_parameter("dry",.46)
	var rows := ["Night desk",data.date,data.time,"Would not say"]
	for i in rows.size(): _write(rows[i],Rect2(84.+3.*(i%3),TO[i]-32.5,246,38),29,ink)
	_write("BW-02",Rect2(362,SIGNED-33.,164,38),31,ink)
	var words := _write(data.words,Rect2(40,281,486,PITCH*5.),31,ink)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	words.add_theme_constant_override("line_spacing",SPACING)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(data.words)
	for name_of in ticked(data.get("id","")):
		var at := BOXES.find(name_of)
		var mark := TextureRect.new()
		var piece := AtlasTexture.new()
		piece.atlas = TICKS
		piece.region = Rect2(72*dice.randi_range(0,3),0,72,64)
		mark.texture = piece
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.material = ink
		mark.self_modulate = PEN
		_lay(mark,Rect2(Vector2(349.,79.+26.*at)+Vector2(dice.randf_range(-1.,1.4),dice.randf_range(-1.4,1.)),TICK),_paper)

	var light := ColorRect.new()
	light.material = _of(LAMP)
	for part in ["field","page"]: light.material.set_shader_parameter(part,corners)
	_lay(light,whole,_paper)
	var thumb := ColorRect.new()
	thumb.material = _of(THUMB)
	var box := Rect2(HOLD-TIP*WIDE,Vector2.ONE*WIDE)
	thumb.material.set_shader_parameter("hand",FINGERS)
	thumb.material.set_shader_parameter("page",corners)
	thumb.material.set_shader_parameter("box",Vector4(box.position.x+PLACE.position.x,box.position.y+PLACE.position.y,WIDE,WIDE))
	_lay(thumb,box,_paper)
	_lit = [light.material,thumb.material]
	_process(0.)

## Whoever reads never sits quite still.
func _process(dt:float) -> void:
	_clock += dt
	position.y = 34.*pow(1.-minf(_clock/RISE,1.),2.)
	var breath := Vector2(.0030*sin(_clock*.61),.0042*sin(_clock*1.19))
	for mat in _lit:
		mat.set_shader_parameter("breath",breath)
		mat.set_shader_parameter("film",film)

func _write(words:String,box:Rect2,size_of:int,ink:ShaderMaterial) -> Label:
	var line := Label.new()
	line.text = words
	line.material = ink
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_theme_font_override("font",HAND)
	line.add_theme_font_size_override("font_size",size_of)
	line.add_theme_color_override("font_color",PEN)
	_lay(line,box,_paper)
	return line

static func _of(shader:Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("relief",RELIEF)
	return mat

static func _lay(node:Control,box:Rect2,parent:Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	node.position = box.position
	node.size = box.size
