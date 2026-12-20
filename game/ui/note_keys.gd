extends Control
## A controller-operated key tray in the right half of the journal. The real
## TextEdit keeps its selection, caret, undo history and physical keyboard.
signal finished(return_to_button:bool)

const LIMIT := 8000
const Prints := preload("res://ui/skin.gd")
const LETTERS := ["1234567890","QWERTYUIOP","ASDFGHJKL:","ZXCVBNM,./","-+?!'&#()@"]
const WIDE := ["Aa","Space","Erase","Return","Done"]
const DIRECTIONS := {
	JOY_BUTTON_DPAD_RIGHT:Vector2i.RIGHT, JOY_BUTTON_DPAD_LEFT:Vector2i.LEFT,
	JOY_BUTTON_DPAD_UP:Vector2i.UP, JOY_BUTTON_DPAD_DOWN:Vector2i.DOWN,
}
const INTERVAL := .108
const DELAY := .35
const KEY_LIGHT := Color("fff5d52d")
const KEY_BASE := Color("2f170016")
const FRAME := Rect2(550,21,478,460)
const HINT := "D-pad / L  Choose    A  Type    X  Erase    Y  Space    R  Move cursor    LB / RB  Size    B / Esc  Done"

var editor:TextEdit
var cursor := Vector2i.ZERO
var lower := false
var _held := Vector2i.ZERO
var _caret_held := false
var _remaining := 0.
var _repeat_button := -1
var _flash := 0.
var _pressed := ""
var _shell:StyleBoxFlat
var _rim:StyleBoxFlat
var _caps:Array[StyleBoxFlat] = []

func _ready() -> void:
	name="NoteKeys"
	position=FRAME.position
	size=FRAME.size
	mouse_filter=Control.MOUSE_FILTER_STOP
	_rim=_finish("171b18","0a0e0e")
	_rim.set_corner_radius_all(13)
	_rim.shadow_size=13
	_rim.shadow_offset=Vector2(3,10)
	_rim.shadow_color=Color("26190563")
	_shell=_finish("3b4340","232825")
	_shell.shadow_size=5
	_shell.shadow_offset=Vector2(1,5)
	_shell.shadow_color=Color("100f0ca5")
	_shell.set_corner_radius_all(10)
	_caps=[_finish("e8dfc6","908774"), _finish("d4c5a5","887458"),
		_finish("c5d0c3","74847b"), _finish("a23225","631a13"), _finish("85291f","501912")]

func _finish(face:String,edge:String) -> StyleBoxFlat:
	var cap:=StyleBoxFlat.new()
	cap.bg_color=Color(face)
	cap.border_color=Color(edge)
	cap.border_width_bottom=4
	cap.set_corner_radius_all(4)
	return cap

func open(field:TextEdit, saved:Dictionary={}) -> void:
	editor=field
	var key:Variant=saved.get("key")
	if key is Vector2i: cursor=key.clamp(Vector2i.ZERO,Vector2i(9,5))
	if saved.get("lower") is bool: lower=saved.lower
	_held=Vector2i.ZERO
	_repeat_button=-1
	_flash=0.
	show()
	editor.grab_focus()
	queue_redraw()

func bookmark() -> Dictionary:
	return {"key":cursor,"lower":lower}

func _done(return_to_button:bool) -> void:
	hide()
	finished.emit(return_to_button)

func _rect(col:int,row:int) -> Rect2:
	var wide:=row==5
	return Rect2(16+col*45,73+row*52,86 if wide else 41,47)

func _letter(col:int,row:int) -> String:
	if row==5: return WIDE[col/2]
	var glyph:String=LETTERS[row][col]
	return glyph.to_lower() if lower else glyph

# Draw the moulded case in journal coordinates, preserving crisp key legends
# and exact hit areas as the book moves to make room for captions.
func _shade(rect:Rect2,top:Color,bottom:Color) -> void:
	var a:=rect.position
	var b:=rect.end
	draw_polygon(PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]),PackedColorArray([top,top,bottom,bottom]))

