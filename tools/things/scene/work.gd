extends RefCounted
## What scene.gd asks for, in a script of its own, so that it can change while the hall stands.
static var HOME := OS.get_environment("HELD_HOME")+"/" if OS.has_environment("HELD_HOME") else ProjectSettings.globalize_path("res://")+"../"
const LAYER := 1<<9
var stage: Node3D
var camera: Camera3D
var room: Node3D
var torch: SpotLight3D
var beam: MeshInstance3D
var tree: SceneTree
var hands := {}
var materials: Array[ShaderMaterial] = []

func clear() -> void:
	for k in hands: hands[k].rig.free()
	hands.clear()
	for m in materials: room._hall.materials.erase(m)
	materials.clear()

func shader(file: String) -> Shader:
	var s := Shader.new()
	var text := FileAccess.get_file_as_string(HOME+"tools/things/scene/"+file)
	s.code = text.replace('#include "carry.gdshaderinc"',FileAccess.get_file_as_string(HOME+"tools/things/scene/carry.gdshaderinc"))
	return s

func sheet(file: String) -> ImageTexture:
	var image := Image.load_from_file(file)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func model(file: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(file,state)
	if err!=OK: push_error("%s: %d" % [file,err])
	return doc.generate_scene(state)

func vec(a: Array) -> Vector3: return Vector3(a[0],a[1],a[2])

## One hand with its thing, in the space of the thing, and the sleeve on it.
func carry(name: String) -> Dictionary:
	var h := {"name":name,"skin":[],"cloth":[]}
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HOME+"build/things/"+name+".json"))
	h.cuff = vec(info.cuff)
	h.fore = Basis(vec(info.sleeve[0]),vec(info.sleeve[1]),vec(info.sleeve[2]))
	var rig := Node3D.new()
	stage.add_child(rig)
	h.rig = rig
	# The hook is the bar, turned in the same fist.
	var hand := "bar" if name=="hook" else name
	var glb := model(HOME+"build/things/"+hand+"_hand.glb")
	rig.add_child(glb)
	var grip: MeshInstance3D
	for other in [glb]+glb.find_children("*","",true,false):
		if other is MeshInstance3D: grip = other
	# Shirt, cuff and wool are the ones that the game puts on every hand.
	var dressed: Node = load("res://desk/grip.glb").instantiate()
	var sleeve: MeshInstance3D = dressed.get_node("Sleeve")
	dressed.remove_child(sleeve)
	rig.add_child(sleeve)
	dressed.free()
	sleeve.mesh = quiet(sleeve.mesh)
	h.sleeve = sleeve
	h.grip = grip
	var pivots := PackedVector3Array()
	var hinges := PackedVector3Array()
	for a in info.pivots: pivots.append(vec(a))
	for a in info.hinges: hinges.append(vec(a))
	var Flesh = load("res://desk/skin.gd")
	var skin := shader("carry_skin.gdshader")
	for i in grip.mesh.get_surface_count():
		var key: String = grip.mesh.surface_get_material(i).resource_name
		var mat: ShaderMaterial = Flesh.finish(skin,key)
		mat.set_shader_parameter("pivots",pivots)
		mat.set_shader_parameter("hinges",hinges)
		mat.set_shader_parameter("arm",h.fore.z)
		grip.set_surface_override_material(i,mat)
		h.skin.append(mat)
	var cloth := shader("carry_sleeve.gdshader")
	for i in sleeve.mesh.get_surface_count():
		var key: String = sleeve.mesh.surface_get_material(i).resource_name
		var mat := ShaderMaterial.new()
		mat.shader = cloth
		mat.set_shader_parameter("fibers",load("res://desk/hand_fibers.png"))
		mat.set_shader_parameter("dermis",load("res://desk/pencil/dermis.png"))
		mat.set_shader_parameter("part",["Palm","Nail","Shirt","Cuff","Wool"].find(key))
		sleeve.set_surface_override_material(i,mat)
		h.cloth.append(mat)
	var thing := model(HOME+"build/things/"+name+".glb")
	rig.add_child(thing)
	var body: MeshInstance3D
	for other in [thing]+thing.find_children("*","",true,false):
		if other is MeshInstance3D: body = other
	var mat := ShaderMaterial.new()
	mat.shader = shader("things.gdshader")
	for key in ["surface","relief","stuff"]: mat.set_shader_parameter(key,sheet(HOME+"build/things/%s_%s.png" % [hand,key]))
	body.material_override = mat
	mat.set_shader_parameter("lip",.05 if name=="torch" else 0.)
	h.body = body
	h.fist = thing
	h.baked = info
	h.thing = mat
	for m in h.skin+h.cloth+[mat]:
		room._hall.adopt(m)
		materials.append(m)
	for part in [grip,sleeve,body]:
		part.layers = LAYER
		part.custom_aabb = AABB(Vector3.ONE*-2.,Vector3.ONE*4.)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if part!=body or name!="torch" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return h

