extends SceneTree
## Take the picture of the desk that the glass of the terminal reflects.
##
##     godot --path game --disable-render-loop --resolution 1900x1060 -s ../tools/desk/tube_view.gd
##
## The camera stands in the middle of the tube with only the desk lamp lit.
## game/desk/tube_view.png holds azimuth to the right and height downwards,
## the square root of the light, and in alpha whether anything stands there.
## Run it again after the desk has been moved round.
const Room = preload("res://world/room.gd")
const AT := Vector3(-.4319,1.0050,-.1646)
const SPAN := Vector4(.10,1.80,-.62,.44)	# BEFORE in desk_light.gdshaderinc
const SIZE := Vector2i(512,256)
var env := Environment.new()

func _init() -> void: _take.call_deferred()

func _shot(ground: Color) -> Image:
	env.background_color = ground
	for i in 3: await process_frame
	RenderingServer.force_draw(true)
	return root.get_texture().get_image()

func _take() -> void:
	root.msaa_3d = Viewport.MSAA_4X
	var world := Node3D.new()
	root.add_child(world)
	env.background_mode = Environment.BG_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var sky := WorldEnvironment.new()
	sky.environment = env
	world.add_child(sky)
	var desk = load("res://desk/desk.gd").new()
	world.add_child(desk)
	var papers = load("res://duty/desk_papers.gd").new()
	world.add_child(papers)
	var state := {"power":true,"lamp":true,"time":9.,"screen":"","hands":false,"sway":0.}
	desk.sync(state)
	papers.sync(state)
	desk._model.get_node("Computer").visible = false
	# The shader mirrors the bulb and the bowl itself, wherever the eye is.
	for key in ["Reflector","Opal"]: desk._fixture._mats[key].set_shader_parameter("lamp_on",0.)
	RenderingServer.global_shader_parameter_set("room_power",Vector4(Room.BULB,0.,0.,0.))
	RenderingServer.global_shader_parameter_set("room_glow",Vector4.ZERO)
	var eye := Camera3D.new()
	world.add_child(eye)
	eye.near = .012
	eye.fov = 100.
	var turn := (SPAN.x+SPAN.y)*.5
	eye.look_at_from_position(AT,AT+Vector3(sin(turn),-.08,cos(turn)))
	eye.make_current()
	var dark := await _shot(Color.BLACK)
	var bright := await _shot(Color.WHITE)
	var out := Image.create_empty(SIZE.x,SIZE.y,true,Image.FORMAT_RGBA8)
	# The camera answers in units of the canvas, which the window stretches.
	var fit := Vector2(dark.get_size())/root.get_visible_rect().size
	for y in SIZE.y:
		for x in SIZE.x:
			var seen := Color(0.,0.,0.,0.)
			for i in 9:
				var a := lerpf(SPAN.x,SPAN.y,(x+(i%3+.5)/3.)/SIZE.x)
				var h := lerpf(SPAN.w,SPAN.z,(y+(floorf(i/3.)+.5)/3.)/SIZE.y)
				var spot := eye.unproject_position(AT+Vector3(sin(a)*cos(h),sin(h),cos(a)*cos(h)))*fit
				var at := Vector2i(spot.clamp(Vector2.ZERO,Vector2(dark.get_size())-Vector2.ONE))
				var lit := dark.get_pixelv(at).srgb_to_linear()
				lit.a = 1.-clampf(bright.get_pixelv(at).srgb_to_linear().b-lit.b,0.,1.)
				seen += lit/9.
			out.set_pixel(x,y,Color(sqrt(seen.r),sqrt(seen.g),sqrt(seen.b),seen.a))
	out.save_png(ProjectSettings.globalize_path("res://desk/tube_view.png"))
	print("tube_view.png")
	quit()
