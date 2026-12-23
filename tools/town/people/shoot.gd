extends SceneTree
## Pictures of people in a place that is there already, without the station.
##
##	tools/town/people/shoot.sh PLACE --dir=OUT "put=standing sol 0,0,-10 180 wet=.8" "p=0,1.5,0:a=0,1,-10+torch+as=sol"
##
## PLACE has a place.gd (open air) or a set.glb with traced light. put= is a call of
## people.gd: its name, who if it wants one, where (g for the height: on the road of the
## place), the bearing in degrees, values. The same words for a picture as in tools/town/air/look.gd. clear takes everybody away.
## PLACE "line" is the line room of the station with the tubes off. chair= puts a folding
## chair there: where, the bearing in degrees. door= the same for two leaves with a gap.
const Night := preload("res://storm/night.gd")
const Place := preload("res://town/place.gd")
const PlaceLight := preload("res://town/place_light.gd")

class Story:
	var state := {"place":"","aboard":[]}
	var flags := {}
	var water := 0.
	func has(what: String) -> bool: return flags.get(what,false)
	func flag(what: String, on := true) -> void: flags[what] = on
	func busy() -> bool: return false
	func _get(_what: StringName) -> Variant: return null

class Host:
	func shot(_a, _b, _c, _d) -> void: pass
	func loop(_a, _b, _c, _d, _e) -> int: return 0
	func stop(_a) -> void: pass
	func level(_a, _b) -> void: pass
	func carry(_a, _b) -> void: pass

class Walker extends Node3D:
	var camera: Camera3D
	var torch: SpotLight3D

class Room extends "res://town/place.gd":
	var light

var camera := Camera3D.new()
var env := Environment.new()
var torch: SpotLight3D
var place
var people
var put: Array[Node3D] = []

func _init() -> void: run.call_deferred()

func run() -> void:
	var out := "../build/town/people"
	var id := ""
	var shots: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="): out = arg.trim_prefix("--dir=")
		elif id=="": id = arg
		else: shots.append(arg)
	DirAccess.make_dir_recursive_absolute(out)
	root.msaa_3d = Viewport.MSAA_4X
	root.use_debanding = false
	preload("res://world/atmosphere.gd").fill(env)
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
	var next_door := id=="line"
	var stands := ResourceLoader.exists("res://town/%s/place.gd" % id) and not ResourceLoader.exists("res://town/%s/set.glb" % id)
	place = load("res://town/%s/place.gd" % id).new() if stands else Room.new()
	place.id = id
	place.name = "Place"
	place.player = walker
	place.town = Host.new()
	place.night = Story.new()
	place.environment = env
	root.add_child(place)
	place.position = Vector3.ZERO if place.grounds() or next_door else Place.ORIGIN
	if next_door:
		for line in ["res://world/line_room.gd"]:
			var wing: Node3D = load(line).new()
			place.add_child(wing)
			wing.light(0.,true)
			wing.lean(0.)
	elif stands:
		env.background_color = Color.BLACK
		env.fog_enabled = false
		place._open()
	else:
		place.light = PlaceLight.new(place,"res://town/"+id)
		var set_: Node3D = (load("res://town/%s/set.glb" % id) as PackedScene).instantiate()
		place.add_child(set_)
		place.light.dress(set_)
		for node: MeshInstance3D in set_.find_children("*","MeshInstance3D",true,false):
			place._solid(node,node.mesh)
	people = load("res://town/people/people.gd")
	for i in 6: await process_frame
	for shot in shots:
		if shot.begins_with("put="): _put(shot.trim_prefix("put=")+(" light=line" if next_door else ""))
		elif shot.begins_with("chair="): _chair(shot.trim_prefix("chair="))
		elif shot.begins_with("door="): _door(shot.trim_prefix("door="))
		elif shot.begins_with("lamp="):		# lamp=0 x,y,z r,g,b [haze]
			var w := shot.trim_prefix("lamp=").split(" ",false)
			var a := w[1].split_floats(",")
			var c := w[2].split_floats(",")
			place.air.lamp(int(w[0]),Vector3(a[0],a[1],a[2]),Vector3(c[0],c[1],c[2]),Vector3.DOWN,Vector2(-1.2,-1.1),.6,float(w[3]) if w.size()>3 else 1.)
		elif shot=="clear":
			for it in put: it.queue_free()
			put.clear()
		else: await _take(shot,out)
	if place.has_method("_close") and stands: place._close()
	elif place.light: place.light.close()
	quit()

func _put(line: String) -> void:
	var words := Array(line.split(" ",false))
	var call_: String = words.pop_front()
	var args := [place]
	if not "," in words[0]: args.append(words.pop_front())
	var where: String = words.pop_front()
	var n := where.split_floats(",")
	var at := Vector3(n[0],n[1],n[2])
	if ",g," in where:			# on the road, however high that is
		var over: Vector2 = place.road.near(at)
		at.y = place.road.beside(over.x,over.y).y
	args.append(at)
	args.append(deg_to_rad(words.pop_front().to_float()) if words and not "=" in words[0] else 0.)
	var values := {}
	for word: String in words:
		var v := word.get_slice("=",1)
		values[word.get_slice("=",0)] = v.to_float() if v.is_valid_float() else (v=="true" if v in ["true","false"] else v)
		if values[word.get_slice("=",0)] is float and is_equal_approx(fmod(v.to_float(),1.),0.) and not "." in v: values[word.get_slice("=",0)] = v.to_int()
	args.append(values)
	var it: Node3D = Callable(people,call_).callv(args)
	put.append(it)
	print("PUT  ",line," -> ",it.name)

