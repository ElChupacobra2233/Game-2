extends Node3D
## Folded field edition of the wall index. Origin is the centre of the sheet
## at tabletop height. Positive Z points at the dispatcher.
const STOCK:=preload("res://art/desk_survey.png")
# The older survey extends west into the mountains. This is the area
# reprinted in the modern road index, measured in original survey dots.
const FIELD_DOTS:=Vector2(4500,3000)
const INDEX_DOTS:=Rect2(1400,325,3000,2000)
const ORIGIN:=Vector3(-.456,.7602,.369)
const TURN:=.164
const STOCK_WIDTH:=.760
const KEY_ORIGIN:=Vector3(-.393,.787,-.033)
const KEY_HALF:=Vector2(.176,.0675)
const KEY_TURN:=.304
const LOG_ORIGIN:=Vector3(.012,.7602,.142)
const LOG_TURN:=.225
const DEFAULT_BUS:=Vector2(.317,.512)
const HEADING:=.354
# The hand pivots around the nib. Its local distances are in model metres.
const PROFILE:=preload("res://desk/pencil/profile.gd")
const GRIP_SCALE:=1.174
const GRIP_YAW:=-.187
const BUS_LIMITS:=Rect2(.075,.094,.815,.807)
const SEGMENTS:=74
const WAX_RISE:=.00063
const WAX_EDGE:=.00036
const WAX_VERTICES:=(SEGMENTS*2+1)*3
const NO_MARK:=Vector2(-10.,-10.)
const COLUMNS:=144
const ROWS:=96
const STRIDE:=COLUMNS+1
# Folded in half across, then eight times like a bellows, and never quite
# along the middle. A crease that rises on the far half sinks on the near one.
# Columns and rows of the mesh that lie along the folds; field.gdshader and
# tools/map/survey.py draw the broken fibres in the same places.
const PLEATS:=[0,18,36,55,73,90,107,125,COLUMNS]
const WAIST:=47
const RISE:=.00018
const SINK:=.0004
# How far each crease stands up where it rises, in metres.
const CRESTS:=[.0034,.0070,.0084,.0060,.0080,.0008,.0058,.0076,.0046]
var width:=STOCK_WIDTH
var depth:=STOCK_WIDTH*2./3.
var overhang:=ORIGIN.z+STOCK_WIDTH/3.-.525
var sheet:=MeshInstance3D.new()
var pencil:=MeshInstance3D.new()
var contact:=MeshInstance3D.new()
var trim:=MeshInstance3D.new()
var bus:=preload("res://art/bus7.glb").instantiate() as Node3D
var bus_at:=NO_MARK
var carried:=false
var paper:=ShaderMaterial.new()
var ink:=ShaderMaterial.new()
# The glTF instance releases its geometry before the five materials.
var paint:Array[ShaderMaterial]=[]
var inking:=NO_MARK
var live:=MeshInstance3D.new()
var body:=StaticBody3D.new()
var collider:=CollisionShape3D.new()
var marks:=PackedVector2Array()
var vertices:=PackedVector3Array()
var _layout:=Vector4.ZERO
var _origin:=Vector3.ZERO

func layout() -> void:
	position=ORIGIN
	rotation.y=TURN
	configure(STOCK_WIDTH,STOCK_WIDTH*2./3.,ORIGIN.z+STOCK_WIDTH/3.-.525)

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
	paper.shader=preload("res://art/field.gdshader")
	paper.set_shader_parameter("stock",STOCK)
	paper.set_shader_parameter("rag",preload("res://art/rag.png"))
	paper.set_shader_parameter("crumple",preload("res://desk/crumple.png"))
	sheet.material_override=paper
	add_child(trim)
	trim.name="RawEdge"
	var deckle:=StandardMaterial3D.new()
	deckle.albedo_color=Color("b99d75")
	deckle.roughness=.93
	deckle.cull_mode=BaseMaterial3D.CULL_DISABLED
	trim.material_override=preload("res://world/stock.gd").from(deckle)
	trim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	ink.shader=preload("res://art/grease.gdshader")
	ink.set_shader_parameter("rag",preload("res://art/rag.png"))
	pencil.material_override=ink
	add_child(live)
	live.name="PencilStroke"
	live.material_override=ink
	live.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bus.name="Bus7"
	for part in bus.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var model_paint:=ShaderMaterial.new()
			model_paint.shader=preload("res://art/enamel.gdshader")
			var name_on_tin:String=part.mesh.surface_get_material(i).resource_name
			model_paint.set_shader_parameter("trim",["Enamel","Rubber","Chrome","Gloss","Transfer"].find(name_on_tin))
			if name_on_tin=="Transfer": model_paint.set_shader_parameter("transfer",preload("res://art/fleet.png"))
			paint.append(model_paint)
			part.set_surface_override_material(i,model_paint)
	paper.set_shader_parameter("heading",HEADING)
	add_child(bus)
	bus.add_to_group(&"desk_bus")
	add_child(body)
	body.name="RoadIndex"
	body.set_meta("action","atlas")
	body.collision_layer=2
	body.collision_mask=0
	body.add_child(collider)
	_build()

