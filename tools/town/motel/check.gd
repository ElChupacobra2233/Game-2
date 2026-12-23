extends SceneTree
## Plays every call of room six once, without a picture:
##     godot --headless --path game -s ../tools/town/motel/check.gd
var wrong := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var host = (load("res://town/place.gd") as GDScript).new()
	root.add_child(host)
	host.position = Vector3(-700.,0.,-100.)
	var six = (load("res://town/motel/room_six.gd") as GDScript).new()
	six.build(host,Transform3D(Basis(Vector3.UP,.7),Vector3(3.,2.8,-4.)))
	await _wait(3)
	_same("the old bottle can be used",_free(six,"old_valve"),true)
	_same("the new one is not there yet",_free(six,"new_valve"),false)
	six.open(true,.3)
	await _wait(30)
	_same("the door is open",six.door,1.)
	six.bottle(true)
	await _wait(2)
	_same("the new bottle can be used",_free(six,"new_valve"),true)
	for step in [1,2,3]:
		six.work(step,.3)
		await _wait(40)
	_same("the collar sits on the new bottle",six._over,1.)
	_same("the needle has risen",six._pressure>.5,true)
	six.breath(1.)
	six.green(.4)
	six.ora(true)
	six.lamp(false,.5)
	await _wait(40)
	_same("the lantern is out",six._burning,0.)
	six.show_state("gone")
	await _wait(2)
	_same("Ora stays while the room changes",six.visitor.visible,true)
	_same("nobody sits there",six.woman.visible or six.amos.visible,false)
	_same("nothing hangs in the air",_free(six,"collar") or _free(six,"old_valve") or _free(six,"new_valve"),false)
	six.lamp(true,.2)
	six.ora(false)
	six.receiver(true)
	six.open(false,.2)
	await _wait(30)
	_same("the door is shut",six.door,0.)
	six.close()
	host.free()
	print("room six: ","all well" if wrong==0 else "%d wrong" % wrong)
	quit(1 if wrong else 0)

func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
		await process_frame

func _free(six: Node, action: String) -> bool:
	for body: Node in six.find_children("*","StaticBody3D",true,false):
		if body.get_meta("action","")==action: return not (body.get_child(0) as CollisionShape3D).disabled
	return false

func _same(what: String, got: Variant, due: Variant) -> void:
	if got==due or (got is float and is_equal_approx(got,due)): return
	wrong += 1
	push_error("Not so: "+what+", but "+str(got))
