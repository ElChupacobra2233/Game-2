extends Node3D
## CAM 03 keeps a physical return in the room. The trolley and its glass are
## absent from both the interlaced feed and every window reflection. No UI
## is sent to the return. A second dispatcher belongs only to its camera.
const CART:=preload("res://watch/watch.glb")
const TUBE:=preload("res://watch/tube.gdshader")
const FINISH:=preload("res://watch/patina.gdshader")
const PATINA:=preload("res://watch/patina.png")
const RELIEF:=preload("res://world/relief.gd")
const Stock:=preload("res://world/stock.gd")
const Room:=preload("res://world/room.gd")
const POSITION:=Vector3(-1.256,0,2.716)
const ANGLE:=.68
const BODY:=8
const GHOST:=16
const CHAIR:=32
## The room, the yard and the south hall with its own traced light.
const ROOMS:=3|preload("res://world/hall.gd").TRACED|preload("res://storm/focus.gd").GLASS
const STOOL:=Vector3(0.,0.,.887)
# Optical centre of the box camera under the hall lintel. Keep the
# bracket on its ceiling strip when moving these two vectors.
const MOUNT:=Vector3(-.811,2.66,3.314)
const AIM:=Vector3(.149,1.108,.61)
const LENS:=31.0
const SCREEN:=Vector3(0,1.463,.208)
const MAX_RANGE:=3.37
var actor
var instruments:=preload("res://watch/instruments.gd").new()
var coat:Node3D
var blackout:ShaderMaterial
var slick:=ShaderMaterial.new()
var live:=false
var seen:=false
var captures:=0
var cart:Node3D
var housing:Node3D
var material:=ShaderMaterial.new()
var lamp:Stock
var view:SubViewport
var camera:Camera3D
var tube:MeshInstance3D
var normal_mask:=0
var _cooldown:=0.
var _last_pose:=-1.
var _last_action:=""
var _mains:=false
var _lit:=false
var _key:Node3D
var _press:=0.
var _start_key:=0.

func _ready()->void:
	name="CountyVideoCart"
	position=POSITION
	rotation.y=ANGLE
	cart=CART.instantiate()
	add_child(cart)
	material.shader=TUBE
	material.set_shader_parameter("wear",PATINA)
	material.set_shader_parameter("osd",preload("res://watch/cam03.png"))
	var pilot:=StandardMaterial3D.new()
	pilot.albedo_color=Color("761a0a")
	pilot.emission_enabled=true
	pilot.emission=Color("fd0406")
	lamp=Stock.from(pilot)
	var paint:={}
	for part:MeshInstance3D in cart.find_children("*","MeshInstance3D",true,false):
		part.layers=BODY
		for n in part.mesh.get_surface_count():
			var base:StandardMaterial3D=part.mesh.surface_get_material(n)
			var id:=base.resource_name
			if not paint.has(id):
				if id in ["Case","Rail","Steel"]:
					var mat:=ShaderMaterial.new()
					mat.shader=FINISH
					mat.set_shader_parameter("patina",PATINA)
					mat.set_shader_parameter("service",preload("res://watch/service.png"))
					mat.set_shader_parameter("bare",.68 if id=="Steel" else (.37 if id=="Rail" else .061))
					mat.set_shader_parameter("loss",1.24 if id=="Rail" else .85)
					paint[id]=mat
				elif id=="Video":
					paint[id]=material
					tube=part
				elif id=="Pilot": paint[id]=lamp
				else:
					var other:StandardMaterial3D=base.duplicate()
					other.vertex_color_use_as_albedo=true
					if id=="Legends": other.albedo_texture=preload("res://watch/legends.png")
					paint[id]=Stock.from(other) if Stock.takes(other) else other
			part.set_surface_override_material(n,paint[id])
	_stand()
	_overhead(paint.Case)
	_key=cart.get_node("Key2")
	_start_key=_key.position.z
	# Use the same dimensions for aisle physics, chair deflection and the
	# offline contact bake. The trolley itself is not an interaction target.
	_body("Stand",Vector3(0,.599,0),Vector3(.617,1.194,.52))
	_body("Monitor",Vector3(0,1.452,.0),Vector3(.559,.486,.509),"watch")
	if DisplayServer.get_name()!="headless": _wire()
	else: material.set_shader_parameter("powered",false)

