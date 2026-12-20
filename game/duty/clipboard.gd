extends Node3D
## A carbon set clipped to the desk. The pad is redrawn on edits and immediately
## cleared at the title, where the former player's notes must never be visible.
const STOCK:=preload("res://duty/clipboard.glb")
const FORM:=preload("res://duty/docket.png")
const Pad:=preload("res://desk/pad.gd")
var leaf
var model:Node3D
var stick:MeshInstance3D
var cotton:=ShaderMaterial.new()
var paint:=ShaderMaterial.new()
var _task:=true
var _parked:=true
const Writer=preload("res://desk/pencil/writing.gd")
const POINT:=Vector3(-.043,.01668,-.024)
const DIRECTION:=Vector3(.9444,.0,-.3288)

func _ready()->void:
	name="DutyLog"
	model=STOCK.instantiate()
	add_child(model)
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null: continue
		for i in mesh.mesh.get_surface_count():
			var m:StandardMaterial3D=mesh.mesh.surface_get_material(i).duplicate()
			m.vertex_color_use_as_albedo=true
			match m.resource_name:
				"Duty":
					cotton.shader=preload("res://duty/bond.gdshader")
					cotton.set_shader_parameter("lamp",_task)
					cotton.set_shader_parameter("parked",_parked)
					cotton.set_shader_parameter("form",FORM)
					cotton.set_shader_parameter("rag",preload("res://art/rag.png"))
					cotton.set_shader_parameter("point",Vector2(POINT.x,POINT.z))
					cotton.set_shader_parameter("shaft",Vector2(DIRECTION.x,DIRECTION.z))
					mesh.set_surface_override_material(i,cotton)
					continue
				"Metal":
					m.roughness=.345
					m.metallic=.52
				"Chrome":
					m.metallic=.62
					m.roughness=.235
				"Gloss":
					m.roughness=.295
				_:
					m.metallic_specular=.18
			mesh.set_surface_override_material(i,m)
	var kit:=Writer.MODEL.instantiate()
	stick=MeshInstance3D.new()
	stick.name="Pencil"
	stick.mesh=kit.get_node("Pencil").mesh
	kit.free()
	paint.shader=preload("res://desk/pencil/writing.gdshader")
	paint.set_shader_parameter("lit",_task)
	paint.set_shader_parameter("part",5)
	paint.set_shader_parameter("fibers",Writer.FIBERS)
	paint.set_shader_parameter("dermis",Writer.DERMIS)
	stick.set_surface_override_material(0,paint)
	stick.position=POINT
	stick.basis=Basis(Quaternion(Vector3(.727,.647,.227).normalized(),DIRECTION.normalized())).scaled(Vector3.ONE*1.174)
	model.add_child(stick)
	var field:=StaticBody3D.new()
	var hit:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(.223,.024,.287)
	hit.shape=shape
	hit.position.y=.011
	field.name="Notes"
	field.set_meta("action","notes")
	field.collision_layer=2
	field.collision_mask=0
	add_child(field)
	field.add_child(hit)

func light(lamp:bool,parked:bool)->void:
	if lamp!=_task:
		_task=lamp
		cotton.set_shader_parameter("lamp",lamp)
		paint.set_shader_parameter("lit",lamp)
	if parked!=_parked:
		_parked=parked
		stick.visible=parked
		cotton.set_shader_parameter("parked",parked)

func sync(text:String,source:Variant)->void:
	if not leaf and text!="":
		leaf=Pad.new()
		add_child(leaf)
		leaf.rotation=Vector3.ZERO
		leaf.position=Vector3(.00255,.01168,.0544)
		leaf.mesh.size=Vector2(.17,.1109)
	if leaf: leaf.sync(text,source)

func _process(dt:float)->void:
	if leaf: leaf.advance(dt)
