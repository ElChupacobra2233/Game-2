extends Control
## Work directly on the desk copy of the county survey. Only the close
## camera, moving pencil and bus drag are temporary. All navigation uses
## the road index coordinates shared by the wall plate and dispatch log.
signal pin_at(uv:Vector2)
signal request_page(id:String)
signal close_requested
signal cue(id:String)

const Survey=preload("res://art/desk_map.gd")
const Styles=preload("res://ui/skin.gd")
const Keys=preload("res://controls.gd")
const EYE:=Vector3(-.332,1.40,.956)
const ANGLES:=Vector3(-.688,-.039,0)
const ANGLE:=32.
const NEUTRAL:=Vector2(.41,.59)
const DRAW_TIME:=.51
const INVALID:=Vector2(-10.,-10.)
const COMMANDS:=["mark","bus","zoom","map","crossings","text","close"]
const WIDTHS:=[139,158,171,162,146,109,99]

var camera:Camera3D
var survey:Survey
var writer:Callable
var field:Dictionary
var settings:Dictionary
var old_view:Transform3D
var old_fov:float
var use_pad:=false
var cursor:=NEUTRAL
var zoom:=1.
var held:=false
var dragging:=false
var over_chart:=true
var stroke_at:=INVALID
var stroke_time:=.0
var stick:=Vector2.ZERO
var wheel:=.0
var keys:Dictionary={}
var hotspots:Array[Rect2]=[]
var hover:=-1
var hint_time:=.0
var snap_offset:=Vector2.ZERO

func _ready() -> void:
	name="SurveyView"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_arrange)
	_arrange()
	hide()

func _arrange() -> void:
	hotspots.clear()
	var left:=(size.x-984.)*.5
	for width in WIDTHS:
		hotspots.append(Rect2(left,11,width,42))
		left+=width
	queue_redraw()

func enter(cam:Camera3D,sheet:Node3D,write:Callable=Callable(),items:Dictionary={},pad:bool=false,prefs:Dictionary={}) -> void:
	if visible and camera: leave()
	camera=cam
	survey=sheet as Survey
	writer=write
	settings=prefs
	if not items.get("field") is Dictionary: items.field={}
	field=items.field
	old_view=cam.transform
	old_fov=cam.fov
	use_pad=pad
	cursor=Survey.coord(field.get("cursor"),NEUTRAL)
	survey.place_bus(Survey.coord(field.get("bus"),Survey.DEFAULT_BUS))
	var level:Variant=field.get("zoom",1.)
	zoom=clampf(level,1.,1.6) if typeof(level) in [TYPE_FLOAT,TYPE_INT] and is_finite(level) else 1.
	keys.clear()
	stick=Vector2.ZERO
	wheel=.0
	snap_offset=Vector2.ZERO
	held=false
	dragging=false
	over_chart=true
	hover=-1
	hint_time=6. if settings.get("guide",true) else .0
	_apply_camera()
	_store()
	show()
	_hand(.0)
	queue_redraw()

func _store() -> void:
	field.cursor=[cursor.x,cursor.y]
	field.bus=[survey.bus_at.x,survey.bus_at.y]
	field.zoom=zoom

func _apply_camera() -> void:
	camera.global_position=EYE
	camera.global_rotation=ANGLES
	camera.fov=ANGLE/zoom
	# At close zoom the view follows the index, keeping its edges reachable.
	# Native scale keeps the original optical axis exactly.
	if zoom>1.:
		var looking:=camera.global_transform.looking_at(survey.to_global(survey.point(cursor)),Vector3.UP)
		camera.global_basis=camera.global_basis.slerp(looking.basis,smoothstep(1.,1.76,zoom)*.79)

func leave() -> void:
	if not camera: return
	if held: survey.place_bus(survey.bus_at)
	_stop_drawing()
	survey.shadow(false)
	if writer.is_valid(): writer.call(Vector3.ZERO,false,false)
	_store()
	camera.transform=old_view
	camera.fov=old_fov
	camera=null
	survey=null
	writer=Callable()
	keys.clear()
	held=false
	dragging=false
	hide()

func _stop_drawing() -> void:
	survey.finish_stroke()
	stroke_at=INVALID
	stroke_time=.0

func _hand(dt:float) -> void:
	var down:=stroke_at!=INVALID
	var active:=bool(settings.get("hands",true)) and writer.is_valid() and not held and (down or over_chart)
	var tip:=survey.to_global(survey.point(cursor))
	if down:
		stroke_time+=dt
		tip=survey.stroke(stroke_at,stroke_time/DRAW_TIME)
		if stroke_time>=DRAW_TIME: _stop_drawing()
	# Keep the point clear of the model when the pointer is over the bus.
	if not down and not held and (tip-survey.bus.global_position).length()<.031:
		active=false
	survey.shadow(active,tip+Vector3.UP*(.0 if down else .013))
	if writer.is_valid(): writer.call(tip,down,active)