func _free_edge(at:Vector2,center:Vector2,half:Vector2,yaw:float) -> float:
	var distance:=(at-center).rotated(yaw).abs()-half
	return smoothstep(.006,.053,maxf(distance.x,distance.y))

func _pleat(u:float,v:float) -> float:
	var at:=u*COLUMNS
	var i:=0
	while i<7 and at>PLEATS[i+1]: i+=1
	var span:float=(PLEATS[i+1]-PLEATS[i])*width/COLUMNS
	var t:float=(at-PLEATS[i])/float(PLEATS[i+1]-PLEATS[i])
	var away:=(v-float(WAIST)/ROWS)*depth
	var odd:=i%2==1
	var up:=1.-t if odd else t
	# The panels stay nearly flat between a crest and a gutter. A hand has
	# pressed some lengths of a crease harder than others.
	var rear:=i if odd else i+1
	var far:float=CRESTS[rear]*(.88+.12*sin(v*11.+i))*pow(up,1.22)
	# The middle of the far edge has never gone down since it was last carried.
	if rear==3: far+=.0140*exp(-11.*v)*pow(up,1.22)
	var near:float=CRESTS[i+1 if odd else i]*(.90+.10*sin(v*13.-i))*pow(1.-up,1.22)
	var turn:=smoothstep(-.080,.080,away)
	var y:=lerpf(far+minf(.0005,.1*CRESTS[rear])*exp(-(1.-up)*span/.0048),near+.0005*exp(-up*span/.0048),turn)
	# The fold across stands up in one panel and sinks in the next.
	return y+(1. if odd else -1.)*sin(PI*t)*.0026*exp(-absf(away)/.017)

func _position_at(u:float,v:float) -> Vector3:
	# Eight pleats and the fold across them, curl at the edges and corners,
	# and smaller waves where the stock has cockled. Units are metres.
	var x:=(u-.5)*width
	var z:=(v-.5)*depth
	var cockle:=.00070*cos(21.*u+3.*v)*sin(27.*v+u)+.00045*sin(43.*u+35.*v)*sin(34.*u-23.*v)
	cockle+=.00022*sin(158.*u+57.*v)
	var near_u:=minf(u,1.-u)
	var near_v:=minf(v,1.-v)
	var curl:=(.0046+.0015*sin(v*29.))*exp(-48.*near_u)+(.0028+.0012*sin(u*19.))*exp(-43.*near_v)
	curl+=.013*exp(-26.*(1.-u+v))+.009*exp(-22.*(u+1.-v))
	curl+=.006*exp(-34.*(u+v))+.0038*exp(-24.*absf(u-.367)-83.*v)
	# Across the valley the dispatcher has pressed the sheet flat for years,
	# so type survives the creases and the miniature sits level.
	var palm:=(1.-smoothstep(.13,.30,absf(u-.54)))*(1.-smoothstep(.11,.27,absf(v-.43)))
	var y:=.0011+_pleat(u,v)*(1.-.42*palm)+cockle*(1.-.88*palm)+curl
	y=maxf(.00065,y*(1.-.25*smoothstep(.87,1.,v)))
	# Allow the keyboard to hold down the far edge without hiding the print.
	var at:=Vector2(x,z).rotated(-rotation.y)+Vector2(position.x,position.z)
	var keys:=_free_edge(at,Vector2(KEY_ORIGIN.x,KEY_ORIGIN.z),KEY_HALF,KEY_TURN)
	var clipboard:=_free_edge(at,Vector2(LOG_ORIGIN.x,LOG_ORIGIN.z),Vector2(.11,.1425),LOG_TURN)
	y=lerpf(.00062,y,minf(keys,clipboard))
	# Uneven trimmed edges, worn corners and two short half tears along folds.
	x+=exp(-75.*near_u)*(.00042*sin(99.*v+u)+.00028*sin(235.*v+u*5.))
	z+=exp(-66.*near_v)*(.00053*sin(65.*u)+.00029*cos(227.*u+5.*v))
	z-=.006*exp(-99.*absf(u-107./COLUMNS))*smoothstep(.965,1.,v)
	z-=.003*exp(-122.*absf(u-73./COLUMNS))*smoothstep(.965,1.,v)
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
	var solid:=PackedVector3Array()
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
				for k:int in [i,i+1,i+STRIDE,i+1,i+STRIDE+1,i+STRIDE]: solid.append(vertices[k]*4.)
	var rows:=_bends(ROWS,STRIDE,COLUMNS,1)
	var columns:=_bends(COLUMNS,1,ROWS,STRIDE)
	for i in rows.size()-1:
		for j in columns.size()-1:
			var a:int=rows[i]*STRIDE
			var b:int=rows[i+1]*STRIDE
			var west:int=columns[j]
			var east:int=columns[j+1]
			triangles.append_array(PackedInt32Array([a+west,a+east,b+west,a+east,b+east,b+west]))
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
	shape.data=solid
	collider.scale=Vector3.ONE*.25
	shape.backface_collision=true
	collider.shape=shape
	_edge_shade()
	_stock_edge(normals)
	_draw_marks()
	place_bus(DEFAULT_BUS if bus_at==NO_MARK else bus_at,carried,true)

