extends SceneTree
## Sample every step of all three pickups at two frame rates. Large CAM 03 uses
## the cart logic even in a headless build. It must never take a real call.
var checked:=0
var failed:=0

func _init()->void: run.call_deferred()

func check(ok:bool,label:String)->void:
	checked+=1
	if not ok:
		failed+=1
		if failed<=5: push_error(label)

func run()->void:
	var game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-watch-instruments"
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.set_process(false)
	game.player.set_physics_process(false)
	var v=game.video
	var rig=v.instruments
	var cam:Camera3D=game.player.camera
	var phones:Dictionary=game.desk._phones
	var events:=0
	var worst:=.0
	var fastest:=.0
	var raised:=0
	for hz in [24,120]:
		for motion in ["right","left"]:
			var id:="beige" if motion=="left" else "red"
			var device:Dictionary=phones[id]
			var opposite:Dictionary=phones["red" if motion=="left" else "beige"]
			var actual:Transform3D=device.handset.global_transform
			for bias in [-.57,.0,.57]:
				var state:={"enlarged":true,"watching":false,"occupied":true,"gesture":motion,"glance":bias}
				var last_elbow:=Vector3.ZERO
				for frame in range(5*hz):
					events+=1
					state.acted=float(frame)/hz
					v.sync(state,cam,1./hz)
					var a=v.actor
					var elbow:Vector3=(a._left[1] if motion=="left" else a._right[1]).global_position
					if frame>0:
						fastest=maxf(fastest,last_elbow.distance_to(elbow)*hz)
					last_elbow=elbow
					check(actual.is_equal_approx(device.handset.global_transform),"Live receiver shifted")
					check(opposite.handset.layers==1 and opposite.lead.shade.layers==1,"Other line hidden")
					check(rig.active==(a.lift_phone>.0002),"Receiver pickup disagrees with grip")
					if not rig.active:
						check(device.handset.layers==1 and device.cord.layers==1 and device.lead.shade.layers==1,"Residual layers")
						continue
					raised+=1
					check(rig.picked==id,"Wrong line")
					var left:bool=motion=="left"
					var offset:Vector3=a.socket(-1. if left else 1.,a.lift_phone)
					check(absf(offset.y-.0375)<.001 and absf(Vector2(offset.x,offset.z).length()-.079)<.001,"Keep a palm on the grip")
					var hand:Node3D=a._left[2] if left else a._right[2]
					var joint:Vector3=a.phone_pose*offset
					var distance:=hand.position.distance_to(joint)
					worst=maxf(distance,worst)
					check(distance<.0005,"Wrist lost the grip at %s %.4fs, %.3f mm"%[id,state.acted,distance*1000.])
					check(rig.phone.global_basis.is_finite() and rig.phone.global_basis.determinant()>.5,"Singular receiver")
					var plug:Vector3=game.desk.to_local(rig.phone.to_global(device.plug))
					check(plug.is_equal_approx(rig.lead.material.get_shader_parameter("plug")),"Disconnected cord")
					if a.lift_phone>.995:
						var shoulder:Vector3=(a._left[0] if left else a._right[0]).global_position
						check(elbow.y<shoulder.y-.073 and elbow.y>.72,"Tuck elbow during call (%.3f, %.3f)"%[elbow.y,shoulder.y])
						check(rig.phone.global_position.distance_to(a.head.global_position)<.22,"Handset missed ear")
						check(rig.phone.global_basis.get_scale().distance_to(Vector3.ONE)<.003,"Handset recalled at display scale")
				# Directly restore an unrelated action over the previous one.
				state.acted=2.15
				v.sync(state,cam,.0)
				check(rig.active,"Direct restore")
				state.power=false
				v.sync(state,cam,.0)
				check(not rig.active and not rig.phone.visible and not rig.lead.visible and not rig.lead.shade.visible,"Phantom load while unpowered")
				check(not v.actor.visible and device.hook.layers==1 and device.handset.layers==1,"Physical return after loss of power")
	check(raised>1000 and rig._sets.size()==2,"Both sets exercised and reused")
	check(game.items.receiver=="" and game.shift.state.contact=="","No invented call")
	check(fastest<3.1,"Elbow jumps between successive poses")
	print("Peak elbow motion ",snappedf(fastest,.001)," m/s")
	print("CAM 03, ",events," frames / ",raised," lifted / largest error ",snappedf(worst*1000.,.0001)," mm / ",checked," checks / ",failed," failures")
	pencil(v,cam,game.papers)
	region(v,cam,game.papers.survey)
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failed!=0))

