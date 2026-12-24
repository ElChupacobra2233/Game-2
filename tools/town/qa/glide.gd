extends SceneTree
## How evenly her eyes move and turn at a given number of pictures a second.
##
##     for n in 40 60 75 144; do godot --headless --fixed-fps $n --path game -s ../tools/town/qa/glide.gd; done
##
## The feet have sixty ticks a second. With `smooth` (dispatcher.gd) no picture may stand
## still or jump while she walks or turns, without it a line shows what it was like. The mouse
## has to turn the view exactly as far as before, and the feet have to come exactly as far.
const Operator := preload("res://dispatcher.gd")
var wrong := 0

## Looks when everybody has moved, as the picture does.
class Last extends Node:
	signal seen
	func _init() -> void: process_priority = 1000
	func _process(_dt: float) -> void: seen.emit()

func _init() -> void: run.call_deferred()

func check(ok: bool, what: String) -> void:
	if ok: return
	wrong += 1
	print("  WRONG  ",what)

func press(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func walk(smooth: bool) -> Dictionary:
	Engine.physics_jitter_fix = 0. if smooth else .5
	var world := Node3D.new()
	root.add_child(world)
	var floor_ := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(200.,1.,200.)
	shape.position.y = -.5
	floor_.add_child(shape)
	world.add_child(floor_)
	var one = Operator.new()
	world.add_child(one)
	one.smooth = smooth
	var end := Last.new()
	world.add_child(end)
	one.sway = 0.
	one.roam(true)
	one.walking = true
	one.position = Vector3(0.,.005,0.)
	for i in 20: await end.seen
	press(KEY_W,true)
	for i in 60: await end.seen
	var steps := []
	var last: Vector3 = one.camera.global_position
	var from: Vector3 = one.position
	var frames := 0
	var ticks := Engine.get_physics_frames()
	for i in 240:
		await end.seen
		# The free look: a mouse that moves evenly.
		var before: float = one.rotation.y
		one.look(Vector2(1.,0.) if i%2 else Vector2(-1.,0.))
		check(absf(absf(one.rotation.y-before)-.00175)<1e-6,"The mouse turned the view by %f" % absf(one.rotation.y-before))
		var now: Vector3 = one.camera.global_position
		steps.append(Vector2(now.x-last.x,now.z-last.z).length())
		last = now
		frames += 1
	var speed: float = one.position.distance_to(from)/((Engine.get_physics_frames()-ticks)/60.)
	press(KEY_W,false)
	for i in 60: await end.seen
	check(one.camera.global_position.distance_to(one.position+Vector3(0.,one.camera.global_position.y-one.position.y,0.))<.001,"The eyes do not come to rest over the feet")
	press(KEY_RIGHT,true)
	for i in 60: await end.seen
	var turns := []
	var yaw: float = one.rotation.y
	for i in 240:
		await end.seen
		turns.append(absf(wrapf(one.rotation.y-yaw,-PI,PI)))
		yaw = one.rotation.y
	press(KEY_RIGHT,false)
	# Being put somewhere is no step.
	var elsewhere := Vector3(20.,.005,20.)
	one.position = elsewhere
	await end.seen
	check(Vector2(one.camera.global_position.x-20.,one.camera.global_position.z-20.).length()<.02,"She glides to a place where she was put")
	world.queue_free()
	await process_frame
	return {"walk":spread(steps),"turn":spread(turns),"speed":speed}

## A stair of fifteen centimetres a step. The eyes go up it without standing still or leaping.
func climb() -> void:
	var world := Node3D.new()
	root.add_child(world)
	for k in 30:
		var tread := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(4.,.15,.34 if k else 8.)
		tread.add_child(shape)
		tread.position = Vector3(0.,.15*k-.075,-.34*k+(0. if k else 3.83))
		world.add_child(tread)
	var one = Operator.new()
	world.add_child(one)
	one.smooth = true
	one.sway = 0.
	one.roam(true)
	one.walking = true
	one.position = Vector3(0.,.005,1.5)
	var end := Last.new()
	world.add_child(end)
	for i in 20: await end.seen
	press(KEY_W,true)
	var last: Vector3 = one.camera.global_position
	var most := 0.
	var still := 0
	var fps := 1./root.get_process_delta_time()
	for i in int(fps*4.):
		await end.seen
		var now: Vector3 = one.camera.global_position
		most = maxf(most,now.distance_to(last)*fps)
		if i>fps*.5 and now.distance_to(last)<.0005: still += 1
		last = now
	press(KEY_W,false)
	print("GLIDE  stairs  up %.2f m, %d pictures stand still, at most %.1f m/s" % [one.position.y,still,most])
	check(one.position.y>1.5,"She does not get up the stairs")
	check(still==0,"The eyes stand still on the stairs")
	world.queue_free()
	await process_frame

func spread(all: Array) -> Dictionary:
	var sum := 0.
	for v: float in all: sum += v
	var mean := sum/all.size()
	return {"still":all.filter(func(v): return v<mean*.05).size(),"least":all.min()/mean,"most":all.max()/mean}

func run() -> void:
	var speed := 0.
	for smooth in [false,true]:
		var got := await walk(smooth)
		print("GLIDE  %s  walk %3d of 240 stand still, %.2f to %.2f of the mean   turn %3d, %.2f to %.2f   %.4f m/s" % ["after " if smooth else "before",
			got.walk.still,got.walk.least,got.walk.most,got.turn.still,got.turn.least,got.turn.most,got.speed])
		if smooth:
			for what in ["walk","turn"]: check(got[what].least>.9 and got[what].most<1.1,"The %s is uneven" % what)
			check(absf(got.speed-speed)<.002,"She walks at another speed")
		speed = got.speed
	await climb()
	print("GLIDE  ","ok" if wrong==0 else "NOT OK")
	quit(mini(wrong,1))
