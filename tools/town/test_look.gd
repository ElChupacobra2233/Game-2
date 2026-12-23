extends SceneTree
## She looks where she likes while she walks: forward, backward, sideways and slantwise, with
## the mouse and with the arrow keys, and as far as she would standing still. The arrow keys are
## there for laptops, where Windows stops the touchpad as long as a key is held down.
## Needs no station: godot --headless --path game -s ../tools/town/test_look.gd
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
	print("looking while walking: %d checks, %d faults" % [checks,bad])
	quit(1 if bad else 0)
