extends CharacterBody3D
## Metres, +Y up. Pitch belongs to the camera head. Walking never tilts the collision hull.
signal footfall
signal chair_moved(in_seat:bool)
signal fell(at:Vector3)	# She walked off the edge of a place and stands on safe ground again.

const View = preload("res://duty/view.gd")
const SEAT_TIME := .49
const TURN_TIME := .4
const REST := .026	# How far the eyes may stray before she is looking at something.
const TAKES_OVER := .1	# How far she has to look by hand to break off a half turn.
const BODY_RADIUS := .24

const EYE := 1.51
const REACH := 2.05
const REMOTE := {"clock":3.7,"map":3.2,"window":2.8}
const START := Vector3(0,0.005,1.24)
const SPEED := 1.92
const SHORT := 1.95	# What either cord gives in any direction.
const LONG := 3.6	# The red one pays out through the doorway behind the chair.
const HURRY := 3.2	# Out of doors only.
const STEP := .185	# The highest kerb or stair she takes without a ramp, away from the station.
const FORWARD := .1	# The round foot of the hull stands on a kerb once it is this far over it.
var seated := false
var seat_blend := 0.
var _phase := 1.
var _start_blend := 0.
var _slide := Vector2.ZERO
var _to_chair := 0.	# Seconds left to get there, while she walks up to it by herself.
var _seat_yaw := 0.
var _seat_pitch := 0.
var _align := false
var _height := EYE
var head := Node3D.new()
var camera := Camera3D.new()
var torch := preload("res://world/torch.gd").new()
var device := 0
var dead_zone := 0.16
var keys := preload("res://controls.gd").STANDARD.duplicate()
var sensitivity := 1.0
var invert := false
var sway := 0.75
var field := 63.0
var look_speed := 1.0
var list_open := false	# Up and down choose an answer just now.
var _turns := Vector2.ZERO	# How fast the arrow keys turn the view.
var _still := 0	# How often the mouse moved while no walking key was down,
var _under_way := 0	# how often while one was,
var _held := 0.	# and how long they were down in all.
var pad_stops := false	# This laptop's touchpad stops under a held key. See touchpad_stops().
var walks_on := false	# She keeps walking, and no key is held.
var _ahead := false	# The key forward was down at the last tick,
var _since := 9.	# went down so long ago,
var _stuck := 0.	# and so long nothing has moved her.
var walking := false
var zoom := false
var crouch := false
var holds := true	# Off for whoever presses once to start and once to stop.
var _inspecting := false	# What is pressed, whatever it did.
var _lowering := false
var _afoot := false	# The last tick could walk. The press that closes a page does nothing else.
var tether := false
var lets_go := true	# The right mouse button puts the receiver down.
var lead := SHORT
var _tied := false
var _slack := SHORT
var pitch := -0.41
var travel := 0.0
var bob := 0.0
var _breath := 0.
var _aim_changed := false
var target := "":
	get:
		# A mouse sweep and click can arrive between two physics ticks.
		# Cast once on demand to avoid extra queries during the sweep.
		if _aim_changed and walking and not cinematic:
			target = ray_target()
			_aim_changed = false
		return target
	set(value):
		target = value
		_aim_changed = false
var target_shape:CollisionShape3D
var cinematic := false
var _turn_phase := 0.
var _turn := Vector2(PI,0.)	# How far a half turn takes the view, around and up.
var _stray := Vector2.ZERO
var turning := false
var menu_clock := 0.0
var oriented := true
## The feet move sixty times a second, whatever the screen does. With this the eyes
## glide from one of those places to the next, and keys and sticks turn the view with
## every picture. Off for tools, which count on eyes that stand where the feet are.
var smooth := false
var _glides := false	# There are two places to glide between:
var _eye := [Vector3.ZERO,Vector3.ZERO]	# of the head,
var _nod := [Vector3.ZERO,Vector3.ZERO]	# of the camera in it,
var _stood := Vector3.ZERO	# and of the feet, at the last tick.
var wary := false	# Off for tools, whose sticks come from nowhere.
var pressed_on := {}	# Devices that somebody has pressed a button on. See trusts().
## Away from the station: kerbs, haste, and ground that may lie at any height.
var roaming := false
var outdoors := false
var hurrying := false
## The body belongs to a seat that moves. ride() sets it with every frame.
var driven := false
var ground := ""	# What the last step fell on.
var _seat := Basis.IDENTITY
var _facing := 0.	# Where she looks from that seat.
var _lag := Vector3.ZERO	# How far the eyes are still behind feet that took a step.
var _rushing := false
var _safe := Vector3.ZERO
var _safer := Vector3.ZERO	# The one before. The last may have been the very edge.
var _falling := 0.

