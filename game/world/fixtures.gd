extends Node3D
## Room construction toolkit in metres. Local +Z points towards the user.
## Static primitives are folded down by material once the station is furnished.

const FINISHES := "res://world/finishes/"
var _mat := {}
var _surface := {}
var _bevels := {}
var _bevel_indices := PackedInt32Array()
var _hardware: ShaderMaterial
var _light_field := true
## Pieces in this zone take their light from the traced hall instead.
const HALL := 1
const Stock := preload("res://world/stock.gd")
const PAINTED := ["ink_contact","ink_bar"]
const SOAKED := ["ink_leak","ink_coffee_ring"]
var _hall: RefCounted
## The dispatch room has a traced light of its own (world/room.gd). Its
## finishes read it, and drawn contact shadows are left out where the real
## ones are already in the light. The line room keeps its lamps.
var _traced := false
var _furnished := false
var _layer := 1

func _palette() -> void:
	_finish("plaster", "ffffff", .89, 0, "moss", 2.48)
	_finish("transom", "ffffff", .49, .23, "transom", .89)
	_finish("acoustic", "ffffff", .94, 0, "acoustic", 2.38)
	_finish("panel", "ffffff", .53, 0, "fir", 1.964)
	_finish("oak", "ffffff", .62, 0, "oak", 1.25)
	_finish("paint", "e2d8bd", .85, 0, "paint", 1.61)
	_finish("wainscot", "6d8882", .63, 0, "paint", 1.34)
	_finish("iron", "313b39", .53, .26, "paint", .9)
	_finish("enamel", "90a5a0", .52, .16, "paint", .8)
	_finish("lino", "ffffff", .64, 0, "linoleum", 1.2192)
	_finish("hall", "e1cd9f", .63, 0, "hall", 2.85)
	_finish("carpet", "ffffff", .97, 0, "carpet", 1.37)
	_finish("felt", "7b4437", .92, 0, "carpet", .74)
	_finish("jacket", "dd922b", .66, 0, "paint", .76)
	_finish("cork", "ffffff", .96, 0, "cork", .78)
	_finish("steel", "acb4ad", .36, .63)
	_finish("chrome", "dfdfcf", .25, .78)
	_finish("brass", "b29056", .35, .42)
	_finish("tile", "80918b", .68)
	_finish("grille", "535751", .48)
	_finish("seal", "1e201e", .72)
	_finish("rubber", "0d1212", .75)
	_finish("seat", "3c484b", .67, 0, "carpet", .67)
	_finish("strap", "3e2920", .69)
	_finish("trim", "704433", .53)
	_finish("ivory", "d7cea7", .67)
	_finish("wine", "7c291e", .51)
	_finish("red", "b73627", .33, .15)
	_finish("khaki", "ac9e72", .82)
	_finish("green", "334843", .77)
	_finish("arch", "7d7564", .71, .19, "paint", .95)
	_finish("paper", "eee5c9", .93)
	_finish("ticket", "e4c97c", .88)
	_finish("box", "a58766", .92, 0, "paint", .96)
	_finish("tape", "b0997c", .4)
	_finish("bottle", "294e43", .26)
	_glow("tube", "e2fff4", 2.3)
	_glow("halftube", "bed6d4", .10)
	_glow("safety", "ff3015", 2.6)
	_glow("online", "82ffc2", 1.45)
	_glow("amber", "ffac3a", 1.3)
	_glow("bulkhead", "ff4f2d", .93)
	_glow("outside", "70a6cc", .81)
	_glow("ruby", "ff6f39", 1.05)

