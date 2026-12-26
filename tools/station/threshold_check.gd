extends SceneTree
## Motion, saved phases and accessible routes through the actual vestibule.
const ROOM=preload("res://world/station.gd")
const ENTRY=preload("res://world/threshold.gd")
const PLAYER=preload("res://dispatcher.gd")
var room
var player
var checks:=0
var failures:=0
var impacts:=0

func _initialize()->void:
	_run.call_deferred()

func _check(value: bool, reason: String)->void:
	checks+=1
	if not value:
		if failures<10: push_error(reason)
		failures+=1

func _sample(seconds:float, campaign:bool) -> Vector4:
	var state:={"campaign":campaign,"time":2478.,"threshold_age":seconds,"horror":5,
		"director_memory":{},"context":{"coat":{"stage":"blank"}},"power":true,"flood":.79,"rain":.915}
	var copy:=state.duplicate(true)
	room.sync(state)
	_check(state==copy,"The door altered shift state.")
	_check(room.threshold.pane.get_shader_parameter("contact")==room.threshold.contact,"Pane and pressure disagree.")
	# The wet floor against the pane at its earlier time, whatever the finish was handed.
	var late:float=room.threshold.contact.x if seconds<=11.641 else ENTRY.pressure(seconds-2.62).x
	for material:ShaderMaterial in room._hall.materials:
		var wet:bool=material in [room.threshold.lino,room._water_marks]
		if not is_equal_approx(material.get_shader_parameter("hall_visitor"),late if wet else room.threshold.contact.x):
			_check(false,"The wet tile missed its late departure." if wet else "A wall, coat or tile missed whoever stands at the glass.")
	_check(room.threshold.gasket.get_shader_parameter("storm")==room.threshold.storm,"Rain at sill diverged from glass.")
	_check(room.threshold.lino.get_shader_parameter("storm")==room.threshold.storm,"The water on the tiles disagreed with the weather.")
	_check(_shared("hall_power",room._hall.power),"Two finishes in the hall saw different light.")
	return room.threshold.contact

func _shared(key:String,value:Variant) -> bool:
	# Every finish in the hall reads the same sources.
	for material:ShaderMaterial in room._hall.materials:
		if material.get_shader_parameter(key)!=value: return false
	return room._hall.materials.size()>8

func _phases(campaign:bool)->void:
	var last:=Vector4.ZERO
	var samples:={}
	for i in 753:
		var t:=i/24.-.1
		var q:=ENTRY.pressure(t)
		_check(q.is_finite() and q.is_equal_approx(q.clamp(Vector4.ZERO,Vector4.ONE)),"Pressure out of range.")
		_check(q.distance_to(last)<.108,"A single frame changed pressure abruptly.")
		if t<=.0 or t>=31.: _check(q==Vector4.ZERO,"A clean pane retained a hand.")
		if t>=3. and t<10.: _check(q.y==1. and q.z==1.,"The palm did not hold.")
		if t>17. and t<29.: _check(q.x==0. and q.y==0. and q.z>0.,"The hand left no trace.")
		if i%25==0:
			samples[t]=_sample(t,campaign)
			_check(samples[t].is_equal_approx(q),"Live pressure diverged.")
		last=q
	# In both directions, as when a kept visit is loaded.
	for at in [16.9, 9., 16.9, 19.51, 16.9, -1.]:
		var glass:=_sample(at,campaign)
		var wet:float=room.threshold.lino.get_shader_parameter("hall_visitor")
		if at==16.9:
			_check(glass.x==0. and glass.z>0. and wet>.47 and wet<.51,"No interval between pane and tile.")
		elif at==9.:
			_check(wet==1. and glass.x==wet,"The floor was not covered with the pane.")
		else:
			_check(wet==0.,"The floor stayed dark after its time.")
	for t in samples.keys():
		_sample(-1.,campaign)
		_check(_sample(t,campaign).is_equal_approx(samples[t]),"Restored pressure differs.")
	_check(impacts==0,"Silently restoring a pane replayed an unrelated physical stroke.")