func _ready() -> void:
	name = "Dispatcher"
	process_priority = -1	# Before anybody asks where the eyes are.
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = 1.64
	var body := CollisionShape3D.new()
	body.shape = capsule
	body.position.y = 0.82
	add_child(body)
	floor_snap_length = 0.14
	add_child(head)
	head.position = Vector3.UP * EYE
	head.add_child(camera)
	camera.near = 0.027
	camera.far = 300.0
	camera.fov = field
	camera.current = true
	camera.add_child(torch)
	reset()

func reset() -> void:
	oriented=true
	cinematic = false
	target = ""
	target_shape = null
	seated = false
	seat_blend = 0.
	_phase = 1.
	_to_chair = 0.
	_start_blend = 0.
	_align = false
	_height = EYE
	turning = false
	walks_on = false
	position = START
	rotation = Vector3.ZERO
	pitch = -0.41
	head.rotation.x = pitch
	head.position = Vector3.UP * EYE
	camera.transform = Transform3D.IDENTITY
	camera.fov = field
	torch.visible = false
	zoom = false
	crouch = false
	travel = 0.0
	bob = 0.0
	_breath = 0.
	velocity = Vector3.ZERO
	_facing = 0.
	_lag = Vector3.ZERO
	_falling = 0.
	hurrying = false

## Out of the station, or back in it.
func roam(on:bool) -> void:
	roaming = on
	outdoors = false
	driven = false
	floor_snap_length = STEP if on else .14

# Seated optics frame both phones even on a 16:10 screen. Keep the usual
# FOV slider active and allow the same zoom, mouse, and controller gestures.
func resting_fov() -> float:
	if seat_blend<=0.: return field
	var aspect:=get_viewport().get_visible_rect().size.aspect()
	var h := maxf(1.,View.RESOLUTION.aspect()/maxf(1.,aspect))
	var lens:=rad_to_deg(2.*atan(tan(deg_to_rad(View.FOV*.5))*h*field/63.))
	return lerpf(field,lens,seat_blend)

func near_seat() -> bool:
	return absf(position.x-START.x)<.94 and position.z>.71 and position.z<1.99

func take_seat(instant:bool=false) -> bool:
	if not near_seat(): return false
	turning=false
	seated=true
	# A reversal begins at the actual hips and eye height. Moving the body
	# straight to START leaves a metre of hidden travel on a canceled sit.
	_slide=Vector2(position.x,position.z)
	_start_blend=seat_blend
	_phase=0.
	velocity=Vector3.ZERO
	travel=0.
	bob=0.
	zoom=false
	_seat_yaw=wrapf(rotation.y,-PI,PI)
	_seat_pitch=pitch
	_align=true
	if instant:
		position=START
		_phase=1.
		_set_eye()
		camera.fov=resting_fov()
	else:
		chair_moved.emit(true)
	return true

## The same from a few steps away: she walks up to the chair by herself and sits down.
## Any walking key ends it.
func go_and_sit() -> bool:
	_to_chair = 0.
	if take_seat(): return true
	if position.z<=.71 or Vector2(position.x-START.x,position.z-START.z).length()>3.6: return false
	_to_chair = 3.4
	return true

func get_up() -> void:
	oriented=true
	_to_chair = 0.
	if not seated: return
	seated=false
	_align=false
	_start_blend=seat_blend
	_phase=0.
	velocity=Vector3.ZERO
	chair_moved.emit(false)

