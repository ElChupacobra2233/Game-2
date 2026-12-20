extends Node3D
## Folded field edition of the wall index. Origin is the centre of the sheet
## at tabletop height. Positive Z points at the dispatcher.
const STOCK:=preload("res://art/desk_survey.png")
# The older survey extends west into the mountains. This is the area
# reprinted in the modern road index, measured in original survey dots.
const FIELD_DOTS:=Vector2(4500,3000)
const INDEX_DOTS:=Rect2(1400,325,3000,2000)
const COLUMNS:=96
const ROWS:=64
const STRIDE:=COLUMNS+1
var width:=.65
var depth:=.434
var overhang:=.074
var sheet:=MeshInstance3D.new()
var pencil:=MeshInstance3D.new()
var contact:=MeshInstance3D.new()
var body:=StaticBody3D.new()
var collider:=CollisionShape3D.new()
var marks:=PackedVector2Array()
var vertices:=PackedVector3Array()
var _layout:=Vector4.ZERO
var _origin:=Vector3.ZERO

func configure(width_m:float,depth_m:float,front_overhang_m:float) -> void:
	width=maxf(.10,width_m)
	depth=maxf(.10,depth_m)
	overhang=clampf(front_overhang_m,0.,depth*.4)
	if is_node_ready(): _build()

func _ready() -> void:
	name="DeskSurvey"
	add_child(sheet)
	sheet.name="RagStock"
	sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var paper:=StandardMaterial3D.new()
	paper.albedo_texture=STOCK
	paper.albedo_color=Color("e0dded")
	paper.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	paper.roughness=.88
	paper.metallic_specular=.14
	paper.cull_mode=BaseMaterial3D.CULL_DISABLED
	paper.vertex_color_use_as_albedo=true
	sheet.material_override=paper
	add_child(contact)
	contact.name="EdgeShade"
	contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shade:=StandardMaterial3D.new()
	shade.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.cull_mode=BaseMaterial3D.CULL_DISABLED
	shade.vertex_color_use_as_albedo=true
	contact.material_override=shade
	add_child(pencil)
	pencil.name="GreasePencil"
	pencil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Fresh chinagraph marks stay distinct from the old red high-water line.
	var ink:=StandardMaterial3D.new()
	ink.roughness=.72
	ink.albedo_color=Color("123352")
	ink.cull_mode=BaseMaterial3D.CULL_DISABLED
	pencil.material_override=ink
	add_child(body)
	body.name="RoadIndex"
	body.set_meta("action","map")
	body.collision_layer=2
	body.collision_mask=0
	body.add_child(collider)
	_build()

func _free_edge(at:Vector2,center:Vector2,half:Vector2,yaw:float) -> float:
	var distance:=(at-center).rotated(yaw).abs()-half
	return smoothstep(.006,.053,maxf(distance.x,distance.y))

