extends SceneTree
## Packs what build/things holds for the running game: both arms with their sleeves,
## bent for good and laid where the picture that was chosen has them, once for each thing
## that the right one can hold, the things, and their sheets. Whatever does not move by
## itself is worked out here once, so that the whole of it is five draws and three short shaders.
##
##	godot --headless --path game -s ../tools/things/pack.gd
##
## The bends are those of desk/skin_joints.gdshaderinc and desk/pencil/writing.gdshaderinc.

const TO := "res://town/held/"
## side -1 is the left hand. Where they lie stands in START of scene/work.gd: the picture that
## the owner was shown, in the space of the lens.
const LEFT := {"id":"torch","name":"torch","hand":"torch","side":-1.}
const RIGHT := [{"id":"iron","name":"hook","hand":"bar","side":1.},{"id":"knife","name":"knife","hand":"knife","side":1.},{"id":"axe","name":"axe","hand":"axe","side":1.}]
const LENS := -.1955		# The glass, from the middle of the thing, along it.

var kit := OS.get_environment("HELD_HOME")+"/" if OS.has_environment("HELD_HOME") else ProjectSettings.globalize_path("res://")+"../"	# As in scene.gd.
var home := kit+"build/things/"

func _initialize() -> void:
	var poses := {}
	var work := GDScript.new()
	work.source_code = FileAccess.get_file_as_string(kit+"tools/things/scene/work.gd")
	if work.reload()!=OK:
		quit(1)
		return
	var said: Dictionary = work.get_script_constant_map().START
	var right := ""
	for which: Dictionary in RIGHT:
		# Until it is modelled the iron stands in for it, as in held.gd.
		if not FileAccess.file_exists(home+which.name+"_hand.glb") and which.id!="iron":
			right += "\t\"%s\":%s,\n" % [which.id,_told(poses.iron)]
			continue
		var skin := _empty()
		var cloth := _empty()
		for i in 2:
			var arm := _arm([LEFT,which][i],said)
			var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(home+arm.name+".json"))
			if work.call("stale",info,said,arm.name):
				push_error(arm.name+": its shade was baked for another grip, see hold.py")
				quit(1)
				return
			var pose := _pose(arm)
			var cuff := _cuff(arm,info,pose)
			_skin(skin,_model(home+arm.hand+"_hand.glb"),i,pose,cuff)
			_cloth(cloth,i,pose,cuff,work)
			if poses.has(arm.id): continue
			poses[arm.id] = pose*work.call("lies",said,arm.name)
			_save(_plain(_model(home+arm.name+".glb")),arm.id+".res")
			for sheet: String in ["surface","relief","stuff"]: _sheet(arm.hand,arm.id,sheet)
		right += "\t\"%s\":%s,\n" % [which.id,_told(poses[which.id])]
		var arms := ArrayMesh.new()
		_add(arms,skin,"skin")
		_add(arms,cloth,"cloth")
		_save(arms,"arms.res" if which.id=="iron" else "arms_%s.res" % which.id)
	var lens: Vector3 = poses.torch*Vector3(LENS,0.,0.)
	var file := FileAccess.open(ProjectSettings.globalize_path(TO)+"poses.gd",FileAccess.WRITE)
	file.store_string("extends RefCounted\n## Written by tools/things/pack.gd: where the things lie in the space of the lens of the eye.\n")
	file.store_string("const TORCH := %s\nconst RIGHT := {\n%s}\nconst GLASS := %s\n" % [_told(poses.torch),right,var_to_str(lens)])
	file.close()
	print("glass at ",lens)
	quit()

func _told(t: Transform3D) -> String:
	return "Transform3D(%s,%s,%s,%s)" % [var_to_str(t.basis.x),var_to_str(t.basis.y),var_to_str(t.basis.z),var_to_str(t.origin)]

func _v(a: Array) -> Vector3: return Vector3(a[0],a[1],a[2])

func _model(file: String) -> Mesh:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(file,state)!=OK: push_error("Cannot read "+file)
	var scene := doc.generate_scene(state)
	var mesh: Mesh
	for node in [scene]+scene.find_children("*","",true,false):
		if node is MeshInstance3D: mesh = node.mesh
		elif node is ImporterMeshInstance3D: mesh = node.mesh.get_mesh()
	scene.free()
	return mesh

## at: the middle of the thing, head: where it points, elbow: the way to it from the wrist,
## roll: how far the hand turns round the thing before the forearm follows. over: the thing is
## turned round in the fist, its head leaves on the side of the little finger. slide: how far
## the hand sits towards the head. back: how far the cuff has slipped up the arm.
func _arm(which: Dictionary, s: Dictionary) -> Dictionary:
	var k: String = which.name
	var head: Array = s.get(k+"_head",[])
	if s.has(k+"_to"): head = [s[k+"_to"][0]-s[k+"_at"][0],s[k+"_to"][1]-s[k+"_at"][1],s[k+"_to"][2]-s[k+"_at"][2]]
	return {"id":which.id,"name":k,"hand":which.hand,"side":which.side,"at":_v(s[k+"_at"]),"head":_v(head),"elbow":_v(s[k+"_elbow"]),"sag":_v(s[k+"_sag"]),
		"roll":s.get(k+"_roll",0.),"over":s.get(k+"_over",false),"slide":s.get(k+"_slide",0.),"back":s.get(k+"_back",0.),"bend":s.bend}