func _set_eye() -> void:
	var progress := smoothstep(0.,1.,_phase)
	seat_blend=lerpf(_start_blend,1. if seated else 0.,progress)
	if _align:
		rotation.y=lerpf(_seat_yaw,0.,progress)
		pitch=lerpf(_seat_pitch,View.TILT,progress)
		head.rotation.x=pitch
		_align=progress<1.
		if not _align: _settle()
	if driven: return
	# Pivot at the operator's neck. Looking back cannot sweep the head through
	# a prop or push it behind the seat when turning 180 degrees.
	var offset:=Vector3.BACK*(View.EYE.z-START.z)*seat_blend
	offset.y=lerpf(_height,View.EYE.y-position.y,seat_blend)
	# Lean forward as weight comes off the vinyl. Let the cushion give a
	# little at the end of the return. Both offsets vanish at the stops.
	var weight := absf((1. if seated else 0.)-_start_blend)*sway
	if seated:
		offset.y -= .009*weight*smoothstep(.51,.82,progress)*(1.-smoothstep(.82,1.,progress))
	else:
		offset.z -= .035*weight*smoothstep(0.,.24,progress)*(1.-smoothstep(.24,1.,progress))
	head.position=basis.inverse()*(offset+_lag)

func title_camera(delta:float) -> void:
	# Hold both the lamp and the rescue line in the clear side of the frame.
	menu_clock += delta
	var drift:=sin(menu_clock*.13)*sway
	camera.global_position = Vector3(.027 + .028*drift, 1.023, .987)
	camera.look_at(Vector3(.104+.008*drift,.932,.194))
	var ratio:=maxf(1.,View.RESOLUTION.aspect()/maxf(1.,get_viewport().get_visible_rect().size.aspect()))
	camera.fov = rad_to_deg(2.*atan(tan(deg_to_rad(21.1))*ratio))

## Half a revolution. The desk and the front door are on one line, and between
## them it ends on that line with the eyes level, from whatever telephone she
## was looking at.
func turn_back() -> void:
	var rest := _turn*(1.-_turn_at(_turn_phase))
	# Two presses in quick succession are one. Any later and she goes on
	# round, back to where she came from.
	if turning and rest.x>_turn.x*.5: return
	var off := wrapf(rotation.y+PI*.5,0.,PI)-PI*.5
	if turning: _turn = rest+Vector2(PI,0.)
	elif absf(position.x)<1.2 and absf(off)<.9: _turn = Vector2(PI-off,View.TILT-pitch)
	else: _turn = Vector2(PI,0.)
	oriented=true
	_align=false
	_turn_phase = 0.
	_stray = Vector2.ZERO
	turning = true

## The VHF sits under the resting sight line. Its label waits for the first
## deliberate look, so that the task and the window can be read. E still works.
func _settle() -> void:
	oriented = not seated or absf(wrapf(rotation.y,-PI,PI))>REST or absf(pitch-View.TILT)>REST

static func _turn_at(t: float) -> float:
	# Ramp up and down for 50 ms each. Integrating the velocity profile
	# keeps half a revolution below 9 rad/s.
	const RAMP := .05/TURN_TIME
	if t < RAMP: return .5*t*t/(RAMP*(1.-RAMP))
	if t > 1.-RAMP: return 1.-.5*(1.-t)*(1.-t)/(RAMP*(1.-RAMP))
	return (t-.5*RAMP)/(1.-RAMP)

func look(motion:Vector2) -> void:
	if not walking or cinematic or motion.is_zero_approx():
		return
	_aim_changed = true
	if motion.length_squared()>.02: _align=false
	var factor := sensitivity * 0.00175 * camera.fov / 63.0
	if turning:
		# Pressing the stick tilts it, and no hand on a mouse is quite still.
		_stray += motion*factor
		turning = _stray.length()<TAKES_OVER
	_face_by(-motion.x * factor)
	pitch = clampf(pitch - motion.y * factor * (-1 if invert else 1),-1.49,1.47)
	head.rotation.x = pitch
	if absf(rotation.y)>REST or absf(pitch-View.TILT)>REST: oriented=true
	if seat_blend>0.: _set_eye()

