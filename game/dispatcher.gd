extends CharacterBody3D
## Metres, +Y up. Pitch belongs to the camera head. Walking never tilts the collision hull.
signal footfall
signal chair_moved(in_seat:bool)

const View = preload("res://duty/view.gd")
const SEAT_TIME := .49

const EYE := 1.51
const REACH := 2.05
const REMOTE := {"clock":3.7,"map":3.2,"window":2.8}
const START := Vector3(0,0.005,1.24)
const SPEED := 1.92
var seated := false
var seat_blend := 0.
var _phase := 0.
var _slide := Vector3.ZERO
var _seat_yaw := 0.
var _seat_pitch := 0.
var _align := false
var _height := EYE
var head := Node3D.new()
var camera := Camera3D.new()
var torch := SpotLight3D.new()
var device := 0
var dead_zone := 0.16
var keys := preload("res://controls.gd").STANDARD.duplicate()
var sensitivity := 1.0
var invert := false
var sway := 0.75
var field := 63.0
var look_speed := 1.0
var walking := false
var zoom := false
var crouch := false
var tether := false
var pitch := -0.41
var travel := 0.0
var bob := 0.0
var target := ""
var target_shape:CollisionShape3D
var cinematic := false
var turn_left := 0.0
var turning := false
var menu_clock := 0.0
var oriented := true

func _ready() -> void:
	name = "Dispatcher"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.24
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
	torch.position = Vector3(0.14, -0.13, -0.08)
	torch.spot_range = 13.0
	torch.spot_attenuation = 1.1
	torch.spot_angle = 22.0
	torch.spot_angle_attenuation = 1.55
	torch.light_color = Color("fff0ca")
	torch.light_energy = 3.15
	torch.shadow_enabled = true
	torch.shadow_bias = 0.06
	torch.visible = false
	reset()

func reset() -> void:
	oriented=true
	cinematic = false
	seated = false
	seat_blend = 0.
	_phase = 0.
	_align = false
	_slide = Vector3.ZERO
	_height = EYE
	turning = false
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
	velocity = Vector3.ZERO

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
	_slide=Vector3(position.x-START.x,0.,position.z-START.z)
	position=START
	velocity=Vector3.ZERO
	travel=0.
	bob=0.
	zoom=false
	_seat_yaw=wrapf(rotation.y,-PI,PI)
	_seat_pitch=pitch
	_align=true
	if instant:
		_phase=1.
		_set_eye()
		camera.fov=resting_fov()
	else:
		chair_moved.emit(true)
	return true

func get_up() -> void:
	oriented=true
	if not seated: return
	seated=false
	_align=false
	# Walking away always starts from the actual seat position.
	_slide=Vector3.ZERO
	chair_moved.emit(false)

func _set_eye() -> void:
	seat_blend=smoothstep(0.,1.,_phase)
	if _align:
		rotation.y=lerpf(_seat_yaw,0.,seat_blend)
		pitch=lerpf(_seat_pitch,View.TILT,seat_blend)
		head.rotation.x=pitch
		_align=seat_blend<1.
	# Pivot at the operator's neck. Looking back cannot sweep the head through
	# a prop or push it behind the seat when turning 180 degrees.
	var offset:=_slide.lerp(Vector3(0.,0.,View.EYE.z-START.z),seat_blend)
	offset.y=lerpf(_height,View.EYE.y-position.y,seat_blend)
	head.position=basis.inverse()*offset

func title_camera(delta:float) -> void:
	# Hold both the lamp and the rescue line in the clear side of the frame.
	menu_clock += delta
	var drift:=sin(menu_clock*.13)*sway
	camera.global_position = Vector3(.027 + .028*drift, 1.023, .987)
	camera.look_at(Vector3(.104+.008*drift,.932,.194))
	var ratio:=maxf(1.,View.RESOLUTION.aspect()/maxf(1.,get_viewport().get_visible_rect().size.aspect()))
	camera.fov = rad_to_deg(2.*atan(tan(deg_to_rad(21.1))*ratio))

func turn_back() -> void:
	oriented=true
	_align=false
	turn_left = PI
	turning = true

