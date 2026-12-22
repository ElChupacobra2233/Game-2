extends SceneTree
## The actual writing hand, including both live receivers and paper overhangs.
const Room := preload("res://world/room.gd")
const Traced := preload("res://../tools/station/traced.gd")
const Field := preload("res://art/field_view.gd")
const PENCIL := Vector3(.727,.647,.227)
const CIDER := Vector3(-.322,.766,.318)
var camera: Camera3D
var desk
var count := 0
var errors := 0
var state := {"field_view":true,"hands":true,"sway":1.,"time":983.}

func _init() -> void:
	call_deferred("run")

func verify(value: bool, label: String) -> void:
	count += 1
	if not value:
		push_error(label)
		errors += 1

func update(frames := 1) -> void:
	for frame in frames:
		desk._process(1./60.)

func stroke() -> void:
	var pen = desk._writer
	var root_id: int = pen.get_instance_id()
	var tip: Node3D = pen._rig.get_node("Pencil")
	var exact := true
	var bound := true
	var elbow_clear := true
	var angle_ok := true
	var face_ok := true
	for fov in [Field.ANGLE,32.,28.,20.]:
		camera.fov = fov
		for center in [CIDER,Vector3(-.575,.763,.274),Vector3(-.206,.767,.457),Vector3(-.538,.743,.537)]:
			for i in 56:
				var roll := TAU*i/46.
				var mark: Vector3 = center + Vector3(.028*cos(roll),.003*sin(roll*2.),.028*sin(roll))
				desk.write(mark,true,true)
				update()
				exact = exact and mark.distance_to(tip.global_position)<.00001
				bound = bound and pen.get_instance_id()==root_id and pen._hand.visible
				var fabric: ShaderMaterial = pen._materials.Wool
				var reach: float = fabric.get_shader_parameter("reach")
				var axis: Vector3 = fabric.get_shader_parameter("direction")
				var edge: Vector3 = pen._sleeve.to_global(Vector3.BACK*.062+axis*(reach-.062))
				elbow_clear = elbow_clear and not camera.is_position_in_frustum(edge)
				# Strip the actor's uniform body scale from the angle measurement.
				var shaft := (tip.global_basis*PENCIL).normalized()
				angle_ok = angle_ok and shaft.y>.55 and shaft.y<.88
				face_ok = face_ok and tip.global_basis.determinant()>.98
	verify(exact,"Every point stays within 0.01 mm of the folded chart")
	verify(bound,"One hand object for all strokes across the sheet")
	verify(elbow_clear,"Cuff turns below the camera at every zoom")
	verify(angle_ok,"The pencil clears the working surface")
	verify(face_ok,"The right hand preserves winding")

func phone() -> void:
	camera.fov = 32.
	for id in ["red","beige"]:
		state.receiver = id
		state.field_view = true
		desk.sync(state)
		desk.write(CIDER,true,true)
		update(44)
		var set: Dictionary = desk._phones[id]
		var projected := camera.unproject_position(set.handset.global_position)
		verify(not root.get_visible_rect().has_point(projected),"Live receiver tucked clear while writing "+id)
		verify(not set.arm.visible and desk._writer._hand.visible,"Only the pencil arm is visible "+id)
		verify(set.lift==1. and set.lead.visible,"Receiver stays connected "+id)
		desk.write(Vector3.ZERO,false,false)
		update()
		verify(not set.arm.visible and not desk._writer.visible,"Picking up the school bus hides the pencil "+id)
		desk.write(CIDER,false,true)
		update()
		state.field_view = false
		desk.sync(state)
		update()
		verify(not desk._writer.visible and set.arm.visible,"Interrupting inspection restores the held line "+id)
		verify(set.lift==1. and set.lead.visible,"Closing map preserves call state "+id)
		state.receiver = ""
		desk.sync(state)
		update(39)

func compare_clock() -> void:
	var label := "LOCAL TIME   00:03\nCALL LOG     00:12"
	state.screen = label
	state.field_view = true
	desk.sync(state)
	var text: Image = desk._display._buffer.get_image()
	var expected := (" ".repeat(18*4)+label.replace("\n","")).to_ascii_buffer()
	verify(text.get_size()==Vector2i(18,6),"Large type for the two clocks")
	verify(text.get_data()==expected,"Clock and stamp occupy the two bottom rows")
	state.screen = "LOCAL TIME   23:47\nCALL LOG   NO CALL"
	desk.sync(state)
	text = desk._display._buffer.get_image()
	verify(desk._display._last.get_slice("\n",1)=="CALL LOG   NO CALL","Preserve real empty log")
	state.field_view = false
	desk.sync(state)
	text = desk._display._buffer.get_image()
	verify(text.get_size()==Vector2i(26,9),"Restore ordinary terminal even when text is unchanged")
	verify(text.get_data().slice(0,18).get_string_from_ascii()=="LOCAL TIME   23:47","Return to top row after leaving the paper")
	state.field_view = true
	desk.sync(state)

func run() -> void:
	root.size = Vector2i(1672,941)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.global_position = Vector3(-.332,1.40,.956)
	camera.global_rotation = Vector3(-.688,-.039,.0)
	camera.fov = 32.
	camera.make_current()
	desk = preload("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	verify(desk.write(CIDER,false,false).is_equal_approx(CIDER),"No shadow offset from an inactive pencil")
	verify(desk._writer==null,"No resources allocated before first inspection")
	compare_clock()
	desk.write(CIDER,false,true)
	update(15)
	var pen = desk._writer
	verify(pen.visible and pen._sleeve.visible and pen._hand.visible,"Physical grip enabled")
	verify(pen.global_position.y-CIDER.y>.011,"No dry mark during hover")
	var hover: Vector3 = desk.write(CIDER,false,true)
	verify(hover.is_equal_approx(pen.global_position),"Paper shadow follows the breathing offset")
	desk.write(CIDER,true,true)
	verify(CIDER.is_equal_approx(pen.global_position),"Immediate stroke on the first input")
	update(8)
	verify(pen._pressure==1.,"Pads close around the pencil")
	desk.write(CIDER,true,true,.267)
	update()
	verify(absf(pen.global_basis.x.normalized().y-sin(.267))<.0001,"Angle follows the highest contacted fold")
	verify(pen.global_position.is_equal_approx(CIDER),"Lifting the knuckles preserves contact at the point")
	desk.write(CIDER,true,true)
	update()
	verify(pen.global_basis.x.normalized().y<.03,"A flat section releases the hand")
	stroke()
	camera.global_position = Field.EYE
	camera.global_rotation = Field.ANGLES
	stroke()
	state.power = false
	state.hands = false
	state.sway = .0
	desk.sync(state)
	desk.write(CIDER,false,true)
	update(14)
	verify(not pen._hand.visible and not pen._sleeve.visible,"Hide hand without hiding tool")
	verify(Traced.takes(pen._materials.Palm) and Room._power.x==0.,"Task light gone when the breaker opens")
	verify(pen._rig.get_node("Pencil").is_visible_in_tree(),"Pencil stays legible on backup")
	var hold: Transform3D = pen.global_transform
	update(60)
	verify(pen.global_transform.is_equal_approx(hold),"No idle movement with sway disabled")
	state.power = true
	state.hands = true
	state.sway = .7
	desk.sync(state)
	update()
	verify(Room._power.x>0.,"Restore warm return on the knuckles")
	phone()
	print("Writing checks: %d, failures: %d" % [count,errors])
	quit(int(errors>0))