func pencil(v,cam,papers)->void:
	var rig=v.instruments
	var survey=papers.survey
	var real:MeshInstance3D=papers.clipboard.stick
	var dock:=real.global_transform
	var failures:=failed
	var count:=checked
	var high:=.0
	var fast:=.0
	var traveled:=.0
	var bus=survey.bus
	var last:=Vector3.ZERO
	var last_tip:=Vector3.ZERO
	var cases:=[[],[[.537,.50]],[[.21,.51]],[[.075,.095]],[[.537,.50],[.57,.754]],[[.537,.50]],[[.537,.50]]]
	for item in cases.size():
		var marks:Array=cases[item]
		survey.sync(marks,{"bus":[.537,.5]} if item==5 else {})
		var held:=false
		var model:Transform3D=bus.global_transform
		var copy:PackedVector2Array=survey.marks.duplicate()
		var trace:bool=item!=6 and not marks.is_empty() and rig._reachable(survey,survey.marks[-1])
		if item==1: check(trace,"Cider can be traced")
		if item in [0,2,3,5,6]: check(not trace,"Use the log at a remote or obstructed pin")
		var state:={"enlarged":true,"watching":false,"occupied":true,"gesture":"write","glance":.13,"logbook":item==6}
		for hz in [24,120]:
			for i in range(5*hz):
				var t:float=float(i)/hz
				state.acted=t
				v.sync(state,cam,1./hz)
				var actor=v.actor
				var elbow:Vector3=actor._right[1].global_position
				var tip:Vector3=rig.pen.global_position if rig.tracing else real.global_position
				if i>0:
					fast=maxf(fast,last.distance_to(elbow)*hz)
					traveled=maxf(traveled,last_tip.distance_to(tip)*hz)
				last=elbow
				last_tip=tip
				check(rig.tracing==(t>1.08 and t<3.34),"Borrow once")
				check((real.layers==v.CHAIR)==rig.tracing,"One pencil per view")
				check(not rig.active and not actor.lift_phone,"Both lines stay on hook")
				if not rig.tracing: continue
				held=true
				check(rig.pen.visible and rig.pen.layers==v.GHOST,"Pencil isolated on video")
				check(rig.pen.mesh==real.mesh and rig.pen.get_active_material(0)==real.get_active_material(0),"Identical pencil")
				check(papers.clipboard.cotton.get_shader_parameter("on_loan"),"Pencil shade in the room only")
				var wrist:Vector3=actor._right[2].position
				var err:float=wrist.distance_to(actor.writing_pose*Vector3(.052,.046,.016)+Vector3(.047,.027,.063))
				high=maxf(high,err)
				check(err<.0005,"Writing wrist lost shaft at case %d, %.3f s, %.3f mm"%[item,t,err*1000.])
				if t>=1.65 and t<=2.63:
					if trace:
						var at:Vector3=survey.to_global(survey.point(survey.marks[-1]))
						check(tip.distance_to(at)<.05 and tip.distance_to(at)>.023,"Trace the wax")
					else:
						var local:Vector3=papers.clipboard.to_local(tip)
						check(absf(local.x)<.08 and absf(local.z)<.06,"Stay on the duty log")
			check(held,"Pencil actually used")
			state.acted=2.11
			v.sync(state,cam,.0)
			var key:Transform3D=rig.pen.global_transform
			state.power=false
			v.sync(state,cam,.0)
			check(real.layers==1 and not rig.pen.visible and not rig.tracing,"Power loss restores marker")
			state.power=true
			v.sync(state,cam,.0)
			check(rig.pen.global_transform.is_equal_approx(key),"Same wax grain after restore")
			state.occupied=false
			v.sync(state,cam,.0)
			check(real.layers==1 and not rig.pen.visible and not papers.clipboard.cotton.get_shader_parameter("on_loan"),"Release on leaving the cart")
			state.occupied=true
			check(survey.marks==copy and survey.inking==survey.NO_MARK and survey.live.mesh==null,"No mark or false stroke")
			check(real.global_transform.is_equal_approx(dock) and model.is_equal_approx(bus.global_transform),"The actual desk is still")
	check(fast<3.1 and traveled<1.85,"Continuous elbow and pencil")
	print("Pencil / peak elbow ",snappedf(fast,.001)," m/s, nib ",snappedf(traveled,.001)," m/s, grip error ",snappedf(high*1000.,.0001)," mm / ",checked-count," checks / ",failed-failures," failures")

# A broad reach can put two mathematical solutions for the elbow on
# opposite sides of the same wrist. Sample the path between both sheets,
# including marks which are nearer to the chair than the elbow.
func region(v,cam,survey)->void:
	var rig=v.instruments
	var errors:=failed
	var visits:=0
	var fastest:=.0
	var palm_speed:=.0
	var clearance:=INF
	var sleeve_gap:=INF
	var state:={"enlarged":true,"watching":false,"occupied":true,"gesture":"write","glance":.0,"acted":.0}
	for i in 14:
		for j in 11:
			var mark:=Vector2(.35+i*.05,.2+j*.07)
			if not rig._reachable(survey,mark): continue
			visits+=1
			survey.sync([[mark.x,mark.y]],{})
			var prev:=Vector3.ZERO
			var other:=Vector3.ZERO
			for tick in 153:
				state.acted=.024+float(tick)/32.
				v.sync(state,cam,.03125)
				var arm=v.actor._right
				var free=v.actor._left
				var elbow:Vector3=arm[1].global_position
				var wrist:Vector3=arm[2].global_position
				var left:Vector3=free[1].global_position
				if tick!=0:
					palm_speed=maxf(palm_speed,other.distance_to(left)*32.)
					fastest=maxf(fastest,prev.distance_to(elbow)*32.)
				prev=elbow
				other=left
				if not rig.tracing: continue
				# Taper the sleeve from 57 to 39 mm. The desk lip is
				# 525 mm from origin, 760 mm above the floor.
				for n in 10:
					var point:=elbow.lerp(wrist,n*.1)
					var gap:=Vector2(maxf(.0,point.y-.76),maxf(.0,point.z-.525)).length()-.057+n*.002
					clearance=minf(clearance,gap)
					sleeve_gap=minf(sleeve_gap,point.distance_to(free[2].global_position))
				var joint:Vector3=v.actor.writing_pose*Vector3(.052,.046,.016)+Vector3(.047,.027,.063)
				check(arm[2].position.distance_to(joint)<.0005,"Writing reach at "+str(mark))
	check(visits>62,"Near and far reaches sampled")
	check(clearance>.0,"Sleeve clear of the desk")
	check(sleeve_gap>.095,"Writing sleeve cleared the other wrist")
	check(fastest<3.1 and palm_speed<3.1,"Elbows never change sides")
	print("Survey ",visits," marks / peak elbows ",snappedf(fastest,.001)," and ",snappedf(palm_speed,.001)," m/s / desk clearance ",snappedf(clearance*1000.,.001)," mm / ",failed-errors," failures")
