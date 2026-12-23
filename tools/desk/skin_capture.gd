extends SceneTree
## The operator's hands in the light of the furnished room, without the rest
## of the station. The pose is taken through the player's own lens. Then the
## camera leans in from the same place.
## usage: … -s ../tools/desk/skin_capture.gd -- --dir=OUT pose[+option…] …
## options: wide (the whole picture) w=METRES d=X_Y_Z f=FRAMES into the reach
## f=0…11 names the switch for the pose strike
## f=1 and more shows key and wheel letting go, in steps of 1/240 s
## at=X_Y_Z (what to lean towards, in millimetres of the model)
## nolamp notubes dark flash torch noshadow local (print the eye in the space of the hand)
const Atmosphere := preload("res://world/atmosphere.gd")
const Room := preload("res://world/room.gd")
const Stock := preload("res://world/stock.gd")
const EYE := Vector3(0.,1.015,1.095)
const POSES := ["approach","reach","red","back","chair","dial","rest","swing","come","beige","key","wheel","pencil","knock","recoil"]
var folder := ProjectSettings.globalize_path("res://../build/desk/skin")
var desk
var camera := Camera3D.new()
var close := Camera3D.new()
var vignette := ShaderMaterial.new()
var torch

func _init() -> void: run.call_deferred()

func step(count: int, each := 1./60.) -> void:
	for i in count:
		desk._process(each)
		if desk._dialer.focused: desk._dialer._process(each)
		if desk._vhf.focused: desk._vhf._process(each)

func state(hand: String, more := {}) -> void:
	var s := {"receiver":hand,"hands":true,"power":true,"lamp":true,"sway":.72,"danger":.2,"frequency":"155.7"}
	s.merge(more,true)
	desk.sync(s)

func seat() -> void:
	camera.position = EYE
	camera.rotation = Vector3(-.061,0.,0.)
	camera.fov = 44.5

func look(at: Vector3, angles: Vector3, lens: float) -> void:
	camera.position = at
	camera.rotation = angles
	camera.fov = lens

## Take the pose. Returns the point to lean towards and the width of the frame there.
func pose(id: String, frames := 0) -> Array:
	desk.dial_leave()
	desk.radio_leave()
	desk.knock_leave()
	desk.write(Vector3.ZERO,false,false)
	seat()
	state("")
	step(150)
	match id:
		"approach","reach","red":
			state("red")
			step(frames if frames>0 else {"approach":6,"reach":12,"red":90}[id])
			return [desk._phones.red.arm._hand,Vector3(0.,-.004,-.014),.19]
		"back":
			# The same grip from the side of the lamp.
			state("red")
			step(90)
			return [desk._phones.red.arm._hand,Vector3(0.,.0,.02),.24]
		"chair":
			# The local set, taken without the keypad in view.
			state("beige",{"number":"2174"})
			step(frames if frames>0 else 90)
			return [desk._phones.beige.arm._hand,Vector3(0.,-.004,-.014),.19]
		"dial","rest","swing","come","beige":
			desk.dial_enter(camera,"21")
			step(80)
			if id=="dial":
				desk._dialer.update_digits("217")
				step(4)
				return [desk._dialer._index._hand,Vector3(.035,.02,-.01),.17]
			if id=="rest": return [desk._dialer._index._hand,Vector3(.035,.02,-.01),.17]
			state("beige",{"number":"2174"})
			step(frames if frames>0 else {"swing":6,"come":14,"beige":90}[id])
			return [desk._phones.beige.arm._hand,Vector3(0.,-.004,-.014),.19]
		"strike":
			# Down on a switch: f=0 to 11 in the order of the pad.
			desk.dial_enter(camera,"21")
			step(80)
			desk._dialer._focus_key(frames)
			step(30)
			desk._dialer._activate(frames)
			# Four more frames pass before the picture is taken; the finger stays down for a tenth of a second.
			step(1)
			return [desk._dialer._index._hand,Vector3(.035,.02,-.01),.17]
		"key","wheel":
			desk.radio_enter(camera,"155.7")
			step(80)
			desk._vhf._touch(1 if id=="key" else 4)
			# The finger rests on the switch for a twentieth of a second.
			while desk._vhf._reach.age<desk._vhf._reach.LAND+.01: step(1,1./240.)
			step(frames,1./240.)
			return [desk._vhf._reach._hand,Vector3(.045,.02,-.01),.17]
		"pencil":
			look(Vector3(-.438,1.294,1.245),Vector3(-.451,-.218,0.),28.875)
			state("",{"field_view":true})
			desk.write(Vector3(-.322,.766,.318),true,true)
			step(30)
			return [desk._writer._hand,Vector3(.06,.035,.01),.20]
		"knock","recoil":
			look(Vector3(-.437,1.452,7.137),Vector3.ZERO,54.)
			camera.look_at(Vector3(-.548,1.391,7.94))
			desk.knock_enter(camera)
			step(30)
			desk.knock_tap()
			if id=="recoil": step(6)
			return [desk._knock._hand,Vector3(0.,.0,-.01),.20]
	return []