func _bends(count:int,step:int,across:int,stride:int) -> Array[int]:
	# The lines of the grid that are drawn. Between two of them the sheet runs
	# straight. The marks ride a third of a millimetre above the full grid, so
	# what is drawn may sink a little but hardly rise.
	var lines:Array[int]=[0]
	for to in range(2,count+1):
		if not _straight(lines[-1],to,step,across,stride): lines.append(to-1)
	lines.append(count)
	return lines

func _straight(from:int,to:int,step:int,across:int,stride:int) -> bool:
	if to-from>6: return false
	for k in across+1:
		var a:=vertices[k*stride+from*step].y
		var b:=vertices[k*stride+to*step].y
		for i in range(from+1,to):
			var off:=lerpf(a,b,float(i-from)/(to-from))-vertices[k*stride+i*step].y
			if off>RISE or off<-SINK: return false
	return true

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
			# Only what looks out from under the sheet is ever seen.
			var under:bool=col>4 and col<=COLUMNS-4 and row>4 and row<=ROWS-4
			if col!=xs[0] and row!=zs[0] and not under:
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

func _stock_edge(normals:PackedVector3Array) -> void:
	var edge:=SurfaceTool.new()
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ids:=range(COLUMNS)
	for i in ROWS: ids.append(i*STRIDE+COLUMNS)
	for j in COLUMNS: ids.append(ROWS*STRIDE+COLUMNS-j)
	for i in ROWS+1: ids.append((ROWS-i)*STRIDE)
	for i in ids.size():
		var p:=vertices[ids[i]]
		var normal:=normals[ids[i]]
		# The raw edge follows the stock as it bends under the desk lip.
		# Exposed fibres split and wear thinner along the hanging section.
		var wear:=1.-smoothstep(.38,.92,normal.y)
		var gauge:=.00026+.000045*sin(31.*ids[i])+.00003*cos(9.*ids[i])
		edge.set_normal(Vector3.RIGHT)
		edge.add_vertex(p)
		edge.add_vertex(p-normal*gauge*(1.-.46*wear))
		if i:
			for j in [-2,-1,0,0,-1,1]: edge.add_index(i*2+j)
	edge.generate_normals()
	trim.mesh=edge.commit()

static func coord(values:Variant,fallback:Vector2) -> Vector2:
	if not values is Array or values.size()!=2: return fallback
	for value in values:
		if typeof(value) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(value): return fallback
	return Vector2(values[0],values[1]).clamp(Vector2.ZERO,Vector2.ONE)

static func bus_coord(uv:Vector2) -> Vector2:
	# The marker has to rest on the desk. Leave clearance around the clip
	# and the edge curling over the knee well.
	uv=uv.clamp(BUS_LIMITS.position,BUS_LIMITS.end)
	uv.y=minf(uv.y,.775+uv.x*.39)
	return uv

## In the new night a place is marked with the pencil and with nothing else, so the
## tin bus is not on the desk.
func clear_bus(away:bool) -> void:
	if bus.visible!=away: return
	bus.visible=not away
	# The cord of the phone looks for it there.
	if away: bus.remove_from_group(&"desk_bus")
	else: bus.add_to_group(&"desk_bus")
	if is_node_ready(): place_bus(bus_at,carried,true)

