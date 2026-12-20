extends SceneTree
## Verify that the middle finger follows the operating stroke and clears the return.
const Plate := preload("res://world/entry_contact.gd")
const TARGET := Vector3(-.015,-.010,.0)
var desk
var camera: Camera3D
var checks := 0
var errors := 0

func _init() -> void:
	call_deferred("run")

func verify(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		push_error(what)
		errors += 1

func pads(hand) -> PackedVector3Array:
	# Independent sampling of the authored skin and nail vertices. Apply
	# the grip shader's wrist action and finger closure in local metres.
	var points := PackedVector3Array()
	var mesh: Mesh = hand._hand.mesh
	for i in mesh.get_surface_count():
		var surface: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for p in surface:
			var wrist := smoothstep(.026,.086,p.z)
			var thumb := smoothstep(.001,.016,p.z)
			var fold := 1.-smoothstep(-.023,.013,p.y)
			var curl := fold*smoothstep(-.036,-.011,p.z)
			var finger := Vector3(.007*thumb*fold,curl*(.017-.018*thumb),curl*(.011-.031*thumb))
			points.append(p+Vector3(.031,.0,-.009)*wrist+finger)
	return points

func strike(sway: float, skin: PackedVector3Array, center: Vector3) -> void:
	desk.sync({"hands":true,"sway":sway})
	desk.knock_enter(camera,center)
	var hand = desk._knock
	var initial: Transform3D = hand.global_transform
	var at_rest: float = center.z-hand.to_global(hand.CONTACT).z
	verify(at_rest>=.026 and at_rest<.058,"Wrist within reach of the strike plate")
	var edge: Vector2 = camera.unproject_position(center+Vector3(-.031,-.021,.0))
	var min_x := INF
	for pt in skin:
		var pix := camera.unproject_position(initial*pt)
		if pix.y<=edge.y:
			min_x = minf(min_x,pix.x)
	verify(min_x>edge.x,"TAP PLATE legend remains visible")
	desk.knock_tap()
	var hit := center+TARGET+Vector3.BACK*.006
	verify(hand.to_global(hand.CONTACT).distance_to(hit)<.0001,"Impact on input")
	verify(hand._shadow.visible and absf(hand._shadow.global_position.z-hit.z)<.001,"Contact shadow follows the diaphragm")
	var lowest := INF
	var most := .0
	var opening := false
	var arm_ok := true
	var sleeve = hand._sleeve
	var mat: ShaderMaterial = hand._materials.Wool
	for frame in 51:
		if frame>0:
			desk._process(.005)
		var transform: Transform3D = hand.global_transform
		var time := frame*.005
		var depth := center.z+.006*exp(-37.*time)*cos(57.*time)*(1.-smoothstep(.057,.13,time))
		var separation: float = depth-hand.to_global(hand.CONTACT).z
		if time>.07:
			most = maxf(most,separation)
			opening = opening or separation>.022
		var end: Vector3 = mat.get_shader_parameter("direction")
		var reach: float = mat.get_shader_parameter("reach")
		var elbow: Vector3 = sleeve.to_global(Vector3.BACK*.062+end*(reach-.062))
		arm_ok = arm_ok and camera.is_position_behind(elbow) and elbow.y<sleeve.global_position.y
		# Only points nearest to impact need validating after the first
		# 50 ms. Skin can sink into the spring surface by up to 0.5 mm.
		if time>.05 and frame%10!=0:
			continue
		for pt in skin:
			lowest = minf(lowest,depth-(transform*pt).z)
	verify(lowest>-.0005 and lowest<.0001,"Plate contact, separation %.3f mm" % (1000.*lowest))
	verify(opening and most>at_rest and most<.092,"One restrained recoil")
	verify(arm_ok,"Sleeve end stays below the operator's wrist and out of sight")
	verify(initial.origin.distance_to(hand.global_position)<.0015,"Returned by the next allowed input")
	desk.knock_tap()
	verify(hand.to_global(hand.CONTACT).distance_to(hit)<.0001,"Second strike after 250 ms")
	desk.knock_leave()
	desk.knock_tap()
	verify(not hand.visible and not hand._shadow.visible,"A strike outside the close-up cannot call back the player's hand")

func run() -> void:
	root.size = Vector2i(1280,720)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	Plate.new().frame(camera)
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	desk.sync({"hands":false})
	desk.knock_enter(camera)
	desk.knock_tap()
	verify(desk._knock==null,"No first-person rig when disabled")
	desk.knock_leave()
	desk.sync({"hands":true})
	desk.knock_enter(camera)
	var hand = desk._knock
	verify(hand.visible and hand._materials.Palm.get_shader_parameter("knocking"),"Closed fist")
	verify(hand._materials.Nail.get_shader_parameter("knocking"),"Nails follow the closed hand")
	verify(hand._target.distance_to(Plate.CENTER+TARGET)<.0001,"Default strike matches the station")
	var folded := pads(hand)
	desk.knock_leave()
	for amount in [.0,.72,1.]:
		strike(amount,folded,Plate.CENTER)
	desk.knock_enter(camera)
	desk.knock_tap()
	desk.sync({"hands":false})
	desk._process(.02)
	verify(not hand.visible,"Hand preference hides a live gesture")
	desk.knock_leave()
	desk.sync({"hands":true,"receiver":"red"})
	desk._process(.1)
	var arm = desk._phones.red.arm
	verify(arm.visible and not hand.visible,"The receiver has an independent grip")
	verify(arm._materials.Palm.get_shader_parameter("knocking")!=true,"No closure left on the telephone")
	print("Knock checks: %d, failures: %d" % [checks,errors])
	quit(1 if errors else 0)
