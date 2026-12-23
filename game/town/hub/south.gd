extends Node3D
## The south door of the hall. Nobody ever sees it move: it is shut, or it
## stands open against the wall. The open one is a second leaf, cut from the same
## models with the same finishes, and only one of the two is ever there.
const Threshold := preload("res://world/threshold.gd")
const OPEN := ["opened","open"]
const HINGE := Vector3(.518,0.,-.018)
const SWING := 101.
## The frame of the leaf, in the door's own metres.
const EDGE := .512
var hub
var open := false
## Her own hand on the wet pane, from "Go in." on. Whoever comes later lays a palm
## on the same place: both are the same plate of threshold.gd.
const MARKED := ["inside","knock","shut","still"]
const PRINT := .80
var _marked := false
var _told := Vector4(-1.,0.,0.,0.)
var _shut: Node3D
var _leaf: Node3D
var _frame: Node3D
var _other
var _solid := {}
var _outside: Array[ShaderMaterial] = []
var _time := 0.
## Meshes of the station that hold a piece of the shut leaf: whole, and without it.
var _cut := {}

func build(owner_) -> void:
	hub = owner_
	name = "South"
	var s = hub.station
	_shut = s.threshold.front
	var turn: Node3D = s._bolt
	_frame = s._at(self,Vector3(0,0,8.),180.)
	_frame.name = "Frame"
	_leaf = s._at(_frame,HINGE,SWING)
	_leaf.name = "OpenLeaf"
	var hung: Node3D = s._at(_leaf,-HINGE)
	_other = Threshold.new()
	_other._leaf(s,hung)
	for part in s._modelled("doorway"):
		for side in 2:
			var cut := _part(part[1],side==0)
			if cut: s._piece(hung if side==0 else _frame,cut,Vector3.ZERO,part[0])
	_other._latch(s,hung)
	# Drawn back, as a hand has left it.
	_other.set_bolt(s._bolt,-PI/2.)
	s._bolt = turn
	s._hall.take(_frame)
	_outer(s,hung)
	hub._hit(_leaf,Vector3(-.505,1.07,0.),Vector3(1.01,2.14,.1))
	_step()
	hub.touch(_shut,"bolt",Vector3(-.386,1.206,.13),Vector3(.24,.15,.09))
	for body: StaticBody3D in _shut.find_children("*","StaticBody3D",true,false): _solid[body] = body.collision_layer
	_carve()
	show_open(false)

## The station joins what never moves into a few large meshes, and the shut leaf
## is in there too. Each of them gets a twin without it, for when the door is open.
func _carve() -> void:
	var box := AABB(Vector3(-EDGE,-.002,7.80),Vector3(2.*EDGE,2.150,.33))
	for part: MeshInstance3D in hub.station.find_children("*","MeshInstance3D",true,false):
		if hub.is_ancestor_of(part) or _shut.is_ancestor_of(part) or not part.mesh or part.layers&3==3: continue
		var frame := part.global_transform
		if not (frame*part.get_aabb()).intersects(box): continue
		var out := ArrayMesh.new()
		var lost := 0
		for k in part.mesh.get_surface_count():
			var data := part.mesh.surface_get_arrays(k)
			if part.mesh is ArrayMesh and part.mesh.surface_get_primitive_type(k)!=Mesh.PRIMITIVE_TRIANGLES: continue
			var at: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var faces = data[Mesh.ARRAY_INDEX]
			if faces==null or faces.is_empty(): faces = PackedInt32Array(range(at.size()))
			var inside := PackedByteArray()
			inside.resize(at.size())
			for i in at.size(): inside[i] = int(box.grow(.002).has_point(frame*at[i]))
			var kept := PackedInt32Array()
			for i in range(0,faces.size(),3):
				var top := maxf(at[faces[i]].y,maxf(at[faces[i+1]].y,at[faces[i+2]].y))+frame.origin.y
				if top>.030 and inside[faces[i]] and inside[faces[i+1]] and inside[faces[i+2]]: lost += 1
				else: kept.append_array(faces.slice(i,i+3))
			if kept.is_empty(): continue
			data[Mesh.ARRAY_INDEX] = kept
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			if part.mesh.surface_get_material(k): out.surface_set_material(out.get_surface_count()-1,part.mesh.surface_get_material(k))
		if lost: _cut[part] = [part.mesh,out]

## The side that has stood in the rain. It is turned to the hall now, so it takes
## the light of the hall like everything else that hangs there.
func _outer(s, hung: Node3D) -> void:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in [Rect2(-.505,.012,1.01,1.200),Rect2(-.505,1.996,1.01,.149),Rect2(-.505,1.212,.114,.784),Rect2(.391,1.212,.114,.784)]:
		var at := [Vector2(r.position.x,r.position.y),Vector2(r.position.x,r.end.y),Vector2(r.end.x,r.end.y),Vector2(r.end.x,r.position.y)]
		for i in [0,1,2,0,2,3]:
			made.set_normal(Vector3.FORWARD)
			made.set_color(Color(.20,.275,.262,1.))
			made.set_uv(Vector2.ZERO)
			made.set_uv2(Vector2(.34,0.))
			made.add_vertex(Vector3(at[i].x,at[i].y,-.0775))
	var part := MeshInstance3D.new()
	part.name = "OuterFace"
	part.mesh = made.commit()
	part.layers = 64
	part.material_override = hub.ending.stuff(false,0.)
	hung.add_child(part)

