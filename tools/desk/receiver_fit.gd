extends SceneTree
## The two sets use different castings. Measure the span of the ear caps
## through every lift, reversal and replacement, including at low frame rates.
var desk := preload("res://desk/desk.gd").new()
var eye := Camera3D.new()
var checks := 0
var failures := 0
var samples := 0
var vertices := PackedVector3Array()
var poses := 0

func _init() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		push_error(why)
		failures += 1

func exercise(id: String, fps: int, hands: bool) -> void:
	var phone: Dictionary = desk._phones[id]
	var receiver: MeshInstance3D = phone.handset
	var axis: Basis = phone.axis
	var scale: float = phone.body.scale.x
	var width := .188 * scale
	var origin := receiver.to_global(phone.plug)
	var pin: Vector3 = phone.lead.material.get_shader_parameter("return_pin")
	check(origin.distance_to(pin)<.00005, id+" meets the stowed coil")
	var expansion := 0.
	var squeeze := 0.
	var slip := 0.
	var tilted := 0.
	var moved := false
	var quarter := -1.
	var dt := 1./fps
	for stage in [[true,.29], [false,.067], [true,.61], [false,.74]]:
		desk.sync({"hands":hands, "receiver":id if stage[0] else "", "sway":1.})
		for frame in ceili(stage[1]*fps):
			desk._process(dt)
			samples += 1
			if quarter<0. and (frame+1)*4==fps:
				quarter = phone.lift
			var grip := receiver.global_basis*axis
			var span := grip.x.length()*.188
			moved = moved or phone.lift>.999
			expansion = maxf(expansion, absf(span-width))
			squeeze = maxf(squeeze, absf(grip.y.length()-scale))
			tilted = maxf(tilted, absf(grip.x.dot(grip.y)))
			var plug := receiver.to_global(phone.plug)
			var anchor: Vector3 = phone.lead.material.get_shader_parameter("plug") if phone.lead.visible else origin
			slip = maxf(slip, plug.distance_to(anchor))
	var tag := "%s %d Hz, hands %s" % [id, fps, hands]
	print(tag," / max span change %.3f mm, socket slip %.3f mm" % [1000.*expansion, 1000.*slip])
	check(moved and receiver.transform.is_equal_approx(phone.rest), tag+" takes the instrument off the hook and returns it")
	check(expansion < .00005, tag+" preserves ear cap spacing")
	check(squeeze < .0001 and tilted < .0001, tag+" rigid cross section")
	check(slip < .0001, tag+" attached to the jack through contact and release")
	if hands:
		# At 250 ms, 89 ms have elapsed since the 161 ms pickup click.
		check(absf(quarter-(.25-.161)/.329)<.003,tag+" grip timing at 250 ms")

# Sample the actual sleeve through the same bend as pencil/writing.gdshader.
# A straight line from the wrist to the elbow misses the lowest fold.
func clearance(arm: Node3D, grasp := false) -> float:
	var sleeve: MeshInstance3D = arm._sleeve
	var cloth: ShaderMaterial = arm._materials.Wool
	var direction: Vector3 = cloth.get_shader_parameter("direction")
	var reach: float = cloth.get_shader_parameter("reach")
	var curve: Vector3 = cloth.get_shader_parameter("elbow")
	if vertices.is_empty():
		for index in sleeve.mesh.get_surface_count():
			var points: PackedVector3Array = sleeve.mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]
			for j in range(0,points.size(),29): vertices.append(points[j])
	var low := INF
	# Outer edge of the last thumb joint, from tools/desk/skin_poses.py. Sample the visible
	# edge of the sleeve level with it as the hand takes the handset: the
	# forearm comes in at the lower right, so all of it lies on that side.
	var thumb := Vector2.ZERO
	var screen := root.get_visible_rect().size
	var left := INF
	if grasp: thumb = eye.unproject_position(arm._hand.to_global(Vector3(-.043,-.022,.024)))
	for v in vertices:
		var u := clampf((v.z-.018)/.088,0.,1.)
		var normal := Vector3.BACK.lerp(direction,smoothstep(0.,1.,u)).normalized()
		var radial := Basis(Quaternion(Vector3.BACK,normal))*Vector3(v.x,v.y,0.)
		var blend := .088*u*u*u*(1.-.5*u)
		var along := blend+maxf(0.,v.z-.106)*(reach-.106)/.284
		var bend := sin(clampf((v.z-.062)/.328,0.,1.)*PI)
		var center := Vector3.BACK*minf(.062,v.z-blend)+direction*along+curve*bend
		var point := sleeve.to_global(center+radial*(1.+.16*bend))
		if absf(point.x)<1.32 and absf(point.z)<.52:
			low = minf(low,point.y-.760)
		if grasp and not eye.is_position_behind(point):
			var pixel := eye.unproject_position(point)
			if absf(pixel.y-thumb.y)<.02*screen.y: left = minf(left,pixel.x)
	if grasp:
		check(left>thumb.x+.012*screen.x,"The sleeve leaves the grasp visible from the chair")
	poses += 1
	return low