func _case() -> void:
	draw_style_box(_rim,Rect2(Vector2.ZERO,size))
	draw_style_box(_shell,Rect2(3,2,size.x-6,size.y-7))
	_shade(Rect2(6,5,466,442),Color("f8ecd71f"),Color("110f0b20"))
	draw_line(Vector2(12,3),Vector2(465,3),Color("fff0cf73"),2.)
	# Raised retaining lips and a couple of marks in the old finish.
	for x in [7.,468.]:
		draw_rect(Rect2(x,66,3,324),Color("232c26"))
		draw_line(Vector2(x+1.,67),Vector2(x+1.,388),Color("e7e6ca63"))
	draw_line(Vector2(8,210),Vector2(8,223),Color("f7e1b8a9"))
	draw_line(Vector2(469,356),Vector2(469,375),Color("eadfbd93"))
	draw_line(Vector2(48,4),Vector2(72,4),Color("fcefd799"))
	# Recessed readout with a dark lip and a weak reflected strip.
	draw_rect(Rect2(14,13,450,46),Color("8d9181"))
	draw_rect(Rect2(13,12,450,46),Color("181a17"))
	_shade(Rect2(16,16,446,41),Color("131c1a"),Color("29342e"))
	_shade(Rect2(16,17,446,12),Color("dce9d51a"),Color("dce9d504"))
	draw_rect(Rect2(13,70,452,318),Color("1c201dc9"))
	draw_line(Vector2(14,389),Vector2(464,389),Color("b9bfa758"))
	for center in [Vector2(25,424),Vector2(453,424)]:
		draw_circle(center+Vector2(0,1),5.,Color("ffffff45"),true,-1.,true)
		draw_circle(center,5.,Color("1c211f"),true,-1.,true)
		draw_circle(center,3.5,Color("676b60"),true,-1.,true)
		var slot:=Vector2(3,1 if center.x<100 else -2)
		draw_line(center-slot,center+slot,Color("252825"),1.4,true)

func _draw() -> void:
	if not editor: return
	_case()
	draw_string(Prints.MONO,Vector2(28,42),"NIGHT DESK",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Prints.CREAM)
	var used:=editor.text.length()
	var count:="FULL    /    ERASE" if used>=LIMIT else "%d / %d"%[used,LIMIT]
	draw_string(Prints.MONO,Vector2(198,42),count,HORIZONTAL_ALIGNMENT_RIGHT,249,18,Prints.AMBER)
	for row in 6:
		for col in range(0,10,2 if row==5 else 1):
			var key:=_rect(col,row)
			var current:=row==cursor.y and col==cursor.x-(cursor.x%2 if row==5 else 0)
			var style:=0 if row in [1,2,3] else (2 if row==5 else 1)
			var glyph:=_letter(col,row)
			if current:
				draw_rect(key.grow(2.),Color("fff9dd"),false,2.)
				style=3
			if _flash>0. and glyph==_pressed:
				style=4
				key.position.y+=2.
				key.size.y-=2.
			draw_style_box(_caps[style],key)
			_shade(key.grow_individual(-2,-2,-2,-5),KEY_LIGHT,KEY_BASE)
			var sheen:=Color("fffff0a4")
			draw_line(key.position+Vector2(4.,1.),key.position+Vector2(key.size.x-4.,1.),sheen,1.5)
			draw_line(key.position+Vector2(1.,4.),key.end-Vector2(key.size.x-1.,7.),Color("fff5d878"),1.5)
			draw_line(key.position+Vector2(key.size.x-2.,4.),key.end-Vector2(2.,7.),Color("43280945"),2.)
			draw_line(key.end-Vector2(key.size.x-3.,5.),key.end-Vector2(3.,5.),Color("4328094b"),2.)
			if row==2 and col in [3,6]:
				# Worn index ridges on F and J.
				var ridge:=key.end-Vector2(25.,10.)
				draw_line(ridge,ridge+Vector2(9.,0.),Color("3d2c1e6a"),1.5)
				draw_line(ridge-Vector2(0.,1.),ridge+Vector2(9.,-1.),sheen)
			var wide:=row==5
			var font:Font=Prints.BOLD if wide else Prints.MONO
			var baseline:=27. if wide else 29.
			draw_string(font,key.position+Vector2(0,baseline),glyph,HORIZONTAL_ALIGNMENT_CENTER,key.size.x,18 if wide else 22,Color.WHITE if style>=3 else Prints.INK)
	draw_line(Vector2(15,396),Vector2(463,396),Color("232926"),2.)
	draw_string(Prints.MONO,Vector2(19,430),"X  Erase     Y  Space     B  Done",HORIZONTAL_ALIGNMENT_CENTER,440,18,Prints.CREAM)