func shoot(arg: String) -> void:
	var bits := arg.split("+")
	var frames := 0
	for b in bits:
		if b.begins_with("f="): frames = int(b.substr(2))
	var at := pose(bits[0],frames)
	if at.is_empty():
		push_error("Unknown pose "+arg)
		return
	Room.lamp(0. if "nolamp" in bits or "dark" in bits else 1.)
	desk._fixture.power(not ("nolamp" in bits or "dark" in bits))
	Room.tubes(0. if "notubes" in bits or "dark" in bits else 1.,not "dark" in bits)
	Room.lightning(1. if "flash" in bits else 0.)
	if torch==null and "torch" in bits:
		torch = load("res://world/torch.gd").new()
		camera.add_child(torch)
	if torch!=null: torch.visible = "torch" in bits
	desk._fixture.task.shadow_enabled = not "noshadow" in bits
	desk._fixture.task.light_specular = Room.SHADOWED if desk._fixture.task.shadow_enabled else .5
	var eye: Camera3D = root.get_camera_3d()
	var hand: MeshInstance3D = at[0]
	var point := hand.global_transform*(at[1] as Vector3)
	var width: float = at[2]
	for b in bits:
		if b.begins_with("w="): width = float(b.substr(2))
		if b.begins_with("at="):
			var m := b.substr(3).split_floats("_")
			point = hand.global_transform*(Vector3(m[0],m[1],m[2])*.001)
	close.global_position = eye.global_position
	close.near = .02
	if "wide" in bits: close.global_transform = eye.global_transform
	else:
		if (point-close.global_position).length()>.01: close.look_at(point,eye.global_basis.y)
	for b in bits:
		if b.begins_with("d="):
			# Another place to stand, given round the hand.
			var v := b.substr(2).split_floats("_")
			close.global_position = point+Vector3(v[0],v[1],v[2])
			close.look_at(point)
	var size := Vector2(root.size)
	close.fov = eye.fov if "wide" in bits else rad_to_deg(2.*atan(.5*width*size.y/size.x/(point-close.global_position).length()))
	close.make_current()
	for i in 2: await physics_frame
	for i in 12 if "torch" in bits else 2: await process_frame
	RenderingServer.force_draw(true)
	var image: Image = root.get_texture().get_image()
	image.save_png(folder.path_join(arg.replace("+","_").replace("=","")+".png"))
	if "local" in bits: print("  seen from ",hand.global_transform.affine_inverse()*close.global_position," up ",hand.global_basis.inverse()*close.global_basis.y," towards ",hand.global_basis.inverse()*-close.global_basis.z)
	print(arg," fov %.1f  distance %.3f  primitives %d"%[close.fov,(point-close.global_position).length(),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	camera.make_current()

func run() -> void:
	var wanted := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="): folder = arg.trim_prefix("--dir=")
		else: wanted.append(arg)
	DirAccess.make_dir_recursive_absolute(folder)
	root.msaa_3d = Viewport.MSAA_4X
	var world := Node3D.new()
	root.add_child(world)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	Atmosphere.fill(sky.environment)
	world.add_child(sky)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var film := ColorRect.new()
	layer.add_child(film)
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.shader = preload("res://ui/lens.gdshader")
	vignette.set_shader_parameter("amount",.021)
	film.material = vignette
	world.add_child(camera)
	world.add_child(close)
	camera.near = .02
	seat()
	camera.make_current()
	desk = load("res://desk/desk.gd").new()
	world.add_child(desk)
	desk.set_process(false)
	var paper := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2(.62,.44)
	paper.mesh = sheet
	var card := StandardMaterial3D.new()
	card.albedo_color = Color(.80,.77,.68)
	card.roughness = .93
	paper.material_override = Stock.from(card)
	world.add_child(paper)
	paper.transform = Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(-.34,.7655,.30))
	paper.visible = false
	await process_frame
	for arg in wanted if not wanted.is_empty() else PackedStringArray(POSES):
		paper.visible = arg.begins_with("pencil")
		await shoot(arg)
	quit()
