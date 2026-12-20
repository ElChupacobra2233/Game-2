extends RefCounted
## A separate cradle, hook and coiled lead for the transmission. The real
## handset remains on its actual cradle. The tube already excludes the real
## chair, so the same mask can momentarily hide these three parts as well.
const Lead := preload("res://desk/receiver_lead.gd")
const SURVEY := preload("res://desk/pencil/writing.glb")
var desk
var layer:=0
var room:=0
var red:= {}
var phone:MeshInstance3D
var lead:Lead
var hook:MeshInstance3D
var pen:MeshInstance3D
var active:=false
var rest:=Transform3D.IDENTITY

func setup(equipment,ghost:int,chair:int)->void:
	desk=equipment
	layer=ghost
	room=chair
	if not is_instance_valid(desk) or not "_phones" in desk: return
	red=desk._phones.red
	rest=red.body.global_transform*red.rest*Transform3D(red.axis,Vector3.ZERO)

func _transmit(part:MeshInstance3D)->void:
	part.layers=layer
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desk.add_child(part)

func _copy(original:MeshInstance3D)->MeshInstance3D:
	var copy:=MeshInstance3D.new()
	copy.mesh=original.mesh
	for i in original.mesh.get_surface_count():
		copy.set_surface_override_material(i,original.get_surface_override_material(i))
	_transmit(copy)
	return copy

func _connect_phone()->void:
	phone=_copy(red.handset)
	hook=_copy(red.hook)
	var wire:ShaderMaterial=red.lead.material
	lead=Lead.new(wire.get_shader_parameter("jack"),1.,wire.get_shader_parameter("align"))
	_transmit(lead)
	_transmit(lead.shade)

func _pencil()->void:
	var tool:=SURVEY.instantiate()
	pen=MeshInstance3D.new()
	pen.mesh=tool.get_node("Pencil").mesh
	tool.free()
	var lacquer:=StandardMaterial3D.new()
	lacquer.vertex_color_use_as_albedo=true
	lacquer.roughness=.51
	lacquer.albedo_color=Color("eaba99")
	lacquer.emission_enabled=true
	lacquer.emission=Color("3d0d04")
	pen.material_override=lacquer
	_transmit(pen)

func hand(actor,present:bool)->void:
	if red.is_empty(): return
	var pencil:bool=present and actor.writing
	if pencil:
		if not pen: _pencil()
		pen.global_transform=actor.global_transform*actor.writing_pose
	if pen: pen.visible=pencil
	var up:bool=present and actor.lift_phone>.0002
	if up!=active:
		active=up
		if not phone: _connect_phone()
		for part:GeometryInstance3D in [red.handset,red.cord,red.hook,red.lead.shade]:
			part.layers=room if active else 1
		for part:GeometryInstance3D in [phone,lead,hook,lead.shade]:
			part.visible=active
	if not up: return
	var transform:Transform3D=actor.global_transform*actor.phone_pose
	phone.global_transform=transform*Transform3D(red.axis.inverse(),Vector3.ZERO)
	var sprung:Transform3D=red.hook.global_transform
	sprung.origin.y+=.0086*smoothstep(.0,.057,actor.lift_phone)
	hook.global_transform=sprung
	var plug:Vector3=desk.to_local(phone.to_global(red.plug))
	lead.stretch(plug,desk._coffee.rim,-transform.basis.x,Vector3.LEFT,actor.lift_phone)