func _face_by(angle:float) -> void:
	if driven:
		_facing = wrapf(_facing+angle,-PI,PI)
		basis = _seat*Basis(Vector3.UP,_facing)
	else: rotate_y(angle)

## Where she sits in something that moves: the eye of whoever drives. The view
## turns with the cab, and looks where it likes inside it.
func ride(at:Transform3D) -> void:
	_seat = at.basis.orthonormalized()
	basis = _seat*Basis(Vector3.UP,_facing)
	position = at.origin-basis.y*EYE
	head.position = Vector3.UP*EYE

func face(yaw:float,up:float) -> void:
	if driven: _facing = yaw
	else: rotation.y = yaw
	pitch = up
	head.rotation.x = pitch

## What the keys that walk ask for: x to the right, y backwards.
func wish() -> Vector2:
	if not walking or cinematic: return Vector2.ZERO
	var move := Vector2(float(Input.is_physical_key_pressed(keys.right))-float(Input.is_physical_key_pressed(keys.left)),float(Input.is_physical_key_pressed(keys.backward))-float(walks_on or Input.is_physical_key_pressed(keys.forward)))
	move += _stick(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)
	return move.limit_length()

## Pedals, a throttle or a worn stick report all the time without being touched. A device
## counts as a controller from the first press of one of its buttons.
func trusts(id:int) -> bool: return not wary or pressed_on.has(id)

func _stick(x:JoyAxis, y:JoyAxis) -> Vector2:
	# A single radial dead zone keeps fine diagonal aim available around the
	# edge of a telephone key. Avoid a second cutoff after the response curve.
	if not trusts(device): return Vector2.ZERO
	var raw := Vector2(Input.get_joy_axis(device,x),Input.get_joy_axis(device,y))
	var magnitude := raw.length()
	if magnitude <= dead_zone: return Vector2.ZERO
	return (raw/magnitude) * pow((minf(1.,magnitude)-dead_zone)/(1.-dead_zone),1.6)

## The arrow keys look around as well, whatever the feet do. Windows stops the touchpad
## of a laptop as long as a key is held down, and then nobody could turn while walking.
## A key that somebody has given to walking keeps to that.
func _arrows(delta:float) -> Vector2:
	var way := Vector2(_arrow(KEY_RIGHT)-_arrow(KEY_LEFT),0. if list_open else _arrow(KEY_DOWN)-_arrow(KEY_UP)).limit_length()
	# A short press turns a little, for aiming. A long one gathers way.
	_turns = Vector2(_gather(_turns.x,way.x*.68,delta),_gather(_turns.y,way.y*.42,delta))
	return _turns

func _steps() -> bool:
	return ["forward","backward","left","right"].any(func(id): return Input.is_physical_key_pressed(keys[id]))

## The mouse has moved, whatever that did. At the wheel one looks ahead for minutes,
## and that says nothing about anybody's touchpad.
func mouse_moved() -> void:
	if driven: return
	if _steps(): _under_way += 1
	else: _still += 1

## Whoever looks around while standing and never once while walking has a touchpad that
## stops as soon as a key is down.
func touchpad_stops() -> bool:
	return _still>40 and _held>4. and _under_way<_held*3.

## She turns while she walks after all: it is a mouse, or the touchpad was set right.
func mouse_follows() -> bool: return _under_way>30 and _under_way>=_held*3.

## Under a key that is held such a touchpad never turns the view. There two quick presses
## forward keep her walking, at the wheel driving, until a step of her own, a wall, or
## whatever she uses.
func _walk_on(delta:float) -> void:
	var down := Input.is_physical_key_pressed(keys.forward)
	var pressed := down and not _ahead
	_ahead = down
	_since += delta
	if walks_on:
		_stuck = 0. if driven or get_position_delta().length()>delta*.15 else _stuck+delta
		if pressed or _to_chair>0. or _stuck>.7 or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or \
				Input.is_physical_key_pressed(keys.backward) or Input.is_physical_key_pressed(keys.use):
			walks_on = false
			_since = 9.
	elif pressed:
		# Whoever does not hold keys down presses the gas once already.
		walks_on = _since<.4 and ((pad_stops and holds) if driven else (pad_stops or not holds))
		_since = 0.
		_stuck = 0.

