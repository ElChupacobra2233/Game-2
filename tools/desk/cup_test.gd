extends SceneTree
## Deterministic cooling, afterimage persistence and representative receiver paths.
const Wire := preload("res://desk/receiver_lead.gd")
const View := preload("res://duty/view.gd")
var desk
var coffee
var camera: Camera3D
var guide: Image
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

# Check the conservative body and handle volumes against the actual imported
# geometry in both orientations before using them for the animated sweeps.
func covered_by_clearance() -> bool:
	var mesh: Mesh = coffee._cup.mesh
	var placed: Transform3D = coffee._cup.transform
	for index in mesh.get_surface_count():
		var points: PackedVector3Array = mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]
		for point in points:
			if clearance(placed*point,.0)>.00001:
				return false
	return true

func rest_wire(index: int, row: int) -> Vector3:
	var high := guide.get_pixel(index,row)
	var low := guide.get_pixel(index,row+1)
	return (Vector3(high.r,high.g,high.b)*256.+Vector3(low.r,low.g,low.b))*(.5/257.)-Vector3.ONE*.25

# Centreline mirror of receiver_lead.gdshader for checking the new cup against
# the actual authored path. The 12.5 mm margin includes the round cable section.
func lead_position(t: float, base: Vector3, shift: Vector3, red: bool, plug: Vector3, outlet: Vector3, amount: float) -> Vector3:
	var tension := smoothstep(.11,1.04,shift.length())
	var q := smoothstep(lerpf(.45,.11,tension),1.,t)
	var open := smoothstep(.0,.42,amount)
	var p := base+shift*q
	p.y -= (.168+.11*tension)*sin(PI*q)*open
	p.z += (.081+.075*tension)*sin(PI*q)*open
	var f := clampf((1.-t)/.32,.0,1.)
	var collar := outlet*(.078*f)
	if red:
		collar -= camera.global_basis.x*.020*f*f+Vector3.UP*.035*f*f*f
	p = p.lerp(plug+collar,smoothstep(.60,.774,t)*smoothstep(.19,.81,amount))
	var support := (1.-smoothstep(.5292,.5812,absf(p.z)))*(1.-smoothstep(1.33,1.375,absf(p.x)))
	var resting := .77286 if red else .76931
	p.y += maxf(0.,resting-p.y)*support*(1.-smoothstep(.88,1.,t))
	var casing := 1.-smoothstep(.103,.174,absf(p.x-(.314 if red else -.686)))
	var below := 1.-smoothstep(.847,.939,p.y)
	p.z += maxf(0.,(.493 if red else .065)-p.z)*casing*below*smoothstep(.18,.46,t)*(1.-smoothstep(.72,1.,t))*open
	if p.x>-.23 and p.y<1.07 and p.z<.46:
		var d: Vector3 = p-coffee.rim
		var front := smoothstep(-.369,-.158,d.z)*(1.-smoothstep(.082,.284,absf(d.x)))
		var low := 1.-smoothstep(.02,.16,d.y)
		p.z += maxf(0.,.121-d.z)*front*low*(1.-smoothstep(.84,1.,t))
		var lip := 1.-smoothstep(.081,.124,Vector2(d.x,p.z-coffee.rim.z).length())
		p.y += maxf(.0,coffee.rim.y+.024-p.y)*lip*(1.-smoothstep(.962,1.,t))
	if red and t>.045 and t<.995 and p.y<.904:
		var local := Basis(Vector3.UP,.632)*(p-Vector3(.314,.7605,.349))
		var edge := maxf(absf(local.x)-.095,absf(local.z-.010)-.120)
		var span := lerpf(.106,.046,smoothstep(.0,.069,local.z))
		var touch := (1.-smoothstep(.013,span,edge))*smoothstep(.0007,.0032,Vector2(p.x-base.x,p.z-base.z).length())
		touch *= smoothstep(.045,.099,t)*(1.-smoothstep(.943,.995,t))
		var across := 1.-smoothstep(.053,.092,absf(local.x))
		var roof := .7605+minf(.115,maxf(.047,.106-.471*local.z))+.015+across*.009
		p.y += maxf(.0,roof-p.y)*touch
	if p.x<.04 and p.y<.86 and p.z>-.04 and t>.025 and t<.99:
		var stock := paper_height(p,red)
		p.y += maxf(.0,stock-p.y)*smoothstep(.025,.08,t)*(1.-smoothstep(.955,.99,t))
	return p

