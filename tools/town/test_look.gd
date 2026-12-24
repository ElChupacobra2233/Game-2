extends SceneTree
## She looks where she likes while she walks: forward, backward, sideways and slantwise, with
## the mouse and with the arrow keys, and as far as she would standing still. The arrow keys are
## there for laptops, where Windows stops the touchpad as long as a key is held down. For the same
## laptops two quick presses forward keep her walking, with nothing held down.
## Needs no station: godot --headless --fixed-fps 60 --path game -s ../tools/town/test_look.gd
const Operator := preload("res://dispatcher.gd")
const WAYS := {"forward":[KEY_W],"back":[KEY_S],"left":[KEY_A],"right":[KEY_D],"slantwise":[KEY_W,KEY_D],"slantwise back":[KEY_S,KEY_A],"nowhere":[]}
var checks := 0
var bad := 0
var she
func _init() -> void: run.call_deferred()
func want(good: bool, what: String) -> void:
	checks += 1
	if good: return
	bad += 1
	print("FAIL  "+what)
func press(codes: Array, on: bool) -> void:
	for code in codes:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = on
		Input.parse_input_event(event)
	Input.flush_buffered_events()
func stand() -> void:
	she.reset()
	she.walking = true
	she.position = Vector3(0,.005,0)
	for i in 12: await physics_frame
func run() -> void:
	var floor_ := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(80,1,80)
	floor_.position.y = -.5
	floor_.add_child(shape)
	root.add_child(floor_)
	she = Operator.new()
	root.add_child(she)
	var still := {}
	for way in WAYS.keys().filter(func(id): return id=="nowhere")+WAYS.keys().filter(func(id): return id!="nowhere"):
		for hand in ["mouse","arrows"]:
			await stand()
			press(WAYS[way],true)
			var from: Vector3 = she.position
			var yaw: float = she.rotation.y
			var up: float = she.pitch
			var turned := 0.
			var trod := 0.
			if hand=="arrows": press([KEY_RIGHT,KEY_DOWN],true)
			for i in 60:
				if hand=="mouse": she.look(Vector2(7,-2))
				await physics_frame
				turned += absf(wrapf(she.rotation.y-yaw,-PI,PI))
				yaw = she.rotation.y
				trod += Vector2(she.position.x-from.x,she.position.z-from.z).length()
				from = she.position
			press([KEY_RIGHT,KEY_DOWN]+WAYS[way],false)
			var tilt := absf(she.pitch-up)
			if way=="nowhere": still[hand] = [turned,tilt]
			want(turned>.6,"%s, %s: the view turned only %.2f" % [way,hand,turned])
			want(tilt>.12,"%s, %s: the view went up or down only %.2f" % [way,hand,tilt])
			want(absf(turned-still[hand][0])<.06 and absf(tilt-still[hand][1])<.06,"%s, %s: another turn than standing still: %.2f %.2f, not %s" % [way,hand,turned,tilt,still[hand]])
			want(trod>1.3 if way!="nowhere" else trod<.05,"%s, %s: she walked %.2f m" % [way,hand,trod])
	# Her feet go where she looks now, not where she looked when the key went down.
	await stand()
	press([KEY_W],true)
	for i in 30: await physics_frame
	for i in 40:
		she.look(Vector2(22,0))
		await physics_frame
	for i in 20: await physics_frame
	var ahead: Vector3 = -she.global_basis.z
	want(Vector2(she.velocity.x,she.velocity.z).normalized().dot(Vector2(ahead.x,ahead.z).normalized())>.995,"she walks on where she looked before")
	press([KEY_W],false)
	# While she chooses an answer, up and down belong to the list.
	await stand()
	she.list_open = true
	var level: float = she.pitch
	press([KEY_DOWN],true)
	for i in 30: await physics_frame
	want(is_equal_approx(she.pitch,level),"the view goes down while an answer is chosen")
	press([KEY_DOWN],false)
	she.list_open = false
	# A short press for aiming.
	await stand()
	press([KEY_RIGHT],true)
	for i in 4: await physics_frame
	press([KEY_RIGHT],false)
	for i in 20: await physics_frame
	want(absf(she.rotation.y)>.001 and absf(she.rotation.y)<.05,"a short press turns by %.3f" % absf(she.rotation.y))
	# Whoever walks with the arrow keys keeps them for that.
	await stand()
	she.keys.forward = KEY_UP
	she.keys.right = KEY_RIGHT
	level = she.pitch
	press([KEY_UP,KEY_RIGHT],true)
	for i in 40: await physics_frame
	want(is_equal_approx(she.pitch,level) and is_zero_approx(she.rotation.y),"keys that walk turn the view")
	want(Vector2(she.position.x,she.position.z).length()>.8,"the arrow keys do not walk any more")
	press([KEY_UP,KEY_RIGHT],false)
	she.keys = preload("res://controls.gd").STANDARD.duplicate()
	# The mouse of a desk and the touchpad of a laptop.
	for pad in [false,true]:
		she._still = 0
		she._under_way = 0
		she._held = 0.
		for walk in 3:
			for i in 30: she.mouse_moved()
			press([KEY_W],true)
			for i in 100:
				if not pad and i%4==0: she.mouse_moved()
				await physics_frame
			press([KEY_W],false)
		want(she.touchpad_stops()==pad,"a %s is taken for the other" % ("touchpad" if pad else "mouse"))
	# The next time the same laptop has a mouse.
	press([KEY_W],true)
	for i in 100:
		she.mouse_moved()
		await physics_frame
	want(she.mouse_follows() and not she.touchpad_stops(),"a mouse is still taken for a touchpad")
	press([KEY_W],false)
	# At the wheel one looks ahead for a long time, with W down.
	she._still = 60
	she._under_way = 20
	she._held = 4.5
	she.driven = true
	press([KEY_W],true)
	for i in 400: await physics_frame
	press([KEY_W],false)
	she.driven = false
	want(not she.touchpad_stops(),"whoever drives without looking around has a touchpad")
	await _walk_on()
	print("looking while walking: %d checks, %d faults" % [checks,bad])
	quit(1 if bad else 0)