func _position_at(u:float,v:float) -> Vector3:
	# A broken central fold, two old accordion creases, curl at the corners
	# and smaller waves across the grain. Units are metres throughout.
	var x:=(u-.5)*width
	var z:=(v-.5)*depth
	var fold:=u-.505-.187*v+.004*sin(v*13.)
	var ridge:=.012*exp(-absf(fold)*17.)+.005*exp(-absf(fold)*65.)
	ridge*=.94+.14*sin(v*16.)+.06*cos(27.*v)
	var crease1:=absf(u-.232-.012*v+.004*cos(13.*v))
	var crease2:=absf(u-.759+.004*sin(12.*v))
	var folds:=.006*exp(-crease1*48.)+.0038*exp(-crease2*38.)
	var across:=absf(v-.508+.013*sin(7.*u))
	var ripple:=.0048*exp(-34.*across)+.00175*cos(21.*u+3.*v)*sin(27.*v+u)
	ripple+=.0013*cos(51.*u+3.*v)*sin(29.*v+u)+.0007*sin(106.*v-29.*u)
	var cockle:=.00078*sin(43.*u+35.*v)*sin(34.*u-23.*v)+.00035*sin(158.*u+57.*v)
	var near_u:=minf(u,1.-u)
	var near_v:=minf(v,1.-v)
	var curl:=(.004+.002*sin(v*32.))*exp(-42.*near_u)+(.004+.002*sin(u*36.))*exp(-36.*near_v)
	curl+=.016*exp(-26.*(1.-u+v))+.009*exp(-22.*(u+1.-v))
	var y:=.004+ridge+folds+ripple+cockle+curl
	y=maxf(.00065,y*(1.-.25*smoothstep(.87,1.,v)))
	# Allow the keyboard to hold down the far edge without hiding the print.
	var at:=Vector2(x,z).rotated(-rotation.y)+Vector2(position.x,position.z)
	var keys:=_free_edge(at,Vector2(-.402,.061),Vector2(.225,.085),.14)
	var clipboard:=_free_edge(at,Vector2(-.026,.142),Vector2(.11,.1425),.225)
	y=lerpf(.00062,y,minf(keys,clipboard)*smoothstep(.0,.064,v))
	# Uneven trimmed edges, worn corners and two short half tears along folds.
	x+=exp(-75.*near_u)*(.0011*sin(99.*v+u)+.0007*sin(235.*v+u*5.))
	z+=exp(-66.*near_v)*(.00093*sin(65.*u)+.00065*cos(227.*u+5.*v))
	z-=.006*exp(-99.*absf(u-.756))*smoothstep(.965,1.,v)
	z-=.003*exp(-122.*absf(u-.47))*smoothstep(.965,1.,v)
	var tear:=maxf(0.,.014-absf(x-width*.5)-absf(z-depth*.5))
	z-=tear*.7
	x-=tear*.3
	# Resolve the front edge in desk space, even when the paper is skewed.
	var toward:=Vector2(-sin(rotation.y),cos(rotation.y))
	var beyond:=toward.dot(Vector2(x,z))-(depth*.5-overhang)
	if beyond>0.:
		var radius:=.048+.009*sin(u*17.)+.01*cos(u*7.)
		var angle:=minf(1.24,beyond/radius)
		var free:=maxf(0.,beyond-radius*angle)
		var adjust:=radius*sin(angle)+free*cos(angle)-beyond
		x+=adjust*toward.x
		z+=adjust*toward.y
		y-=radius*(1.-cos(angle))+free*sin(angle)
	return Vector3(x,y,z)

func _build() -> void:
	var layout:=Vector4(width,depth,overhang,rotation.y)
	if layout==_layout and position==_origin: return
	_origin=position
	_layout=layout
	var normals:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	var colors:=PackedColorArray()
	var triangles:=PackedInt32Array()
	vertices.clear()
	for row in ROWS+1:
		for col in COLUMNS+1:
			var uv:=Vector2(float(col)/COLUMNS,float(row)/ROWS)
			var p:=_position_at(uv.x,uv.y)
			vertices.append(p)
			uvs.append(uv)
			var tone:=.92+.08*smoothstep(.001,.012,p.y)
			colors.append(Color(tone,tone,tone))
	for row in ROWS+1:
		for col in COLUMNS+1:
			var i:=row*STRIDE+col
			var east:=vertices[i+int(col<COLUMNS)]-vertices[i-int(col>0)]
			var south:=vertices[i+STRIDE*int(row<ROWS)]-vertices[i-STRIDE*int(row>0)]
			normals.append(south.cross(east).normalized())
			if row<ROWS and col<COLUMNS:
				triangles.append_array(PackedInt32Array([i,i+1,i+STRIDE,i+1,i+STRIDE+1,i+STRIDE]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=triangles
	var paper:=ArrayMesh.new()
	paper.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	sheet.mesh=paper
	# Preserve the small paper triangles even for short, oblique picking rays.
	# Godot tests ray determinants in shape space against a fixed epsilon.
	var shape:=ConcavePolygonShape3D.new()
	shape.data=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*4.),Vector3.ZERO)*paper.get_faces()
	collider.scale=Vector3.ONE*.25
	shape.backface_collision=true
	collider.shape=shape
	_edge_shade()
	_draw_marks()