static func _gather(now:float,to:float,delta:float) -> float:
	return move_toward(now,to,delta*(2.4 if absf(to)>absf(now) and to*now>=0. else 9.))

func _arrow(code:int) -> float: return float(Input.is_physical_key_pressed(code) and code not in keys.values())

## Leaning in and bending down, for as long as the button is held or from one
## press to the next.
func _bend() -> void:
	var mouse := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	# A trigger that trembles on its way presses once.
	var pulled := .25 if _inspecting and not holds else .45
	var inspect := mouse or trusts(device) and Input.get_joy_axis(device,JOY_AXIS_TRIGGER_LEFT)>pulled
	var pressed := Input.is_joy_button_pressed(device,JOY_BUTTON_LEFT_STICK)
	var lower:bool = Input.is_physical_key_pressed(keys.lower) or pressed and not outdoors
	var rush:bool = outdoors and not driven and (pressed or Input.is_physical_key_pressed(keys.get("hurry",KEY_SHIFT)))
	if holds: hurrying = rush
	elif rush and not _rushing: hurrying = not hurrying
	elif not outdoors: hurrying = false
	_rushing = rush
	if holds:
		if walking:
			zoom = inspect
			crouch = lower
	else:
		if walking and _afoot:
			# With a receiver in hand the right button hangs up, in the old nights.
			if inspect and not _inspecting and not (mouse and _tied and lets_go): zoom = not zoom
			if lower and not _lowering: crouch = not crouch
		else: zoom = false
		# Nothing shows it in the chair, and the night would wait for it.
		if seated: crouch = false
	_inspecting = inspect
	_lowering = lower
	_afoot = walking

## Keys, a stick or a turn of the whole body move the view.
func _turn_view(delta:float) -> void:
	var stick := _stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)+_arrows(delta)
	if not stick.is_zero_approx():
		look(stick*delta*1460.0*look_speed/sensitivity)
	if turning:
		var prior := _turn_at(_turn_phase)
		_turn_phase = minf(1.,_turn_phase+delta/TURN_TIME*PI/_turn.x)
		var step := _turn*(_turn_at(_turn_phase)-prior)
		_face_by(step.x)
		pitch += step.y
		head.rotation.x = pitch
		turning = _turn_phase<1.
		if not turning: _settle()

func _process(delta:float) -> void:
	if not smooth or cinematic: return
	if walking: _turn_view(minf(delta,.1))
	# Somebody has put her elsewhere since the last tick, or something carries her.
	if driven or not _glides or position!=_stood: return
	var share := clampf(Engine.get_physics_interpolation_fraction(),0.,1.)
	head.position = basis.inverse()*(_eye[0].lerp(_eye[1],share)-position)
	camera.position = _nod[0].lerp(_nod[1],share)

## Where the eyes are after a tick. A leap is not a step.
func _glide() -> void:
	if not smooth: return
	var now := position+basis*head.position
	var on:bool = _glides and now.distance_to(_eye[1])<.35
	_eye = [_eye[1] if on else now,now]
	_nod = [_nod[1] if on else camera.position,camera.position]
	_stood = position
	_glides = true

