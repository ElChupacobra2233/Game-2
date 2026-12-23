extends "cup_test.gd"
## Measure the cable as actually drawn, including the steep drop over the
## front lip. The renderer remaps phase to distance along the same guide.
const Bend := preload("res://../tools/desk/skin_bend.gd")
const GRIP := .016
const JOINTS := preload("res://desk/skin_joints.gd")

# The points of the hand as grip.gdshader draws them, fingers opened as far as
# the turn of the handset asks. The push off the casting is left out: it
# lifts single pads by up to 11 mm, but no further than the handle's surface.
func posed(skin: MeshInstance3D, side: String) -> PackedVector3Array:
	var mat: ShaderMaterial = skin.get_surface_override_material(0)
	var hand := Bend.skin(skin.mesh,5)
	var loose: float = mat.get_shader_parameter("looseness")
	var slack: float = mat.get_shader_parameter("slack")
	var out := PackedVector3Array()
	for j in hand.points.size():
		var share: Vector4 = hand.shares[j]
		var digit := int(share.w+.5)
		var amount := maxf(loose+Bend.LATE[digit]*loose*(1.-loose),slack)
		var p := Bend.flex(hand.points[j]+hand.springs[j]*amount,share,-Bend.OPEN[digit]*amount,JOINTS.PIVOTS[side],JOINTS.HINGES[side])
		out.append(Bend.wrist(p,mat.get_shader_parameter("joint"),mat.get_shader_parameter("arm"),mat.get_shader_parameter("hem")))
	return out

func unroll(phase: float, knots: PackedVector2Array) -> float:
	var q := phase*float(knots.size()-1)
	var i := mini(int(q),knots.size()-2)
	var f := q-float(i)
	var a := knots[i]
	var b := knots[i+1]
	var dx := b.x-a.x
	var cubic := a.y+b.y-2.*dx
	var quad := dx-a.y-cubic
	return a.x+f*(a.y+f*(quad+cubic*f))

# The upper edge of the oak follows an 8 mm roundover. Include
# the 0.2 mm laminate on the top and front of the desk.
func oak_gap(p: Vector3, radius: float) -> float:
	var distance := Vector3(absf(p.x)-1.3172,p.y-.7522,absf(p.z)-.5172)
	return distance.max(Vector3.ZERO).length()-.008-radius