func place_bus(uv:Vector2,lifted:bool=false,force:bool=false) -> void:
	uv=bus_coord(uv)
	if not force and carried==lifted and bus_at.is_equal_approx(uv): return
	bus_at=uv
	carried=lifted
	var center:=field_uv(uv)
	var p:=sheet_point(center)
	var wheels:=PackedVector3Array()
	for x in [-.022,.0293]:
		for z in [-.0087,.0087]:
			wheels.append(sheet_point(center+Vector2(x,z).rotated(-HEADING)/Vector2(width,depth)))
	# Seat all four tyres against the actual folded sheet. A single axle
	# may bridge a millimetre or two of paper if the chassis sits on a fold.
	var east:=(wheels[2]+wheels[3]-wheels[0]-wheels[1]).normalized()
	var south:=(wheels[1]+wheels[3]-wheels[0]-wheels[2]).normalized()
	var up:=south.cross(east).normalized()
	var level:=-INF
	for tyre in wheels:
		level=maxf(level,up.dot(tyre-p))
	level=maxf(level,-.0026)
	var lift:=.019 if carried else .0
	bus.transform=Transform3D(Basis(east,up,east.cross(up)),p+Vector3.UP*(level/up.y+lift))
	paper.set_shader_parameter("bus_feet",p if bus.visible else p+Vector3.RIGHT*9.)
	var lamp:=bus.to_local(Vector3(.481,1.074,-.143))
	var fall:=Vector2(-lamp.x,-lamp.z)/maxf(.18,lamp.y)
	paper.set_shader_parameter("fall",fall.limit_length(3.9))
	paper.set_shader_parameter("lift",lift)

func shadow(active:bool,tip:Vector3=Vector3.ZERO) -> void:
	for layer in [paper,ink]:
		layer.set_shader_parameter("hand_active",active)
		if active: layer.set_shader_parameter("hand_tip",tip)

func sync(markers:Array,field:Dictionary={}) -> void:
	if is_node_ready() and not carried: place_bus(coord(field.get("bus"),DEFAULT_BUS))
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

func radius_limit(mark:Vector2) -> float:
	# Use a tighter loop at the edge of the paper. Even an exact corner
	# click must not send the tip onto the oak or through the carbon pad.
	var uv:=field_uv(mark)
	var p:=to_global(sheet_point(uv))
	var clip:=(Vector2(p.x-LOG_ORIGIN.x,p.z-LOG_ORIGIN.z).rotated(LOG_TURN).abs()-Vector2(.112,.145)).max(Vector2.ZERO)
	var room:=minf((1.-uv.x)*width,clip.length())
	return clampf(room/.052,.20,1.)

func _stroke_span(mark:Vector2,n:float,scale_by:float) -> Vector4:
	var t:=TAU*n/(SEGMENTS-5.)+.071+mark.x*.12
	var grain:=.00030*sin(t*21.5+mark.y*51.)+.00017*cos(t*33.)
	var radius:=.0375+.0022*sin(t*3.+mark.y)+.0013*cos(t*5.)+grain
	radius+=.003*smoothstep(SEGMENTS-7.,SEGMENTS,float(n))
	var direction:=Vector2(cos(t)*1.08,sin(t)*.88)/Vector2(width,depth)
	var center:=field_uv(mark)+direction*(radius*scale_by)
	var edge:=direction*((.00199+.00037*cos(t*3.)+.00015*sin(t*19.))*sqrt(scale_by))
	return Vector4(center.x,center.y,edge.x,edge.y)

func _sample(mark:Vector2,n:int,side:float,scale_by:float) -> Vector3:
	var span:=_stroke_span(mark,n,scale_by)
	var at:=Vector2(span.x,span.y)+Vector2(span.z,span.w)*side
	return sheet_point(at)+Vector3.UP*lerpf(WAX_RISE,WAX_EDGE,absf(side))

func _line(tool:SurfaceTool,mark:Vector2,steps:int,offset:int=0) -> void:
	# Bisect each chord and sample the centre of the ribbon as well as
	# both edges. Keep the nib on the high centre and bevel the thinner
	# shoulders down to the paper, even over the old pleats.
	var zoom:=radius_limit(mark)
	for n in steps*2+1:
		var span:=_stroke_span(mark,n*.5,zoom)
		for k in 3:
			var uv:=Vector2(span.x,span.y)+Vector2(span.z,span.w)*(k-1)
			tool.set_uv(Vector2(n*.5/SEGMENTS,k*.5))
			tool.set_uv2(uv)
			tool.set_normal(Vector3.UP)
			tool.add_vertex(sheet_point(uv)+Vector3.UP*(WAX_RISE if k==1 else WAX_EDGE))
			if n and k:
				for i in [-4,-3,-1,-1,-3,0]: tool.add_index(offset+n*3+k+i)