## The triangles of a model that belong to the leaf, or those that do not.
func _part(mesh: Mesh, leaf: bool) -> Mesh:
	var out := ArrayMesh.new()
	for k in mesh.get_surface_count():
		var data := mesh.surface_get_arrays(k)
		var at: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i in range(0,faces.size(),3):
			var middle := (at[faces[i]]+at[faces[i+1]]+at[faces[i+2]])/3.
			if (absf(middle.x)<EDGE and middle.y<2.146 and middle.y>.012)==leaf: kept.append_array(faces.slice(i,i+3))
		if kept.is_empty(): continue
		data[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return out if out.get_surface_count() else null

## An empty wet step, the rain in the red light, and nothing behind it.
func _step() -> void:
	var out := Node3D.new()
	out.name = "Step"
	_frame.add_child(out)
	out.global_transform = Transform3D.IDENTITY
	var box := SurfaceTool.new()
	box.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The step, the ground behind it a hand lower, and the dark on five sides.
	for quad in [
		[Vector3(-.95,-.035,8.03),Vector3(.95,-.035,8.03),Vector3(.95,-.045,9.02),Vector3(-.95,-.045,9.02)],
		[Vector3(-4,-.17,8.03),Vector3(4,-.17,8.03),Vector3(4,-.17,14),Vector3(-4,-.17,14)],
		[Vector3(-4,-.3,14),Vector3(4,-.3,14),Vector3(4,5,14),Vector3(-4,5,14)],
		[Vector3(-4,-.3,8.05),Vector3(-4,-.3,14),Vector3(-4,5,14),Vector3(-4,5,8.05)],
		[Vector3(4,-.3,14),Vector3(4,-.3,8.05),Vector3(4,5,8.05),Vector3(4,5,14)],
		[Vector3(-4,5,14),Vector3(4,5,14),Vector3(4,5,8.05),Vector3(-4,5,8.05)]]:
		var normal: Vector3 = Vector3.UP if absf(quad[0].y-quad[2].y)<.1 and quad[0].y<1. else Vector3.FORWARD
		for i in [0,1,2,0,2,3]:
			box.set_normal(normal)
			box.add_vertex(quad[i])
	_plain(out,box.commit(),0.)
	for i in 5:
		var sheet := QuadMesh.new()
		sheet.size = Vector2(3.2,3.4)
		var part := _plain(out,sheet,i+1.)
		part.position = Vector3(0,1.5,8.34+.52*i)
		part.rotation.y = PI

func _plain(parent: Node3D, mesh: Mesh, layer: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.layers = 64
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var made := ShaderMaterial.new()
	made.shader = preload("res://town/hub/step.gdshader")
	made.set_shader_parameter("rain",Threshold.PLATES.rain)
	made.set_shader_parameter("grit",hub.GRIT)
	made.set_shader_parameter("layer",layer)
	# The dark first, then the rain from the farthest sheet to the nearest.
	made.render_priority = 0 if layer<.5 else 6-int(layer)
	part.material_override = made
	parent.add_child(part)
	_outside.append(made)
	return part

func show_open(on: bool) -> void:
	open = on
	_shut.visible = not on
	_frame.visible = on
	for part in _cut: part.mesh = _cut[part][int(on)]
	for body in _solid: body.collision_layer = 0 if on else _solid[body]
	# Whoever goes for the open door means the way out.
	for body in _leaf.find_children("*","StaticBody3D",true,false): body.collision_layer = 1 if on else 0

func sync(state: Dictionary) -> void:
	_marked = str(state.get("finale","")) in MARKED
	var on: bool = str(state.get("finale","")) in OPEN or bool(state.get("door_open",false))
	if on!=open: show_open(on)

func frame(dt: float) -> void:
	_print()
	if not open: return
	_time = fmod(_time+dt,3600.)
	var storm: Vector4 = hub.station.threshold.storm
	for made in [_other.pane,_other.enamel]: made.set_shader_parameter("storm",storm)
	for made in _outside:
		made.set_shader_parameter("seconds",_time)
		made.set_shader_parameter("flash",storm.z)
		made.set_shader_parameter("mains",storm.w)

## threshold.gd tells the pane only what has changed, so this may add to it.
func _print() -> void:
	var door = hub.station.threshold
	var now: Vector4 = door.contact
	if _marked: now.z = maxf(now.z,PRINT)
	if now==_told: return
	_told = now
	door.pane.set_shader_parameter("contact",now)