func probe(state: Dictionary, side: String, eye: Vector3, target: Vector3, label: String) -> void:
	camera.position = eye
	camera.look_at(target)
	var phone: Dictionary = desk._phones[side]
	var mat: ShaderMaterial = phone.lead.material
	var red := side=="red"
	var turns := 48 if red else 44
	var row := 0 if red else 3
	var jack: Vector3 = mat.get_shader_parameter("jack")
	var mount: Basis = mat.get_shader_parameter("align")
	var pin: Vector3 = mat.get_shader_parameter("return_pin")
	var entry: Vector3 = mat.get_shader_parameter("entry")
	var points := PackedVector3Array()
	for i in 1024:
		points.append(jack+mount*(rest_wire(i,row)-entry))
	state.receiver = side
	desk.sync(state)
	var ordered := true
	var exact := true
	var attached := true
	var straight := true
	var tight := INF
	var longest := .0
	var peak := .0
	var desk_gap := INF
	var grip_gap := INF
	var cup_gap := INF
	var face_gap := INF
	var mount_inverse := mount.inverse()
	var ticks := 0
	var retained := 0
	for frame in range(1,73):
		if frame==37:
			state.receiver = ""
			desk.sync(state)
		desk._process(1./60.)
		if not phone.lead.visible: continue
		ticks += 1
		var skin: MeshInstance3D = phone.arm._hand
		var bounds := skin.custom_aabb
		# The whole grip bounds include the travel of the fingers. They also
		# hold empty corners: a coil inside them is measured to the skin.
		var drawn := PackedVector3Array()
		var grip := skin.global_transform.affine_inverse()
		var plug: Vector3 = phone.handset.to_global(phone.plug)
		var outlet: Vector3 = mat.get_shader_parameter("outlet")
		var lift: float = mat.get_shader_parameter("lift")
		var winding: PackedVector2Array = mat.get_shader_parameter("winding")
		retained = maxi(retained,phone.lead._fixed_samples)
		# Between a socket and the first loop the rubber keeps its sides.
		var loops: Vector2 = mat.get_shader_parameter("loops")
		for end in 2: straight = straight and absf(unroll(loops[end],winding)-phone.lead.LOOPS[end])<.004
		if frame in [14,18,27,35,39,50]:
			# Reintegrate from the jack as tension grows and falls.
			var cached := winding.duplicate()
			phone.lead._fixed_length = -1.
			phone.lead._wind(plug,outlet,mat.get_shader_parameter("left"),lift)
			exact = exact and cached==mat.get_shader_parameter("winding")
		var slack := 1.-smoothstep(.34,1.96,plug.distance_to(jack))
		var radius := lerpf(.004,.00848 if red else .0074,slack)*(1. if red else .785)
		var last := -.001
		var prev := jack
		var turn := .0
		var start := .0
		for i in turns*16+1:
			var t := unroll(float(i)/(turns*16),winding)
			ordered = ordered and t>last
			last = t
			var u := clampf(t*1023.,.0,1023.)
			var index := mini(1022,int(u))
			var base := points[index].lerp(points[index+1],u-index)
			var p := lead_position(t,base,plug-pin,red,plug,outlet,lift)
			if i==0:
				attached = attached and p.distance_to(jack)<.00004
			elif i==turns*16:
				attached = attached and p.distance_to(plug)<.00004
			var coil := smoothstep(.040,.072,t)*(1.-smoothstep(.861,.893,t))
			var outer := radius*coil+(.00384 if red else .00272)
			# Enclose the full turn and the thickness of the rubber.
			desk_gap = minf(desk_gap,oak_gap(p,outer))
			cup_gap = minf(cup_gap,clearance(p,outer))
			if red and t>.035:
				var body := mount_inverse*(p-jack)+entry
				face_gap = minf(face_gap,red_plate_gap(body,outer))
			var local := grip*p
			var to_hand := local.distance_to(local.clamp(bounds.position,bounds.end))-outer
			if to_hand<GRIP:
				if drawn.is_empty(): drawn = posed(skin,side)
				to_hand = INF
				for v in drawn: to_hand = minf(to_hand,local.distance_squared_to(v))
				to_hand = sqrt(to_hand)-outer
			grip_gap = minf(grip_gap,to_hand)
			turn += p.distance_to(prev)
			prev = p
			if i%16==0:
				if start>=.113 and t<=.82:
					peak = maxf(peak,turn)
					if frame==35:
						tight = minf(tight,turn)
						longest = maxf(longest,turn)
				turn = .0
				start = t
	var name_ := side+" "+label
	print("%s %.2f–%.2f mm/turn, transient %.1f, desk %.2f, grip %.2f, ticks %d"%[name_,1000.*tight,1000.*longest,1000.*peak,1000.*desk_gap,1000.*grip_gap,ticks])
	verify(ticks>=35 and phone.cord.visible,name_+" full pickup and return")
	verify(ordered,name_+" winding advances all the way to the mouthpiece")
	verify(attached,name_+" both sockets anchored through travel")
	verify(exact,name_+" a complete reintegration gives the identical pitch")
	verify(straight,name_+" the bare ends do not turn with the winding")
	if red and label=="forward":
		verify(retained>phone.lead.STEPS*phone.lead.FIXED_SPAN,name_+" reuses more of the settled turns at the ear")
	verify(desk_gap>.0002,name_+" rubber clears the front lip")
	verify(cup_gap>.0,name_+" rubber clears the cup and handle")
	if red: verify(face_gap>.0,name_+" rubber clears the keys and casing")
	verify(grip_gap>GRIP,name_+" coil clears the grip")
	# A trip around the side pulls more line across the plate.
	var limit := .081 if label=="rear" else (.057 if label=="flank" else .046)
	verify(tight>.008 and tight<=longest and longest<limit,name_+" suspended turns share tension")
	verify(peak<limit*1.45,name_+" transient stretch under load")

func run() -> void:
	# A receiver is held at a place in the picture, and headless runs start with a square one.
	root.size = View.RESOLUTION
	guide = preload("res://desk/lead_paths.png").get_image()
	camera = Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	desk = preload("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	coffee = desk._coffee
	var state := {"time":960.,"power":true,"fan":false,"hands":true,"context":{"seen":{}}}
	desk.sync(state)
	for id in ["red","beige"]:
		var target := Vector3(.314,.827,.349) if id=="red" else Vector3(-.686,.815,-.078)
		camera.fov = View.FOV
		probe(state,id,View.EYE,View.EYE+Vector3.FORWARD.rotated(Vector3.RIGHT,View.TILT),"forward")
		probe(state,id,View.EYE,target,"aim")
		camera.fov = 63.
		probe(state,id,Vector3(0.,1.51,1.24),target,"stand")
		probe(state,id,Vector3(1.58,1.04,.19),target,"flank")
		probe(state,id,Vector3(1.58,1.04,-.74),target,"rear")
	print("Winding checks: ",checks,", errors: ",errors)
	quit(int(errors!=0 or checks!=106))
