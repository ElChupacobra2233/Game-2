extends ShaderMaterial
## Small character ROM display. Only the glyph index texture is touched when the log changes.

const ROM := preload("res://desk/phosphor.png")
const PHOSPHOR := preload("res://desk/phosphor.gdshader")

var _last := ""
var _radio: bool
var _buffer: ImageTexture

func _init(is_radio := false) -> void:
	_radio = is_radio
	shader = PHOSPHOR
	set_shader_parameter("radio", is_radio)
	set_shader_parameter("glyphs", ROM)
	set_shader_parameter("phosphor", Color("ffac46") if is_radio else Color("64f79b"))

func write(value: String) -> void:
	if _last == value and _buffer != null:
		return
	_last = value
	var rows := value.to_upper().replace("•","/").replace("—","-").replace("’","'").split("\n")
	var w := 5 if _radio else 26
	var h := maxi(rows.size(), 1 if _radio else 9)
	for line in rows:
		w = maxi(w, line.length())
	var bytes := PackedByteArray()
	bytes.resize(w*h)
	bytes.fill(32)
	for j in rows.size():
		for i in rows[j].length():
			var code := rows[j].unicode_at(i)
			bytes[w*j+i] = code if code >= 32 and code < 127 else 32
	var image := Image.create_from_data(w,h,false,Image.FORMAT_R8,bytes)
	if _buffer == null or _buffer.get_size() != Vector2(w,h):
		_buffer = ImageTexture.create_from_image(image)
		set_shader_parameter("text", _buffer)
		set_shader_parameter("cells", Vector2(w,h))
	else:
		_buffer.update(image)