func project(uv:Vector2) -> Vector2:
	return camera.unproject_position(survey.to_global(survey.point(uv)))

func locate(screen:Vector2) -> Vector2:
	# Start at desk height then intersect the projected, piecewise-linear
	# triangles. No physics queries from the input callback. Deterministic
	# at arbitrary viewport scale including non-16:9 windows and zoom.
	var ray:=camera.project_ray_normal(screen)
	if ray.y>=-.01: return INVALID
	var eye:=camera.project_ray_origin(screen)
	var p:=survey.to_local(eye+ray*((survey.global_position.y+.007-eye.y)/ray.y))
	var flat:=Vector2(.5+p.x/survey.width,.5+p.z/survey.depth)
	var uv:=(flat*Survey.FIELD_DOTS-Survey.INDEX_DOTS.position)/Survey.INDEX_DOTS.size
	if not Rect2(-.075,-.15,1.15,1.3).has_point(uv): return INVALID
	for i in 9:
		var here:=project(uv)
		var offset:=screen-here
		if offset.length_squared()<.04: break
		var east:=project(uv+Vector2(.001,0))-here
		var south:=project(uv+Vector2(0,.001))-here
		var det:=east.cross(south)
		if absf(det)<.00015: return INVALID
		uv+=Vector2(offset.cross(south),east.cross(offset))*.001/det
	uv=uv.clamp(Vector2.ZERO,Vector2.ONE)
	if (project(uv)-screen).length_squared()>5.: return INVALID
	return uv

func _move(uv:Vector2) -> void:
	if uv==INVALID: return
	over_chart=true
	cursor=Survey.bus_coord(uv) if held else uv.clamp(Vector2.ZERO,Vector2.ONE)
	if held: survey.place_bus(cursor,true)
	_store()
	queue_redraw()

func _toggle_bus() -> void:
	_stop_drawing()
	held=not held
	dragging=false
	snap_offset=Vector2.ZERO
	if held: _move(survey.bus_at)
	else: survey.place_bus(cursor)
	_store()
	hint_time=4. if settings.get("guide",true) else .0
	cue.emit("click")
	_hand(.0)
	queue_redraw()

func _zoom(amount:float) -> void:
	zoom=clampf(zoom+amount,1.,1.6)
	_store()
	_apply_camera()
	queue_redraw()

func _mark() -> void:
	if held:
		_toggle_bus()
		return
	_stop_drawing()
	var before:=survey.marks.size()
	pin_at.emit(cursor)
	if not camera: return
	if survey.marks.size()>before and settings.get("sway",1.)>0.:
		stroke_at=cursor
		_hand(.0)
	queue_redraw()

func _command(id:String) -> void:
	match id:
		"close": close_requested.emit()
		"map","crossings","text": request_page.emit(id)
		"bus": _toggle_bus()
		"mark": _mark()
		"zoom": _zoom(.2 if zoom<1.59 else -.6)

func _bar_active() -> bool:
	return settings.get("guide",true) and (settings.get("stay",false) or held or hint_time>.0)

func _hit_bar(screen:Vector2) -> int:
	if not _bar_active(): return -1
	for i in hotspots.size():
		if hotspots[i].has_point(screen): return i
	return -1

func _mouse(event:InputEventMouse) -> bool:
	var screen:=event.position
	var over_bus:=false
	if not held:
		var bus_center:=camera.unproject_position(survey.bus.to_global(Vector3(0,.013,0)))
		var size_x:=project(survey.bus_at+Vector2(.091,0)).distance_to(project(survey.bus_at))
		var delta:=(screen-bus_center).rotated(.26)
		over_bus=absf(delta.x)<size_x and absf(delta.y)<size_x*.51
	if event is InputEventMouseMotion:
		if event.relative.length_squared()<.01: return true
		if screen.y<62. and settings.get("guide",true): hint_time=4.
		hover=_hit_bar(screen)
		var uv:=locate(screen+snap_offset)
		over_chart=uv!=INVALID and hover==-1 and not over_bus
		if over_chart: _move(uv)
		queue_redraw()
		return true
	if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		if dragging:
			_move(locate(screen+snap_offset))
			_toggle_bus()
		return true
	if not event.pressed: return false
	match event.button_index:
		MOUSE_BUTTON_RIGHT: close_requested.emit()
		MOUSE_BUTTON_WHEEL_UP: _zoom(.15)
		MOUSE_BUTTON_WHEEL_DOWN: _zoom(-.15)
		MOUSE_BUTTON_LEFT:
			var button:=_hit_bar(screen)
			if button>=0:
				_command(COMMANDS[button])
			elif over_bus:
				_toggle_bus()
				dragging=true
				snap_offset=project(survey.bus_at)-screen
			else:
				var uv:=locate(screen)
				if uv!=INVALID:
					_move(uv)
					_mark()
				elif settings.get("guide",true): hint_time=4.
		_: return false
	return true