## The fist, x away from the side of the first finger.
func _pose(arm: Dictionary) -> Transform3D:
	var head: Vector3 = arm.head.normalized()
	var at: Vector3 = arm.at+head*arm.slide
	if arm.over: head = -head
	var out: Vector3 = (arm.elbow-head*arm.elbow.dot(head)).normalized()
	out = out.rotated(head,-arm.side*deg_to_rad(arm.roll))
	var x: Vector3 = -head*arm.side
	return Transform3D(Basis(x,out.cross(x),out)*Basis.from_scale(Vector3(arm.side,1.,1.)),at)

## Where the cuff lies on the wrist, and how the sleeve runs from there to the elbow.
func _cuff(arm: Dictionary, info: Dictionary, pose: Transform3D) -> Dictionary:
	var inside := pose.basis.inverse()
	var joint := _v(info.cuff)
	var fore := Basis(_v(info.sleeve[0]),_v(info.sleeve[1]),_v(info.sleeve[2]))
	var to: Vector3 = (inside*arm.elbow.normalized()).normalized()
	var way := fore.z.slerp(to,arm.bend)
	var hem := Basis(Quaternion(fore.z,way))*fore
	var axis: Vector3 = hem.inverse()*(to*arm.elbow.length())-Vector3.BACK*.062
	return {"joint":joint,"mouth":joint+way*arm.back,"arm":fore.z,"hem":hem,"direction":axis.normalized(),"elbow":hem.inverse()*(inside*arm.sag),
		"reach":clampf(axis.length()+.062,.33,3.15)}

func _empty() -> Dictionary:
	return {"p":PackedVector3Array(),"n":PackedVector3Array(),"t":PackedFloat32Array(),"uv":PackedVector2Array(),
		"what":PackedVector2Array(),"c":PackedColorArray(),"i":PackedInt32Array()}

func _add(mesh: ArrayMesh, all: Dictionary, name: String) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = all.p
	arrays[Mesh.ARRAY_NORMAL] = all.n
	if all.t.size()>0: arrays[Mesh.ARRAY_TANGENT] = all.t
	arrays[Mesh.ARRAY_TEX_UV] = all.uv
	arrays[Mesh.ARRAY_TEX_UV2] = all.what
	arrays[Mesh.ARRAY_COLOR] = all.c
	arrays[Mesh.ARRAY_INDEX] = all.i
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_name(mesh.get_surface_count()-1,name)
	print(name,": ",all.p.size()," points, ",all.i.size()/3," faces")

## A mirrored hand has its faces the other way round.
func _faces(into: Dictionary, from: PackedInt32Array, first: int, mirrored: bool) -> void:
	for i in range(0,from.size(),3):
		into.i.append(first+from[i])
		into.i.append(first+from[i+(2 if mirrored else 1)])
		into.i.append(first+from[i+(1 if mirrored else 2)])

func _turn(p: Vector3, axis: Vector3, angle: float) -> Vector3:
	var c := cos(angle)
	return p*c+axis.cross(p)*sin(angle)+axis*axis.dot(p)*(1.-c)

func _skin(into: Dictionary, mesh: Mesh, which: int, pose: Transform3D, w: Dictionary) -> void:
	var mirrored := pose.basis.determinant()<0.
	var axis: Vector3 = w.arm.cross(w.hem.z)
	var s := axis.length()
	var whole := atan2(s,w.arm.dot(w.hem.z))
	if s>.0001: axis /= s
	var back: Basis = w.hem.inverse()
	for k in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(k)
		var nail := 1. if mesh.surface_get_material(k).resource_name=="Nail" else 0.
		var first: int = into.p.size()
		for i in a[Mesh.ARRAY_VERTEX].size():
			var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
			var n: Vector3 = a[Mesh.ARRAY_NORMAL][i]
			var t := Vector3(a[Mesh.ARRAY_TANGENT][i*4],a[Mesh.ARRAY_TANGENT][i*4+1],a[Mesh.ARRAY_TANGENT][i*4+2])
			var along: float = (p-w.joint).dot(w.arm)
			if along>-.050:
				var angle := whole*smoothstep(-.016,.012,along)
				if s>.0001:
					p = w.joint+_turn(p-w.joint,axis,angle)
					n = _turn(n,axis,angle)
					t = _turn(t,axis,angle)
				var local: Vector3 = back*(p-w.joint)
				var lining := Vector2(.027,.019).lerp(Vector2(.021,.014),smoothstep(.002,.023,local.z))
				var flat_ := Vector2(local.x,local.y)
				var outside := maxf(0.,(flat_/lining).length()-1.)
				flat_ /= 1.+outside*smoothstep(-.030,-.014,along)*smoothstep(-.012,.001,local.z)
				var wide := flat_.length()
				var over := wide-wide/maxf(1.,(flat_/lining).length())
				var give := minf(over,maxf(0.,local.z+.0005))
				flat_ *= 1.-give/maxf(wide,.001)
				p = w.joint+w.hem*Vector3(flat_.x,flat_.y,local.z-give)
			t = (pose.basis*t).normalized()
			into.p.append(pose*p)
			into.n.append((pose.basis*n).normalized())
			into.t.append_array([t.x,t.y,t.z,a[Mesh.ARRAY_TANGENT][i*4+3]*(-1. if mirrored else 1.)])
			into.uv.append(a[Mesh.ARRAY_TEX_UV][i])
			into.what.append(Vector2(nail,which))
			into.c.append(a[Mesh.ARRAY_COLOR][i])
		_faces(into,a[Mesh.ARRAY_INDEX],first,mirrored)

