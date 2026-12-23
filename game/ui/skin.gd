extends Control
## Shared typography, controls and focus handling at a 1280 × 720 design size.
signal command(id:String)
signal adjustment(id:String, value:float)
const BODY = preload("res://ui/fonts/Barlow-Medium.ttf")
const BOLD = preload("res://ui/fonts/Barlow-SemiBold.ttf")
const DISPLAY = preload("res://ui/fonts/BarlowCondensed-ExtraBold.ttf")
const MONO = preload("res://ui/fonts/IBMPlexMono-Medium.ttf")
const CREAM := Color("f4e9d3")
const RED := Color("ef493b")
const AMBER := Color("f1b76a")
const PALE := Color("b2bcb6")
const INK := Color("151e1f")
const PAPER := Color("e2d9bd")
const GREEN := Color("9cf5a7")
const DARK := Color("0e1515f8")
const WORD := 2	# Pixels that every space between two words gets on top.
var device := 0
var dead_zone := 0.16
var scroll_remainder := 0.
var first:Control
var actions := []
var active := ""
var dock := 0.0
var aside := 0.	# So much further to the right than the middle.
var use_top_margin := false

func _ready() -> void:
	# Ship a deterministic fallback for arrows and check marks even when a
	# clean desktop has no matching system fonts installed.
	for font in [BODY,BOLD,DISPLAY,preload("res://desk/DeskPencil.ttf")]:
		if font.fallbacks.is_empty(): font.fallbacks=[MONO]
	# Barlow is spaced for signs. At the size of a caption its words close up.
	for font in [BODY,BOLD]:
		font.set_extra_spacing(0,TextServer.SPACING_SPACE,WORD)
	size = Vector2(1280,720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(recenter)
	recenter()

func reserve(px:float,to_the_right:=0.) -> void:
	if is_equal_approx(px,dock) and is_equal_approx(to_the_right,aside): return
	dock = px
	aside = to_the_right
	recenter()

func stick_axis(axis:JoyAxis) -> float:
	# Reject drift on each axis before combining the two sticks for text.
	# Leave a continuous range for fine aiming even at the largest dead zone.
	var raw := Input.get_joy_axis(device,axis)
	return signf(raw)*maxf(0.,absf(raw)-dead_zone)/(1.-dead_zone)

func stick_scroll(target:ScrollContainer,amount:float) -> void:
	# ScrollContainer takes whole pixels. Keep fractional motion between
	# frames so small deliberate movements work at high refresh rates.
	if amount==0.:
		scroll_remainder=0.
		return
	scroll_remainder+=amount
	var pixels:=int(scroll_remainder)
	if pixels!=0:
		target.scroll_vertical+=pixels
		scroll_remainder-=pixels

func recenter() -> void:
	# Let printed sheets occupy spare space above the centred layout on
	# taller screens before reducing type size. Keep the same bottom edge
	# above speech. Camera-aligned panels keep their original origin.
	var frame := get_viewport_rect().size
	var top := (frame.y-size.y)*.5
	var rise := minf(dock,maxf(top,0.)) if use_top_margin else 0.
	scale = Vector2.ONE*(1.0-(dock-rise)/size.y)
	position = Vector2((frame.x-size.x*scale.x)*.5+aside,top-rise).round()

func clear() -> void:
	first = null
	actions = []
	scroll_remainder=0.
	for child in get_children():
		remove_child(child)
		child.queue_free()

func send(id:String) -> void:
	command.emit(id)

func place(node:Control, parent:Node, box:Rect2) -> void:
	parent.add_child(node)
	node.position = box.position
	node.size = box.size

func fill(parent:Node, rect:Rect2, color:Color) -> ColorRect:
	var tile := ColorRect.new()
	tile.color = color
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(tile,parent,rect)
	return tile

func shade(alpha:float = 0.65) -> void:
	fill(self,Rect2(-2500,-1600,6400,4000),Color(0.008,0.016,0.017,alpha))

func card(parent:Node, rect:Rect2, color:Color, radius:int=4, depth:int=22) -> Panel:
	var p := Panel.new()
	var style := flat(color,radius,0)
	style.shadow_color = Color(0,0,0,0.44)
	style.shadow_size = depth
	style.shadow_offset = Vector2(2,5)
	p.add_theme_stylebox_override("panel",style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(p,parent,rect)
	return p

func flat(color:Color, radius:int, margin:int=10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style

func picture(parent:Node, tex:Texture2D, rect:Rect2) -> TextureRect:
	var im := TextureRect.new()
	im.texture = tex
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(im,parent,rect)
	return im

func label(parent:Node, content:String, rect:Rect2, font_size:int=20, color:Color=CREAM, font:Font=BODY, align:HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT, wrap:bool=false) -> Label:
	var l := Label.new()
	l.size = rect.size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = align
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = content
	place(l,parent,rect)
	return l

func shadow(l:Control) -> void:
	l.add_theme_color_override("font_shadow_color",Color.BLACK)
	l.add_theme_constant_override("shadow_offset_x",1)
	l.add_theme_constant_override("shadow_offset_y",2)
	l.add_theme_constant_override("shadow_outline_size",4)

func button(parent:Node,id:String,caption:String,rect:Rect2,theme_id:String="dark",fs:int=19, centered:bool=false) -> Button:
	var b := Button.new()
	b.text = caption
	b.name = "Action"+str(actions.size())
	b.set_meta("command",id)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",fs)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fg := CREAM
	var bg := Color("273032")
	# White over the brighter indicator red falls below 4:1. Use a darker
	# enamel for type and a solid edge for focus, even under a parked mouse.
	var hot := Color("c33d2e")
	var text_hot := Color.WHITE
	var font:Font = BOLD
	match theme_id:
		"plain":
			bg = Color.TRANSPARENT
			hot = Color("ffffff12")
			text_hot = AMBER
		"lamp":
			# Beside the lit desk only the red telephone is red.
			bg = Color("1c2425")
			hot = Color("7a4a1e")
		"menu":
			bg = Color.TRANSPARENT
			hot = Color("b22c22")
			font = BOLD
		"primary":
			# Darker than what is chosen. Two bright red buttons side by side do
			# not tell whoever holds a controller which one they are on.
			bg = Color("74261e")
		"glass":
			font = MONO
			fg = Color("ffd390")
			bg = Color("361f0c99")
			hot = Color("ffbf73")
			text_hot = Color("27160a")
		"green":
			font = MONO
			fg = GREEN
			bg = Color("1a3629")
			hot = GREEN
			text_hot = INK
		"paper":
			bg = Color("cfc5ac")
			fg = INK
			hot = Color("913e32")
		"pencil":
			# Lettering on a page. A red pencil goes under what is chosen.
			bg = Color.TRANSPARENT
			fg = INK
			hot = Color.TRANSPARENT
			text_hot = Color("82201a")
		"leaf":
			# The same in ink, in a book that is ruled already.
			bg = Color.TRANSPARENT
			fg = INK
			hot = Color.TRANSPARENT
			text_hot = Color("7c1d17")
		"bare":
			# Lettering on the dark below a page. What is chosen is lit and ruled.
			bg = Color.TRANSPARENT
			hot = Color.TRANSPARENT
			text_hot = Color("ffcf87")
		"tab":
			# Letters pressed white into the tape of a divider.
			bg = Color.TRANSPARENT
			fg = Color("e2dac4")
			hot = Color.TRANSPARENT
			text_hot = Color("ffcf87")
		"key":
			font = MONO
			bg = Color("e5ddc6")
			fg = INK
			hot = Color("b84430")
		"amber":
			font = MONO
			bg = Color("3d3329")
			fg = AMBER
			hot = AMBER
			text_hot = INK
	b.add_theme_font_override("font",font)
	for state in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		var is_hot:bool = state not in ["normal","disabled"]
		var style := flat(hot if is_hot else bg,1 if theme_id in ["green","glass","menu"] else 3,4 if centered or theme_id=="leaf" else 13)
		if theme_id=="leaf":
			style.content_margin_top = 0.
			style.content_margin_bottom = 0.
		if theme_id == "key":
			style.border_width_bottom = 4
			style.border_color = Color("877e68")
		if theme_id in ["bare","tab"]:
			if is_hot:
				style.border_width_bottom = 2 if theme_id=="bare" else 3
				style.border_color = text_hot
				style.expand_margin_bottom = -3.
				style.set_corner_radius_all(0)
		elif state=="focus" and theme_id not in ["pencil","leaf"]:
			style.border_width_left=3
			style.border_color=text_hot
		b.add_theme_stylebox_override(state,style)
		b.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",text_hot if is_hot else fg)
	if theme_id=="bare": shadow(b)
	if theme_id in ["pencil","leaf"]: b.draw.connect(_ruled.bind(b,theme_id=="pencil"))
	b.pressed.connect(send.bind(id))
	b.mouse_entered.connect(func():
		if b.is_visible_in_tree() and not b.disabled:
			# A drifting pointer must not turn typed letters into game
			# shortcuts. A deliberate click still focuses the button.
			if active=="notes" and get_viewport().gui_get_focus_owner() is TextEdit: return
			b.grab_focus()
	)
	place(b,parent,rect)
	if not first:
		first = b
	actions.append(b)
	return b

## Whatever can be pressed on a written page has a thin pencil line under it, and
## a red one drawn twice when it is chosen.
func _ruled(b:Button,always:=true) -> void:
	var chosen := b.has_focus() or b.is_hovered()
	if not chosen and not always: return
	var points := b.get_theme_font_size("font_size")
	var font := b.get_theme_font("font")
	var wide := minf(font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x,b.size.x-8.)
	var left := (b.size.x-wide)*.5 if b.alignment==HORIZONTAL_ALIGNMENT_CENTER else b.get_theme_stylebox("normal").content_margin_left
	var hand := RandomNumberGenerator.new()
	hand.seed = hash(b.text)
	for pass_ in 2 if chosen else 1:
		var line := PackedVector2Array()
		var lead := PackedColorArray()
		var low := b.size.y*.5+font.get_height(points)*.5+hand.randf_range(-.5,1.)+pass_*1.6
		var lean := hand.randf_range(-1.2,1.2)
		var steps := maxi(6,roundi(wide/7.))
		for i in steps+1:
			var t := float(i)/steps
			line.append(Vector2(left-4.+(wide+9.)*(t if pass_==0 else 1.-t*.93),low+lean*(t-.5)+sin(t*PI)*.9+hand.randf_range(-.25,.25)))
			lead.append(Color(.62,.12,.08,hand.randf_range(.62,.95)) if chosen else Color(.15,.165,.18,hand.randf_range(.16,.42)))
		b.draw_polyline_colors(line,lead,2.4 if chosen else 1.2,true)

## A name on the page is boxed in with the desk's pencil. The four strokes belong
## to the word, so they stay put when it is drawn again.
static func boxed(b:Control,box:Rect2,words:String) -> void:
	var hand := RandomNumberGenerator.new()
	hand.seed = hash(words)
	var corners := [box.position+Vector2.ONE,box.position+Vector2(box.size.x-1.,1.),box.end-Vector2.ONE,box.position+Vector2(1.,box.size.y-1.)]
	for i in 4:
		var side:Vector2 = corners[(i+1)%4]-corners[i]
		var along := side.normalized()
		var from:Vector2 = corners[i]-along*hand.randf_range(0.,3.)+Vector2(hand.randf_range(-.7,.7),hand.randf_range(-.7,.7))
		var to:Vector2 = corners[i]+side+along*hand.randf_range(0.,4.)+Vector2(hand.randf_range(-.7,.7),hand.randf_range(-.7,.7))
		var bow := hand.randf_range(-.8,.8)
		var steps := maxi(4,roundi(from.distance_to(to)/8.))
		var points := PackedVector2Array()
		var lead := PackedColorArray()
		for k in steps+1:
			var t := float(k)/steps
			points.append(from.lerp(to,t)+along.orthogonal()*(sin(t*PI)*bow+hand.randf_range(-.16,.16)))
			lead.append(Color(.15,.165,.18,hand.randf_range(.5,.86)*minf(1.,.35+minf(t,1.-t)*7.)))
		b.draw_polyline_colors(points,lead,1.4,true)

func focus_first() -> void:
	if is_instance_valid(first) and first.is_visible_in_tree():
		first.grab_focus()

func scroll_stack(parent:Node,rect:Rect2,spacing:int=6) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.get_v_scroll_bar().custom_minimum_size.x = 7
	place(sc,parent,rect)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",spacing)
	sc.add_child(list)
	return list

func choice_list(parent:Node,options:Dictionary,rect:Rect2,style:String="dark",fs:int=18,height:int=46) -> void:
	var stack := scroll_stack(parent,rect)
	for id in options:
		var b := button(stack,"act|"+str(id),str(options[id]),Rect2(0,0,rect.size.x,height),style,fs)
		b.custom_minimum_size.y = height

func footer(text:String) -> Label:
	var l := label(self,text,Rect2(20,672,1240,32),15,CREAM,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	shadow(l)
	return l
