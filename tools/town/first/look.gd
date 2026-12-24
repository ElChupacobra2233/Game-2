extends SceneTree
## The four things of the opening in the real room and hall, without the game round
## them. It loads the station and the desk once and then waits for lines in ASK:
##
##	a name, then a dictionary that changes START, or quit
##
##	ASK=/tmp/ask.txt PICTURES=/tmp/pictures godot --path game --audio-driver Dummy --disable-render-loop -s ../tools/town/first/look.gd
##
## Every line loads first.gd again. A window is needed.
const START := {"size":[1280,720],"eye":[.03,1.51,4.95],"look":[-.85,1.45,4.46],"fov":63.,"power":true,"time":2478.,"torch":false,"lamp":true,
	"tubes":true,"dated":false,"burns":1.,"things":["speaker","sheet","flashlight","handset"],"zoom":[]}
const Plain := preload("res://town/hub_plain.gd")
var room: Node3D
var desk: Node3D
var camera: Camera3D
var torch: SpotLight3D
var stage: Node3D

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	seed(14111997)
	stage = Node3D.new()
	root.add_child(stage)
	root.msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	load("res://world/atmosphere.gd").fill(env)
	camera = Camera3D.new()
	camera.environment = env
	stage.add_child(camera)
	camera.current = true
	camera.near = .027
	room = load("res://world/station.gd").new()
	stage.add_child(room)
	room.set_process(false)
	desk = load("res://desk/desk.gd").new()
	stage.add_child(desk)
	desk.set_process(false)
	torch = load("res://world/torch.gd").new()
	camera.add_child(torch)
	torch.set_process(false)
	var ask := OS.get_environment("ASK")
	print("room ready ",Time.get_time_string_from_system())
	for wait in 40000:
		if not FileAccess.file_exists(ask):
			OS.delay_msec(150)
			continue
		var lines := FileAccess.get_file_as_string(ask).split("\n",false)
		DirAccess.remove_absolute(ask)
		for line in lines:
			if line=="quit":
				quit()
				return
			var cut := line.find(" ")
			var set_ := START.duplicate(true)
			if cut>0: set_.merge(JSON.parse_string(line.substr(cut+1)),true)
			await shot(line if cut<0 else line.left(cut),set_)
	quit()

func vec(a: Array) -> Vector3: return Vector3(a[0],a[1],a[2])

func shot(name: String, s: Dictionary) -> void:
	var size := Vector2i(int(s.size[0]),int(s.size[1]))
	if root.size!=size:
		root.size = size
		await process_frame
	var old := stage.get_node_or_null("First")
	if old: old.free()
	var First = ResourceLoader.load("res://town/first/first.gd","",ResourceLoader.CACHE_MODE_IGNORE)
	var home := Node3D.new()
	home.name = "First"
	stage.add_child(home)
	for id: String in s.things:
		var spot := Node3D.new()
		home.add_child(spot)
		spot.position = Plain.THINGS[id][0]
		if First.SPOT.has(id): spot.transform = First.SPOT[id]
		var thing: Node3D = First.thing(id)
		spot.add_child(thing)
		if id=="sheet": First.dated(thing,s.dated)
		if id=="speaker": First.burn(thing,s.burns)
	camera.position = vec(s.eye)
	camera.look_at(vec(s.look))
	camera.fov = s.fov
	room.set("_task_lamp",s.lamp)
	room.sync({"time":s.time,"water_time":32.691,"power":s.power,"rain":.91,"flood":.79,"lightning":0.,"threshold_age":-1.,"horror":5,"task_lamp":s.lamp,"work_light":s.tubes,
		"visitor_has_turned":true,"director_memory":{"stencil":false},"campaign":false,"context":{"coat":{"stage":"blank"}},
		"operator_position":camera.position,"listener_position":camera.position,"reduced_flashes":false,"flicker":false})
	room._process(.012)
	desk.sync({"time":s.time,"power":s.power,"task_lamp":s.lamp})
	desk._process(.012)
	await process_frame
	torch.visible = s.torch
	if not s.torch: torch._tell()
	else:
		torch.position = Vector3(-.17,-.15,-.1)
		torch.look_at(vec(s.look))
		torch._heat = 1.
		torch._tell()
		meet(torch.global_position,-torch.global_basis.z)
	room.wet_floor.follow(camera)
	for i in 2:
		await process_frame
		RenderingServer.force_draw(true)
	root.get_texture().get_image().save_png(OS.get_environment("PICTURES")+"/"+name+".png")
	print(name," ",Time.get_time_string_from_system()," draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

## There are no bodies here for the flashlight to find the wall with. Do it by the plan.
func meet(from: Vector3, way: Vector3) -> void:
	var best := 11.
	var normal := -way
	for wall in [[Vector3.RIGHT,.86],[Vector3.LEFT,.86],[Vector3.BACK,7.93],[Vector3.DOWN,0.],[Vector3.UP,2.83]]:
		var facing: float = way.dot(wall[0])
		if facing<=.0001: continue
		var d: float = (wall[1]-from.dot(wall[0]))/facing
		if d>0. and d<best:
			best = d
			normal = -wall[0]
	var middle := from+way*maxf(best-.02,.05)
	var radius := .14*best
	RenderingServer.global_shader_parameter_set("torch_patch",Vector4(middle.x,middle.y,middle.z,torch.POWER*.075*.16*maxf(.25,-way.dot(normal))))
	RenderingServer.global_shader_parameter_set("torch_face",Vector4(normal.x,normal.y,normal.z,radius*radius+.01))
