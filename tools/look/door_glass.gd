extends SceneTree
## Photographs of the south door alone. Arguments: --dir=FOLDER and names of cuts, or
## name:key=value,key=value to change age, water, sky, reduced, rain, flood, fov, power, torch.
const EYE:=Vector3(.024,1.51,4.066)
const AIM:=Vector3(.0,.748,7.934)
var folder:=""

func _initialize()->void:
	_capture.call_deferred()

func _capture()->void:
	seed(14111997)
	var stage:=Node3D.new()
	root.add_child(stage)
	root.msaa_3d=Viewport.MSAA_2X
	var env:=Environment.new()
	preload("res://world/atmosphere.gd").fill(env)
	var camera:=Camera3D.new()
	camera.environment=env
	stage.add_child(camera)
	camera.current=true
	camera.near=.027
	var room=load("res://world/station.gd").new()
	stage.add_child(room)
	room.set_process(false)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shader="):
			var code:=Shader.new()
			code.code=FileAccess.get_file_as_string(arg.trim_prefix("--shader="))
			room.threshold.pane.shader=code
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--dir="):
			folder=arg.trim_prefix("--dir=")
	DirAccess.make_dir_recursive_absolute(folder)
	var cuts:={
		"still":[Vector3(.022,1.07,3.62),Vector3(.022,.671,7.62),43.,2.81],
		"regular":[Vector3(.022,1.51,4.006),Vector3(.0,.885,7.942),63.,3.72],
		"patrol":[Vector3(0.,1.515,2.81),Vector3(0.,1.302,7.95),63.,2.81],
		"desk":[Vector3(0.1,1.30,-.35),Vector3(0.,1.40,7.95),63.,3.81],
		"wire":[Vector3(.217,1.511,7.122),Vector3(.003,1.582,7.936),48.,3.6],
		"oblique":[Vector3(.47,1.51,6.042),Vector3(-.06,1.39,7.937),53.,3.6],
		"steep":[Vector3(-.62,1.56,7.35),Vector3(.0,1.58,7.976),58.,3.6],
		"front":[Vector3(.0,1.604,7.03),Vector3(.0,1.604,7.976),48.,3.6],
		"close":[Vector3(.05,1.60,7.40),Vector3(.0,1.60,7.976),63.,3.6],
		"hand":[Vector3(.16,1.56,7.62),Vector3(.20,1.545,7.976),63.,3.6],
		"face":[Vector3(-.05,1.66,7.64),Vector3(-.03,1.70,7.976),63.,3.6],
		"corner":[Vector3(-.22,1.82,7.67),Vector3(-.24,1.84,7.976),63.,3.6],
		"sill":[Vector3(-.10,1.36,7.67),Vector3(-.12,1.30,7.976),63.,3.6],
		"floor":[Vector3(.05,1.51,4.35),Vector3(.0,.12,6.35),63.,3.6],
		"floor_low":[Vector3(.05,.95,4.6),Vector3(.0,.10,6.6),63.,3.6],
		"peep_in":[Vector3(0,1.54,7.67),Vector3(0,1.35,0),26.5,3.6],
		"peep_out":[Vector3(0,1.54,8.19),Vector3(0,.90,13.7),78.,3.6],
		"outside":[Vector3(.1,1.6,8.9),Vector3(.0,1.60,7.976),58.,3.6],
	}
	var failed:=false
	for spec in args:
		if spec.begins_with("--"): continue
		var bits:PackedStringArray=spec.split(":")
		var name:=bits[0]
		if not cuts.has(name): 
			print("no cut ",name)
			continue
		var pose:Array=cuts[name]
		var opt:={"age":pose[3],"water":32.691,"sky":0.,"reduced":0.,"rain":.91,"flood":.79,"fov":pose[2],"power":1.,"torch":0.,"dx":0.,"dz":0.,"dy":0.,"time":2478.}
		var label:=name
		if bits.size()>1:
			for pair in bits[1].split(","):
				var kv:=pair.split("=")
				opt[kv[0]]=float(kv[1])
				label+="_"+kv[0]+kv[1]
		camera.position=pose[0]+Vector3(opt.dx,opt.dy,opt.dz)
		camera.look_at(pose[1])
		camera.fov=opt.fov
		var beam:SpotLight3D=null
		if opt.torch>0.:
			beam=SpotLight3D.new()
			camera.add_child(beam)
			beam.position=Vector3(.16,-.18,-.05)
			beam.light_energy=opt.torch
			beam.spot_angle=24.
			beam.spot_range=11.
			beam.light_color=Color("ffe6c2")
		room.threshold.storm=Vector4.ZERO
		room.sync({"time":opt.time,"water_time":opt.water,"power":opt.power>0.,"rain":opt.rain,
			"flood":opt.flood,"lightning":opt.sky,"threshold_age":opt.age,"horror":5,
			"visitor_has_turned":true,"director_memory":{},"campaign":false,
			"context":{"coat":{"stage":"blank"}},
			"operator_position":camera.position,"listener_position":camera.position,
			"reduced_flashes":opt.reduced>0.,"flicker":false})
		room._process(.012)
		await process_frame
		room.wet_floor.follow(camera)
		RenderingServer.force_draw(true)
		if root.get_texture().get_image().save_png(folder.path_join(label+".png"))!=OK: failed=true
		print("look ",label)
		if beam: beam.queue_free()
	quit(int(failed))