## Shirt, cuff and wool are the ones that the game puts on every hand. what.x: 0 plaid, 1 the
## plain shirt, 2 a loose thread, whose grain follows its place and not the weave.
func _cloth(into: Dictionary, which: int, pose: Transform3D, w: Dictionary, work: GDScript) -> void:
	var dressed: Node = load("res://desk/grip.glb").instantiate()
	var mesh: Mesh = dressed.get_node("Sleeve").mesh
	dressed.free()
	var mirrored := pose.basis.determinant()<0.
	for k in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(k)
		var plain := mesh.surface_get_material(k).resource_name=="Shirt"
		var first: int = into.p.size()
		for i in a[Mesh.ARRAY_VERTEX].size():
			var at: Vector3 = a[Mesh.ARRAY_VERTEX][i]
			var n: Vector3 = a[Mesh.ARRAY_NORMAL][i]
			var uv: Vector2 = a[Mesh.ARRAY_TEX_UV][i]
			var thread := uv.x<-.5
			var u := clampf((at.z-.018)/.088,0.,1.)
			var tangent: Vector3 = Vector3.BACK.lerp(w.direction,u*u*(3.-2.*u)).normalized()
			var axis := Vector3.BACK.cross(tangent)
			var angle := atan2(axis.length(),tangent.z)
			axis = axis/maxf(.00001,axis.length())
			var radial := _turn(Vector3(at.x,at.y,0.),axis,angle)
			n = _turn(n,axis,angle)
			var along: float = .088*u*u*u*(1.-.5*u)+maxf(0.,at.z-.106)*(w.reach-.106)/.284
			var bend := sin(clampf((at.z-.062)/.328,0.,1.)*PI)
			var p: Vector3 = Vector3.BACK*minf(.062,at.z-.088*u*u*u*(1.-.5*u))+w.direction*along+radial*(1.+.16*bend)+w.elbow*bend
			into.p.append(pose*(w.mouth+w.hem*p))
			into.n.append((pose.basis*(w.hem*n)).normalized())
			into.uv.append(Vector2(at.x,at.z)*39. if thread else uv)
			into.what.append(Vector2(2. if thread else 1. if plain else 0.,which))
			into.c.append(work.call("dull",a[Mesh.ARRAY_COLOR][i]) if thread else a[Mesh.ARRAY_COLOR][i])
		_faces(into,a[Mesh.ARRAY_INDEX],first,mirrored)

## The thing alone, in its own space, for the hand and for the wall that it hangs on.
func _plain(from: Mesh) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var a := from.surface_get_arrays(0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]: arrays[k] = a[k]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	print("thing: ",a[Mesh.ARRAY_VERTEX].size()," points, ",a[Mesh.ARRAY_INDEX].size()/3," faces, box ",mesh.get_aabb())
	return mesh

func _sheet(hand: String, id: String, sheet: String) -> void:
	var image := Image.load_from_file(home+hand+"_"+sheet+".png")
	image.convert(Image.FORMAT_RGBA8)
	image.resize(image.get_width()/2,image.get_height()/2,Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps()
	var made := PortableCompressedTexture2D.new()
	made.keep_compressed_buffer = true
	# The slopes of the relief would show the blocks of a packed sheet.
	made.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS if sheet=="relief" else
			PortableCompressedTexture2D.COMPRESSION_MODE_BPTC if sheet=="surface" else PortableCompressedTexture2D.COMPRESSION_MODE_S3TC)
	_save(made,id+"_"+sheet+".res")

func _save(what: Resource, name: String) -> void:
	var to := ProjectSettings.globalize_path(TO)+name
	var err := ResourceSaver.save(what,TO+name,ResourceSaver.FLAG_COMPRESS)
	if err!=OK: push_error("%s: %d" % [name,err])
	print(name," ",FileAccess.get_file_as_bytes(to).size()/1024," kB")