## How a thing lies in the fist, in the space of the fist. NAME_over: turned round, its head
## leaves on the side of the little finger. NAME_slide: how far the hand sits towards the
## head, in metres. NAME_spin: turned about its own axis, in degrees. hold.py bakes with the
## same, as lies().
static func lies(s: Dictionary, name: String) -> Transform3D:
	var turn := Basis(Vector3.RIGHT,deg_to_rad(s.get(name+"_spin",0.)))
	if s.get(name+"_over",false): turn = Basis.from_scale(Vector3(-1.,-1.,1.))*turn
	return Transform3D(turn,Vector3(s.get(name+"_slide",0.)*(-1. if s.get(name+"_over",false) else 1.),0.,0.))

## True if the shade of hand, cuff and thing on each other was baked for another grip.
static func stale(baked: Dictionary, s: Dictionary, name: String) -> bool:
	if baked.get("over",false)!=s.get(name+"_over",false): return true
	for k: String in ["slide","spin","back"]:
		if absf(baked.get(k,0.)-s.get(name+"_"+k,0.))>(.5 if k=="spin" else .0005): return true
	return false

## So close to the beam the loose threads would glow like wire. They are as dull as the cloth.
static func dull(c: Color) -> Color:
	var g := c.get_luminance()
	return Color(lerpf(c.r,g,.45)*.40,lerpf(c.g,g,.45)*.40,lerpf(c.b,g,.45)*.40,c.a)