func reach(id: String, pose: String) -> void:
	var phone: Dictionary = desk._phones[id]
	preload("res://duty/view.gd").seat(eye)
	if pose in ["low","zoom"]:
		eye.position = Vector3((1.03 if pose=="zoom" else .50)*phone.side,1.04,.84)
		eye.fov = 28.5 if pose=="zoom" else 50.
	if pose not in ["seat","glance"]: eye.look_at(phone.handset.global_position)
	if pose=="glance": eye.rotation += Vector3(-.32,.34*phone.side,0.)
	if pose=="zoom": eye.rotation += Vector3(-.68,-.74*phone.side,0.)
	if pose=="dial": desk.dial_enter(eye,"")
	var low := INF
	for held in [true,false]:
		desk.sync({"receiver":id if held else "", "hands":true, "sway":.72})
		for frame in 42:
			if desk._dialer.focused: desk._dialer._process(1./60.)
			desk._process(1./60.)
			if phone.arm.visible and (frame%2==0 or frame==9):
				var grasp: bool = held and id=="red" and pose=="seat" and frame in [6,8,9,12,14]
				low = minf(low,clearance(phone.arm,grasp))
	if desk._dialer.focused: desk.dial_leave()
	print(id," / ",pose," / minimum desktop clearance %.2f mm" % [low*1000.])
	check(low>0. and low<INF,id+" clears desktop on "+pose+" reach")

func restore() -> void:
	preload("res://duty/view.gd").seat(eye)
	var red: Dictionary = desk._phones.red
	var beige: Dictionary = desk._phones.beige
	var state := {"director_memory":{}, "receiver":"", "hands":true, "sway":1.}
	desk.sync(state)
	state.receiver = "red"
	state.director_memory.visitor = true
	desk.sync(state)
	for i in 5: desk._process(1./60.)
	check(red.reach>.0 and red.reach<1. and red.lift==0.,"Changing a clue leaves the pickup in progress")
	for i in 31: desk._process(1./60.)
	check(red.lift==1. and red.arm.visible,"Call in progress before loading a different save")
	desk.sync({"director_memory":{}, "receiver":"beige", "hands":true})
	desk._process(1./60.)
	check(red.lift==0. and not red.arm.visible and red.clasp==0.,"No grip from the previous call")
	check(red.handset.transform==red.rest and red.cord.visible and not red.lead.visible,"Stowed set and cable after restore")
	check(not red.hull.disabled and red.hook.position==red.closed,"Returned receiver is solid and switch closed")
	check(beige.lift==1. and beige.arm.visible and beige.lead.visible,"Restore at the ear without repeating the pickup")
	for i in 36: desk._process(1./60.)
	desk.sync({"director_memory":{}, "hands":true})
	desk._process(1./60.)
	check(beige.lift==0. and beige.handset.transform==beige.rest and not beige.arm.visible,"Returning to title clears the grip")
	check(beige.cord.visible and not beige.lead.visible and not beige.hull.disabled,"Return cable and contact shape on the same frame")

