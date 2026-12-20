extends Node3D
## A carbon set clipped to the desk. The pad is redrawn on edits and immediately
## cleared at the title, where the former player's notes must never be visible.
const STOCK:=preload("res://duty/clipboard.glb")
const FORM:=preload("res://duty/docket.png")
const Pad:=preload("res://desk/pad.gd")
var leaf
var model:Node3D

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
					m.albedo_texture=FORM
					m.albedo_color=Color(.84,.81,.78)
					m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					m.roughness=.79
					m.metallic_specular=.19
					m.cull_mode=BaseMaterial3D.CULL_DISABLED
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