func _weather() -> void:
	var threshold=room.threshold
	room.sync({"threshold_age":3.01,"power":false,"rain":.37,"flood":.16,"lightning":.99,"reduced_flashes":true})
	var q:Vector4=threshold.contact
	var receded:float=threshold.sill.light_energy
	_check(is_zero_approx(threshold.storm.w) and not room._sconce_halo.visible,"Dead cage remained lit.")
	_check(threshold.storm.z<.06 and q.y>.95,"Reduced flashes hid the clue or allowed a full flash.")
	_check(_shared("hall_power",room._hall.power) and room._hall.power.y==0.,"Dead lantern still lit a coat or the brass.")
	var dim:float=room._hall.power.x
	_check(room.timeclock._crystal in room._hall.materials,"The time-clock glass kept a light of its own.")
	room.sync({"threshold_age":3.01,"power":true,"rain":.79,"flood":1.,"lightning":1.})
	_check(threshold.storm.z==1. and threshold.storm.w==1.,"Weather was not restored.")
	_check(_shared("hall_power",room._hall.power) and room._hall.power.y>0.,"Repaired lamp missing from the hall.")
	_check(room._hall.power.x>3.*dim,"Lightning did not light the hall through the glass.")
	_check(threshold.storm.y==1. and threshold.sill.light_energy>receded,"Spill ignored rising water.")
	room.sync({"threshold_age":3.01,"power":true,"rain":.37,"flood":.16,"lightning":.99,"reduced_flashes":true,"reflections":false})
	_check(threshold.enamel.get_shader_parameter("storm")==threshold.storm,"Rain and receding flood did not reach the lower door.")
	_check(threshold.contact==q and is_equal_approx(threshold.sill.light_energy,receded),"Receding water or reflections changed the clue.")
	room.sync({"horror":5,"power":true,"director_memory":{}})
	_check(threshold.contact==Vector4.ZERO,"A legacy save fabricated a visitor.")
	_check(room._bolt.global_position.is_equal_approx(Vector3(.386,1.206,7.867)),"Bolt axis moved.")

func _lock()->void:
	var shift:={"context":{"door_reply":""},"director_memory":{}}
	room.sync(shift)
	_check(is_zero_approx(room._bolt.rotation.z),"A new shift began unbolted.")
	shift.context.door_reply="open"
	room.sync(shift)
	room._process(.174)
	var slide:Node3D=room.threshold.crossbar
	_check(room._bolt.rotation.z<-.25 and room._bolt.rotation.z>-.5*PI,"Live bolt teleported open.")
	_check(slide.position.x>.01 and slide.position.x<.075,"Crossbar did not follow the cam.")
	room._process(.33)
	_check(is_equal_approx(room._bolt.rotation.z,-.5*PI) and slide.position.x-.563>-.505,"Bolt did not clear the keeper.")
	for reply in ["readback","silent","open"]:
		var opened:bool=reply=="open"
		room.sync({"context":{"door_reply":reply},"director_memory":{}})
		_check(is_equal_approx(room._bolt.rotation.z,-.5*PI if opened else 0.),"Restored reply and lever disagree.")
		_check(is_equal_approx(slide.position.x,.081 if opened else .0),"Reload restored the lever but not the crossbar.")
	for t in [0.,.25,.53,1.,1.]:
		var angle:float=-.5*PI*t
		room.sync({"bolt_turn":angle})
		room._process(.018)
		_check(is_equal_approx(room._bolt.rotation.z,angle),"Ending shot lost the sampled angle.")