func _finish(key: String, tint: String, rough: float = .65, metal: float = 0, texture: String = "", repeat: float = 1) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = key
	m.albedo_color = Color(tint)
	m.roughness = rough
	m.metallic = metal
	if texture:
		m.albedo_texture = load(FINISHES + texture + ".png")
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / repeat
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if _traced or key not in ["seat","felt"]:
			var finish := ShaderMaterial.new()
			finish.shader = load("res://world/room_finish.gdshader" if _traced else "res://world/finish.gdshader")
			if not _traced:
				finish.set_shader_parameter("occlusion",load(FINISHES+"contact_volume.png"))
				finish.set_shader_parameter("waxed",key=="lino")
			finish.set_shader_parameter("surface",m.albedo_texture)
			finish.set_shader_parameter("pigment",m.albedo_color)
			finish.set_shader_parameter("density",1.0/repeat)
			finish.set_shader_parameter("metallic",metal)
			finish.set_shader_parameter("roughness",rough)
			finish.set_shader_parameter("rough_map",key in ["hall","lino","plaster","panel","transom"])
			var height := .0012
			if key in ["acoustic","carpet","cork","blocks","blueblocks"]:
				height = .0038
			elif key in ["lino","panel","plaster","hall","oak","transom"]:
				height = .002
			finish.set_shader_parameter("relief",height)
			_surface[m] = finish
	_mat[key] = m
	return m

# This only changes a uniform at a switch transition. Dynamic spotlights
# keep their own shadows and are not part of the packed visibility field.
func _set_field(working: bool) -> void:
	if _traced or _light_field == working:
		return
	_light_field = working
	for material in _surface.values():
		material.set_shader_parameter("work_lights",working)
	if _hardware:
		_hardware.set_shader_parameter("work_lights",working)

func _glow(key: String, tint: String, energy: float) -> void:
	var m := _finish(key,tint)
	m.emission_enabled = true
	m.emission = Color(tint)
	m.emission_energy_multiplier = energy

func _at(parent: Node3D, p: Vector3, yaw := 0.0, movable := false) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = p
	node.rotation.y = deg_to_rad(yaw)
	if movable:
		node.set_meta("movable", true)
	return node

func _piece(parent: Node3D, mesh: Mesh, p: Vector3, key: String) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	parent.add_child(item)
	item.mesh = mesh
	item.material_override = _dressed(_mat[key]) if _furnished else _mat[key]
	item.layers = _layer
	item.position = p
	return item

## What a stock material looks like once the room is furnished.
func _dressed(stock: StandardMaterial3D) -> Material:
	if _traced and not _surface.has(stock):
		if Stock.takes(stock): _surface[stock] = Stock.from(stock)
		elif stock.resource_name in SOAKED:
			var stain := ShaderMaterial.new()
			stain.shader = preload("res://world/room_stain.gdshader")
			stain.resource_name = stock.resource_name
			stain.set_shader_parameter("stain",stock.albedo_texture)
			_surface[stock] = stain
	return _surface.get(stock,stock)

## Pilots and tubes are dimmed on the stock and on the finish made from it.
func _level(stock: StandardMaterial3D, energy: float) -> void:
	stock.emission_energy_multiplier = energy
	var made: Material = _surface.get(stock)
	if made is Stock: made.emission_energy_multiplier = energy

## Moving parts keep their own nodes, so they change finish one by one.
func _furnish(root: Node) -> void:
	_furnished = true
	for part: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if part.layers==_layer and part.material_override is StandardMaterial3D:
			part.material_override = _dressed(part.material_override)

func _b(parent: Node3D, p: Vector3, size: Vector3, key: String) -> MeshInstance3D:
	var shortest := minf(size.x,minf(size.y,size.z))
	if key=="transom" or (shortest >= .016 and size.length() < 2.35 and key in ["grille","steel","chrome","arch","enamel","wainscot","seal","tape","box","ivory","red","paint","seat","brass"]):
		return _piece(parent,_rounded(size),p,key)
	var mesh := BoxMesh.new()
	mesh.size = size
	return _piece(parent,mesh,p,key)

