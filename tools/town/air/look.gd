extends SceneTree
## Pictures of a place outdoors, without the station and without its player.
##
##	tools/town/air/look.sh PLACE --dir=OUT "p=0,1.51,8:a=0,1.4,-20" "p=1,1.51,2:a=1,0,-1+torch"
##
## A shot is where the eye stands (p), what it looks at (a) and the field of view
## (f, 63), local to the place. With d=40,1.5 it stands 40 metres along the road
## of the place and 1.5 to its right, and a=n or a=s looks along the road. After a
## plus sign (h=1.2 after a point on the ground looks so many metres over it):
##	torch		with the flashlight
##	nobeam		without what beams leave in the air
##	drive		with the head lamps of a car on the move, where the eye stands
##	flash		at the height of a stroke of lightning, flash=2.1 is its bearing
##	rain=.3		less of it. .75 is an ordinary hour of this night
##	dark		the lamps of the place are out
##	calm		the player has chosen Reduce flashes
##	lin			without the film, to measure light
##	clock=20	seconds on the clock that moves rain and water
##	seq=5		that many pictures a tenth of a second apart
##	step=.09	metres the eye moves on between them, which then are a frame apart
##	cost		says what the picture costs
const Night := preload("res://storm/night.gd")
const Place := preload("res://town/place.gd")

class Story:
	var state := {"place":"","aboard":[]}
	var flags := {}
	var water := 0.
	func has(what: String) -> bool: return flags.get(what,false)
	func flag(what: String, on := true) -> void: flags[what] = on
	func busy() -> bool: return false
	func _get(_what: StringName) -> Variant: return null

class Host:
	var calm := false
	func shot(_a, _b, _c, _d) -> void: pass
	func loop(_a, _b, _c, _d, _e) -> int: return 0
	func stop(_a) -> void: pass
	func level(_a, _b) -> void: pass
	func carry(_a, _b) -> void: pass

class Walker extends Node3D:
	var camera: Camera3D
	var torch: SpotLight3D

var camera := Camera3D.new()
var env := Environment.new()
var torch: SpotLight3D
var place

func _init() -> void: run.call_deferred()

func run() -> void:
	var out := "../build/town/look"
	var id := ""
	var shots: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="): out = arg.trim_prefix("--dir=")
		elif id=="": id = arg
		else: shots.append(arg)
	DirAccess.make_dir_recursive_absolute(out)
	root.msaa_3d = Viewport.MSAA_4X
	preload("res://world/atmosphere.gd").fill(env)
	env.background_color = Color.BLACK
	env.fog_enabled = false
	var world := WorldEnvironment.new()
	world.environment = env
	root.add_child(world)
	camera.near = .027
	camera.far = 300.
	var walker := Walker.new()
	walker.camera = camera
	root.add_child(walker)
	walker.add_child(camera)
	camera.make_current()
	torch = load("res://world/torch.gd").new()
	camera.add_child(torch)
	walker.torch = torch
	Night.feed(0.,1.,.75,-50.)
	Night.strike(Vector3(.3,0.,-.95),1.)
	place = load("res://town/%s/place.gd" % id).new()
	place.id = id
	place.name = "Place "+id
	place.player = walker
	place.town = Host.new()
	place.night = Story.new()
	place.environment = env
	root.add_child(place)
	place.position = Vector3.ZERO if place.grounds() else Place.ORIGIN
	var began := Time.get_ticks_msec()
	place._open()
	print("LOOK  built in %d ms" % (Time.get_ticks_msec()-began))
	for i in 6: await process_frame
	for shot in shots: await _take(shot,out)
	quit()

func _take(shot: String, out: String) -> void:
	var flags := {}
	var bits := shot.split("+")
	for bit in bits.slice(1): flags[bit.get_slice("=",0)] = bit.get_slice("=",1) if "=" in bit else ""
	var eye := Vector3(0.,1.51,0.)
	var at := Vector3(0.,1.4,-20.)
	camera.fov = 63.
	for part in bits[0].split(":"):
		var value := part.get_slice("=",1)
		var n := value.split_floats(",")
		match part.get_slice("=",0):
			"p": eye = Vector3(n[0],n[1],n[2])
			"d":
				var pose: Transform3D = place.road.at(n[0])
				eye = place.road.beside(n[0],n[1])+Vector3.UP*(n[2] if n.size()>2 else 1.51)
				at = eye-pose.basis.z*20.
			"a":
				if value=="n": at = place.road.at(minf(place.road.length,place.road.near(eye).x+24.)).origin+Vector3.UP*1.2
				elif value=="s": at = place.road.at(maxf(0.,place.road.near(eye).x-24.)).origin+Vector3.UP*1.2
				elif value=="up": at = eye+Vector3(.02,1.,-.05)
				elif value=="down": at = eye+Vector3(.02,-1.,-.35)
				elif n.size()==2: at = place.road.beside(n[0],n[1])
				else: at = Vector3(n[0],n[1],n[2])
			"h": at.y += n[0]
			"f": camera.fov = value.to_float()
	camera.look_at_from_position(place.to_global(eye),place.to_global(at),Vector3.UP if absf((at-eye).normalized().y)<.99 else Vector3.FORWARD)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if flags.has("lin") else Environment.TONE_MAPPER_AGX
	env.adjustment_enabled = not flags.has("lin")
	env.glow_enabled = not flags.has("lin")
	torch.visible = flags.has("torch")
	place.town.calm = flags.has("calm")
	var bearing := float(flags.flash) if flags.get("flash","")!="" else .32
	Night.strike(Vector3(sin(bearing),0.,-cos(bearing)),1.)
	Night.feed(1. if flags.has("flash") else 0.,1.,float(flags.get("rain",".75")),-50.)
	if "air" in place:
		for beam in place.air.find_children("Beam*","",false,false): beam.visible = not flags.has("nobeam")
		var way := (at-eye).normalized()
		place.air.headlights(eye+Vector3(0.,.72-1.51,0.)+way*1.1,Vector3(way.x,-.012,way.z),330. if flags.has("drive") else 0.)
	for i in 8:
		if place._lamps: place.lamp_level(i,0. if flags.has("dark") else 1.)
	for i in 16: await process_frame
	var name_: String = flags.get("as",shot.replace("+","_").replace(":","_").replace(",","_").replace("=",""))
	for k in int(flags.get("seq","1")):
		if k>0:
			if flags.has("step"): camera.position -= camera.basis.z*float(flags.step)
			for i in (1 if flags.has("step") else 6): await process_frame
		RenderingServer.force_draw(true,(.016 if flags.has("step") else .1) if k>0 else float(flags.get("clock","2")))
		root.get_texture().get_image().save_png(out.path_join(name_+("_%d" % k if flags.has("seq") else "")+".png"))
	if flags.has("cost"):
		print("COST  %d draws, %d triangles, %.1f MB of textures, %.1f MB of buffers" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1e6,Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)/1e6])
	print("LOOK  ",shot)
