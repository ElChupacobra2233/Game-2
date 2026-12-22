extends SceneTree
## Exercise both swivels with a body standing, moving and sitting at
## coarse and fine frame rates, and with the direction restored silently.
const Room := preload("res://world/room.gd")
const Traced := preload("res://../tools/station/traced.gd")
var checks := 0
var failures := 0
var turns := 0
var room
var rig
var camera: Camera3D
var state := {"operator_position":Vector3(0.,.005,1.24),"seat_blend":.0,
		"operator_heading":0.,"director_memory":{}}

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		if failures<10:
			push_error(message)
		failures+=1

func _step(h: float) -> void:
	rig.sync(state,false)
	rig.advance(h)

func _new_shift() -> void:
	state.director_memory={}
	rig.sync(state,true)

func _exercise(fps: int) -> void:
	var dt := 1./fps
	state.operator_position=Vector3(0.,.005,1.24)
	state.seat_blend=0.
	state.operator_heading=0.
	_new_shift()
	var empty: float=rig._seat.position.y
	var free: Vector3 = rig.position
	var last: Vector3=free
	var peak := 0.
	var highest := 0.
	for j in fps+1:
		state.seat_blend=minf(1.,j*dt/.49)
		_step(dt)
		peak=maxf(peak,rig.position.distance_to(last)/dt)
		last=rig.position
	_check(peak<4.9,"Chair jumped on approach at %d Hz."%fps)
	_check(rig.position.is_equal_approx(Vector3(0.,0.,1.06)),"Chair did not reach the desk.")
	_check(rig._seat.position.y < empty-.013,"No weight on the column.")
	_check(is_equal_approx(rig._vinyl.get_shader_parameter("pressure"),1.),"Cushion did not compress.")
	for angle in 28:
		state.operator_heading=TAU*angle/28.
		_step(dt)
		var bounds: AABB=rig._back.global_transform*rig._back.mesh.get_aabb()
		highest=maxf(highest,bounds.end.y)
		_check(bounds.end.y+.045<1.015,"Turning brought the chair into the seated camera.")
		_check(rig._seat.transform.is_finite(),"Unstable yaw.")
	print("Chair at %d Hz, peak %.2f m/s, back envelope %.3f m"%[fps,peak,highest])
	state.seat_blend=.0
	last=rig.position
	peak=0.
	for j in fps:
		_step(dt)
		peak=maxf(peak,rig.position.distance_to(last)/dt)
		last=rig.position
	_check(peak<6.2,"Abrupt stand caused a snap.")
	_check(rig.position.is_equal_approx(free),"Chair did not roll clear.")
	_check(is_zero_approx(rig._pressure),"Pressure remained on the empty seat.")
	var castor_yaw: float=rig._casters[0].rotation.y
	var park_yaw: float=rig._seat.rotation.y
	for i in fps:
		var u := float(i+1)/fps
		state.operator_position=Vector3(-1.22*u,.005,1.24+.29*u)
		_step(dt)
		var distance: float=rig.position.distance_to(state.operator_position)
		_check(distance>.539,"The standing operator passed through the back.")
		_check(rig.position.z>.875,"A wheel passed into the desk.")
	_check(rig.position.distance_to(free)>.37,"Chair did not yield to the operator.")
	_check(absf(rig._seat.rotation.y-park_yaw)>.035,"Back did not swivel on contact.")
	_check(absf(rig._casters[0].rotation.y-castor_yaw)>.07,"Caster pin did not rotate.")
	for i in fps*5:
		_step(dt)
	_check(rig._speed.is_zero_approx() and is_zero_approx(rig._spin),"The unoccupied chair never settled.")
	_check(rig.position.distance_to(Vector3(-2.055,0.,2.626))>.665,"Chairs overlapped.")
	state.operator_position=Vector3(0.,.005,1.24)
	for i in fps:
		state.seat_blend=minf(1.,i*dt*2.)
		_step(dt)
	_check(rig.position.distance_to(Vector3(0.,0.,1.06))<.006,"Could not sit again after moving the chair.")

func _approaches() -> void:
	# Push directly into the counter, the other chair and the end of the
	# desk. The chair must turn aside without snapping out of a corner.
	var peak:=0.
	var nearest:=INF
	for i in 48:
		var angle:=TAU*i/48.
		var direction:=Vector2(cos(angle),sin(angle))
		var point:Vector2=rig.PARK-direction*.69
		state.seat_blend=0.
		state.operator_position=Vector3(point.x,.005,point.y)
		_new_shift()
		var previous:Vector3=rig.position
		for k in 145:
			var spot:=point+direction*minf(2.5,k*.028)
			if (spot.y<.784 or spot.y>3.04) and absf(spot.x)<1.69: break
			if absf(spot.x)>2.835 or spot.distance_squared_to(rig.VISITOR)<.54*.54: break
			var trolley:Vector2=(spot-rig.CART).rotated(.68).abs()-Vector2(.3085,.26)
			if trolley.max(Vector2.ZERO).length()<.24: break
			state.operator_position=Vector3(spot.x,.005,spot.y)
			_step(1./60.)
			peak=maxf(peak,rig.position.distance_to(previous)*60.)
			nearest=minf(nearest,rig.position.distance_to(state.operator_position))
			if rig._loose.distance_to(rig.CART)<rig.CART_GAP-.003:
				_check(false,"A caster passed through the CCTV trolley.")
			previous=rig.position
		_check(peak<3.21,"Snapping out of a corner.")
		_check(nearest>.535,"Operator passed through the back.")
	print("48 pushes, peak %.2f m/s, closest centre %.3f m"%[peak,nearest])

