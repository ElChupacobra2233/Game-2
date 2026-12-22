extends Node3D
## Tonight's names on the second leaf of the carbon set. It is pulled out from
## under the form towards the chair, between the county map and the red cord.
## Nobody sees it being written: the host only passes on rows the dispatcher
## could not have watched.
const Entry := preload("res://duty/entry.gd")
const Unseen := preload("res://incidents/last_nine.gd")
const RAG := preload("res://art/rag.png")
const RELIEF := preload("res://ui/paper_relief.png")
const ROWS := 8
const PAGE := Vector2i(612,1140)
const SPAN := Vector2(.102,.190)
const DOTS := 6000.	# In a metre.
const CORNER := Vector3(-.0615,.76,.262)
const FORM := .027	# So much of the leaf stays under the form.
const HELD := .041	# So far the sheets below it hold it up.
const DROP := .136	# And after this it lies on the desk.
const RISE := .01078	# Between the form and the first carbon.
const DEEP := .012	# From its edge to where it is dark under it.
const FIRST := .049
const PITCH := .0178
const SIZE := 74
const NARROW := .76	# A slip is written on in narrow letters.
const MARGIN := .0065
const REFRESH := .125
## Wax on a leaf that nobody ever sees. With it the renderer knows the pencil
## before the first line, which must not stop the hand that draws it.
const BLANK := {"id":"","at":0.,"who":"","fate":"lost","share":1.}
var leaf: MeshInstance3D
var _view: SubViewport
var _lead: Node2D
var _wax: Node2D
var _rows := []
var _record: Variant
var _pending := false
var _cooldown := 0.

func _ready() -> void:
	name = "Names"
	position = CORNER
	# With the desk and not with the first name. Making it takes a moment.
	_lay()
	_ink()

## Null for a record is the title, where nobody has written anything yet.
func sync(rows:Array,record:Variant) -> void:
	if not is_same(record,_record):
		_record = record
		_cooldown = 0.
	var last := rows.slice(-ROWS)
	if last==_rows:
		visible = not _rows.is_empty()
		return
	_rows = last.duplicate(true)
	_pending = true
	if _cooldown<=0.: _ink()

func _process(dt:float) -> void:
	_cooldown = maxf(0.,_cooldown-dt)
	if _pending and _cooldown<=0.: _ink()

func unseen(camera:Camera3D) -> bool:
	return Unseen.unseen(camera,global_transform*AABB(Vector3.ZERO,Vector3(SPAN.x,.02,SPAN.y)))

func _ink() -> void:
	_pending = false
	_cooldown = REFRESH
	visible = not _rows.is_empty()
	leaf.get_node("Slip/Shape").disabled = not visible
	_lead.queue_redraw()
	_wax.queue_redraw()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _each(on:Node2D,rows:Array,mark:Callable) -> void:
	for i in rows.size():
		var row:Dictionary = rows[i]
		var size := Entry.fit(row,SIZE,(PAGE.x-2.*MARGIN*DOTS)/NARROW)
		var place := Vector2(MARGIN*DOTS+4.*cos(2.32*i),(FIRST+PITCH*i)*DOTS+1.8*sin(2.32*i))
		on.draw_set_transform_matrix(Transform2D(.006*sin(1.33*i-.41),Vector2(NARROW,1.),0.,place))
		mark.call(row,size)

