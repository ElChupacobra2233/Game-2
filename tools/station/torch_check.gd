extends SceneTree
## The flashlight tells the shaders where its beam goes, follows the eyes a
## moment late and leaves nothing lit when it is switched off.

const Torch := preload("res://world/torch.gd")
var failures := 0

func _init() -> void: run.call_deferred()

func check(ok: bool, what: String) -> void:
	if ok: return
	failures += 1
	printerr("FAIL: ",what)

func settle(count: int) -> void:
	for i in count: await physics_frame
	await process_frame

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	game.record.directory = "user://torch"
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	game.record.erase("auto")
	game.record.erase("settings")
	root.add_child(game)
	await settle(3)
	game.begin()
	await settle(3)
	var torch: Torch = game.player.torch
	check(not torch.visible and torch._told.w<=0.,"Dark until it is wanted")
	torch.sway = 0.
	game.player.restore({"at":Vector3(0.,.005,5.),"yaw":PI,"pitch":0.,"torch":true})
	await settle(20)
	var eye: Camera3D = game.player.camera
	var ahead := -eye.global_basis.z
	check(torch._told.w>.9*Torch.POWER,"The coil comes up")
	check((-torch.global_basis.z).angle_to(ahead)<.08,"The beam crosses the line of sight")
	var patch := Vector3(torch._patch.x,torch._patch.y,torch._patch.z)
	check(absf(patch.z-7.95)<.2 and absf(patch.x)<.4,"The lit patch lies on the south door, at %s" % patch)
	check(torch._face.z<-.9,"The patch looks back into the hall")
	check(torch._patch.w>0.,"The patch sends light back")
	# Turn quickly: the hand is late, but not far, and then it arrives.
	game.player.rotate_y(.8)
	await process_frame
	await process_frame
	var first := -torch.global_basis.z
	await settle(60)
	var rest := -torch.global_basis.z
	check(rest.angle_to(-eye.global_basis.z)<.08,"The hand arrives")
	var late := first.angle_to(rest)
	check(late>.04 and late<=Torch.TRAIL+.001,"The hand is late by %.3f" % late)
	# Shaders tell this lamp from others by one number, with and without shadows.
	game.prefs.shadows = false
	game._apply()
	check(not torch.shadow_enabled and is_equal_approx(torch.light_specular,Torch.PLAIN),"Tag without shadows")
	game.prefs.shadows = true
	game._apply()
	check(torch.shadow_enabled and is_equal_approx(torch.light_specular,Torch.CASTS),"Tag with shadows")
	var code: String = load("res://world/torch.gdshaderinc").code
	check(code.contains("TORCH_CASTS = %s" % (2.*Torch.CASTS)) and code.contains("TORCH_PLAIN = %s" % (2.*Torch.PLAIN)),"Both sides agree about the tags")
	torch.visible = false
	await settle(2)
	check(torch._told==Vector4.ZERO and torch._patch==Vector4.ZERO,"Nothing stays lit")
	await game.sound.drain()
	game.queue_free()
	await process_frame
	await process_frame
	print("Torch: ","OK" if failures==0 else "%d failures" % failures)
	quit(1 if failures else 0)