func _physics_process(delta:float) -> void:
	if position!=_stood or driven or cinematic: _glides = false
	if cinematic:
		_afoot = false
		walks_on = false
		return
	_bend()
	if not walking: walks_on = false
	var move := Vector2.ZERO
	if walking:
		_walk_on(delta)
		if _steps() and not driven: _held += delta
		if not smooth: _turn_view(delta)
		move = wish()
	if driven:
		_ride_along(delta)
		return
	if seated and move.length_squared()>.0001:
		get_up()
	if _to_chair>0.:
		_to_chair -= delta
		if not walking or not move.is_zero_approx(): _to_chair = 0.
		elif near_seat(): go_and_sit()
	_phase=minf(1.,_phase+delta/SEAT_TIME)
	var stride := (0.48 if crouch or zoom else 1.0)
	# Pressed once to run: standing still ends it.
	if not holds and move.is_zero_approx(): hurrying = false
	var pace := HURRY if hurrying and stride==1. else SPEED
	var direction := transform.basis * Vector3(move.x,0,move.y)
	if _to_chair>0.: direction = Vector3(START.x-position.x,0.,START.z-position.z).normalized()
	var horizontal := Vector2(position.x,position.z)
	var out := Vector2(velocity.x,velocity.z)
	if seated:
		var at := _slide.lerp(Vector2(START.x,START.z),smoothstep(0.,1.,_phase))
		out = ((at-horizontal)/maxf(delta,.001)).limit_length(4.)
	else:
		out = out.move_toward(Vector2(direction.x,direction.z)*pace*stride,delta*14.)
	velocity.y = maxf(velocity.y - 10*delta,-6.0)
	if tether:
		# A receiver may be picked up from further away than its cord would let
		# anybody walk. That distance is kept until the operator comes closer.
		if not _tied: _slack = horizontal.length()
		_slack = maxf(SHORT,minf(_slack,horizontal.length()))
		# Constrain the next position. Merely sliding a tangent velocity lets
		# the cord get longer on each step around the desk.
		var end := horizontal + out*delta
		var limit := maxf(reach(end),minf(_slack,horizontal.length()))
		if end.length_squared()>limit*limit:
			out = (end.limit_length(limit)-horizontal)/maxf(delta,.001)
			if lead>SHORT: out = out.limit_length(SPEED)
	_tied = tether
	velocity.x = out.x
	velocity.z = out.y
	var stood := position.y
	var grounded := is_on_floor()
	move_and_slide()
	var dist := 0. if seated else Vector2(get_position_delta().x,get_position_delta().z).length()
	if roaming: _find_footing(Vector3(out.x,0.,out.y)*delta,stood,grounded,delta)
	elif position.y < -1:
		reset()
	# Use a two-step cycle for the eyes and feet. Preserve the fractional
	# step through a crouch and the distance left over after heel contact.
	var previous_step := floori(travel)
	travel += dist/(.48 if crouch else .75 if pace==SPEED else 1.06)
	if floori(travel)>previous_step:
		travel = fmod(travel,2.)
		if roaming: ground = _ground()
		footfall.emit()
	bob = lerpf(bob, minf(1,dist/maxf(delta,0.001)/SPEED),1-exp(-10*delta))
	_height=lerpf(_height,1.04 if crouch else EYE,1-exp(-9*delta))
	_set_eye()
	_breath=fmod(_breath+delta*1.75,TAU)
	camera.position.x = .005*sin(travel*PI)*bob*sway
	camera.position.y = (-cos(travel*TAU)*.009*bob+sin(_breath)*.0022)*sway
	camera.rotation.z = lerpf(camera.rotation.z,-move.x*.009*bob*sway,1-exp(-6*delta)) if sway>0. else 0.
	camera.fov = lerpf(camera.fov,resting_fov() * (0.57 if zoom else 1.0),1-exp(-12*delta))
	_glide()
	if walking:
		target = ray_target()

## Eyes and hands of somebody who is driven. The feet do nothing.
func _ride_along(delta:float) -> void:
	velocity = Vector3.ZERO
	_height = EYE
	bob = lerpf(bob,0.,1-exp(-10*delta))
	_breath=fmod(_breath+delta*1.75,TAU)
	camera.position = Vector3(0.,sin(_breath)*.0022*sway,0.)
	camera.rotation.z = 0.
	camera.fov = lerpf(camera.fov,field*(0.57 if zoom else 1.0),1-exp(-12*delta))
	if walking: target = ray_target()