func look(motion:Vector2) -> void:
	if not walking or cinematic:
		return
	turning = false
	if motion.length_squared()>.02: _align=false
	var factor := sensitivity * 0.00175 * camera.fov / 63.0
	rotate_y(-motion.x * factor)
	pitch = clampf(pitch - motion.y * factor * (-1 if invert else 1),-1.49,1.47)
	head.rotation.x = pitch
	if absf(rotation.y)>.026 or absf(pitch-View.TILT)>.026: oriented=true
	if seat_blend>0.: _set_eye()

func _axis(axis:JoyAxis) -> float:
	var raw := Input.get_joy_axis(device,axis)
	return signf(raw) * pow(maxf(0,absf(raw)-dead_zone)/(1.-dead_zone),1.6)

func _physics_process(delta:float) -> void:
	if cinematic:
		return
	var move := Vector2.ZERO
	if walking:
		var stick := Vector2(_axis(JOY_AXIS_RIGHT_X),_axis(JOY_AXIS_RIGHT_Y))
		if stick.length_squared() > 0.001:
			look(stick*delta*1460.0*look_speed/sensitivity)
		if turning:
			var amount := minf(turn_left,delta*9)
			rotate_y(amount)
			turn_left -= amount
			turning = turn_left>0.0
		move = Vector2(float(Input.is_physical_key_pressed(keys.right))-float(Input.is_physical_key_pressed(keys.left)),float(Input.is_physical_key_pressed(keys.backward))-float(Input.is_physical_key_pressed(keys.forward)))
		move += Vector2(_axis(JOY_AXIS_LEFT_X),_axis(JOY_AXIS_LEFT_Y))
		move = move.limit_length()
		zoom = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.get_joy_axis(device,JOY_AXIS_TRIGGER_LEFT)>0.45
		crouch = Input.is_physical_key_pressed(keys.lower) or Input.is_joy_button_pressed(device,JOY_BUTTON_LEFT_STICK)
	if seated and move.length_squared()>.0001:
		get_up()
	if seated: move=Vector2.ZERO
	var stride := (0.48 if crouch or zoom else 1.0)
	var direction := transform.basis * Vector3(move.x,0,move.y)
	var goal := direction * SPEED * stride
	velocity.x = move_toward(velocity.x,goal.x,delta*14.0)
	velocity.z = move_toward(velocity.z,goal.z,delta*14.0)
	velocity.y = maxf(velocity.y - 10*delta,-6.0)
	if tether:
		var horizontal := Vector2(position.x,position.z)
		var out := Vector2(velocity.x, velocity.z)
		if horizontal.length()>1.95 and horizontal.dot(out)>0:
			out = out.slide(horizontal.normalized())
			velocity.x = out.x
			velocity.z = out.y
	move_and_slide()
	if position.y < -1:
		reset()
	var dist := Vector2(get_position_delta().x,get_position_delta().z).length()
	travel += dist
	if travel > (0.48 if crouch else 0.75):
		travel = 0
		footfall.emit()
	bob = lerpf(bob, minf(1,dist/maxf(delta,0.001)/SPEED),1-exp(-10*delta))
	_height=lerpf(_height,1.04 if crouch else EYE,1-exp(-9*delta))
	_phase=move_toward(_phase,1. if seated else 0.,delta/SEAT_TIME)
	_set_eye()
	camera.position.y = (sin(travel*TAU/0.75)*0.013*bob+sin(Time.get_ticks_msec()*0.00175)*0.0022)*sway
	camera.rotation.z = lerpf(camera.rotation.z,-move.x*0.009*sway,1-exp(-6*delta))
	camera.fov = lerpf(camera.fov,resting_fov() * (0.57 if zoom else 1.0),1-exp(-12*delta))
	if walking:
		target = ray_target()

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
	if id in ["photo","notes"] and collider is CollisionObject3D:
		target_shape=collider.shape_owner_get_owner(collider.shape_find_owner(hit.shape)) as CollisionShape3D
	return id

func store() -> Dictionary:
	return {"at":position,"yaw":rotation.y,"pitch":pitch,"torch":torch.visible,"seated":seated}

func restore(data:Dictionary) -> void:
	reset()
	position = data.at
	if data.get("seated",false) and near_seat(): take_seat(true)
	rotation.y = data.yaw
	pitch = data.pitch
	head.rotation.x = pitch
	_align=false
	_set_eye()
	torch.visible = data.torch