func _rounded(size: Vector3) -> Mesh:
	# Three vertices per corner. Face normals roll through each bevel.
	# Paint and metal use spatial projection, so adjoining faces can share
	# these same vertices, including across a rounded edge.
	if _bevels.has(size):
		return _bevels[size]
	var radius := minf(.0075, size[size.min_axis_index()]*.16)
	var inset := size*.5 - Vector3.ONE*radius
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for corner in 8:
		var sign_vector := Vector3(1 if corner&1 else -1,1 if corner&2 else -1,1 if corner&4 else -1)
		for axis in 3:
			var normal := Vector3.ZERO
			normal[axis] = sign_vector[axis]
			vertices.append(sign_vector*inset+normal*radius)
			normals.append(normal)
	if _bevel_indices.is_empty():
		_bevel_faces(vertices)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = _bevel_indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_bevels[size] = mesh
	return mesh

func _bevel_faces(vertices: PackedVector3Array) -> void:
	# Six faces, twelve chamfers, eight tiny triangular corners.
	for corner in 8:
		var i := 3*corner
		_bevel_face(vertices,i,i+1,i+2)
		for axis in 3:
			var u := (axis+1)%3
			var v := (axis+2)%3
			var width := 1 << u
			var height := 1 << v
			if (corner&(width|height)) == 0:
				var a := i+axis
				_bevel_face(vertices,a,a+3*width,a+3*(width+height),a+3*height)
			if (corner&(1 << axis)) == 0:
				var j := i + 3*(1 << axis)
				_bevel_face(vertices,i+u,i+v,j+v,j+u)

func _bevel_face(vertices: PackedVector3Array, a: int, b: int, c: int, d := -1) -> void:
	# Emit clockwise front faces for either half of the centred box.
	if (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a]).dot(vertices[a])>0.:
		_bevel_indices.append_array([a,c,b])
		if d>=0:
			_bevel_indices.append_array([a,d,c])
	else:
		_bevel_indices.append_array([a,b,c])
		if d>=0:
			_bevel_indices.append_array([a,c,d])