## Kerbs, stairs and the edge of the world, for places other than the station.
func _find_footing(motion:Vector3,stood:float,grounded:bool,delta:float) -> void:
	_lag *= exp(-11.*delta)
	if is_on_wall() and (grounded or is_on_floor()): _climb(motion)
	elif grounded and is_on_floor():
		# Down a stair the hull drops at once. The eyes take their time.
		var drop := position.y-stood
		if absf(drop)>motion.length()*1.1+.012: _lag.y = clampf(_lag.y-drop,-.3,.3)
	if is_on_floor():
		_falling = 0.
		if _safe.distance_to(position)>.9:
			_safer = _safe
			_safe = position
	else:
		_falling += delta
		if _falling>1.1:
			var where_ := position
			position = _safer
			velocity = Vector3.ZERO
			_lag = Vector3.ZERO
			_safe = _safer
			_falling = 0.
			fell.emit(where_)

## Feet that meet a kerb go up on it. The round foot of the hull rolls over
## seven centimetres and stops at anything higher.
func _climb(motion:Vector3) -> void:
	if motion.length_squared()<.00001: return
	var way := motion.normalized()*maxf(FORWARD,motion.length())
	var from := global_transform
	var up := Vector3.UP*(STEP+.02)
	if test_move(from,up): return
	from.origin += up
	if test_move(from,way): return
	from.origin += way
	var hit := KinematicCollision3D.new()
	if not test_move(from,-up,hit) or hit.get_normal().y<cos(floor_max_angle): return
	var at := from.origin+hit.get_travel()
	var rise := at.y-global_position.y
	if rise<.015 or rise>STEP: return
	# The hull is on the kerb with one jump. The eyes follow over a tenth of a second.
	_lag -= at-global_position-motion*.5
	_lag = _lag.limit_length(.32)
	global_position = at

## The surface under the feet. A puddle or a mat may lie on the floor proper.
func _ground() -> String:
	var space := get_world_3d().direct_space_state
	var from := global_position+Vector3.UP*.35
	var query := PhysicsRayQueryParameters3D.create(from,from+Vector3.DOWN*.75,0xffffffff,[get_rid()])
	query.collide_with_areas = true
	for i in 4:
		var hit := space.intersect_ray(query)
		if hit.is_empty(): return ""
		if hit.collider.has_meta("surface"): return hit.collider.get_meta("surface")
		query.exclude = query.exclude+[hit.rid]
	return ""

## How far the cord lets the operator go in the direction of a point.
func reach(at: Vector2) -> float:
	return lerpf(SHORT,lead,smoothstep(.86,.97,at.y/maxf(.001,at.length())))

func ray_target() -> String:
	target_shape=null
	var space := get_world_3d().direct_space_state
	var origin := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(origin,origin-camera.global_basis.z*3.8,0xffffffff,[get_rid()])
	query.collide_with_areas = true
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return ""
	var collider:Node = hit.collider
	var id := str(collider.get_meta("action",""))
	if origin.distance_to(hit.position) > float(REMOTE.get(id,REACH)):
		return ""
	if id in ["photo","notes","names","peephole"] and collider is CollisionObject3D:
		target_shape=collider.shape_owner_get_owner(collider.shape_find_owner(hit.shape)) as CollisionShape3D
	return id

## What the eyes rest on, however far away it is.
func seen(far := 9.) -> String:
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from,from-camera.global_basis.z*far,0xffffffff,[get_rid()])
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return "" if hit.is_empty() else str(hit.collider.get_meta("action",""))

func store() -> Dictionary:
	return {"at":position,"yaw":_facing if driven else rotation.y,"pitch":pitch,"torch":torch.visible,"seated":seated}

func restore(data:Dictionary) -> void:
	reset()
	position = data.at
	_safe = position
	_safer = position
	if data.get("seated",false) and near_seat(): take_seat(true)
	rotation.y = data.yaw
	pitch = data.pitch
	head.rotation.x = pitch
	_align=false
	_settle()
	_set_eye()
	torch.visible = data.torch
