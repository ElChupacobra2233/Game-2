extends ShaderMaterial
## Small character ROM display. Only the glyph index texture is touched when the log changes.

const ROM := preload("res://desk/phosphor.png")
const PHOSPHOR := preload("res://desk/phosphor.gdshader")
const TUBE := preload("res://desk/tube.gdshader")
# The login page stood on the tube through its first ten years.
const OLD_PAGE := "BELLWETHER COUNTY\n\n--------------------------\n\n  UNIT      STATUS    TIME\n\n\nLOGIN:\nPASSWORD:"

var _last := ""
var _radio: bool
var _field_view := false
var _buffer: ImageTexture
var _written: ImageTexture

func _init(is_radio := false) -> void:
	_radio = is_radio
	shader = PHOSPHOR if is_radio else TUBE
	set_shader_parameter("radio", is_radio)
	set_shader_parameter("glyphs", ROM)
	if is_radio:
		set_shader_parameter("surface_marks",preload("res://desk/lacquer.png"))
	else:
		set_shader_parameter("touch",preload("res://desk/touch.png"))
		set_shader_parameter("before",preload("res://desk/tube_view.png"))
		set_shader_parameter("burnt",ImageTexture.create_from_image(_page(OLD_PAGE.split("\n"),26,9)))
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
	if _buffer == null or _buffer.get_size() != Vector2(w,h):
		_buffer = ImageTexture.create_from_image(image)
		set_shader_parameter("text", _buffer)
		set_shader_parameter("cells", Vector2(w,h))
		if not _radio:
			_written = ImageTexture.create_from_image(_spread(image))
			set_shader_parameter("halo",_written)
	else:
		_buffer.update(image)
		if not _radio: _written.update(_spread(image))

static func _page(rows: PackedStringArray, w: int, h: int, start := 0) -> Image:
	var bytes := PackedByteArray()
	bytes.resize(w*h)
	bytes.fill(32)
	for j in rows.size():
		for i in rows[j].length():
			var code := rows[j].unicode_at(i)
			bytes[w*(j+start)+i] = code if code >= 32 and code < 127 else 32
	return Image.create_from_data(w,h,false,Image.FORMAT_R8,bytes)

## The light that the glass spreads round what is written, a cell to a dot.
static func _spread(page: Image) -> Image:
	var w := page.get_width()
	var h := page.get_height()
	var bytes := page.get_data()
	var lit := PackedFloat32Array()
	lit.resize(w*h)
	for i in bytes.size(): lit[i] = 0. if bytes[i]<=32 else (.35 if bytes[i] in [45,46,58] else 1.)
	for pass_down in [false,true]:
		var from := lit.duplicate()
		for y in h:
			for x in w:
				var sum := 0.
				for k in range(-2,3):
					var at := Vector2i(x,y+k) if pass_down else Vector2i(x+k,y)
					if at.x<0 or at.y<0 or at.x>=w or at.y>=h: continue
					sum += from[at.y*w+at.x]*([.40,.24,.06] if not pass_down else [.62,.18,.01])[absi(k)]
				lit[y*w+x] = sum
	for i in bytes.size(): bytes[i] = clampi(roundi(lit[i]*255.),0,255)
	return Image.create_from_data(w,h,false,Image.FORMAT_R8,bytes)
