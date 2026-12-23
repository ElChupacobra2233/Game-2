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
const EYE:=Vector3(-.438,1.294,1.245)
const NEAR_EYE:=Vector3(-.343,1.228,1.092)
# The two nearer paper corners fill the lens together at full zoom.
# Looking at the index centre would let the right edge hit the guard
# early, forcing a wider lens through the last part of the stick throw.
const NEAR_ANGLES:=Vector3(-.552,-.013,0.)
const ANGLES:=Vector3(-.451,-.218,0)
const ANGLE:=28.875
# Halfway through a player-controlled zoom, the two time stamps and the
# road under the pencil share a frame. The last half favours the paper.
const MID_EYE:=Vector3(-0.37465,1.21805,1.16803)
const MID_ANGLES:=Vector3(-0.3965,-0.06562,0.)
const MID_LENS:=26.88
const NEUTRAL:=Vector2(.765,.625)
const DRAW_TIME:=.51
# The writing rig lifts the point into the air by HOVER. Use the full
# clearance for travelling across paper and a low stance for studying it.
const FULL_LIFT:=.013
const IDLE_LIFT:=.00185
const INVALID:=Vector2(-10.,-10.)
# Two local volumes follow Bus 7's orientation and the pitch of the folds.
# The hood is much lower than the roof. Leave the paper above it free.
const BUS_BODY:=AABB(Vector3(-.039,.001,-.011),Vector3(.065,.024,.022))
const BUS_HOOD:=AABB(Vector3(.026,.001,-.011),Vector3(.013,.015,.022))
const DRAG_PIXELS:=4.
const EDGE_TRAVEL:=.060
const COMMANDS:=["mark","bus","zoom","map","crossings","text","close"]
const WIDTHS:=[92,110,118,132,114,75,94]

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
var drag_point:=Vector2.ZERO
var drag_moved:=false
var beyond_edge:=.0
var over_chart:=true
var stroke_at:=INVALID
var stroke_time:=.0
var stick:=Vector2.ZERO
var wheel:=.0
var keys:Dictionary={}
var hotspots:Array[Rect2]=[]
## The night that leaves the station has no crossings and no tin bus, and T asks the
## man on the loudspeaker there. Both set by the host.
var crossings := true:
	set(on):
		crossings = on
		_arrange()
var read_key := KEY_T
var hover:=-1
var hint_time:=.0
var snap_offset:=Vector2.ZERO
var rest:=INVALID
var help_rect:=Rect2()
var fitted:=Transform3D()
var fitted_fov:=ANGLE
var lens_size:=Vector2.ZERO
var lens_zoom:=-1.
var wrist:=.0
var pen_lift:=IDLE_LIFT
var last_surface:=Vector3.INF
var last_tip:=Vector3.INF
var last_down:=false
var minimum_wrist:=.0
var lift:=.0

func _ready() -> void:
	name="SurveyView"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_arrange)
	_arrange()
	hide()

