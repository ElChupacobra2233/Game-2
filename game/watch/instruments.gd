extends RefCounted
## A separate cradle, hook and coiled lead for the transmission. The real
## handset remains on its actual cradle. The tube already excludes the real
## chair, so the same mask can momentarily hide these three parts as well.
const Lead := preload("res://desk/receiver_lead.gd")
const SURVEY := preload("res://desk/pencil/writing.glb")
var desk
var layer:=0
var room:=0
var lines:={}
var picked:=""
var _sets:={}
var phone:MeshInstance3D
var lead:Lead
var hook:MeshInstance3D
var pen:MeshInstance3D
var active:=false
var seats:={}

func cradle(gesture:String)->Transform3D:
	return seats.get(_name(gesture),Transform3D.IDENTITY)

func _name(gesture:String)->String:
	return "beige" if gesture=="left" else "red"

func setup(equipment,ghost:int,chair:int)->void:
	desk=equipment
	layer=ghost
	room=chair
	if not is_instance_valid(desk) or not "_phones" in desk: return
	for id in ["red","beige"]:
		var p:Dictionary=desk._phones[id]
		lines[id]=p
		# The shorter desk set is compressed along two axes on its cradle.
		# Keep only a rigid frame for joint interpolation. Its shell takes
		# that scale back progressively as the plungers take the weight.
		var placed:Transform3D=p.body.global_transform*p.rest*Transform3D(p.axis,Vector3.ZERO)
		seats[id]=placed.orthonormalized()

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

func _select(id:String)->void:
	var device:Dictionary
	if active:
		device=lines[picked]
		for part:GeometryInstance3D in [device.handset,device.cord,device.hook,device.lead.shade]:
			part.layers=1
		for part:GeometryInstance3D in [phone,lead,hook,lead.shade]:
			part.visible=false
	picked=id
	active=id!=""
	if not active: return
	device=lines[id]
	if not _sets.has(id):
		var wire:ShaderMaterial=device.lead.material
		var flex:=Lead.new(wire.get_shader_parameter("jack"),device.side,wire.get_shader_parameter("align"))
		_transmit(flex)
		_transmit(flex.shade)
		_sets[id]=[_copy(device.handset),_copy(device.hook),flex]
	phone=_sets[id][0]
	hook=_sets[id][1]
	lead=_sets[id][2]
	for part:GeometryInstance3D in [device.handset,device.cord,device.hook,device.lead.shade]:
		part.layers=room
	for part:GeometryInstance3D in [phone,lead,hook,lead.shade]:
		part.visible=true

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

func hand(actor,present:bool,gesture:String)->void:
	if lines.is_empty(): return
	var pencil:bool=present and actor.writing
	if pencil:
		if not pen: _pencil()
		pen.global_transform=actor.global_transform*actor.writing_pose
	if pen: pen.visible=pencil
	var id:=_name(gesture) if present and actor.lift_phone>.0002 else ""
	if id!=picked: _select(id)
	if not active: return
	var device:Dictionary=lines[picked]
	var transform:Transform3D=actor.global_transform*actor.phone_pose
	var size:Vector3=device.body.global_basis.get_scale().lerp(Vector3.ONE,actor.lift_phone)
	phone.global_transform=transform*Transform3D(Basis.from_scale(size)*device.axis.inverse(),Vector3.ZERO)
	var sprung:Transform3D=device.hook.global_transform
	sprung.origin.y+=.0086*smoothstep(.0,.057,actor.lift_phone)
	hook.global_transform=sprung
	var plug:Vector3=desk.to_local(phone.to_global(device.plug))
	lead.stretch(plug,desk._coffee.rim,-transform.basis.x,Vector3.LEFT,actor.lift_phone)
