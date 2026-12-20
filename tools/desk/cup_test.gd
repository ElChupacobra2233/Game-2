extends SceneTree
## Deterministic cooling, afterimage persistence and representative receiver paths.
var desk
var coffee
var camera: Camera3D
var checks := 0
var errors := 0

func _init() -> void:
	call_deferred("run")

func verify(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		push_error(why)
		errors += 1

func clearance(point: Vector3, radius: float) -> float:
	var offset: Vector3 = point-coffee._cup.position
	var xz := Vector2(offset.x, offset.z)
	var body := maxf(xz.length()-.051,absf(offset.y-.058)-.058)
	var handle := Vector2(.068,.023).rotated(-coffee._cup.rotation.y)
	var loop := maxf(xz.distance_to(handle)-.029,absf(offset.y-.057)-.046)
	return minf(body,loop)-radius

func check_pickup(state: Dictionary, side: String, where: Vector3) -> void:
	camera.position = where
	var phone: Dictionary = desk._phones[side]
	camera.look_at(phone.handset.global_position)
	state.receiver = side
	desk.sync(state)
	var palm := INF
	var cord := INF
	var attached := true
	var receiver := INF
	var yaw: Basis = phone.axis
	var jack: Vector3 = phone.lead.material.get_shader_parameter("jack")
	var corner := jack+Vector3(-.068,-.016,.142)
	# The first coils are next to the phone. Sample the hanging line after
	# the desk bend, allowing the full helix radius around its centreline.
	for i in 36:
		desk._process(1./60.)
		palm = minf(palm,clearance(phone.arm.global_position,.066))
		palm = minf(palm,clearance(phone.arm._sleeve.global_position,.052))
		for x in [-.094,.094]:
			var ear: Vector3 = phone.handset.to_global(yaw*Vector3(x,-.024,0.))
			receiver = minf(receiver,clearance(ear,.048))
		if not phone.lead.visible:
			continue
		var plug: Vector3 = phone.handset.to_global(phone.plug)
		var slack := 1.-smoothstep(.38,1.93,plug.distance_to(jack))
		for j in 31:
			var u := float(j)/30.
			var p := corner.lerp(plug,u)
			p.z += .081*sin(PI*minf(1.,u*1.54))
			p.y = maxf(.775,p.y-(.16+.127*slack)*sin(PI*u))
			var d: Vector3 = p-coffee.rim
			var front := smoothstep(-.369,-.158,d.z)*(1.-smoothstep(.082,.284,absf(d.x)))
			var low := 1.-smoothstep(.02,.16,d.y)
			p.z += maxf(0.,.121-d.z)*front*low*(1.-smoothstep(.84,1.,u))
			var lip := 1.-smoothstep(.081,.124,Vector2(d.x,p.z-coffee.rim.z).length())
			p.y += maxf(.0,coffee.rim.y+.024-p.y)*lip*(1.-smoothstep(.962,1.,u))
			cord = minf(cord,clearance(p,.011))
			if j==30 and plug.y>=.775:
				attached = attached and p.distance_to(plug)<.001
	var target := "%s from %s with cup at %s" % [side,where,coffee._cup.position]
	verify(palm>0.,"%s arm clearance %.3f m" % [target,palm])
	verify(receiver>0.,"%s handset clearance %.3f m" % [target,receiver])
	verify(attached,target+" cord endpoint preserved")
	verify(cord>0.,"%s lead clearance %.3f m" % [target,cord])
	state.receiver = ""
	desk.sync(state)
	for i in 36:
		desk._process(1./60.)

func run() -> void:
	camera = Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.fov = 63.
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	coffee = desk._coffee
	var state := {"time":.0,"power":true,"fan":true,"hands":true,"context":{"seen":{}}}
	desk.sync(state)
	var initial: Transform3D = coffee._cup.transform
	verify(coffee.visible and coffee._heat==1.,"A fresh cup during Kit’s briefing")
	verify(desk._mats.Brew==coffee.brew,"The coffee surface has its own reflection")
	var least := INF
	var most := .0
	for i in 110:
		desk._process(.1)
		least = minf(least,coffee._wind.length())
		most = maxf(most,coffee._wind.length())
	verify(most>.89 and least<.18,"Oscillation carries steam into and out of the draft")
	state.time = 250.
	state.power = false
	desk.sync(state)
	for i in 30:
		desk._process(.1)
	verify(coffee._heat>.2 and coffee._heat<.8,"Cup keeps cooling during outage")
	verify(coffee._wind.length()<.01,"No moving air on battery")
	state.time = 960.
	desk.sync(state)
	verify(not coffee.visible and coffee._heat==0.,"Cold by the first future call")
	state.power = true
	for moved in [false,true]:
		if moved:
			state.time = 1924.25
			state.afterimage = true
			state.context.seen.double = 1923.75
		desk.sync(state)
		var cup_bounds: AABB = coffee._cup.global_transform*coffee._cup.get_aabb()
		verify(cup_bounds.end.x<1.314 and cup_bounds.end.z<.513,"Clear of the desk edges")
		verify(cup_bounds.position.x>.119 or cup_bounds.end.z<.001,"Clear of the notes")
		verify(cup_bounds.position.z>-.110,"Clear of the radio fascia and fan")
		for line in ["red","beige"]:
			for where in [Vector3(0.,1.015,1.085),Vector3(0.,1.51,1.24),Vector3(.52,1.04,.89),Vector3(.84,1.51,.88),Vector3(1.13,1.04,.9)]:
				check_pickup(state,line,where)
		# Approach from the right flank, including the low diagonal that
		# drapes a slack coil by the handle.
		for x in [1.58,1.78]:
			for z in [-.74,-.58,-.34,-.19,-.07,.04,.18,.29,.39,.57,.70]:
				for y in [1.04,1.51]:
					check_pickup(state,"red",Vector3(x,y,z))
	var again: Transform3D = coffee._cup.transform
	verify(again.origin.distance_to(initial.origin)>.15 and again.basis.x.normalized().dot(initial.basis.x.normalized())<-.81,"Moved and turned")
	verify(coffee.visible and coffee._heat==1.,"Freshly filled")
	state.afterimage = false
	desk.sync(state)
	verify(coffee._cup.transform==again,"Reopening the peephole cannot move it back")
	state.time += 227.
	desk.sync(state)
	var heat: float = coffee._heat
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(state))
	desk.sync({"time":960.})
	verify(coffee._cup.transform==initial and not coffee.visible,"Earlier checkpoint restores the cold original")
	desk.sync(loaded)
	verify(coffee._cup.transform==again and coffee._heat==heat,"Saved refill time and placement restored")
	state.time += 1000.
	desk.sync(state)
	verify(coffee._cup.transform==again and not coffee.visible,"The cup stays moved after the second cooling")
	print("Cup checks: %d, failures: %d" % [checks,errors])
	quit(1 if errors else 0)