func _door_skin()->void:
	var leaf:MeshInstance3D=room.find_child("Enamel",true,false)
	if not leaf:
		_check(false,"Missing enamel or kick plate.")
		return
	_check(leaf.mesh.get_surface_count()==1,"The door finish uses more than one draw.")
	_check(leaf.material_override==room.threshold.enamel,"The leaf is not receiving weather.")
	var data:=leaf.mesh.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var second:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	_check(points.size()==30 and second.size()==30,"Wrong door panel count.")
	if points.size()!=30 or second.size()!=30: return
	var area:=.0
	var plate:=.0
	for i in range(0,points.size(),3):
		var normal:Vector3=(points[i+2]-points[i]).cross(points[i+1]-points[i])
		_check(normal.dot(normals[i])>0.,"The exposed face of the door points outside.")
		_check((leaf.global_transform.basis*normal).z<.0,"Enamel must face the hall.")
		var raised:=second[i].x>.5
		for j in range(i,i+3):
			_check(is_equal_approx(points[j].z,.055 if raised else .041),"The plating lost its raised lip.")
			_check(raised==(second[j].x>.5),"A single triangle spans two materials.")
		if raised:
			plate+=.5*normal.length()
		else:
			area+=.5*normal.length()
	_check(is_equal_approx(plate,.927*.231),"The steel plate changed dimensions.")
	_check(is_equal_approx(area,1.01*2.145-.782*.784),"Paint was lost or overlapped the glass.")

func _fittings()->void:
	var guide:ArrayMesh=room.threshold._barrel()
	var bore:=1.
	for mesh:ArrayMesh in [guide]:
		var data:=mesh.surface_get_arrays(0)
		var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
		var faces:PackedInt32Array=data[Mesh.ARRAY_INDEX]
		var consistent:=true
		for i in range(0,faces.size(),3):
			var a:=faces[i]
			var b:=faces[i+1]
			var c:=faces[i+2]
			var normal:Vector3=(points[c]-points[a]).cross(points[b]-points[a])
			if normal.dot(normals[a]+normals[b]+normals[c])<=0.: consistent=false
			if mesh==guide:
				# The straight segments of a polygonal bore cut slightly
				# inside the nominal internal diameter.
				var side:=Vector2(points[a].y,points[a].z)
				var next:=Vector2(points[b].y,points[b].z)
				bore=minf(bore,((side+next)*.5).length())
		_check(consistent,"A fixture is degenerate or turned inside out.")
	_check(bore>.0142 and bore<.015,"The crossbar binds or is loose inside the keeper.")
	# Pulls and card frames share a stock. The face of the drawers is at 153 mm.
	var stock:Node=preload("res://world/hall_set.glb").instantiate()
	var grip:float=stock.find_child("file__nickel",true,false).mesh.get_aabb().end.z-.153
	_check(grip<.038 and grip>.027,"Gloved grip no longer clears the files.")
	stock.free()
	# The closet's sign moves with its leaf and the recorder folds its own parts.
	var panels:=0
	var draws:=0
	for part:MeshInstance3D in room.find_children("*","MeshInstance3D",true,false):
		if part.material_override==room._hall.special[room._mat.papers] and not (room._sealed.is_ancestor_of(part) or room.timeclock.is_ancestor_of(part)):
			draws+=part.mesh.get_surface_count()
			panels+=part.mesh.surface_get_array_len(0)
	_check(draws==1 and panels>=2000,"Everything on paper in the hall should use one material.")
	_check(room._mat.papers.albedo_texture.get_size()==Vector2(2048,2048),"The sheet of papers has the wrong dimensions.")
	var forms:Node3D=room.get_node("RoadFiles")
	_check(forms.global_position.z<5.1 and forms.global_position.x>.658,"The records entered the path.")

