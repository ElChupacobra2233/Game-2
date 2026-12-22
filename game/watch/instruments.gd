extends RefCounted
## A separate cradle, hook and coiled lead for the transmission. The real
## handset remains on its actual cradle. The tube already excludes the real
## chair, so the same mask can momentarily hide these three parts as well.
const Lead := preload("res://desk/receiver_lead.gd")
var papers
var tracing:=false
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

func setup(equipment,ghost:int,chair:int,field_copies=null)->void:
	papers=field_copies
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

# Retrace the existing wax line without calling stroke(), which would
# remove evidence from the real survey. Where the marker is beyond reach
# or under Seven, the dispatcher repeats a short tick on the duty log.
func _reachable(survey,mark:Vector2)->bool:
	var center:Vector3=survey.to_global(survey.point(mark))
	if center.x<-.43 or center.z<.286 or center.z>.494: return false
	var relative:Vector3=survey.bus.to_local(center)
	return absf(relative.x)>.10 or absf(relative.z)>.079

func nib(phase:float,logbook:=false)->Vector3:
	var survey=papers.survey
	if not logbook and not survey.marks.is_empty() and _reachable(survey,survey.marks[-1]):
		var mark:Vector2=survey.marks[-1]
		var scale_by:float=survey.radius_limit(mark)
		var f:float=phase*survey.SEGMENTS
		var i:=floori(f)
		var left:Vector3=survey._sample(mark,i,.0,scale_by)
		var right:Vector3=survey._sample(mark,mini(i+1,survey.SEGMENTS),.0,scale_by)
		return survey.to_global(left.lerp(right,f-i))
	var local:=Vector3(-.041+.062*phase,.012,-.001+.003*sin(TAU*4.1*phase)-.002*phase)
	return papers.clipboard.to_global(local)

func pose(gesture:String,t:float,logbook:=false)->Transform3D:
	if gesture!="write" or not is_instance_valid(papers): return cradle(gesture)
	var rest:Transform3D=papers.clipboard.stick.global_transform
	var carry:=smoothstep(1.08,1.65,t)-smoothstep(2.63,3.34,t)
	if carry<=0.: return rest
	var tip:=nib(smoothstep(1.65,2.63,t),logbook)
	var grip:=Basis(Vector3.UP,-.205).scaled(rest.basis.get_scale())
	var here:=rest.interpolate_with(Transform3D(grip,tip),carry)
	here.origin.y+=.069*sin(PI*carry)
	return here

## With the errand behind her she keeps the duty log. The pencil leaves the pad
## once and goes along line after line. It lifts between words and at the margin.
func jot(t:float)->Transform3D:
	var rest:Transform3D=papers.clipboard.stick.global_transform
	var carry:=smoothstep(5.02,5.38,t)
	if carry<=0.: return rest
	var line:=maxf(.0,t-5.38)/2.15
	var row:=floorf(line)
	var back:=smoothstep(.87,1.,line-row)
	var across:=minf((line-row)/.87,1.)-back
	var word:=smoothstep(.0,.22,sin(TAU*(across*3.3+row*.41))+.84)*(1.-back)
	var tip:Vector3=papers.clipboard.to_global(Vector3(-.050+.082*across,.012+.0026*(1.-word)+.007*sin(PI*back),
			.034+.0088*(row+back)+.0023*sin(TAU*24.*across)*word))
	var here:=rest.interpolate_with(Transform3D(Basis(Vector3.UP,-.205).scaled(rest.basis.get_scale()),tip),carry)
	here.origin.y+=.032*sin(PI*carry)
	return here

func _pencil(actor,present:bool)->void:
	if not is_instance_valid(papers): return
	var show:bool=present and actor.writing
	if show!=tracing:
		tracing=show
		var original:MeshInstance3D=papers.clipboard.stick
		if not pen: pen=_copy(original)
		original.layers=room if tracing else 1
		papers.clipboard.cotton.set_shader_parameter("on_loan",tracing)
		pen.visible=tracing
	if tracing: pen.global_transform=actor.global_transform*actor.writing_pose

func hand(actor,present:bool,gesture:String)->void:
	if lines.is_empty(): return
	_pencil(actor,present)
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
