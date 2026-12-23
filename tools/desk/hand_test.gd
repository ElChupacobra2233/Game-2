extends SceneTree
## Pose continuity for both hands, including a raised red handset and the close-up keypad.
const Room := preload("res://world/room.gd")
const Traced := preload("res://../tools/station/traced.gd")
const View := preload("res://duty/view.gd")
var desk
var camera: Camera3D
var checks := 0
var errors := 0

func _init() -> void:
	call_deferred("run")

func verify(result: bool, description: String) -> void:
	checks += 1
	if not result:
		push_error(description)
		errors += 1

func step(frames: int) -> void:
	for frame in frames:
		desk._process(1./60.)

func framing() -> void:
	var cases := [
		[Vector3(.51,1.04,.84),50.], # Crouched, immediately beside the desk.
		[Vector3(0,1.51,1.24),63.],
		[View.EYE,View.FOV],
		[View.EYE,View.FOV,true], # Answer from the default seated angle.
		[Vector3(-.26,1.51,1.86),88.], # Near the end of the interaction ray.
		[Vector3(.15,1.51,1.43),28.5] # 50 degree lens while zooming.
	]
	for id in ["red","beige"]:
		var phone: Dictionary = desk._phones[id]
		var side: float = phone.side
		for pose in cases:
			camera.position = pose[0]*Vector3(side,1.,1.)
			camera.fov = pose[1]
			if pose.size()>2:
				View.seat(camera)
			else:
				camera.look_at(phone.handset.global_position)
			desk.sync({"hands":true,"receiver":id})
			var elbow_hidden := true
			var elbow_below_wrist := true
			var cuff_down := true
			for i in 34:
				step(1)
				var mat: ShaderMaterial = phone.arm._materials.Wool
				var cloth: Node3D = phone.arm._sleeve
				# The sleeve shader spends its first 62 mm turning toward the elbow.
				var direction: Vector3 = mat.get_shader_parameter("direction")
				var reach: float = mat.get_shader_parameter("reach")
				var end := cloth.to_global(Vector3.BACK*.062+direction*(reach-.062))
				var wrist := cloth.global_position
				elbow_below_wrist = elbow_below_wrist and camera.to_local(end).y<camera.to_local(wrist).y
				elbow_hidden = elbow_hidden and camera.is_position_behind(end)
				if i>19:
					cuff_down = cuff_down and cloth.global_basis.z.dot(camera.global_basis.y)<0.
			var tag := "%s at %s degrees" % [id,camera.fov]
			verify(elbow_hidden,"No open sleeve end visible during reach for "+tag)
			verify(elbow_below_wrist,"Elbow aims below wrist for "+tag)
			verify(cuff_down,"Cuff slopes below the wrist while lifting for "+tag)
			var at := camera.unproject_position(phone.handset.global_position)/root.get_visible_rect().size
			verify((at.x-.5)*side>.29 and (at.x-.5)*side<.405 and at.y>.35 and at.y<.81,"Grip stays by the screen edge for "+tag)
			var plug: Vector3 = phone.handset.to_global(phone.plug)
			verify(absf(plug.x)>1.38 or absf(plug.z)>.57 or plug.y>.758,"Plug clears the tabletop for "+tag)
			desk.sync({"hands":true,"receiver":""})
			step(35)

func held_motion() -> void:
	camera.position = Vector3(0,1.51,1.24)
	camera.look_at(Vector3(.011,.987,-.03))
	camera.fov = 63.
	var red: Dictionary = desk._phones.red
	var state := {"hands":true,"receiver":"red","danger":0.,"sway":1.}
	desk.sync(state)
	step(40)
	var low := INF
	var high := -INF
	var pressure := .0
	var attached := true
	for i in 260:
		step(1)
		low = minf(low,red.arm.offset.y)
		high = maxf(high,red.arm.offset.y)
		pressure = maxf(pressure,red.arm._pressure)
		var position: Vector3 = red.handset.to_global(Vector3(0,.024,0))
		attached = attached and position.distance_to(red.arm.global_position)<.0005
	verify(high-low>.004 and high-low<.01,"Breathing stays within 10 mm")
	verify(attached,"Arm follows breathing while in contact")
	state.danger = 1.
	desk.sync(state)
	step(90)
	verify(red.arm._pressure>pressure,"Dispatcher tightens her hold under stress")
	verify(red.arm._materials.Nail.get_shader_parameter("pressure")==red.arm._materials.Palm.get_shader_parameter("pressure"),"Nails and finger pressures agree")
	state.silence = true
	desk.sync(state)
	step(40)
	var frozen: Transform3D = red.handset.global_transform
	step(50)
	verify(red.handset.global_transform.is_equal_approx(frozen),"Held breath during silence")
	state.silence = false
	desk.sync(state)
	step(51)
	verify(not red.handset.global_transform.is_equal_approx(frozen),"Breathing resumes")
	state.sway = 0.
	desk.sync(state)
	step(1)
	var still: Transform3D = red.handset.global_transform
	step(61)
	verify(red.handset.global_transform.is_equal_approx(still) and red.arm._pressure==0.,"Movement preference zero")
	state.receiver = "beige"
	state.sway = 1.
	desk.sync(state)
	step(36)
	desk.dial_enter(camera,"62")
	desk._dialer._process(.5)
	step(1)
	var beige: Dictionary = desk._phones.beige
	var posed: Transform3D = beige.handset.global_transform
	step(60)
	verify(beige.handset.global_transform.is_equal_approx(posed) and beige.arm._pressure==0.,"Dial close-up remains steady")
	desk.dial_leave()
	desk.sync({"hands":true})
	step(35)