func tap(code: int, down := 4, up := 6) -> void:
	press([code],true)
	for i in down: await physics_frame
	press([code],false)
	for i in up: await physics_frame

func trod(ticks: int, sweep := 0.) -> float:
	var from: Vector3 = she.position
	for i in ticks:
		if sweep!=0.: she.look(Vector2(sweep,0))
		await physics_frame
	return Vector2(she.position.x-from.x,she.position.z-from.z).length()

## Two quick presses forward: she keeps walking, and nothing is held down.
func _walk_on() -> void:
	for kind in ["a mouse","a touchpad","press once"]:
		she.pad_stops = kind=="a touchpad"
		she.holds = kind!="press once"
		await stand()
		await tap(KEY_W)
		for i in 30: await physics_frame
		want(await trod(60)<.02,"%s: one press keeps her walking" % kind)
		await tap(KEY_W)
		for i in 40: await physics_frame
		await tap(KEY_W)
		for i in 30: await physics_frame
		want(await trod(60)<.02,"%s: two slow presses keep her walking" % kind)
		await tap(KEY_W)
		await tap(KEY_W)
		for i in 30: await physics_frame
		var yaw: float = she.rotation.y
		var way := await trod(60,7.)
		if kind=="a mouse":
			want(way<.02,"a mouse: two quick presses keep her walking")
			continue
		want(way>1.2,"%s: after two quick presses she walked only %.2f m" % [kind,way])
		want(absf(wrapf(she.rotation.y-yaw,-PI,PI))>.6,"%s: the view does not turn while she keeps walking" % kind)
		for end: Array in [["W",KEY_W],["S",KEY_S],["the key that uses things",KEY_E]]:
			if not she.walks_on:
				await tap(KEY_W)
				await tap(KEY_W)
			want(she.walks_on,"%s: she does not start again" % kind)
			await tap(end[1])
			for i in 30: await physics_frame
			want(not she.walks_on and await trod(40)<.02,"%s: %s does not stop her" % [kind,end[0]])
		await tap(KEY_W)
		await tap(KEY_W)
		she.walking = false
		for i in 3: await physics_frame
		she.walking = true
		for i in 30: await physics_frame
		want(await trod(40)<.02,"%s: she walks on after a page was open" % kind)
	# Against a wall.
	she.pad_stops = true
	she.holds = true
	await stand()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(20,4,1)
	wall.position = Vector3(0,2,-2.5)
	wall.add_child(shape)
	root.add_child(wall)
	await tap(KEY_W)
	await tap(KEY_W)
	for i in 60: await physics_frame
	want(she.walks_on,"she stops before the wall")
	for i in 150: await physics_frame
	want(not she.walks_on,"she walks on against a wall")
