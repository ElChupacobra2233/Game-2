extends Control
## One of tonight's names on the page of the shift log. An open one takes the
## red pencil: the line goes on for as long as the button is held, and stays
## where the hand stopped.
signal drawn(id:String,share:float)
signal moving(speed:float)	# Of the hand, 1 at its usual pace.
signal approached	# Pointed at, pointed away from, or done.

const Entry := preload("res://duty/entry.gd")
const TYPE := preload("res://ui/typed.gdshader")
const WAX := preload("res://duty/wax.gdshader")
const RELIEF := preload("res://ui/paper_relief.png")
const INK := Color("151e1f")
const SHORT := .85	# Seconds for the shortest name and the longest.
const LONG := 1.25
const LETTERS := 14.	# Sizes of the writing.

var row := {}
var size_of := 28
var font:Font = Entry.HAND
var plain := false
var holds := true	# Off for whoever presses once to start and once to stop.
var latched := false
var hovered := false
var held := false
var _for := 0.	# How long the hand has been going.
var _lead := Control.new()
var _wax := Control.new()

func write(name_row:Dictionary,points:int,wide:float,flat:bool,body:Font) -> void:
	row = name_row
	plain = flat
	if plain: font = body
	size_of = Entry.fit(row,roundi(points*(1.15 if plain else 1.55)),wide-8.,font)
	custom_minimum_size = Vector2(wide,roundf(points*1.45+14.))
	size = custom_minimum_size
	set_meta("entry","name|"+str(row.id))
	focus_mode = FOCUS_ALL if open() else FOCUS_NONE
	mouse_filter = MOUSE_FILTER_STOP if open() else MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if open() else CURSOR_ARROW
	for layer:Control in [_lead,_wax]:
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		layer.position = Vector2(4.,roundf(size.y*.5+size_of*.26))
		add_child(layer)
		if plain: continue
		layer.material = ShaderMaterial.new()
		layer.material.shader = TYPE if layer==_lead else WAX
		layer.material.set_shader_parameter("relief",RELIEF)
	if not plain:
		_lead.material.set_shader_parameter("creep",.55)
		_lead.material.set_shader_parameter("dry",.55)
	_lead.draw.connect(func(): Entry.write(_lead,row,size_of,INK if plain else Entry.LEAD,font))
	_wax.draw.connect(_line)

## In the open log a name stands on a ruling between the entries, which are as
## tall as this and have their baseline so far down.
func lay(tall:float,baseline:float,lead:ShaderMaterial,wax:ShaderMaterial) -> void:
	size_of = Entry.fit(row,floori(tall/1.2),custom_minimum_size.x-8.,font)
	custom_minimum_size.y = tall
	size = custom_minimum_size
	material = lead
	_lead.material = lead
	_wax.material = wax
	for layer:Control in [_lead,_wax]: layer.position.y = roundf(baseline)

func open() -> bool:
	return row.fate=="lost" and row.share<1.

func _line() -> void:
	if plain: Entry.straight(_wax,row,size_of,row.share,Color("8a1f17"),font)
	else: Entry.cross(_wax,row,size_of,row.share,font)

func _draw() -> void:
	if not has_focus() or (not open() and not held): return
	var box := Rect2(0.,1.,size.x-2.,size.y-2.)
	if plain:
		draw_rect(box,INK,false,2.)
	else:
		draw_rect(box,Color("fff8df5c"))
		preload("res://ui/skin.gd").boxed(self,box,str(row.id))

func _ready() -> void:
	mouse_entered.connect(_near.bind(true))
	mouse_exited.connect(_near.bind(false))
	focus_entered.connect(_seen)
	focus_exited.connect(_left)

func _near(here:bool) -> void:
	hovered = here and open()
	if hovered and not get_viewport().gui_get_focus_owner() is TextEdit: grab_focus()
	approached.emit()

func _seen() -> void:
	queue_redraw()
	approached.emit()

func _left() -> void:
	stop()
	if not open(): focus_mode = FOCUS_NONE
	_seen()

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_EXIT_TREE]: stop()

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed: grab_focus()
		_button(event.pressed)
		accept_event()

## Keys and the controller come through the page. True once they are used up.
func take(event:InputEvent,use:int) -> bool:
	var ours := false
	if event is InputEventJoypadButton: ours = event.button_index==JOY_BUTTON_A
	elif event is InputEventKey:
		ours = event.keycode in [KEY_ENTER,KEY_KP_ENTER] or preload("res://controls.gd").physical(event)==use
	if not ours: return false
	if event.is_echo(): return true
	if not event.is_pressed() and not held: return false
	_button(event.is_pressed())
	return true

func _button(down:bool) -> void:
	if holds:
		if down: _start()
		else: stop()
	elif down:
		if held: stop()
		else: _start()

func _start() -> void:
	if held or not open(): return
	held = true
	_for = 0.
	queue_redraw()

func stop() -> void:
	if not held: return
	held = false
	moving.emit(0.)
	drawn.emit(str(row.id),row.share)

func _process(dt:float) -> void:
	if not held: return
	_for += dt
	var at := Entry.places(row,size_of,font)
	var takes := lerpf(SHORT,LONG,clampf((at.y-at.x)/(LETTERS*size_of),0.,1.))
	# It gathers way, and the tooth of the paper holds it back here and there.
	var speed := .45+1.1*minf(_for/takes,1.)
	speed *= 1.+.20*sin(row.share*31.+1.)+.12*sin(row.share*83.)
	row.share = minf(1.,row.share+dt*speed/takes)
	_wax.queue_redraw()
	drawn.emit(str(row.id),row.share)
	if row.share<1.:
		moving.emit(speed)
		return
	stop()
	mouse_default_cursor_shape = CURSOR_ARROW
	hovered = false
	queue_redraw()
	approached.emit()