func quiet(mesh: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(i)
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for k in c.size():
			if uv[k].x<-.5: c[k] = dull(c[k])
		a[Mesh.ARRAY_COLOR] = c
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		out.surface_set_material(i,mesh.surface_get_material(i))
	return out

## at: the middle of the grip, head: where the fist points, on the side of the first finger,
## elbow: the way from the wrist to it, all as the eye sees them. side -1 is the left hand.
## roll turns the hand further round the thing than the forearm goes, in degrees; back is
## how far the cuff has slipped up the arm, less than nothing towards the hand.
func place(h: Dictionary, at: Vector3, head: Vector3, elbow: Vector3, side: float, bend: float, sag: Vector3, roll: float, back: float) -> void:
	head = head.normalized()
	var out := (elbow-head*elbow.dot(head)).normalized()
	out = out.rotated(head,-side*deg_to_rad(roll))
	var x := -head*side
	var basis := Basis(x,out.cross(x),out)
	h.rig.global_transform = camera.global_transform*Transform3D(basis*Basis.from_scale(Vector3(side,1.,1.)),at)
	var inside: Basis = (h.rig.global_basis).inverse()*camera.global_basis
	var joint: Vector3 = h.cuff
	var to: Vector3 = (inside*(elbow.normalized())).normalized()
	var fore: Basis = h.fore
	var angle := fore.z.angle_to(to)
	var way := fore.z.slerp(to,bend)
	var cuff := Basis(Quaternion(fore.z,way))*fore
	h.sleeve.basis = cuff
	h.sleeve.position = joint+way*back
	for m in h.skin:
		m.set_shader_parameter("hem",cuff)
		m.set_shader_parameter("joint",joint)
	var point: Vector3 = joint+to*elbow.length()
	var axis := cuff.inverse()*(point-joint)-Vector3.BACK*.062
	var curve := cuff.inverse()*(inside*sag)
	for m in h.cloth:
		m.set_shader_parameter("direction",axis.normalized())
		m.set_shader_parameter("elbow",curve)
		m.set_shader_parameter("reach",clampf(axis.length()+.062,.33,3.15))
	print(h.name,": wrist turned by %.1f degrees, forearm to the thing %.1f" % [rad_to_deg(angle),rad_to_deg(to.angle_to(h.fist.basis*Vector3.LEFT))])

func cone() -> ArrayMesh:
	var p := PackedVector3Array()
	var f := PackedInt32Array()
	for i in 48:
		var a := TAU*i/48.
		p.append(Vector3(cos(a)*.012,sin(a)*.012,0.))
		p.append(Vector3(cos(a)*.66,sin(a)*.66,1.))
	p.append(Vector3.ZERO)
	p.append(Vector3(0.,0.,1.))
	for i in 48:
		var j := (i+1)%48
		f.append_array([i*2,j*2,i*2+1,j*2,j*2+1,i*2+1,96,j*2,i*2,97,i*2+1,j*2+1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = p
	arrays[Mesh.ARRAY_INDEX] = f
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return m

const START := {"size":[1280,720],"eye":[.03,1.51,4.35],"look":[-.02,1.42,7.977],"fov":63.,"power":true,"time":2478.,"show":["torch"],"torch_on":true,
	"torch_at":[-.200,-.178,-.430],"torch_to":[.04,-.04,-3.2],"torch_elbow":[-.37,-.19,.02],"torch_sag":[-.01,-.03,.03],"torch_over":true,"torch_spin":180.,"torch_roll":-5.,"torch_back":-.018,
	"bar_at":[.205,-.205,-.46],"bar_head":[-.17,.80,-.57],"bar_elbow":[.36,-.20,.20],"bar_sag":[.01,-.03,.03],"bend":.7,
	"hook_at":[.215,-.185,-.46],"hook_head":[-.30,.86,-.40],"hook_elbow":[.33,-.16,.28],"hook_sag":[.01,-.03,.03],"hook_roll":10.,
	"knife_at":[.222,-.190,-.44],"knife_head":[-.28,.84,-.46],"knife_elbow":[.33,-.17,.26],"knife_sag":[.01,-.03,.03],"knife_roll":15.,
	"axe_at":[.272,-.193,-.467],"axe_head":[-.14,.90,-.40],"axe_elbow":[.24,-.18,.32],"axe_sag":[.01,-.03,.03],"axe_roll":8.,
	"haze":.010,"haze_at":.20,"fill":[.045,.040,.034],"from":[-.45,.80,.40],"beam":3.,"lens":-.200,"level":1.,"scale":1.}

func shot(name: String, s: Dictionary) -> void:
	var size := Vector2i(int(s.size[0]),int(s.size[1]))
	if tree.root.size!=size:
		tree.root.size = size
		await tree.process_frame
	camera.position = vec(s.eye)
	camera.look_at(vec(s.look))
	camera.fov = s.fov
	for k in s.show:
		if not hands.has(k): hands[k] = carry(k)
	for k in hands: hands[k].rig.visible = k in s.show
	# "bare":["axe"] shows a thing without the hand that holds it.
	for k in hands: hands[k].grip.visible = not k in s.get("bare",[])
	for k in hands: hands[k].sleeve.visible = hands[k].grip.visible
	room.sync({"time":s.time,"water_time":32.691,"power":s.power,"rain":.91,"flood":.79,"lightning":0.,"threshold_age":-1.,"horror":5,
		"visitor_has_turned":true,"director_memory":{"stencil":false},"campaign":false,"context":{"coat":{"stage":"blank"}},
		"operator_position":camera.position,"listener_position":camera.position,"reduced_flashes":false,"flicker":false})
	room._process(.012)
	await tree.process_frame
	var lens := Vector3.ZERO
	for k in s.show:
		var side := -1. if k=="torch" else 1.
		var at := vec(s[k+"_at"])
		var head: Vector3 = vec(s[k+"_to"])-at if s.has(k+"_to") else vec(s[k+"_head"])
		# at is the middle of the thing and stays that, whatever the hand does.
		hands[k].fist.transform = lies(s,k)
		at += head.normalized()*s.get(k+"_slide",0.)
		if s.get(k+"_over",false): head = -head
		place(hands[k],at,head,vec(s[k+"_elbow"]),side,s.bend,vec(s[k+"_sag"]),s.get(k+"_roll",0.),s.get(k+"_back",0.))
		if stale(hands[k].baked,s,k): print(k,": its shade was baked for another grip")
	torch.visible = s.torch_on
	beam.visible = s.torch_on and s.beam>0.
	if beam.mesh==null: beam.mesh = cone()
	if not s.torch_on: torch._tell()
	if s.torch_on:
		var at := vec(s.torch_at)
		var way := (vec(s.torch_to)-at).normalized()
		lens = camera.to_global(at-way*(s.lens+.0045))
		torch.global_transform = Transform3D(Basis.looking_at(camera.global_basis*way,Vector3.UP),lens)
		torch._heat = 1.
		torch._tell()
		meet(lens,camera.global_basis*way,s.level)
	beam.material_override.set_shader_parameter("gain",s.beam)
	for m in materials:
		m.set_shader_parameter("carry_haze",Vector4(0.,0.,0.,0.) if not s.torch_on else Vector4(lens.x,lens.y,lens.z,0.)+vec4((camera.global_basis*(vec(s.torch_to)-vec(s.torch_at)).normalized())*s.haze_at,s.haze))
		m.set_shader_parameter("carry_fill",vec(s.fill)*(1. if s.torch_on else .3))
		m.set_shader_parameter("carry_from",(camera.global_basis*vec(s.from)).normalized())
	# A closer look at a place in the picture, with everything where it is.
	if s.has("zoom"):
		camera.look_at(camera.to_global(Vector3(s.zoom[0],s.zoom[1],s.zoom[2])),camera.global_basis.y)
		camera.fov = s.zoom[3]
	room.wet_floor.follow(camera)
	await tree.process_frame
	RenderingServer.force_draw(true)
	tree.root.get_texture().get_image().save_png(HOME+"build/things/pic/"+name+".png")
	print(name," ",Time.get_time_string_from_system())

func vec4(a: Vector3, w: float) -> Vector4: return Vector4(a.x,a.y,a.z,w)

## This scene has no bodies for the torch to find the wall with. Do it by the plan.
func meet(from: Vector3, way: Vector3, level: float) -> void:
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
	var flux: float = torch.POWER*.075*.16*maxf(.25,-way.dot(normal))*level
	RenderingServer.global_shader_parameter_set("torch_patch",Vector4(middle.x,middle.y,middle.z,flux))
	RenderingServer.global_shader_parameter_set("torch_face",Vector4(normal.x,normal.y,normal.z,radius*radius+.01))
	print("the beam meets something after %.2f m" % best)