func _press(key:String) -> void:
	_pressed=key
	_flash=.11
	queue_redraw()
	match key:
		"Done": _done(true)
		"Aa": lower=not lower
		"Erase": editor.backspace()
		_:
			if editor.text.length()>=LIMIT and not editor.has_selection(): return
			var entry: String={"Space":" ","Return":"\n"}.get(key,key)
			editor.insert_text_at_caret(entry)

func _move(dir:Vector2i) -> void:
	cursor.y=posmod(cursor.y+dir.y,6)
	cursor.x=posmod(cursor.x+dir.x*(2 if cursor.y==5 else 1),10)
	_flash=0.
	queue_redraw()

func _caret(dir:Vector2i) -> void:
	editor.deselect()
	var line:=editor.get_caret_line()
	var col:=editor.get_caret_column()
	if dir.y!=0:
		# Use the editor’s preferred x while crossing soft wraps. A long
		# address should remain reachable even at the largest print size.
		var wrap:=editor.get_caret_wrap_index()+dir.y
		if wrap<0:
			if line==0:return
			line-=1
			wrap=editor.get_line_wrap_count(line)
		elif wrap>editor.get_line_wrap_count(line):
			if line+1==editor.get_line_count():return
			line+=1
			wrap=0
		editor.set_caret_line(line,true,true,wrap)
	elif dir.x<0:
		if col>0:
			editor.set_caret_column(editor.get_previous_composite_character_column(line,col))
		elif line>0:
			editor.set_caret_line(line-1)
			editor.set_caret_column(editor.get_line(line-1).length())
	elif col<editor.get_line(line).length():
		editor.set_caret_column(editor.get_next_composite_character_column(line,col))
	elif line+1<editor.get_line_count():
		editor.set_caret_line(line+1)
		editor.set_caret_column(0)

func _gui_input(event:InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT): return
	accept_event()
	for row in 6:
		for col in range(0,10,2 if row==5 else 1):
			if _rect(col,row).has_point(event.position):
				editor.grab_focus()
				cursor=Vector2i(col,row)
				_press(_letter(col,row))
				return

func handle(event:InputEvent) -> bool:
	if event is InputEventJoypadMotion: return true
	if event is InputEventMouseButton:
		if event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			_done(true)
			return true
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not get_global_rect().has_point(event.position):
			_done(false)
		return false
	if event is InputEventKey and event.pressed:
		# A real key takes over immediately. Forward its very first letter.
		var escape:bool=event.keycode==KEY_ESCAPE or event.physical_keycode==KEY_ESCAPE
		_done(escape)
		return escape
	if not event is InputEventJoypadButton: return false
	var code:int=event.button_index
	if not event.pressed:
		if code==_repeat_button: _repeat_button=-1
		return code in DIRECTIONS or code in [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_X,JOY_BUTTON_Y]
	if code in DIRECTIONS or code==JOY_BUTTON_X:
		if code==JOY_BUTTON_X: _press("Erase")
		else: _move(DIRECTIONS[code])
		_repeat_button=code
		_remaining=DELAY
	elif code==JOY_BUTTON_A: _press(_letter(cursor.x,cursor.y))
	elif code==JOY_BUTTON_B: _done(true)
	elif code==JOY_BUTTON_Y: _press("Space")
	else: return false
	return true

func advance(dt:float,device:int,threshold:float) -> void:
	if _flash>0.:
		_flash-=dt
		if _flash<=0.: queue_redraw()
	if not editor.has_focus(): return
	_remaining-=dt
	if _repeat_button>=0:
		if not Input.is_joy_button_pressed(device,_repeat_button):
			_repeat_button=-1
		elif _remaining<=0.:
			if _repeat_button==JOY_BUTTON_X: _press("Erase")
			else: _move(DIRECTIONS[_repeat_button])
			_remaining=INTERVAL
		return
	for caret in [false,true]:
		var x:=Input.get_joy_axis(device,JOY_AXIS_RIGHT_X if caret else JOY_AXIS_LEFT_X)
		var y:=Input.get_joy_axis(device,JOY_AXIS_RIGHT_Y if caret else JOY_AXIS_LEFT_Y)
		if maxf(absf(x),absf(y))<maxf(.45,threshold): continue
		var dir:=Vector2i(int(signf(x)),0) if absf(x)>=absf(y) else Vector2i(0,int(signf(y)))
		var first:bool=dir!=_held or caret!=_caret_held
		if first or _remaining<=0.:
			if caret: _caret(dir)
			else: _move(dir)
			_held=dir
			_caret_held=caret
			_remaining=DELAY if first else INTERVAL
		return
	_held=Vector2i.ZERO