func _clearance()->void:
	# One amber coat, and two dark ones that share a mount and a finish.
	for key in ["RainShell","SpareShell"]:
		var mount:Node3D=room.find_child(key,true,false)
		var cloth:=mount.find_children("*","MeshInstance3D",true,false)
		_check(cloth.size()==(1 if key=="RainShell" else 2),key+" gained an extra draw call.")
		for piece:MeshInstance3D in cloth:
			_check(piece.mesh.get_surface_count()==1,key+" is split into several surfaces.")
			var extent:AABB=piece.global_transform*piece.mesh.get_aabb()
			# A walking shoulder keeps 0.30 m from this wall.
			_check(extent.end.x<-.59 and extent.position.x>-.89 and extent.position.y>.55,key+" intrudes into the walking path.")
			_check(extent.size.x<.29 and extent.size.y>1.,key+" is missing the weighted shape.")
			var surface:=piece.mesh.surface_get_arrays(0)
			_check(surface[Mesh.ARRAY_INDEX].size()<=90000,key+" is too heavy for the corridor.")
			# Red is how open a fold is to the room, green the share of the desk lamp.
			var tint:PackedColorArray=surface[Mesh.ARRAY_COLOR]
			var shaded:=false
			var lit:=false
			for color:Color in tint:
				if color.r<.12 and color.g<.05: shaded=true
				if color.r>.55 and color.g>.85: lit=true
			_check(shaded and lit,key+" lost the lighting between its folds.")
	var boxes: Array[AABB] = []
	for key in ["FireCylinder","FormsShelf"]:
		var group:Node3D=room.get_node(key)
		var shape:CollisionShape3D=group.find_children("*","CollisionShape3D",true,false)[0]
		var extent:Vector3=shape.shape.size
		var box:AABB=shape.global_transform*AABB(-extent*.5,extent)
		_check(box.end.x<-.54 and box.position.z>4.09,"Equipment entered the doorway or centre aisle.")
		boxes.append(box)
	_check(boxes[1].position.z-boxes[0].end.z>.13,"Hose intrudes into the filing shelf.")

func _walk(campaign:bool) -> void:
	room.sync({"campaign":campaign,"threshold_age":3.4,"horror":5,"context":{"coat":{"stage":"blank"}}})
	await physics_frame
	await physics_frame
	for x in [-.205,.0,.205]:
		player.position=Vector3(x,.005,3.623)
		for j in 101: player.move_and_collide(Vector3(0.,.0,.032))
		_check(player.position.z>6.84,"A filing shelf blocked the dispatcher.")
		for target in [
			["peephole",Vector3(0.,1.54,7.87)],["door",Vector3(.386,1.206,7.867)],
			["door",Vector3(.382,.994,7.819)],["strike",room.entry_contact.CENTER],
			["timecard",Vector3(.714,1.47,6.88)]]:
			player.camera.look_at(target[1])
			_check(player.ray_target()==target[0],"Obstructed %s at x %.3f."%[target[0],x])
		for j in 100: player.move_and_collide(Vector3(0.,.0,-.032))
		_check(player.position.z<3.69,"A shelf prevented the return trip.")
	if campaign:
		var dry:ShaderMaterial=room.service._surface[room.service._mat.lino]
		var wet:ShaderMaterial=room.threshold.lino
		_check(room._surface[room._mat.entry_tile]==wet,"The wet tile missed the actual vestibule floor.")
		_check(dry!=wet and dry.shader!=wet.shader,"The wired pane reflected through the service-room wall.")
		var found:=false
		for part:MeshInstance3D in room.service.find_children("*","MeshInstance3D",true,false):
			if part.material_override==dry: found=true
			if part.material_override==wet: _check(false,"A utility fixture projected the visitor.")
		_check(found,"Utility tile was missing.")
		player.position=Vector3(.0,.005,5.63)
		for j in 50: player.move_and_collide(Vector3(.032,.0,.0))
		_check(player.position.x>1.54,"Entrance blocked the utility room.")

func _run()->void:
	room=ROOM.new()
	player=PLAYER.new()
	root.add_child(room)
	root.add_child(player)
	room.set_process(false)
	player.cinematic=true
	room.punch_impact.connect(func():impacts+=1)
	await physics_frame
	await physics_frame
	_weather()
	_lock()
	_fittings()
	_door_skin()
	_clearance()
	for campaign in [false,true]:
		if campaign and not ResourceLoader.exists("res://campaign/campaign.gd"): continue
		_phases(campaign)
		await _walk(campaign)
	print("Wired pane, flood and path: ",checks," checks. Total failures: ",failures)
	quit(int(failures>0))
