extends SceneTree
## Compare a previous rain function to the live one inside the full pane
## shader. Use --disable-render-loop and an absolute source path after --.
## The multicolored backing exposes even a small change to refraction. Every
## other phase looks through the glass as the player does, in and out of focus.
const View = preload("res://duty/view.gd")
var cam := Camera3D.new()
var glass := MeshInstance3D.new()
var reference := ShaderMaterial.new()
var current := ShaderMaterial.new()
var tests := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _draw(mat: ShaderMaterial, delta: float) -> Image:
	glass.material_override = mat
	RenderingServer.force_draw(false,delta)
	return root.get_texture().get_image()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or args.is_empty() or not FileAccess.file_exists(args[0]):
		push_error("A display and the path of the comparison rain.gdshaderinc are required")
		quit(2)
		return
	var original := FileAccess.get_file_as_string(args[0])
	var tag := '#include "res://storm/rain.gdshaderinc"'
	current.shader = preload("res://storm/glass.gdshader")
	if not current.shader.code.contains(tag) or not original.contains("Descent descend("):
		push_error("Both rain implementations are required")
		quit(2)
		return
	reference.shader = Shader.new()
	reference.shader.code = current.shader.code.replace(tag,original)
	for mat in [reference,current]:
		mat.set_shader_parameter("water",preload("res://storm/pane_water.png"))
		mat.set_shader_parameter("runs",preload("res://storm/pane_runs.png"))
		mat.set_shader_parameter("grime",preload("res://storm/pane_grime.png"))
		mat.set_shader_parameter("room",preload("res://storm/box_south_sheet.png"))
		mat.set_shader_parameter("yard",preload("res://storm/weather.png"))
		mat.set_shader_parameter("soft",preload("res://storm/weather.png"))
		mat.set_shader_parameter("iris",.012)
	var plane := QuadMesh.new()
	plane.size = Vector2(22.,17.)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_texture = preload("res://storm/weather.png")
	paint.uv1_scale = Vector3(4.,2.,1.)
	var card := MeshInstance3D.new()
	card.mesh = plane
	card.material_override = paint
	root.add_child(card)
	glass.mesh = QuadMesh.new()
	root.add_child(glass)
	root.add_child(cam)
	cam.near = .027
	cam.current = true
	await process_frame
	for side: String in ["seat","north","west","reduced"]:
		var west := side=="west"
		var low := side=="reduced"
		root.msaa_3d = Viewport.MSAA_2X if not low else Viewport.MSAA_DISABLED
		root.scaling_3d_scale = .6 if low else 1.
		View.seat(cam)
		if west:
			cam.position = Vector3(-3.31,1.58,1.01)
			cam.look_at(Vector3(-13,1,1))
			cam.fov = 57.
		elif side=="north":
			cam.position = Vector3(-.4875,1.58,-1.29)
			cam.look_at(Vector3(-2.,.8,-12.))
			cam.fov = 57.
		cam.force_update_transform()
		glass.position = Vector3(-3.7,1.69,.24) if west else Vector3(-.46,1.501,-1.7)
		glass.rotation.y = PI*.5 if west else .0
		glass.mesh.size = Vector2(3.02,1.52) if west else Vector2(3.31,1.358)
		card.transform = glass.transform
		card.position -= glass.basis.z*4.
		glass.force_update_transform()
		card.force_update_transform()
		glass.visible = false
		var bare := _draw(current,.0)
		glass.visible = true
		for i in 8:
			for mat in [reference,current]:
				mat.set_shader_parameter("sheet_size",glass.mesh.size)
				mat.set_shader_parameter("task_light",i%3!=0)
				mat.set_shader_parameter("rain",.35+i*.09)
				mat.set_shader_parameter("reflection",not low and i%2==0)
				mat.set_shader_parameter("capture_eye",cam.position)
				mat.set_shader_parameter("sitter",cam.position)
				mat.set_shader_parameter("through",i%2==1)
				mat.set_shader_parameter("power",1.1 if i==1 else 0.)
				mat.set_shader_parameter("beyond",[0.,0.,0.,1.,0.,.5,0.,1.][i])
			_draw(current,.537)
			var base := _draw(reference,.0)
			var result := _draw(current,.0)
			tests += 1
			if result.is_empty() or result.get_data()==bare.get_data() or result.get_data()!=base.get_data():
				push_error("Rain changed on "+side+" phase "+str(i))
				failed += 1
	print("Rain / ",tests," image pairs / ",failed," differences")
	quit(int(failed>0))