func _read_the_meter(fps: int) -> void:
	# The walk from the handover cassette past the VHF dial to
	# the desk originally let the cushion pass 18 cm into the cabinet.
	var route := [Vector2(0.,1.24),Vector2(-.622,2.012),Vector2(-2.254,1.272),
			Vector2(-2.255,1.912),Vector2(-2.398,.223),Vector2(-2.354,1.236)]
	state.operator_position=Vector3(0.,.005,1.24)
	state.seat_blend=0.
	_new_shift()
	var clearance := INF
	var nearest := INF
	var peak := .0
	for k in range(1,route.size()):
		var start: Vector2 = route[k-1]
		var finish: Vector2 = route[k]
		var steps := ceili(fps*start.distance_to(finish)/1.91)
		for i in range(1,steps+fps+1):
			var at := start.lerp(finish,minf(1.,float(i)/steps))
			state.operator_position=Vector3(at.x,.005,at.y)
			var last: Vector2 = rig._loose
			_step(1./fps)
			var edge: Vector2 = rig._loose-rig.RECEIVER_EDGE
			var gap := Vector2(maxf(edge.x,0.),minf(edge.y,0.)).length()
			clearance=minf(clearance,gap)
			nearest=minf(nearest,rig._loose.distance_to(at))
			peak=maxf(peak,last.distance_to(rig._loose)*fps)
	_check(clearance>=rig.RECEIVER_GAP-.001,"The operator chair penetrated the supply cabinet at %d Hz."%fps)
	_check(nearest>.534,"The chair got pinned under the west window at %d Hz."%fps)
	_check(peak<3.21,"Swivel jumped while passing the receiver.")
	print("West corner at %d Hz, closest cabinet %.3f m, operator %.3f m, peak %.2f m/s"%[fps,clearance,nearest,peak])

func _visitors() -> void:
	room.visitor_turned.connect(func(): turns+=1)
	camera.global_position=Vector3(.0,1.51,1.24)
	camera.look_at(room._chair.global_position+Vector3.UP*.27)
	state.horror=0
	state.visitor_has_turned=false
	room.sync(state)
	var start:float=room._chair.rotation.y
	state.horror=3
	room.sync(state)
	_check(turns==0,"The visitor moved in plain sight.")
	camera.look_at(Vector3(0.,1.,0.))
	state.visitor_allowed=false
	room.sync(state)
	_check(turns==0 and is_equal_approx(start,room._chair.rotation.y),"Visitor moved during a call.")
	state.visitor_allowed=true
	room.sync(state)
	room.sync(state)
	var after:float=room._chair.rotation.y
	_check(turns==1 and not is_equal_approx(start,after),"Visitor turn missing or repeated.")
	state.horror=0
	room.sync(state)
	_check(is_equal_approx(after,room._chair.rotation.y),"A lull reset the chair.")
	state.horror=4
	room.sync(state)
	_check(turns==1,"Visitor repeated in the same shift.")
	state.horror=0
	state.director_memory={}
	state.visitor_has_turned=true
	room.sync(state)
	_check(turns==1 and is_equal_approx(after,room._chair.rotation.y),"A quiet save lost a turned visitor.")
	state.horror=4
	state.director_memory={}
	state.visitor_has_turned=false
	state.visitor_allowed=false
	room.sync(state)
	room.sync(state)
	_check(turns==1 and is_equal_approx(start,room._chair.rotation.y),"Restoring a busy line forced a turn.")
	state.visitor_allowed=true
	state.chair_yaw=1.09
	room.sync(state)
	_check(turns==1 and not room._visitor_has_turned,"A film cue consumed the visitor turn.")
	state.erase("chair_yaw")
	room.sync(state)
	_check(turns==2,"The new shift did not re-arm the turn.")
	state.double=true
	room.sync(state)
	_check(not rig.visible and room.replacement.visible,"Two chairs visible in the camera feed.")
	state.double=false
	room.sync(state)
	_check(rig.visible and not room.replacement.visible,"Chair vanished when the camera closed.")

func _run() -> void:
	room=preload("res://world/station.gd").new()
	root.add_child(room)
	room.set_process(false)
	rig=room.operator_chair
	camera=Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	await physics_frame
	_check(rig.find_children("*","CollisionObject3D",true,false).is_empty(),"A collider blocks walking or interaction.")
	# Commissioning CAM 03 moves the real chair to a layer of its own, away
	# from the surveillance actor. The room still has to light it there.
	_check((Room.TRACED&(8|32))==(8|32),"The trolley or the floor chair lost the light of the room.")
	for part in rig.find_children("*","MeshInstance3D",true,false):
		var finish: Material = part.get_active_material(0)
		if part.layers&Room.TRACED and part.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_check(Traced.takes(finish),"The room does not light "+str(part.name)+".")
	_check(rig._casters.size()==5,"Not all five swivel casters mounted.")
	for spoke in rig._casters:
		var wheel: AABB=spoke.global_transform*spoke.mesh.get_aabb()
		_check(absf(wheel.position.y)<.001,"Caster separated from carpet.")
	for fps in [15,30,60,144]:
		_exercise(fps)
		_read_the_meter(fps)
	_approaches()
	_visitors()
	print("Chair motion: ",checks," checks. Total failures: ",failures)
	quit(int(failures>0))