func _stand()->void:
	# Slotted angle, the first recorder and the cables, in the finishes of
	# the furniture along the walls.
	var fittings=preload("res://world/room_set.gd").new()
	for part in fittings.kit("trolley"):
		var piece:=MeshInstance3D.new()
		piece.name="Stand"+part[0].capitalize()
		piece.mesh=part[1]
		piece.material_override=fittings.finish(part[0])
		piece.layers=BODY
		cart.add_child(piece)

func _overhead(enamel:Material)->void:
	# The case and its service loop are seen from the floor. The whole
	# assembly stays on the cart layer, outside its own camera return.
	housing=preload("res://watch/overhead.glb").instantiate()
	housing.top_level=true
	add_child(housing)
	housing.global_position=MOUNT
	housing.look_at(AIM)
	for part:MeshInstance3D in housing.find_children("*","MeshInstance3D",true,false):
		part.layers=BODY
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.material_override=enamel

func _body(label:String,center:Vector3,size:Vector3,action:="")->void:
	var body:=StaticBody3D.new()
	body.name=label
	if action!="": body.set_meta("action",action)
	add_child(body)
	body.position=center
	var box:=BoxShape3D.new()
	box.size=size
	var col:=CollisionShape3D.new()
	col.shape=box
	body.add_child(col)

func _wire()->void:
	view=SubViewport.new()
	view.name="ServiceMonitor"
	view.size=Vector2i(640,480)
	view.gui_disable_input=true
	view.canvas_cull_mask=0
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.positional_shadow_atlas_size=512
	for i in 4:
		view.set_positional_shadow_atlas_quadrant_subdiv(i,2 if i==0 else 0)
	add_child(view)
	camera=Camera3D.new()
	camera.name="DispatchCamera"
	camera.current=true
	camera.cull_mask=ROOMS|CHAIR
	camera.fov=LENS
	camera.far=102.
	view.add_child(camera)
	sight(camera)
	material.set_shader_parameter("video_feed",view.get_texture())

func commission(player:Camera3D,chair:Node3D,equipment=null,field_copies=null)->void:
	instruments.setup(equipment,GHOST,CHAIR,field_copies)
	# On the return, the seated dispatcher brings a period chair of her own.
	# On the floor the real chair can be pushed aside or left by the desk.
	player.cull_mask&=~GHOST
	normal_mask=player.cull_mask
	for part:MeshInstance3D in chair.find_children("*","MeshInstance3D",true,false):
		if part.layers==1: part.layers=CHAIR

func _stand_in()->void:
	if actor: return
	actor=RELIEF.new()
	actor.under_glass=true
	add_child(actor)
	actor.top_level=true
	actor.model.get_node("Drape").visible=false
	actor.global_transform=Transform3D(Basis.IDENTITY,STOOL)
	for part:GeometryInstance3D in actor.find_children("*","GeometryInstance3D",true,false):
		part.layers=GHOST
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _listen(nearness:float)->void:
	if actor: actor.oilskin_shadow(nearness)
	if nearness<=0.:
		if coat: coat.visible=false
		return
	if not coat:
		coat=preload("res://watch/oilskin.glb").instantiate()
		add_child(coat)
		coat.top_level=true
		slick.shader=preload("res://watch/wet.gdshader")
		slick.set_shader_parameter("relief",preload("res://storm/figure_watcher_relief.png"))
		slick.set_shader_parameter("cloth",preload("res://world/finishes/grain.png"))
		slick.set_shader_parameter("rain",PATINA)
		blackout=slick.duplicate()
		blackout.set_shader_parameter("lining",true)
		for part:MeshInstance3D in coat.find_children("*","MeshInstance3D",true,false):
			part.layers=GHOST
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for j in part.mesh.get_surface_count():
				var mat:StandardMaterial3D=part.mesh.surface_get_material(j)
				part.set_surface_override_material(j,slick if mat.resource_name=="Oil" else blackout)
	coat.visible=true
	var lean:=smoothstep(.38,1.,nearness)
	var step:=smoothstep(.0,.677,nearness)
	# At the end of it the left hand lies on the back of her chair (tools/storm/figure/listener.py).
	coat.global_position=Vector3(.569+1.12*(1.-step),.018,1.231+.423*(1.-step))
	coat.rotation.y=.734-.182*lean
	for layer in [slick,blackout]:
		layer.set_shader_parameter("listening",lean)
		layer.set_shader_parameter("pitch",.446*(1.-lean)+.006)

