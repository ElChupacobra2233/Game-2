extends ShaderMaterial
## Small character ROM display. The radios look up each character in the shader.
## The page of the terminal is printed once whenever it changes, with small
## copies of itself for whoever sees it from across the room.

const ROM := preload("res://desk/phosphor.png")
const PHOSPHOR := preload("res://desk/phosphor.gdshader")
const TUBE := preload("res://desk/tube.gdshader")
# The login page stood on the tube through its first ten years.
const CELL := Vector2i(12,18)
const OLD_PAGE := "BELLWETHER COUNTY\n\n--------------------------\n\n  UNIT      STATUS    TIME\n\n\nLOGIN:\nPASSWORD:"

var _last := ""
var _radio: bool
var _field_view := false
var _buffer: ImageTexture
static var _rom: Image

func _init(is_radio := false) -> void:
	_radio = is_radio
	shader = PHOSPHOR if is_radio else TUBE
	set_shader_parameter("radio", is_radio)
	if is_radio:
		set_shader_parameter("glyphs", ROM)
		set_shader_parameter("surface_marks",preload("res://desk/lacquer.png"))
	else:
		set_shader_parameter("touch",preload("res://desk/touch.png"))
		set_shader_parameter("before",preload("res://desk/tube_view.png"))
		set_shader_parameter("burnt",ImageTexture.create_from_image(_print(_page(OLD_PAGE.split("\n"),26,9))))
	set_shader_parameter("phosphor", Color("ffac46") if is_radio else Color("ed8c39"))

func write(value: String, field_view := false) -> void:
	if _last == value and _field_view == field_view and _buffer != null:
		return
	_last = value
	_field_view = field_view
	var rows := value.to_upper().replace("•","/").replace("—","-").replace("’","'").split("\n")
	var w := 5 if _radio else 26
	var h := maxi(rows.size(), 1 if _radio else 9)
	# A caller’s logged time stays visible along the lower lip of the glass
	# when the dispatcher leans over the paper. No synthetic clock values.
	var start := 0
	if _field_view and not _radio and rows.size()<=2:
		w = 18
		h = 6
		start = h-rows.size()
	for line in rows:
		w = maxi(w, line.length())
	var image := _page(rows,w,h,start)
	if not _radio: image = _print(image)
	if _buffer == null or _buffer.get_size() != Vector2(image.get_size()):
		_buffer = ImageTexture.create_from_image(image)
		set_shader_parameter("text" if _radio else "page", _buffer)
		set_shader_parameter("cells", Vector2(w,h))
	else:
		_buffer.update(image)

static func _page(rows: PackedStringArray, w: int, h: int, start := 0) -> Image:
	var bytes := PackedByteArray()
	bytes.resize(w*h)
	bytes.fill(32)
	for j in rows.size():
		for i in rows[j].length():
			var code := rows[j].unicode_at(i)
			bytes[w*(j+start)+i] = code if code >= 32 and code < 127 else 32
	return Image.create_from_data(w,h,false,Image.FORMAT_R8,bytes)

## A page of characters as the beam draws it.
static func _print(page: Image) -> Image:
	if _rom == null:
		_rom = ROM.get_image()
		_rom.convert(Image.FORMAT_R8)
		_rom.shrink_x2()
	var w := page.get_width()
	var codes := page.get_data()
	var sheet := Image.create_empty(w*CELL.x,page.get_height()*CELL.y,false,Image.FORMAT_R8)
	for i in codes.size():
		if codes[i] > 32:
			sheet.blit_rect(_rom,Rect2i(codes[i]%16*CELL.x,codes[i]/16*CELL.y,CELL.x,CELL.y),Vector2i(i%w,i/w)*CELL)
	sheet.generate_mipmaps()
	return sheet