func _draw_marks() -> void:
	var count:=0
	var lines:=SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	for mark in marks:
		if inking.is_equal_approx(mark): continue
		_line(lines,mark,SEGMENTS,count*WAX_VERTICES)
		count+=1
	pencil.visible=count>0
	pencil.mesh=lines.commit() if count else null

func stroke(mark:Vector2,fraction:float) -> Vector3:
	if not inking.is_equal_approx(mark):
		inking=mark
		_draw_marks()
	var steps:=clampi(roundi(fraction*SEGMENTS),1,SEGMENTS)
	var lines:=SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line(lines,mark,steps)
	live.mesh=lines.commit()
	return to_global(_sample(mark,steps,0.,radius_limit(mark)))

func stroke_end(mark:Vector2) -> Vector3:
	return to_global(_sample(mark,SEGMENTS,0.,radius_limit(mark)))

func finish_stroke() -> void:
	if inking==NO_MARK: return
	inking=NO_MARK
	live.mesh=null
	_draw_marks()

func grip(tip:Vector3,down:bool) -> Vector2:
	# Probe the low edges of the bent fingers and heel of the hand. Keep
	# the pencil pivot fixed, even as the little finger crosses a crease.
	# Point spacing is approximately one paper cell, in metres.
	var yaw:=clampf((-.324-tip.x)*.95,-.22,.245)+GRIP_YAW
	var east:=Vector3.RIGHT.rotated(Vector3.UP,yaw)
	var south:=east.cross(Vector3.UP)
	var hand_y:=tip.y+(.0 if down else .01242)
	# The resting edge can settle below the nib. A fixed positive angle
	# would lift the wrist and the little finger when the pencil comes up.
	var slope:=-.127
	var lift:=.0
	var on_board:=tip.x>-.32
	var relief:=global_transform.affine_inverse()
	var miniature:=bus.global_transform.affine_inverse()
	var near_bus:=bus.visible and tip.distance_squared_to(bus.global_position)<.054
	var base:=global_position.y
	var nib:Vector3=miniature*tip if bus.visible else Vector3.INF
	if absf(nib.x)<.046 and absf(nib.z)<.021:
		lift=maxf(.001,bus.global_position.y+.032-hand_y)
	# The curled pad beside the nib can pass over the hood before the
	# knuckles do. Check its own footprint when the miniature is close.
	if absf(nib.x)<.09 and absf(nib.z)<.066:
		for k in [.020,.028]:
			var x:float=k*GRIP_SCALE
			for z in [.0,.009,.018,.027]:
				var local:Vector3=miniature*(tip+east*x+south*(z*GRIP_SCALE))
				if absf(local.x)>.043 or absf(local.z)>.016: continue
				var roof:=.027 if local.x<.027 else .019
				var gap:=bus.to_global(Vector3(local.x,roof,local.z)).y-hand_y-.004
				if gap<=.0: continue
				slope=maxf(slope,(gap+.00145)/x)
				lift=maxf(lift,gap+.002-.366*x)
	for patch:Vector3 in PROFILE.PATCHES:
		var x:=patch.x*GRIP_SCALE
		var z:=patch.z*GRIP_SCALE
		var at:Vector3=tip+east*x+south*z
		var height:=base
		var p:=relief*at
		var uv:=Vector2(.5+p.x/width,.5+p.z/depth)
		if uv.x>=.0 and uv.x<=1. and uv.y>=.0 and uv.y<=1.:
			height+=sheet_point(uv).y
		if on_board:
			var board:=Vector2(at.x-LOG_ORIGIN.x,at.z-LOG_ORIGIN.z).rotated(LOG_TURN)
			if absf(board.x)<.113 and absf(board.y)<.147: height=maxf(height,LOG_ORIGIN.y+.014)
		if near_bus:
			var local:=miniature*at
			if absf(local.x)<.044 and absf(local.z)<.018:
				height=maxf(height,bus.to_global(Vector3(local.x,.027,local.z)).y)
		# A partial roll leaves most of the pad's original height. Correct
		# only for the small change through the observed range of the wrist.
		var gap:=height-hand_y-patch.y*GRIP_SCALE*.946
		var allowance:=.00133 if down else .001145
		if near_bus and gap>0.: allowance=.0014
		slope=maxf(slope,(gap+allowance)/x)
		lift=maxf(lift,gap+.002-.366*x)
	# A miniature directly under the knuckles requires a brief pen lift.
	# The wrist follows the rise and the tip clears the roof before coming
	# down on the next visible section of the mark.
	return Vector2(asin(minf(.386,slope)),lift)