func _edge_shade() -> void:
	# Ambient occlusion where a lifted edge is below the shadow map's bias.
	# Keep the penumbra on the wood, even where the paper runs over its lip.
	var edge:=SurfaceTool.new()
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var forward:=Vector2(-sin(rotation.y),cos(rotation.y))
	var xs:=[-3,-2,-1]+range(0,COLUMNS+1,4)+[COLUMNS+1,COLUMNS+2,COLUMNS+3]
	var zs:=[-3,-2,-1]+range(0,ROWS+1,4)+[ROWS+1,ROWS+2,ROWS+3]
	var i:=0
	for row in zs:
		for col in xs:
			var x:=clampi(col,0,COLUMNS)
			var z:=clampi(row,0,ROWS)
			var normal:=Vector2(col-x,row-z)
			var step:=int(maxf(absf(normal.x),absf(normal.y)))
			var p:=vertices[z*STRIDE+x]
			var reach:=clampf(p.y,0.,.026)
			var span:float=[0.,.002+reach*.23,.005+reach*.48,.014+reach*.81][step]
			var weight:float=[.46,.31,.12,0.][step]
			var xz:=Vector2(p.x,p.z)+normal.normalized()*span
			var excess:=forward.dot(xz)-(depth*.5-overhang-.0003)
			if excess>0: xz-=excess*forward
			edge.set_color(Color(.014,.008,.004,weight))
			edge.add_vertex(Vector3(xz.x,.00037,xz.y))
			if col!=xs[0] and row!=zs[0]:
				var prev:=i-xs.size()
				for h in [prev-1,prev,i-1,i-1,prev,i]: edge.add_index(h)
			i+=1
	contact.mesh=edge.commit()

func field_uv(index_uv:Vector2) -> Vector2:
	return (INDEX_DOTS.position+index_uv*INDEX_DOTS.size)/FIELD_DOTS

func point(index_uv:Vector2) -> Vector3:
	return sheet_point(field_uv(index_uv))

func sheet_point(uv:Vector2) -> Vector3:
	# Barycentric interpolation on the actual two triangles of each mesh cell
	# keeps pencil strokes in contact on ridges and on the overhanging edge.
	var p:=uv.clamp(Vector2.ZERO,Vector2.ONE)*Vector2(COLUMNS,ROWS)
	var x:=mini(COLUMNS-1,int(p.x))
	var y:=mini(ROWS-1,int(p.y))
	var i:=y*STRIDE+x
	p-=Vector2(x,y)
	if p.x+p.y<=1.:
		return vertices[i]*(1.-p.x-p.y)+vertices[i+1]*p.x+vertices[i+STRIDE]*p.y
	return vertices[i+STRIDE+1]*(p.x+p.y-1.)+vertices[i+1]*(1.-p.y)+vertices[i+STRIDE]*(1.-p.x)

func sync(markers:Array) -> void:
	var changed:=marks.size()!=markers.size()
	if not changed:
		for i in marks.size():
			if not marks[i].is_equal_approx(Vector2(markers[i][0],markers[i][1])):
				changed=true
				break
	if not changed: return
	marks.clear()
	for mark in markers:
		marks.append(Vector2(mark[0],mark[1]).clamp(Vector2.ZERO,Vector2.ONE))
	if is_node_ready(): _draw_marks()

func _draw_marks() -> void:
	pencil.visible=not marks.is_empty()
	if marks.is_empty():
		pencil.mesh=null
		return
	var lines:=SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	var i:=0
	for mark in marks:
		var center:=field_uv(mark)
		for n in 57:
			var t:=TAU*n/46.+mark.x*.81
			var unit:=Vector2(cos(t),sin(t))/Vector2(width,depth)
			var r:=.012+.00072*sin(3.*t+mark.y)+.00035*cos(7.*t)+.003*smoothstep(43.,56.,float(n))
			for dr in [-.001,.001]:
				lines.set_normal(Vector3.UP)
				lines.add_vertex(sheet_point(center+unit*(r+dr))+Vector3.UP*.00065)
			if n:
				for j in [i-2,i-1,i,i,i-1,i+1]: lines.add_index(j)
			i+=2
	pencil.mesh=lines.commit()
