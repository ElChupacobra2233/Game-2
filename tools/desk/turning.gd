extends SceneTree
## Turn through both choices of a half turn as each set leaves and returns
## to the hook. A direct slerp from the cradle will reverse direction here.
const View := preload("res://duty/view.gd")
var desk
var camera := Camera3D.new()
var sampled := 0
var worst_rot := .0
var worst_speed := .0
var spikes := 0
var inverted := 0
var description := ""

func _init()->void:
	run.call_deferred()

func path(phone:Dictionary, fps:int, pitch:float, yaw:float, speed:float)->void:
	var dt := 1./fps
	camera.rotation=Vector3(pitch,yaw,0.)
	desk._animate_phone(phone,false,false,1.)
	var grip:MeshInstance3D=phone.handset
	var socket:Vector3=phone.plug
	for picking in [true,false]:
		for tick in ceili(fps/3.):
			var previous:=grip.global_transform
			camera.rotation=Vector3(pitch,yaw,0.)
			yaw+=dt*speed
			desk._animate_phone(phone,picking,false,dt)
			var next:=grip.global_transform
			var rotation:=previous.basis.get_rotation_quaternion().angle_to(next.basis.get_rotation_quaternion())*fps
			var travel:=(previous*socket).distance_to(next*socket)*fps
			if rotation>worst_rot:
				description=str([phone.side,pitch,yaw,speed,fps,picking,tick])
			if rotation>29. or travel>13.: spikes+=1
			worst_rot=maxf(rotation,worst_rot)
			worst_speed=maxf(travel,worst_speed)
			sampled+=1
		if picking:
			var up:=camera.global_basis.y
			# The local set comes out of a smaller casting.
			if up.dot(grip.to_global(socket)-grip.global_position)>-.085*phone.casting: inverted+=1
		elif not grip.transform.is_equal_approx(phone.rest):
			push_error("Missed the hook after a turn")
			spikes+=1

func run()->void:
	# A receiver is held at a place in the picture, and headless runs start with a square one.
	root.size=View.RESOLUTION
	desk=preload("res://desk/desk.gd").new()
	root.add_child(camera)
	root.add_child(desk)
	desk.set_process(false)
	camera.make_current()
	View.seat(camera)
	for id in ["red","beige"]:
		desk.sync({"hands":true,"receiver":id})
		for i in 45: desk._process(1./60.)
		var phone:Dictionary=desk._phones[id]
		for fps in [24,60,120]:
			for pitch in [-1.04,-.203,.09,.87]:
				for speed in [-PI,PI]:
					for j in 24: path(phone,fps,pitch,j*PI/12.,speed)
	print("Handset turn / %d frames / %.2f rad/s / %.2f m/s / %d spikes / %d inverted"%[sampled,worst_rot,worst_speed,spikes,inverted])
	if spikes or inverted: print("Peak angular velocity at ",description)
	quit(int(spikes+inverted>0 or sampled!=52224))