func _interact_key() -> int:
	return settings.get("keys_map",{}).get("use",KEY_E)

func handle(event:InputEvent) -> bool:
	if not camera: return false
	if event is InputEventMouse:
		if event is InputEventMouseButton or event.relative.length_squared()>1.: use_pad=false
		return _mouse(event)
	if event is InputEventJoypadMotion:
		if absf(event.axis_value)>.32: use_pad=true
		match event.axis:
			JOY_AXIS_LEFT_X: stick.x=event.axis_value
			JOY_AXIS_LEFT_Y: stick.y=event.axis_value
			JOY_AXIS_RIGHT_Y: wheel=event.axis_value
			_: return false
		queue_redraw()
		return true
	var key:=KEY_NONE
	var pad:=-1
	if event is InputEventKey:
		key=Keys.physical(event)
		use_pad=false
		if key==_interact_key():
			if event.pressed and not event.is_echo(): _command("mark")
			return true
		if key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_A,KEY_D,KEY_W,KEY_S]:
			keys[key]=event.pressed
			return true
	elif event is InputEventJoypadButton:
		pad=event.button_index
		use_pad=true
	else: return false
	if not event.is_pressed() or event.is_echo(): return false
	if key==KEY_ESCAPE or pad==JOY_BUTTON_B: _command("close")
	elif key==KEY_SPACE or pad==JOY_BUTTON_RIGHT_SHOULDER: _command("map")
	elif key==KEY_Q or pad==JOY_BUTTON_DPAD_UP: _command("crossings")
	elif key==KEY_T or pad==JOY_BUTTON_Y: _command("text")
	elif key==KEY_M or pad==JOY_BUTTON_X: _command("bus")
	elif key in [KEY_ENTER,KEY_KP_ENTER] or pad==JOY_BUTTON_A: _command("mark")
	elif key in [KEY_EQUAL,KEY_PLUS,KEY_KP_ADD] or pad==JOY_BUTTON_DPAD_RIGHT: _zoom(.15)
	elif key in [KEY_MINUS,KEY_KP_SUBTRACT] or pad==JOY_BUTTON_DPAD_LEFT: _zoom(-.15)
	elif key==KEY_H or pad==JOY_BUTTON_LEFT_SHOULDER:
		hint_time=6. if hint_time<=0. else .0
		queue_redraw()
	else: return false
	return true

func _axis(k1:int,k2:int) -> float:
	return 1. if keys.get(k1,false) or keys.get(k2,false) else .0

func advance(dt:float) -> void:
	if not camera: return
	if hint_time>.0:
		hint_time-=dt
		if hint_time<=0.: queue_redraw()
	var move:=Vector2(_axis(KEY_RIGHT,KEY_D)-_axis(KEY_LEFT,KEY_A),_axis(KEY_DOWN,KEY_S)-_axis(KEY_UP,KEY_W))
	var dead:=clampf(settings.get("dead_zone",.16),.04,.55)
	if stick.length()>dead: move+=stick.normalized()*pow((minf(1.,stick.length())-dead)/(1.-dead),1.45)
	if absf(wheel)>dead: _zoom(-signf(wheel)*(absf(wheel)-dead)*dt)
	if move.length_squared()>.0001:
		var delta:=move.limit_length()*Vector2(.54,.81)*dt/zoom
		_move(cursor+delta)
	_apply_camera()
	_hand(dt)

func _draw() -> void:
	if not camera: return
	if _bar_active():
		var pad:=["A  Mark","X  Move bus","RS  Zoom","RB  Road index","↑  Crossings","Y  Read","B  Back"]
		var key_label:=Keys.name_of(_interact_key())
		var keyboard:=[key_label+"  Mark","M  Move bus","Wheel  Zoom","Space  Index","Q  Crossings","T  Read","Esc  Back"]
		var labels:=pad if use_pad else keyboard
		if held:
			labels[0]="A  Place" if use_pad else key_label+"  Place"
			labels[1]="X  Drop bus" if use_pad else "M  Drop bus"
		for i in hotspots.size():
			var rect:=hotspots[i]
			var color:=Color("111817fa") if settings.get("contrast",false) else Color("111817d9")
			draw_rect(rect,Color("723521") if hover==i else color)
			draw_string(Styles.BOLD,rect.position+Vector2(0,27),labels[i],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,18,Styles.CREAM)
	if not held and stroke_at==INVALID and (use_pad or not settings.get("hands",true) or not writer.is_valid()) and over_chart:
		var pos:=project(cursor)
		draw_arc(pos,6,0,TAU,24,Color("130c08"),4,true)
		draw_arc(pos,6,0,TAU,24,Styles.CREAM,1.6,true)