func hands_hidden(id: String) -> void:
	var phone: Dictionary = desk._phones[id]
	eye.position = Vector3(.0,1.04,.81)
	eye.rotation = Vector3(-.62,.5,.0)
	eye.fov = 63.
	var low := INF
	for held in [true,false]:
		desk.sync({"receiver":id if held else "", "hands":false})
		for frame in 36:
			desk._process(1./60.)
			for sign_x in [-1.,1.]:
				var cup: Vector3 = phone.handset.to_global(phone.axis*Vector3(.098*sign_x,-.026,.0))
				if absf(cup.z)<.56: low=minf(low,cup.y-.810)
			var plug: Vector3 = phone.handset.to_global(phone.plug)
			if absf(plug.z)<.54: low=minf(low,plug.y-.772)
	check(low>=0. and low<INF,id+" clears desktop with hands hidden")

func silhouette(part: MeshInstance3D, material: String, bottom: bool) -> float:
	var edge := -INF if bottom else INF
	for index in part.mesh.get_surface_count():
		if part.mesh.surface_get_material(index).resource_name!=material: continue
		var points: PackedVector3Array = part.mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]
		for point in points:
			var height := eye.unproject_position(part.to_global(point)).y
			edge = maxf(edge,height) if bottom else minf(edge,height)
	return edge

func framing() -> void:
	# At the top of a breath the red ear cap used to graze the lit rim.
	root.size = preload("res://duty/view.gd").RESOLUTION
	preload("res://duty/view.gd").seat(eye)
	desk.sync({"director_memory":{},"receiver":"red","hands":true,"sway":1.})
	for i in 54: desk._process(1./60.)
	var metal := desk._fixture.lamp.find_child("Stationery",true,false) as MeshInstance3D
	var shade := silhouette(metal,"Reflector",true)
	var receiver := silhouette(desk._phones.red.handset,"RedLacquer",false)
	var gap := (receiver-shade)/root.get_visible_rect().size.y
	print("Rim to earpiece / %.2f percent of screen height" % [gap*100.])
	check(is_finite(gap) and gap>.006,"Held red line stays separate from the lamp in the opening view")
	desk.sync({"director_memory":{},"receiver":"beige","hands":true,"sway":1.})
	for i in 54: desk._process(1./60.)
	var glass := silhouette(desk._model.get_node("Computer"),"Terminal",true)
	receiver = silhouette(desk._phones.beige.handset,"IvoryResin",false)
	gap = (receiver-glass)/root.get_visible_rect().size.y
	print("Glass to earpiece / %.2f percent of screen height" % [gap*100.])
	check(is_finite(gap) and gap>.0,"Hold the local line clear of the monitor clock and incident stamp")

func run() -> void:
	root.add_child(eye)
	root.add_child(desk)
	desk.set_process(false)
	eye.make_current()
	preload("res://duty/view.gd").seat(eye)
	for id in ["beige","red"]:
		for fps in [24,40,60,120]:
			for hands in [true,false]:
				exercise(id,fps,hands)
	for id in ["beige","red"]:
		for pose in ["seat","aim","low"]:
			reach(id,pose)
	reach("beige","dial")
	root.size = Vector2i(1280,800)
	for id in ["beige","red"]:
		for pose in ["glance","zoom"]:
			reach(id,pose)
		hands_hidden(id)
	restore()
	framing()
	check(poses>200 and vertices.size()>200, "Both sleeves sampled across the work surface")
	print("Sleeves / ", poses, " poses with ", vertices.size(), " surface samples each")
	print("Handset fit / %d poses / %d checks / %d failures" % [samples, checks, failures])
	desk.queue_free()
	await process_frame
	quit(int(failures>0))
