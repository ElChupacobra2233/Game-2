extends "winding_test.gd"
## Check the static cable support against the original folded mesh, then
## exercise a handset across the paper during a dial and hang-up.

const Chart := preload("res://art/desk_map.gd")
var chart
var feed := preload("res://watch/instruments.gd").new()
var roof := Vector3.ZERO
var lane := Vector2.RIGHT
var bridged := 0

func paper_height(p: Vector3, red: bool) -> float:
	var stock := super.paper_height(p,red)
	if p.y>=roof.y+.014: return stock
	var d := Vector2(p.x-roof.x,p.z-roof.z)
	var a := maxf(.0,absf(d.dot(lane))-.041)
	var b := maxf(.0,absf(d.cross(lane))-.016)
	var stop := roof.y+(.0136 if red else .0099)-17.*(a*a+b*b)
	if stop>stock and stop>p.y: bridged += 1
	return maxf(stock,stop)

func inspect_grid() -> void:
	var stock := Wire.FOLDS.get_image()
	if stock.get_format()!=Image.FORMAT_RGB8:
		stock.convert(Image.FORMAT_RGB8)
	var source := stock.get_data()
	var minimum := INF
	var contact := 0.
	var red_gap := INF
	for pt in chart.vertices:
		var p: Vector3 = chart.to_global(pt)
		var height: float = Wire.folded_height(p)
		if p.z<.49:
			var uv := Vector2((p.x+.96)*400.-.5,(p.z+.04)*400.-.5)
			var k := 3*(int(uv.y)*400+int(uv.x))+2
			var i := k+1200
			var a := lerpf(source[k],source[k+3],uv.x-int(uv.x))
			var b := lerpf(source[i],source[i+3],uv.x-int(uv.x))
			var shadow := lerpf(a,b,uv.y-int(uv.y))*(.032/255.)
			var err := absf((p.y-.7602)-shadow)
			contact = maxf(contact,err)
		red_gap = minf(red_gap,height-p.y-.01232)
		# The centreline must clear the full turn in either direction.
		for axis in [Vector3.ZERO,Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
			var check: Vector3 = p+axis*.006
			var free := Wire.folded_height(check)-p.y-.0037
			var pad := sqrt(.00853*.00853-check.distance_squared_to(p))
			minimum = minf(minimum,free-pad)
	print("Mesh clearance %.2f mm, contact error %.2f mm"%[1000.*minf(red_gap,minimum),1000.*contact])
	verify(red_gap>.0 and minimum>.0,"Both spring diameters clear the source mesh")
	verify(contact<.002,"Shadow lies on paper")

# The hand, camera and plug remain motionless. Moving the miniature
# alone must invalidate both cached curves, even on a restored frame.
func frozen_pose(line: Wire, actor: Dictionary) -> void:
	var mat := line.material
	var feed_mat: ShaderMaterial = feed.lead.material
	var area: Vector2 = chart.bus_at
	var stored: Dictionary = JSON.parse_string(JSON.stringify({"bus":[area.x,area.y]}))
	var baseline: PackedVector2Array = mat.get_shader_parameter("winding").duplicate()
	var original: Vector3 = mat.get_shader_parameter("roof")
	for i in 2:
		chart.sync([],{} if i==0 else stored)
		line.stretch(mat.get_shader_parameter("plug"),coffee.rim,mat.get_shader_parameter("outlet"),mat.get_shader_parameter("left"),mat.get_shader_parameter("lift"))
		feed.hand(actor,true,"left")
		var updated: Vector3 = mat.get_shader_parameter("roof")
		var live: PackedVector2Array = mat.get_shader_parameter("winding")
		var diff := .0
		for j in live.size(): diff = maxf(diff,absf(live[j].x-baseline[j].x))
		verify(updated==feed_mat.get_shader_parameter("roof"),"Both camera layers track the same bus")
		if i==0:
			verify(updated.distance_to(original)>.08 and diff>.0001,"Motionless handset pays out over a changed map")
		else:
			verify(updated.is_equal_approx(original) and diff<.00002,"A restored mark recovers the previous coil")

func crossing(dial: bool, power: bool, seated: bool) -> void:
	var phone: Dictionary = desk._phones.beige
	var mat: ShaderMaterial = phone.lead.material
	var jack: Vector3 = mat.get_shader_parameter("jack")
	var mount: Basis = mat.get_shader_parameter("align")
	var pin: Vector3 = mat.get_shader_parameter("return_pin")
	var entry: Vector3 = mat.get_shader_parameter("entry")
	var points := PackedVector3Array()
	for i in 1024:
		points.append(jack+mount*(rest_wire(i,3)-entry))
	camera.position = View.EYE if seated else Vector3(.137,1.51,1.3)
	camera.fov = View.FOV if seated else 63.
	camera.look_at(Vector3(-.697,.815,-.055))
	var state := {"time":960.,"power":power,"hands":true,"receiver":"beige","context":{"seen":{}}}
	desk.sync(state)
	if dial: desk.dial_enter(camera,"")
	var lowest := INF
	var nearby := 0
	var draped := 0
	var bus_gap := INF
	var match_feed := true
	var mirrored := 0
	var first := bridged
	var body: Transform3D = chart.bus.global_transform.affine_inverse()
	var sheet: Transform3D = chart.global_transform.affine_inverse()
	for frame in range(1,76):
		if frame==37:
			if dial: desk.dial_leave()
			state.receiver = ""
			desk.sync(state)
		if desk._dialer.focused: desk._dialer._process(1./60.)
		desk._process(1./60.)
		if not phone.lead.visible: continue
		var plug: Vector3 = phone.handset.to_global(phone.plug)
		var outlet: Vector3 = mat.get_shader_parameter("outlet")
		var lift: float = mat.get_shader_parameter("lift")
		var knots: PackedVector2Array = mat.get_shader_parameter("winding")
		roof = mat.get_shader_parameter("roof")
		lane = mat.get_shader_parameter("lane")
		# Pose the second instrument with the exact same movement. Its
		# winding and contact strip must pick up the miniature independently.
		var size: Vector3 = phone.body.global_basis.get_scale().lerp(Vector3.ONE,lift)
		var pose: Transform3D = phone.handset.global_transform*Transform3D(phone.axis*Basis.from_scale(Vector3.ONE/size),Vector3.ZERO)
		var actor := {"writing":false,"phone_pose":pose,"global_transform":Transform3D.IDENTITY,"lift_phone":lift}
		feed.hand(actor,true,"left")
		if feed.active:
			mirrored += 1
			if not dial and not seated and frame==29:
				frozen_pose(phone.lead,actor)
			var tx: ShaderMaterial = feed.lead.material
			var shade: ShaderMaterial = feed.lead.shade.material_override
			match_feed = match_feed and tx.get_shader_parameter("roof")==roof and tx.get_shader_parameter("lane")==lane
			match_feed = match_feed and shade.get_shader_parameter("roof")==roof and shade.get_shader_parameter("lane")==lane
			var other: PackedVector2Array = tx.get_shader_parameter("winding")
			match_feed = match_feed and absf(knots[54].x-other[54].x)<.00018
		var slack := 1.-smoothstep(.34,1.96,plug.distance_to(jack))
		var radius := lerpf(.004,.0074,slack)*.785
		for i in 705:
			var t := unroll(float(i)/704.,knots)
			var u := clampf(t*1023.,.0,1023.)
			var index := mini(1022,int(u))
			var p := lead_position(t,points[index].lerp(points[index+1],u-index),plug-pin,false,plug,outlet,lift)
			if p.y>.831 or p.z<.042: continue
			var local := sheet*p
			var uv := Vector2(.5+local.x/chart.width,.5+local.z/chart.depth)
			if not Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv): continue
			var coil := smoothstep(.040,.072,t)*(1.-smoothstep(.861,.893,t))
			var outer := radius*coil+.00272
			var delta := ((body*p)-Vector3(0.,.0123,0.)).abs()-Vector3(.0386,.0125,.0134)
			bus_gap = minf(bus_gap,delta.max(Vector3.ZERO).length()-outer)
			if p.z>.522:
				if p.z<.563: draped += 1
				continue
			var actual: Vector3 = chart.to_global(chart.sheet_point(uv))
			var gap := p.y-actual.y-outer
			lowest = minf(lowest,gap)
			if gap<.007: nearby += 1
	feed.hand({"writing":false},false,"left")
	print("Atlas %d flat, %d draped, %d bridged, paper %.2f mm, bus %.2f mm"%[nearby,draped,bridged-first,1000.*lowest,1000.*bus_gap])
	verify(match_feed and mirrored>=35,"CAM 03 uses the same toy position and turn spacing")
	verify(nearby>500 and draped>100 and lowest>.0003,"Live rubber sweeps clear of the paper")
	verify(bus_gap>.0,"Cable clears the parked bus")
	verify(phone.cord.visible,"Receiver is back on its cradle")

func run() -> void:
	guide = preload("res://desk/lead_paths.png").get_image()
	camera = Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	desk = preload("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	coffee = desk._coffee
	chart = Chart.new()
	chart.layout()
	root.add_child(chart)
	chart.sync([],{})
	inspect_grid()
	feed.setup(desk,4,2)
	crossing(true,true,true)
	crossing(false,false,true)
	var field := {"bus":[.075,.54]}
	chart.sync([],field)
	var parked: Transform3D = chart.bus.global_transform
	crossing(true,true,true)
	crossing(false,false,true)
	chart.sync([],{})
	verify(chart.bus.global_transform!=parked,"Move the miniature back to the depot")
	chart.sync([],JSON.parse_string(JSON.stringify(field)))
	verify(chart.bus.global_transform.is_equal_approx(parked),"Restore the parked miniature")
	crossing(true,false,false)
	crossing(false,true,false)
	verify(bridged>0,"A moved bus physically changes the cable path")
	print("Fold checks: ",checks,", errors: ",errors)
	quit(int(errors!=0 or checks!=33))