func _arrange() -> void:
	hotspots.clear()
	help_rect=Rect2(size.x-136.,12.,118.,35.)
	# Keep the physical clock between the primary tool and the index.
	# The remapped action gets its own space. Switching input or zoom
	# never moves any other button under the pointer.
	var right:=size.x-18.
	var legend:=Keys.name_of(_interact_key())+"  Place"
	var wide:=Styles.BOLD.get_string_size(legend,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+16.
	for i in range(WIDTHS.size()-1,-1,-1):
		var width:float=WIDTHS[i]
		if i==0: width=clampf(wide,width,172.)
		if i in [1,4] and not crossings: width=0.
		right-=width
		hotspots.push_front(Rect2(15. if i==0 else right,11,width,42))
	queue_redraw()

func enter(cam:Camera3D,sheet:Node3D,write:Callable=Callable(),items:Dictionary={},pad:bool=false,prefs:Dictionary={}) -> void:
	if visible and camera: leave()
	camera=cam
	survey=sheet as Survey
	writer=write
	wrist=.0
	pen_lift=IDLE_LIFT
	last_surface=Vector3.INF
	last_tip=Vector3.INF
	minimum_wrist=.0
	settings=prefs
	_arrange()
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
	drag_moved=false
	beyond_edge=.0
	over_chart=true
	hover=-1
	rest=INVALID
	for mark in survey.marks:
		if cursor.distance_to(mark)<.008: rest=mark
	hint_time=4. if settings.get("guide",true) else .0
	lens_zoom=-1.
	_apply_camera()
	_store()
	show()
	_hand(.0)
	queue_redraw()

func _store() -> void:
	field.cursor=[cursor.x,cursor.y]
	field.bus=[survey.bus_at.x,survey.bus_at.y]
	field.zoom=zoom

func _fit() -> void:
	# Lock the aiming plane before the first draw. A moving optical axis
	# would slide a pin out from under a mouse click after zooming.
	lens_size=camera.get_viewport().get_visible_rect().size
	lens_zoom=zoom
	var fraction:=clampf((zoom-1.)/.60,.0,1.)
	# Only the player-operated magnifier leans closer. This transform
	# stays fixed during marking and follows a saved zoom exactly.
	var weight:=4.*fraction*(1.-fraction)
	var eye:=EYE.lerp(NEAR_EYE,fraction)+(MID_EYE-EYE.lerp(NEAR_EYE,.5))*weight
	camera.global_position=eye
	camera.global_rotation=ANGLES
	var sight:=ANGLES.lerp(NEAR_ANGLES,fraction)+(MID_ANGLES-ANGLES.lerp(NEAR_ANGLES,.5))*weight
	var axis:=Basis.from_euler(sight)
	fitted=Transform3D(axis,eye)
	# The entire index stays reachable even at 4:3 and 16:10. The desk may
	# extend out of view but all corners of the 1997 chart must remain in it.
	var lens:=lerpf(ANGLE,ANGLE/1.6,fraction)+(MID_LENS-lerpf(ANGLE,ANGLE/1.6,.5))*weight
	var cone:=tan(deg_to_rad(lens)*.5)
	for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var ray:=fitted.affine_inverse()*survey.to_global(survey.point(uv))
		var x:=absf(ray.x)*lens_size.y/(lens_size.x*.935)
		var y:=absf(ray.y)/(.83 if ray.y>.0 else .964)
		cone=maxf(cone,maxf(x,y)/-ray.z)
	fitted_fov=rad_to_deg(2.*atan(cone))

func _apply_camera() -> void:
	if lens_zoom!=zoom or lens_size!=camera.get_viewport().get_visible_rect().size: _fit()
	camera.global_transform=fitted
	camera.fov=fitted_fov

func _notification(what:int) -> void:
	if what in [NOTIFICATION_VISIBILITY_CHANGED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if not is_node_ready(): return
		if what==NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree(): return
		keys.clear()
		stick=Vector2.ZERO
		wheel=.0
		beyond_edge=.0
		if dragging and camera:
			held=false
			dragging=false
			snap_offset=Vector2.ZERO
			survey.place_bus(survey.bus_at)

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

func _approach(tip:Vector3,down:bool,dt:float) -> Vector3:
	# Raise the tip gently after drawing. A moving hand clears the ridges
	# sooner. The solver below checks the adjusted pose, including at rest.
	if down:
		pen_lift=.0
	elif not last_surface.is_finite() or settings.get("sway",1.)<=.0:
		pen_lift=IDLE_LIFT
	elif dt>.0:
		var speed:=tip.distance_to(last_surface)/dt
		var target:=lerpf(IDLE_LIFT,FULL_LIFT,smoothstep(.05,.53,speed))
		var rate:=.055 if target<=IDLE_LIFT else .155
		pen_lift=move_toward(pen_lift,target,rate*dt)
	last_surface=tip
	if not down: tip.y-=FULL_LIFT-pen_lift
	return tip

func _hand(dt:float) -> void:
	var down:=stroke_at!=INVALID
	var active:=bool(settings.get("hands",true)) and writer.is_valid() and not held and (down or over_chart)
	var tip:=survey.to_global(survey.point(cursor))
	if down:
		stroke_time+=dt
		tip=survey.stroke(stroke_at,stroke_time/DRAW_TIME)
		if stroke_time>=DRAW_TIME:
			if cursor.distance_to(stroke_at)<.008: rest=stroke_at
			_stop_drawing()
			queue_redraw()
	elif rest!=INVALID:
		tip=survey.stroke_end(rest)
	var nib:=tip
	if writer.is_valid():
		if active and writer.get_argument_count()>=4:
			tip=_approach(tip,down,dt)
			if last_down!=down or last_tip.distance_squared_to(tip)>.00000016:
				var pose:=survey.grip(tip,down)
				minimum_wrist=pose.x
				lift=pose.y
				last_tip=tip
				last_down=down
			wrist=maxf(minimum_wrist,wrist-1.42*dt) if settings.get("sway",1.)>.0 else minimum_wrist
			if lift>.0:
				tip.y+=maxf(.0,lift-(.011 if down else .0))
				down=false
			var placed:Variant=writer.call(tip,down,active,wrist)
			nib=placed if placed is Vector3 else tip+Vector3.UP*(.0 if down else FULL_LIFT)
		else:
			last_tip=Vector3.INF
			last_surface=Vector3.INF
			wrist=.0
			writer.call(tip,down,active)
			if not down: nib.y+=FULL_LIFT
	survey.shadow(active,nib)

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
		if offset.length_squared()<.000025: break
		var east:=project(uv+Vector2(.001,0))-here
		var south:=project(uv+Vector2(0,.001))-here
		var det:=east.cross(south)
		if absf(det)<.00015: break
		uv+=Vector2(offset.cross(south),east.cross(offset))*.001/det
	uv=uv.clamp(Vector2.ZERO,Vector2.ONE)
	if (project(uv)-screen).length_squared()<.000625: return uv
	# On the far side of a steep accordion crease, the two slopes can
	# bounce Newton's step between adjacent faces. Walk the paper cells
	# crossed by this ray and use the exact rendered triangle instead.
	var hit:=_on_crease(survey.to_local(eye),survey.global_basis.inverse()*ray)
	if hit!=INVALID: return hit
	# Retain the two-pixel allowance at the printed edge, never inside.
	if uv.x in [0.,1.] or uv.y in [0.,1.]:
		if (project(uv)-screen).length_squared()<=5.: return uv
	return INVALID

func _on_crease(eye:Vector3,ray:Vector3)->Vector2:
	var grid:=Vector2(Survey.COLUMNS,Survey.ROWS)
	var dims:=Vector2(survey.width,survey.depth)
	var near:=eye+ray*((.043-eye.y)/ray.y)
	var far:=eye+ray*((-.006-eye.y)/ray.y)
	var a:=(Vector2(near.x,near.z)/dims+Vector2(.5,.5))*grid
	var b:=(Vector2(far.x,far.z)/dims+Vector2(.5,.5))*grid
	var lo:=Vector2i(a.min(b).floor())-Vector2i.ONE
	var hi:=Vector2i(a.max(b).ceil())+Vector2i.ONE
	var table:=survey.vertices
	var nearest:=INF
	var result:=INVALID
	for y in range(maxi(0,lo.y),mini(Survey.ROWS,hi.y)):
		for x in range(maxi(0,lo.x),mini(Survey.COLUMNS,hi.x)):
			var i:=x+y*Survey.STRIDE
			var right:=table[i+1]
			var down:=table[i+Survey.STRIDE]
			for side in 2:
				var corner:=table[i if side==0 else i+Survey.STRIDE+1]
				var point:Variant=Geometry3D.ray_intersects_triangle(eye,ray,corner,right,down)
				if point==null or eye.distance_squared_to(point)>=nearest: continue
				var w:=Geometry3D.get_triangle_barycentric_coords(point,corner,right,down)
				var texel:=(Vector2(x,y)+Vector2(w.y,w.z)+Vector2.ONE*(w.x*side))/grid
				var uv:=(texel*Survey.FIELD_DOTS-Survey.INDEX_DOTS.position)/Survey.INDEX_DOTS.size
				if uv!=uv.clamp(Vector2.ZERO,Vector2.ONE): continue
				nearest=eye.distance_squared_to(point)
				result=uv
	return result

func _move(uv:Vector2) -> void:
	if uv==INVALID: return
	over_chart=true
	if rest.distance_to(uv)>.008: rest=INVALID
	cursor=Survey.bus_coord(uv) if held else uv.clamp(Vector2.ZERO,Vector2.ONE)
	if held: survey.place_bus(cursor,true)
	_store()
	queue_redraw()

func _toggle_bus(quiet:bool=false) -> void:
	_stop_drawing()
	rest=INVALID
	held=not held
	dragging=false
	drag_moved=false
	beyond_edge=.0
	snap_offset=Vector2.ZERO
	if held: _move(survey.bus_at)
	else: survey.place_bus(cursor)
	_store()
	hint_time=4. if settings.get("guide",true) else .0
	if not quiet: cue.emit("click" if held else "bus_pin")
	_hand(.0)
	queue_redraw()

func _zoom(amount:float) -> void:
	zoom=clampf(zoom+amount,1.,1.6)
	_store()
	_apply_camera()
	if dragging: snap_offset=project(cursor)-drag_point
	queue_redraw()

func _mark() -> void:
	if held:
		_toggle_bus()
		return
	_stop_drawing()
	rest=INVALID
	over_chart=true
	beyond_edge=.0
	hint_time=0.
	var before:=survey.marks.size()
	pin_at.emit(cursor)
	if not camera: return
	if survey.marks.size()>before:
		cue.emit("wax")
		if settings.get("sway",1.)>0.:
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

func _bus_hit(screen:Vector2) -> bool:
	if not survey.bus.visible: return false
	var local:=survey.bus.global_transform.affine_inverse()
	var eye:=local*camera.project_ray_origin(screen)
	var ray:=local.basis*camera.project_ray_normal(screen)
	return BUS_BODY.intersects_ray(eye,ray)!=null or BUS_HOOD.intersects_ray(eye,ray)!=null

func _start_drag() -> void:
	if drag_moved: return
	drag_moved=true
	cue.emit("click")

func _drag_to(screen:Vector2) -> void:
	if not drag_moved and drag_point.distance_to(screen)<DRAG_PIXELS: return
	_start_drag()
	drag_point=screen
	_move(locate(screen+snap_offset))

func _mouse(event:InputEventMouse) -> bool:
	var screen:=event.position
	if event is InputEventMouseMotion:
		if event.relative.length_squared()<.01: return true
		beyond_edge=.0
		if dragging:
			_drag_to(screen)
			return true
		if screen.y<62. and settings.get("guide",true): hint_time=4.
		hover=_hit_bar(screen)
		if not held and hover==-1 and _bus_hit(screen):
			# The roof projects well behind the wheels. A key or button
			# while pointing at the bus marks where it stands.
			_move(survey.bus_at)
			over_chart=false
			return true
		var uv:=locate(screen)
		over_chart=uv!=INVALID and hover==-1
		if over_chart: _move(uv)
		queue_redraw()
		return true
	if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		if dragging:
			_drag_to(screen)
			var tapped:=not drag_moved
			_toggle_bus(tapped)
			if tapped: _mark()
		return true
	if not event.pressed: return false
	if event.button_index==MOUSE_BUTTON_LEFT and settings.get("guide",true) and not _bar_active() and help_rect.has_point(screen):
		hint_time=4.
		queue_redraw()
		return true
	match event.button_index:
		MOUSE_BUTTON_RIGHT: close_requested.emit()
		MOUSE_BUTTON_WHEEL_UP: _zoom(.15)
		MOUSE_BUTTON_WHEEL_DOWN: _zoom(-.15)
		MOUSE_BUTTON_LEFT:
			var button:=_hit_bar(screen)
			if button>=0:
				_command(COMMANDS[button])
			elif not held and _bus_hit(screen):
				_toggle_bus(true)
				drag_point=screen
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

## A letter that stands for something else on this bar stays with it. Enter
## marks as well, and then the bar says so.
func _interact_key() -> int:
	var use:int = settings.get("keys_map",{}).get("use",KEY_E)
	return KEY_ENTER if use in [KEY_SPACE,KEY_Q,read_key,KEY_M,KEY_H] else use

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
	elif crossings and (key==KEY_Q or pad==JOY_BUTTON_DPAD_UP): _command("crossings")
	elif key==read_key or pad==JOY_BUTTON_Y: _command("text")
	elif crossings and (key==KEY_M or pad==JOY_BUTTON_X): _command("bus")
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
		if dragging: _start_drag()
		var next:=cursor+delta
		var edge:=next.clamp(Vector2.ZERO,Vector2.ONE)
		# Continue past an edge to set the pencil aside, as when moving
		# the mouse off the sheet. Sliding along it keeps the tip visible.
		if not held and next!=edge and edge.distance_squared_to(cursor)<delta.length_squared()*.0625:
			beyond_edge+=next.distance_to(edge)
		else:
			beyond_edge=.0
		if beyond_edge<EDGE_TRAVEL:
			_move(next)
			# A keyboard or stick nudge during a drag changes the grip
			# offset. Do not snap back when the mouse button comes up.
			if dragging: snap_offset=project(cursor)-drag_point
		elif over_chart:
			over_chart=false
			queue_redraw()
	elif over_chart:
		beyond_edge=.0
	_apply_camera()
	_hand(dt)

func _labels() -> Array:
	var first:="A" if use_pad else Keys.name_of(_interact_key())
	var second:="X" if use_pad else "M"
	var mark:=first+("  Place" if held else "  Mark")
	var bus:=second+("  Drop bus" if held else "  Move bus")
	# In the new night Space first goes to whoever is speaking, so the button names no key.
	var index:=("RB  " if use_pad else "")+"Wall map"
	if crossings: index="RB  Road index" if use_pad else "Space  Index"
	if use_pad: return [mark,bus,"RS  Zoom",index,"↑  Crossings","Y  Read","B  Back"]
	return [mark,bus,"Wheel  Zoom",index,"Q  Crossings",Keys.name_of(read_key)+"  Read","Esc  Back"]

func _draw() -> void:
	if not camera: return
	if _bar_active():
		var labels:=_labels()
		for i in hotspots.size():
			var rect:=hotspots[i]
			if rect.size.x<=0.: continue
			var color:=Color("111817fa") if settings.get("contrast",false) else Color("111817d9")
			draw_rect(rect,Color("723521") if hover==i else color)
			if i>1: draw_rect(Rect2(rect.position+Vector2(0,11),Vector2(1,20)),Color("e1d8b43d"))
			draw_string(Styles.BOLD,rect.position+Vector2(0,27),labels[i],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,18,Styles.CREAM)
	elif settings.get("guide",true) and stroke_at==INVALID:
		draw_rect(help_rect,Color("131817c9"))
		var legend:="LB  Controls" if use_pad else "H  Controls"
		draw_string(Styles.BOLD,help_rect.position+Vector2(0,23),legend,HORIZONTAL_ALIGNMENT_CENTER,help_rect.size.x,17,Styles.CREAM)
	if not held and stroke_at==INVALID and (use_pad or not settings.get("hands",true) or not writer.is_valid()) and over_chart:
		var pos:=project(cursor)
		draw_arc(pos,6,0,TAU,24,Color("130c08"),4,true)
		draw_arc(pos,6,0,TAU,24,Styles.CREAM,1.6,true)
