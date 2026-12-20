extends MeshInstance3D
## The actual journal lives in the save. This is the last eight lines on the desk.
const ROWS := 8
const PAGE := Vector2i(646,720)
const RULE := 86.
const PENCIL := preload("res://desk/DeskPencil.ttf")
const WASH := preload("res://desk/graphite.gdshader")
const REFRESH := .125
var _view: SubViewport
var _paper: Node2D
var _lines := TextParagraph.new()
var _hand := FontVariation.new()
var _input := ""
var _record: Variant
var _pending := false
var _cooldown := .0

func _ready() -> void:
	visible = false
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	# The atlas covers 560 × 760 on the yellow pad. Keep the pencil's
	# right margin clear. Two samples per source pixel preserve small ink.
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(.215*PAGE.x/1120.,.284*PAGE.y/1520.)
	mesh = sheet
	rotation.y = -.169
	var inset := Vector3((.5*PAGE.x+146.-560.)*.215/1120.,.0,(.5*PAGE.y+684.-760.)*.284/1520.)
	position = Vector3(.831,.76843,.266)+basis*inset
	_view = SubViewport.new()
	_view.size = PAGE
	_view.disable_3d = true
	_view.transparent_bg = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_paper = Node2D.new()
	_view.add_child(_paper)
	_paper.draw.connect(_write)
	var ink := ShaderMaterial.new()
	ink.shader = WASH
	ink.set_shader_parameter("letters",_view.get_texture())
	material_override = ink
	_hand.base_font = PENCIL
	_hand.fallbacks = [ThemeDB.fallback_font]
	_lines.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_lines.width = PAGE.x-42
	_lines.break_flags = TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE

func sync(text: String, record: Variant) -> void:
	# A loaded shift must not show writing from the previous save, even
	# for the fraction of a second normally used to group edits.
	if not is_same(record,_record):
		_record = record
		_cooldown = .0
	if text==_input:
		return
	_input = text
	_pending = true
	if text.is_empty() or _cooldown<=.0:
		_ink()

func advance(delta: float) -> void:
	if _cooldown>.0:
		_cooldown = maxf(.0,_cooldown-delta)
	if _pending and _cooldown<=.0:
		_ink()

func _ink() -> void:
	_pending = false
	_lines.clear()
	var part := _input.strip_edges().right(512).replace("\r\n","\n").replace("\r","\n")
	var paragraphs := part.rsplit("\n",true,ROWS)
	if paragraphs.size()>ROWS:
		paragraphs.remove_at(0)
	part = "\n".join(paragraphs).replace("\t","  ")
	visible = not part.is_empty()
	if visible:
		_lines.add_string(part,_hand,54)
		_cooldown = REFRESH
	_paper.queue_redraw()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _write() -> void:
	if not visible:
		return
	var start := maxi(0,_lines.get_line_count()-ROWS)
	for index in range(start,_lines.get_line_count()):
		var row := index-start
		var baseline := 78.+RULE*row+sin(row*2.32)*1.76
		var shift := 14.+4.*cos(2.32*row)
		# Scale tall fallback scripts and single unbreakable clusters so
		# their ink stays on the same rule and inside the pencil margin.
		var bounds := _lines.get_line_size(index)
		var fit := minf(1.,minf(92./maxf(bounds.y,1.),(PAGE.x-36.)/maxf(1.,bounds.x)))
		_paper.draw_set_transform(Vector2(shift,baseline),.0048*sin(row*1.33-.41),Vector2.ONE*fit)
		_lines.draw_line(_paper.get_canvas_item(),Vector2(.0,-_lines.get_line_ascent(index)),index,Color.WHITE)