func _lay() -> void:
	_view = SubViewport.new()
	_view.size = PAGE
	_view.disable_3d = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var night := ColorRect.new()
	night.color = Color.BLACK
	night.size = PAGE
	_view.add_child(night)
	_lead = Node2D.new()
	_lead.material = CanvasItemMaterial.new()
	_lead.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lead.draw.connect(func(): _each(_lead,_rows,func(row,size): Entry.write(_lead,row,size,Color(0.,1.,0.))))
	_view.add_child(_lead)
	_wax = Node2D.new()
	_wax.material = ShaderMaterial.new()
	_wax.material.shader = preload("res://duty/wax.gdshader")
	_wax.material.set_shader_parameter("relief",RELIEF)
	_wax.material.set_shader_parameter("plate",true)
	_wax.draw.connect(func(): _each(_wax,[BLANK] if _rows.is_empty() else _rows,func(row,size): Entry.cross(_wax,row,size,row.share)))
	_view.add_child(_wax)

	leaf = MeshInstance3D.new()
	leaf.name = "Leaf"
	leaf.mesh = _sheet()
	leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var stock := ShaderMaterial.new()
	stock.shader = preload("res://duty/names.gdshader")
	stock.set_shader_parameter("marks",_view.get_texture())
	stock.set_shader_parameter("rag",RAG)
	stock.set_shader_parameter("span",SPAN)
	stock.set_shader_parameter("rule",Vector2(FIRST+.0022,PITCH))
	leaf.material_override = stock
	add_child(leaf)
	var under := MeshInstance3D.new()
	under.name = "Shade"
	under.mesh = _shade()
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	dark.vertex_color_use_as_albedo = true
	under.material_override = dark
	leaf.add_child(under)
	var body := StaticBody3D.new()
	body.name = "Slip"
	body.set_meta("action","names")
	body.collision_layer = 2
	body.collision_mask = 0
	var hit := CollisionShape3D.new()
	hit.name = "Shape"
	hit.shape = BoxShape3D.new()
	hit.shape.size = Vector3(SPAN.x,.012,SPAN.y-FORM)
	hit.position = Vector3(SPAN.x*.5,.006,FORM+(SPAN.y-FORM)*.5)
	body.add_child(hit)
	leaf.add_child(body)

## It leaves the set between two sheets, comes down over the edge of the board
## and has a corner that somebody always turns it over by.
static func height(x:float,z:float) -> float:
	var way := clampf((z-HELD)/DROP,0.,1.)
	var rise := RISE*pow(1.-way,1.35)+.0008
	rise += .00035*way*sin(x*71.+z*23.)*(1.-.5*way)
	var corner := maxf(0.,(x-.066)/.036+(z-.146)/.044-.9)
	return minf(rise+.0034*corner*corner,.016)

static func _sheet() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := 10
	var deep := 26
	for j in deep+1:
		for i in wide+1:
			var uv := Vector2(float(i)/wide,float(j)/deep)
			var p := uv*SPAN
			var lean := Vector3(height(p.x-.001,p.y)-height(p.x+.001,p.y),.002,height(p.x,p.y-.001)-height(p.x,p.y+.001))
			tool.set_uv(uv)
			tool.set_normal(lean.normalized())
			tool.add_vertex(Vector3(p.x,height(p.x,p.y),p.y))
	for j in deep:
		for i in wide:
			var a := j*(wide+1)+i
			for k in [a,a+1,a+wide+1,a+1,a+wide+2,a+wide+1]: tool.add_index(k)
	return tool.commit()

## What the leaf keeps from the desk under it and around it. Close and dark
## where it lies flat, wide and pale where it stands off.
static func _shade() -> ArrayMesh:
	var rim := []
	for i in 21: rim.append([Vector2(0.,FORM+(SPAN.y-FORM)*i/20.),Vector2(-1.,0.)])
	rim.append([Vector2(0.,SPAN.y),Vector2(-.7,.7)])
	for i in 11: rim.append([Vector2(SPAN.x*i/10.,SPAN.y),Vector2(0.,1.)])
	rim.append([SPAN,Vector2(.7,.7)])
	for i in 21: rim.append([Vector2(SPAN.x,SPAN.y-(SPAN.y-FORM)*i/20.),Vector2(1.,0.)])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(at:Vector2,dark:float) -> void:
		tool.set_color(Color(0.,0.,0.,dark))
		tool.add_vertex(Vector3(at.x,.0005,at.y))
	# One layer everywhere, or it would be black under the corner.
	var core := Rect2(DEEP,FORM,SPAN.x-2.*DEEP,SPAN.y-FORM-DEEP)
	for step in rim:
		var p:Vector2 = step[0]
		var off := height(p.x,p.y)
		var dark := lerpf(.62,.34,clampf(off/RISE,0.,1.))
		put.call(p.clamp(core.position,core.end),.62)
		for ring in [[0.,dark*.8],[.0016+.7*off,dark*.32],[.005+2.*off,0.]]: put.call(p+step[1]*ring[0],ring[1])
	for i in rim.size()-1:
		for k in 3:
			var a := i*4+k
			for n in [a,a+1,a+4,a+1,a+5,a+4]: tool.add_index(n)
	var last := rim.size()*4
	for at in [core.position,Vector2(core.end.x,core.position.y),core.end,Vector2(core.position.x,core.end.y)]: put.call(at,.62)
	for n in [0,1,2,0,2,3]: tool.add_index(last+n)
	return tool.commit()