func paper_height(p: Vector3, red: bool) -> float:
	return Wire.folded_height(p)-(.0 if red else .0037)

# Envelope of the sloped plate, key bed and cradle feet in red-set space.
func red_plate_gap(local: Vector3, radius: float) -> float:
	var edge := maxf(absf(local.x)-.095,absf(local.z-.010)-.120)
	var roof := clampf(.093-.471*local.z,.031,.099)
	if absf(local.x)<.044 and local.z>.022 and local.z<.125:
		roof = maxf(roof,.105-.471*local.z)
	if absf(local.x)<.056 and local.z<-.026:
		roof = maxf(roof,.122)
	return maxf(edge,local.y-roof)-radius

func check_pickup(state: Dictionary, side: String, where: Vector3) -> void:
	camera.position = where
	var phone: Dictionary = desk._phones[side]
	camera.look_at(phone.handset.global_position)
	if where.x==.0 and where.y<1.1:
		camera.rotation=Vector3(View.TILT,0.,0.)
		camera.fov=View.FOV
	else:
		camera.fov=63.
	state.receiver = side
	desk.sync(state)
	var palm := INF
	var cord := INF
	var attached := true
	var receiver := INF
	var clearance_to_set := INF
	var yaw: Basis = phone.axis
	var jack: Vector3 = phone.lead.material.get_shader_parameter("jack")
	var mat: ShaderMaterial = phone.lead.material
	var pin: Vector3 = mat.get_shader_parameter("return_pin")
	var mount: Basis = mat.get_shader_parameter("align")
	var red := side=="red"
	var row := 0 if red else 3
	var first := rest_wire(0,row)
	var wire := PackedVector3Array()
	for j in 129:
		wire.append(jack+mount*(rest_wire(roundi(j*1023./128.),row)-first))
	attached = attached and pin.distance_to(wire[-1])<.00003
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
		var outlet: Vector3 = mat.get_shader_parameter("outlet")
		var amount: float = mat.get_shader_parameter("lift")
		for j in wire.size():
			var t := float(j)/128.
			var p := lead_position(t,wire[j],plug-pin,red,plug,outlet,amount)
			cord = minf(cord,clearance(p,.0125 if red else .011))
			# A low approach from the right pulls the rubber across
			# the sloped plate. Allow for the teeth of the cradle too.
			if red and j>4:
				var local: Vector3 = yaw.inverse()*phone.body.to_local(p)
				var coil := smoothstep(.040,.072,t)*(1.-smoothstep(.861,.893,t))
				clearance_to_set = minf(clearance_to_set,red_plate_gap(local,.00384+.00848*coil))
			if j==128:
				attached = attached and p.distance_to(plug)<.001
	var target := "%s from %s with cup at %s" % [side,where,coffee._cup.position]
	if red:
		verify(clearance_to_set>.0,"%s coil clears the front and switch plate by %.3f m" % [target,clearance_to_set])
	verify(palm>0.,"%s arm clearance %.3f m" % [target,palm])
	verify(receiver>0.,"%s handset clearance %.3f m" % [target,receiver])
	verify(attached,target+" cord endpoint preserved")
	verify(cord>0.,"%s lead clearance %.3f m" % [target,cord])
	state.receiver = ""
	desk.sync(state)
	for i in 36:
		desk._process(1./60.)

func run() -> void:
	# A receiver is held at a place in the picture, and headless runs start with a square one.
	root.size = View.RESOLUTION
	guide = preload("res://desk/lead_paths.png").get_image()
	verify(guide.get_size()==Vector2i(1024,6),"Shared rubber trajectory texture imported at authored dimensions")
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
		verify(covered_by_clearance(),"Clearance checks cover the complete stoneware mesh")
		var cup_bounds: AABB = coffee._cup.global_transform*coffee._cup.get_aabb()
		verify(cup_bounds.end.x<1.314 and cup_bounds.end.z<.513,"Clear of the desk edges")
		verify(cup_bounds.position.x>.119 or cup_bounds.end.z<.001,"Clear of the notes")
		verify(cup_bounds.position.z>-.110,"Clear of the radio fascia and fan")
		for line in ["red","beige"]:
			for where in [
				View.EYE, View.EYE+Vector3.FORWARD*.01, View.EYE+Vector3.BACK*.01,
				Vector3(0.,1.51,1.24), Vector3(.52,1.04,.89),
				Vector3(.84,1.51,.88), Vector3(1.13,1.04,.9)
			]:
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