## Only to see who sits how: tubes and two plates, the back as large as people.gd allows.
func _chair(line: String) -> void:
	var words := line.split(" ",false)
	var n := words[0].split_floats(",")
	var it := Node3D.new()
	it.transform = Transform3D(Basis(Vector3.UP,deg_to_rad(words[1].to_float())),Vector3(n[0],n[1],n[2]))
	place.add_child(it)
	var steel := ShaderMaterial.new()
	steel.shader = load("res://town/people/cloth_line.gdshader")
	steel.set_shader_parameter("dye",Vector3(.10,.105,.10))
	steel.set_shader_parameter("rough",.45)
	for row in [[Vector3(0.,-.010,0.),Vector3(.38,.018,.38),0.],[Vector3(0.,.17,-.195),Vector3(.26,.14,.012),-9.],
			[Vector3(.155,-.225,-.02),Vector3(.02,.50,.02),-24.],[Vector3(-.155,-.225,-.02),Vector3(.02,.50,.02),-24.],
			[Vector3(.17,-.225,.05),Vector3(.02,.50,.02),24.],[Vector3(-.17,-.225,.05),Vector3(.02,.50,.02),24.]]:
		var bar := MeshInstance3D.new()
		bar.mesh = BoxMesh.new()
		bar.mesh.size = row[1]
		bar.transform = Transform3D(Basis(Vector3.RIGHT,deg_to_rad(row[2])),row[0])
		bar.material_override = steel
		bar.layers = 1024
		it.add_child(bar)
	put.append(it)

## Only to see what fills a gap: the edges of two leaves and what is over them.
func _door(line: String) -> void:
	var words := line.split(" ",false)
	var n := words[0].split_floats(",")
	var it := Node3D.new()
	it.transform = Transform3D(Basis(Vector3.UP,deg_to_rad(words[1].to_float())),Vector3(n[0],n[1],n[2]))
	place.add_child(it)
	for row in [[Vector3(.505,1.015,-.02),Vector3(.90,2.03,.04)],[Vector3(-.505,1.015,-.02),Vector3(.90,2.03,.04)],[Vector3(0.,2.23,-.02),Vector3(1.91,.40,.06)]]:
		var leaf := MeshInstance3D.new()
		leaf.mesh = BoxMesh.new()
		leaf.mesh.size = row[1]
		leaf.position = row[0]
		leaf.layers = 1024
		it.add_child(leaf)
		var paint: ShaderMaterial = people._cloth("door","canvas",people._light(place,{}),{})
		paint.set_shader_parameter("dye",Vector3(.42,.40,.33))
		leaf.material_override = paint
	put.append(it)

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
			"a": at = Vector3(n[0],n[1],n[2])
			"f": camera.fov = value.to_float()
	camera.look_at_from_position(place.to_global(eye),place.to_global(at),Vector3.UP if absf((at-eye).normalized().y)<.99 else Vector3.FORWARD)
	torch.visible = flags.has("torch") or flags.has("from")
	torch.elsewhere = null
	if flags.has("from"):		# the flashlight held elsewhere: from=x/y/z+onto=x/y/z
		var f := String(flags.from).split_floats("/")
		var t := String(flags.onto).split_floats("/")
		var hand: Vector3 = place.to_global(Vector3(f[0],f[1],f[2]))
		torch.elsewhere = Transform3D(Basis.looking_at(place.to_global(Vector3(t[0],t[1],t[2]))-hand),hand)
	var bearing := float(flags.flash) if flags.get("flash","")!="" else .32
	Night.strike(Vector3(sin(bearing),0.,-cos(bearing)),1.)
	Night.feed(1. if flags.has("flash") else 0.,1.,float(flags.get("rain",".75")),-50.)
	if "air" in place:
		var way := (at-eye).normalized()
		place.air.headlights(eye+Vector3(0.,.72-1.51,0.)+way*1.1,Vector3(way.x,-.012,way.z),330. if flags.has("drive") else 0.)
	for i in 8:
		if place._lamps: place.lamp_level(i,0. if flags.has("dark") else 1.)
	if "light" in place and place.light: place.light.level_all(Vector4.ONE*(0. if flags.has("dark") else 1.))
	for i in 16:
		await physics_frame
		await process_frame
	var name_: String = flags.get("as",shot.replace("+","_").replace(":","_").replace(",","_").replace("=",""))
	for k in int(flags.get("seq","1")):
		if k>0:
			for i in int(flags.get("step","6")): await process_frame
		RenderingServer.force_draw(true,.1 if k>0 else float(flags.get("clock","2")))
		root.get_texture().get_image().save_png(out.path_join(name_+("_%d" % k if flags.has("seq") else "")+".png"))
	if flags.has("cost"):
		print("COST  %d draws, %d triangles, %.1f MB of textures" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1e6])
	print("LOOK  ",shot)