func _c(parent: Node3D, p: Vector3, radius: float, height: float, key: String, along_z := false, top := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top if top >= 0.0 else radius
	mesh.bottom_radius = radius
	var width := maxf(radius,top)
	mesh.radial_segments = 20 if width>.024 else (16 if width>.017 else (10 if width>.007 else 8))
	mesh.rings = 0
	mesh.height = height
	var part := _piece(parent,mesh,p,key)
	if along_z:
		part.rotation.x = PI / 2.0
	return part

func _ring(parent: Node3D, p: Vector3, radius: float, gauge: float, key: String) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - gauge
	mesh.outer_radius = radius + gauge
	mesh.rings = 24
	mesh.ring_segments = 6
	return _piece(parent,mesh,p,key)

func _ball(parent: Node3D, p: Vector3, size: Vector3, key: String) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	var width := size[size.max_axis_index()]
	var segments := 18 if width>.1 else (16 if width>.05 else (12 if width>.017 else 8))
	mesh.radial_segments = segments
	mesh.rings = segments/2
	mesh.radius = .5
	mesh.height = 1
	var item := _piece(parent,mesh,p,key)
	item.scale = size
	return item

func _card(parent: Node3D, p: Vector3, size: Vector2, key: String, angle := 0.0) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	var k := "ink_" + key
	var translucent := key in ["track", "contact", "bar", "leak", "coffee_ring"]
	if not _mat.has(k):
		var m := _finish(k,"ffffff",.91)
		m.albedo_texture = load(key if key.begins_with("res://") else FINISHES + key + ".png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if translucent:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if key in ["cabinet","cabinet_b","cabinet_c","archive","security","kick"]:
			m.metallic = .17
			m.roughness = .64
		if key == "exit":
			m.emission_enabled = true
			m.emission = Color.BLACK
			m.emission_texture = m.albedo_texture
			m.emission_energy_multiplier = 2.3
	var face: Mesh = mesh
	if key in ["fax","notice","calendar","storm_card"]:
		var sheet := ArrayMesh.new()
		sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_paper_mesh(mesh,.019 if key!="calendar" else .008))
		face=sheet
	var piece := _piece(parent,face,p,k)
	piece.rotation.z = deg_to_rad(angle)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return piece

func _shade(parent: Node3D, p: Vector3, size: Vector2, wall := false, bar := false) -> MeshInstance3D:
	var blob := _card(parent,p,size,"bar" if bar else "contact")
	if not wall:
		blob.rotation.x = -PI/2.0
	return blob

func _hit(parent: Node3D, p: Vector3, size: Vector3, action: String = "") -> StaticBody3D:
	var body := StaticBody3D.new()
	parent.add_child(body)
	body.position = p
	body.name = action.capitalize() if action else "Structure"
	if action:
		body.set_meta("action",action)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	return body

func _bulb(parent: Node3D, p: Vector3, tint: String, intensity: float, reach: float, shadows := false) -> OmniLight3D:
	var light := OmniLight3D.new()
	parent.add_child(light)
	light.position = p
	light.light_color = Color(tint)
	light.light_energy = intensity
	light.omni_range = reach
	light.omni_attenuation = 1.38
	light.shadow_enabled = shadows
	light.shadow_bias = .03
	light.shadow_normal_bias = .85
	light.shadow_blur = 1.3
	light.light_specular = .66
	return light

func _batch_static() -> void:
	_batch_unit(self)

# Rigid groups can share meshes even when their parent animates. Keep their
# transforms local to preserve the drawer slide and castor swivel.
func _batch_unit(group: Node3D) -> void:
	var sections := {}
	var home := HALL if _hall and _part_zone(group.global_position)==HALL else 0
	_collect(group,sections,group.global_transform.affine_inverse(),group==self,home)
	for zone in sections:
		_join_parts(group,sections[zone],zone==HALL and _hall!=null)

func _part_zone(_point: Vector3) -> int:
	return 0

func _is_hardware(mat: StandardMaterial3D) -> bool:
	return not (mat.transparency or mat.emission_enabled) and (not mat.albedo_texture or mat.albedo_texture==_mat.paint.albedo_texture)

func _join_parts(group: Node3D, batches: Dictionary, hall := false) -> void:
	var solids := SurfaceTool.new()
	solids.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors := PackedColorArray()
	var coatings := PackedVector2Array()
	var finish := PackedVector2Array()
	for mat in batches:
		if (hall or (_traced and group==self)) and mat.resource_name in PAINTED: continue
		var mesh: ArrayMesh = batches[mat].commit()
		if _is_hardware(mat):
			# Preserve the original enamel, brass and paper values per vertex.
			# Joining these tiny parts removes one shadow pass per paint colour.
			var count := mesh.surface_get_array_len(0)
			var color := PackedColorArray()
			var coating := PackedVector2Array()
			color.resize(count)
			color.fill(mat.albedo_color)
			coating.resize(count)
			coating.fill(Vector2(mat.roughness,mat.metallic))
			var density := PackedVector2Array()
			density.resize(count)
			density.fill(Vector2(mat.uv1_scale.x if mat.albedo_texture else 0.,0.))
			colors.append_array(color)
			coatings.append_array(coating)
			finish.append_array(density)
			solids.append_from(mesh,0,Transform3D.IDENTITY)
			continue
		var instance := MeshInstance3D.new()
		group.add_child(instance)
		instance.mesh = mesh
		instance.material_override = _hall.finish(mat) if hall else _dressed(mat)
		instance.layers = _hall.LAYER if hall else _layer
		if mat.transparency or mat.emission_enabled or mat.resource_name.begins_with("ink_"):
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if colors.is_empty():
		return
	var arrays := solids.commit_to_arrays()
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = finish
	arrays[Mesh.ARRAY_TEX_UV2] = coatings
	var combined := ArrayMesh.new()
	combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if not hall and not _hardware:
		_hardware = ShaderMaterial.new()
		_hardware.shader = load("res://world/room_hardware.gdshader" if _traced else "res://world/hardware.gdshader")
		if not _traced: _hardware.set_shader_parameter("occlusion",load(FINISHES+"contact_volume.png"))
		_hardware.set_shader_parameter("mottle",_mat.paint.albedo_texture)
		_hardware.set_shader_parameter("surface",_mat.paint.albedo_texture)
	var joint := MeshInstance3D.new()
	group.add_child(joint)
	joint.mesh = combined
	joint.material_override = _hall.small_parts() if hall else _hardware
	joint.layers = _hall.LAYER if hall else _layer

func _collect(root: Node3D, sections: Dictionary, world_to_group: Transform3D, fixed: bool, home := 0) -> void:
	for child in root.get_children():
		if child.has_meta("movable"):
			continue
		if child is MeshInstance3D:
			var m: StandardMaterial3D = child.material_override
			var pose: Transform3D = world_to_group * child.global_transform
			var zone := home
			if fixed:
				zone = _part_zone(pose.origin)
				if not _is_hardware(m) and not (_hall and zone==HALL): zone = 0
			if not sections.has(zone):
				sections[zone] = {}
			var batches: Dictionary = sections[zone]
			if not batches.has(m):
				batches[m] = SurfaceTool.new()
				batches[m].begin(Mesh.PRIMITIVE_TRIANGLES)
			batches[m].append_from(child.mesh,0,pose)
			child.free()
		elif child is Node3D:
			_collect(child,sections,world_to_group,fixed,home)


func _paper_mesh(quad: QuadMesh, curl: float) -> Array:
	if curl<=0.:
		return quad.get_mesh_arrays()
	quad.subdivide_width = 5
	quad.subdivide_depth = 6
	var data := quad.get_mesh_arrays()
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var coords: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	for i in vertices.size():
		var x := coords[i].x-.416
		var y := coords[i].y
		var lift := .298+2.*x*x
		vertices[i].z += curl*lift*y*y
		var du := curl*4.*x*y*y / quad.size.x
		var dv := curl*2.*lift*y / quad.size.y
		normals[i] = Vector3(-du,dv,1.).normalized()
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	return data

func _insert(parent: Node3D, p: Vector3, size: Vector2, index: int, angle := 0.) -> MeshInstance3D:
	return _printed(parent,p,size,index,angle,0.,"inserts",8)

func _form(parent: Node3D, p: Vector3, size: Vector2, index: int, angle := 0., curl := 0.) -> MeshInstance3D:
	return _printed(parent,p,size,index,angle,curl,"paperwork",4)

func _printed(parent: Node3D, p: Vector3, size: Vector2, index: int, angle: float, curl: float, stock: String, rows: int, columns := 4) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var data := _paper_mesh(quad,curl)
	var coords: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var start := Vector2(index%columns,floorf(float(index)/columns))
	var fit := Vector2.ONE
	if stock=="paperwork":
		var aspect: float = [1,1,1,2,.25,.25,.25,.25,1,1,1,1,4,2,.5,1][index]
		fit = Vector2(minf(1.,aspect),minf(1.,1./aspect))
	for n in coords.size():
		coords[n] = (start+Vector2.ONE*.5+(coords[n]-Vector2.ONE*.5)*.968*fit)/Vector2(columns,rows)
	data[Mesh.ARRAY_TEX_UV] = coords
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var key := "ink_"+stock
	if not _mat.has(key):
		var m := _finish(key,"ffffff",.9)
		m.albedo_texture = load(FINISHES+stock+".png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var print := _piece(parent,mesh,p,key)
	print.rotation.z = deg_to_rad(angle)
	print.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return print

func _halo(parent: Node3D,p: Vector3, size: Vector2, tint: String, strength: float) -> Node3D:
	var root := _at(parent,p,0,true)
	var key := "halo_"+tint
	if not _mat.has(key):
		var m := _finish(key,tint)
		m.albedo_texture = load(FINISHES + "falloff.png")
		m.albedo_color.a = strength
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		# Draw after the transparent contacts. GLES can lose additive alpha
		# on the first blend when the exterior fog banks are culled.
		m.render_priority = 8
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var mesh := QuadMesh.new()
	mesh.size = size
	var halo := _piece(root,mesh,Vector3.ZERO,key)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root