func in_view(cam:Camera3D)->bool:
	var pos:=to_local(cam.global_position)
	if pos.z<.275 or pos.length_squared()>22.: return false
	if absf(pos.x)>(pos.z-.183)*1.67+.185: return false
	var p:=to_global(SCREEN)
	return cam.global_position.distance_squared_to(p)<MAX_RANGE*MAX_RANGE and cam.is_position_in_frustum(p)

# The eye can still see one shoulder when the centre of the tube
# has left the frame. If that performance ended or changed, replace
# the stale field once. A partial view never counts as a deliberate
# look for the director, and a stationary aisle does not keep drawing.
func _stale_edge(cam:Camera3D,state:Dictionary)->bool:
	# Before the first picture there is nothing on the glass at all.
	if (_last_pose<.0 and (captures>0 or view==null)) or cam.cull_mask&BODY==0: return false
	if state.get("occupied",false) and _last_action==state.get("gesture","") and is_equal_approx(_last_pose,state.get("acted",.54)):
		return false
	if to_local(cam.global_position).z<.183: return false
	# The bowed glass is 434 x 328 mm at its widest, 30 mm deep.
	var centre:=to_global(Vector3(.0,SCREEN.y,.198))
	var basis_t:=global_basis.transposed()
	for plane in cam.get_frustum():
		var support:float=(basis_t*plane.normal).abs().dot(Vector3(.217,.164,.015))
		if plane.distance_to(centre)>support: return false
	return true

static func sight(cam:Camera3D)->void:
	cam.global_position=MOUNT
	cam.look_at(AIM)
	cam.fov=LENS

func inspect(cam:Camera3D)->void:
	cam.global_position=Vector3(-.884,1.684,3.543)
	cam.look_at(Vector3(-.99,1.437,2.722))
	cam.fov=41.

func select()->void:
	_press=.162

func sync(state:Dictionary,cam:Camera3D,dt:float)->void:
	var power:bool=state.get("power",true)
	var working:bool=power and state.get("watching",true)
	var viewing:bool=working and in_view(cam)
	var refresh:bool=working and not viewing and not state.get("enlarged",false) and _stale_edge(cam,state)
	viewing=viewing or refresh
	if _press>0.:
		_press=maxf(0.,_press-dt)
		_key.position.z=_start_key-.0034*sin(_press*PI/.162)
	if _mains!=power or not _lit:
		_lit=true
		_mains=power
		lamp.emission_energy_multiplier=.99 if power else .0
		Room.monitor(float(power))
		material.set_shader_parameter("powered",power)
	seen=viewing
	var enlarged:bool=state.get("enlarged",false)
	var occupied:bool=power and (viewing or enlarged) and state.get("occupied",false)
	# The large accessible return and the physical tube use the same mount
	# and mutually exclusive actors. Never let the cart see its own feed.
	cam.cull_mask=(ROOMS|(GHOST if occupied else CHAIR)) if enlarged else normal_mask
	var gesture:String=state.get("gesture","")
	if occupied:
		_stand_in()
		actor.global_position=STOOL+actor.roll(state.get("acted",.54),gesture)
		if gesture=="":
			actor.pose(state.get("acted",.54))
		else:
			var seat:Transform3D=actor.global_transform.affine_inverse()
			var note:Transform3D=seat*instruments.jot(state.acted) if is_instance_valid(instruments.papers) else Transform3D.IDENTITY
			actor.imitate(state.acted,gesture,state.glance,seat*instruments.pose(gesture,state.acted,state.get("logbook",false)),note)
	instruments.hand(actor,occupied,gesture)
	if actor: actor.visible=occupied
	_listen(state.get("lean",.0) if occupied else .0)
	var change:=live!=occupied
	live=occupied
	if not view: return
	if not viewing:
		_cooldown=0.
		return
	camera.cull_mask=ROOMS|(GHOST if occupied else CHAIR)
	_cooldown-=dt
	if _cooldown>0. and not change and not refresh: return
	_last_pose=state.get("acted",.54) if occupied else -1.
	_last_action=gesture
	captures+=1
	material.set_shader_parameter("reduced",state.get("reduced_flashes",false))
	material.set_shader_parameter("frame_index",float(captures%128))
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	var distance:=cam.global_position.distance_to(to_global(SCREEN))
	_cooldown=1./(12. if distance<1.32 else 4.)