func grip_contact() -> void:
	for id in ["red","beige"]:
		var phone: Dictionary = desk._phones[id]
		var mat: ShaderMaterial = desk._mats.RedLacquer if id=="red" else desk._mats.IvoryResin
		desk.sync({"hands":true,"receiver":id,"lamp":true})
		step(5)
		verify(mat.get_shader_parameter("clasp")==.0,id+" open fingers cast no solid shadow")
		step(27)
		var space: Transform3D = mat.get_shader_parameter("hand_space")
		var crease := Vector3(-.026,-.011,-.029)
		var projected: Vector3 = space*phone.arm._rig.to_global(crease)
		verify(crease.distance_to(projected)<.00001,id+" contact follows the mirrored grip")
		verify(mat.get_shader_parameter("clasp")==1.,id+" full contact at the ear")
		var lit: ShaderMaterial = phone.arm._materials.Palm
		var cloth: ShaderMaterial = phone.arm._materials.Wool
		verify(Traced.takes(lit) and Traced.takes(cloth) and Room._power.x>0.,id+" warm light touches knuckles and flannel")
		desk.sync({"hands":true,"receiver":id,"power":false})
		step(2)
		verify(Room._power.x==0. and desk._fixture.task.light_energy==0.,id+" no phantom highlights after power loss")
		desk.sync({"hands":true,"receiver":id,"field_view":true})
		step(1)
		verify(mat.get_shader_parameter("clasp")==.0,id+" no grip shadow on a tucked receiver")
		desk.sync({"hands":true,"receiver":id})
		step(1)
		verify(mat.get_shader_parameter("clasp")==1.,id+" returning to the line restores the grip")
		desk.sync({"hands":true,"receiver":""})
		step(41)
		verify(mat.get_shader_parameter("clasp")==.0,id+" no ghost on the returned telephone")

func run() -> void:
	# A receiver is held at a place in the picture, and headless runs start with a square one.
	root.size = View.RESOLUTION
	camera = Camera3D.new()
	camera.position = Vector3(0,1.51,1.24)
	root.add_child(camera)
	camera.make_current()
	camera.look_at(Vector3(.011,.987,-.03))
	camera.fov = 63.
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	for id in ["red","beige"]:
		var phone: Dictionary = desk._phones[id]
		var pose: Transform3D = phone.handset.transform
		var side: float = phone.side
		verify(phone.arm==null,"No allocation without hands enabled")
		desk.sync({"hands":true,"receiver":id})
		step(6)
		verify(phone.reach>0. and phone.reach<1. and phone.lift==0.,"Reach precedes lift")
		verify(phone.arm.visible,"Reaching hand visible")
		verify(phone.arm._materials.Palm.get_shader_parameter("looseness")>.7,"Finger extension on approach")
		step(7)
		verify(phone.reach>=1. and phone.lift>0.,"Grip before motion")
		verify(phone.arm._materials.Palm.get_shader_parameter("looseness")<.01,"Finger closure during lift")
		var safe := true
		var attached := true
		for i in 21:
			step(1)
			safe = safe and phone.arm.global_transform.is_finite()
			var anchor: Vector3 = phone.handset.to_global(Vector3(0,.024,0))
			attached = attached and anchor.distance_to(phone.arm.global_position)<.0005
		verify(safe and attached,"Palm stays on arched receiver")
		verify(phone.lift==1. and phone.lead.visible,"Cord active at ear")
		verify(signf(phone.arm._rig.global_basis.determinant())==side,"Thumb orientation "+id)
		var point := camera.unproject_position(phone.handset.global_position)/root.get_visible_rect().size
		verify(signf(point.x-.5)==side,"Held on the corresponding side "+id)
		camera.rotate_y(.4)
		step(3)
		var moved := camera.unproject_position(phone.handset.global_position)/root.get_visible_rect().size
		verify(moved.distance_to(point)<.0015,"Stable across head turns")
		camera.rotate_y(-.4)
		if id=="beige":
			desk.dial_enter(camera,"62")
			desk._dialer._process(.5)
			step(3)
			var screen: Vector2 = desk._dialer._camera.unproject_position(phone.handset.global_position)
			verify(screen.x<0.,"Left receiver stays clear of keypad")
			desk.dial_leave()
		desk.sync({"hands":true,"receiver":""})
		step(20)
		verify(phone.lift==0. and phone.reach>0.,"Set down before release")
		step(11)
		verify(not phone.arm.visible and phone.handset.transform.is_equal_approx(pose),"Withdraw without shifting phone")
	desk.sync({"hands":true,"lift_red":1.})
	step(1)
	var red: Dictionary = desk._phones.red
	var y: float = red.handset.position.y
	desk.sync({"hands":true,"receiver":"red"})
	step(5)
	verify(red.handset.position.y>=y-.001,"Raised pose retained while reaching")
	desk.sync({"hands":true,"receiver":""})
	step(15)
	verify(red.reach==0. and red.lift==0. and not red.arm.visible,"Abort during reach")
	desk.sync({"hands":true,"receiver":"red"})
	step(36)
	desk.sync({"hands":false,"receiver":"red"})
	step(1)
	verify(not red.arm.visible and red.lift==1.,"Disable hands while preserving active call")
	desk.sync({"hands":true,"receiver":"red"})
	step(1)
	verify(red.arm.visible and red.lift==1. and red.reach==1.,"Enable hands on existing call")
	desk.sync({"hands":true,"receiver":""})
	step(35)
	framing()
	grip_contact()
	held_motion()
	print("Grip checks: %d, failures: %d" % [checks,errors])
	quit(1 if errors else 0)
