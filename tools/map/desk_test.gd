extends SceneTree
## Place the relief sheet in a neutral rig at the production camera pose.
const Traced := preload("res://../tools/station/traced.gd")
const DeskMap=preload("res://art/desk_map.gd")
const LANDMARKS := [[.506,.235],[.537,.50],[.57,.754],[.64,.38]]
# Ink extents of the principal lettering, in office index dots. These are
# printed glyphs, so road and bridge symbols can sit outside these boxes.
const PLATE_LABELS:={
	"DAM":Rect2(1482,351,72,39),
	"RIDGE CUT":Rect2(1782,362,365,62),
	"BELLWETHER":Rect2(49,632,636,76),
	"SCHOOL":Rect2(249,888,187,49),
	"FIRE NO. 2":Rect2(1148,657,225,50),
	"RAIL XING":Rect2(1207,834,177,50),
	"PACKING CO.":Rect2(908,1195,337,52),
	"EXCHANGE":Rect2(1253,1255,209,41),
	"CIDER BRIDGE":Rect2(1443,1061,322,58),
	"QUARRY BRIDGE":Rect2(1534,1410,328,60),
	"Catwalk":Rect2(1508,705,137,38),
	"PINE REST":Rect2(1826,638,225,56),
	"GRANGE":Rect2(2098,933,138,43),
	"SHELTER":Rect2(2200,815,148,47),
	"FIR BEND":Rect2(2042,1753,203,65),
}
var checks:=0
var failures:=0
var frames:=""
var camera:=Camera3D.new()
var desk:=Node3D.new()
var survey:=DeskMap.new()

func _init() -> void:
	run.call_deferred()

func require(ok:bool,desc:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",desc)

func setup_rig() -> void:
	root.size=Vector2i(1672,941)
	root.add_child(desk)
	var table:=MeshInstance3D.new()
	var surface:=BoxMesh.new()
	surface.size=Vector3(2.65,.045,1.05)
	var matte:=StandardMaterial3D.new()
	matte.albedo_color=Color("674329")
	matte.roughness=.69
	table.mesh=surface
	table.material_override=matte
	table.position.y=.7377
	desk.add_child(table)
	desk.add_child(camera)
	camera.position=Vector3(0,1.015,1.085)
	camera.rotation.x=-.061
	camera.fov=44.5
	camera.near=.012
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("0e171c")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e2ebff")
	env.ambient_light_energy=.25
	camera.environment=env
	var lamp:=OmniLight3D.new()
	lamp.light_color=Color("ffd091")
	lamp.position=Vector3(.31,1.37,.08)
	lamp.light_energy=.55
	lamp.omni_range=2.2
	lamp.shadow_enabled=true
	lamp.shadow_bias=.035
	lamp.shadow_normal_bias=.45
	desk.add_child(lamp)
	survey.layout()
	desk.add_child(survey)

func shot(id:String) -> void:
	if frames.is_empty(): return
	await process_frame
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	var pic:=root.get_texture().get_image()
	require(pic!=null and pic.save_png(frames.path_join(id+".png"))==OK,"Save "+id)

func inspect_sheet() -> void:
	var minimum:=1.
	var maximum:=-1.
	var top_hits:=0
	for v in survey.vertices:
		var world:=survey.to_global(v)
		if world.z<=.525:
			minimum=minf(minimum,world.y-.7602)
			var near_keys:=Vector2(world.x-survey.KEY_ORIGIN.x,world.z-survey.KEY_ORIGIN.z).rotated(survey.KEY_TURN).abs()
			var near_board:=Vector2(world.x-survey.LOG_ORIGIN.x,world.z-survey.LOG_ORIGIN.z).rotated(survey.LOG_TURN).abs()
			if (near_keys.x<=survey.KEY_HALF.x and near_keys.y<=survey.KEY_HALF.y) or (near_board.x<=.11 and near_board.y<=.1425):
				require(world.y-.7602<.001,"Paper held flat under another object")
			maximum=maxf(maximum,world.y-.7602)
		else: top_hits+=1
	require(minimum>0,"Above desk, clearance "+str(minimum))
	require(maximum>.019 and maximum<.043,"Raised central crease")
	require(top_hits>120,"Front edge drapes over lip")
	require(survey.to_global(survey.sheet_point(Vector2(.2,1))).y<.759,"Left fold falls over lip")
	var arrays:=survey.trim.mesh.surface_get_arrays(0)
	var edge:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	# SurfaceTool reuses the first vertex pair to close the final two faces.
	var segments:=2*(survey.COLUMNS+survey.ROWS)
	require(edge.size()==segments*2 and indices.size()==segments*6 and indices[-1]==1 and indices[-3]==0,"Closed paper edge")
	var desk_gauge:=0.
	var hanging_gauge:=0.
	var flat_count:=0
	var hanging_count:=0
	for i in range(0,edge.size(),2):
		var gauge_mm:=edge[i].distance_to(edge[i+1])*1000.
		var world:=survey.to_global(edge[i])
		if world.y<.746:
			hanging_gauge+=gauge_mm
			hanging_count+=1
		elif world.z<.49:
			desk_gauge+=gauge_mm
			flat_count+=1
	require(hanging_count>25 and flat_count>150,"Sample the supported and hanging edges")
	var stock:=desk_gauge/maxi(1,flat_count)
	var worn:=hanging_gauge/maxi(1,hanging_count)
	require(stock>.22 and stock<.30 and worn>.10 and worn<stock*.80,"Thin the exposed edge on the free fold")
	print("Paper thickness • %.2f mm on table • %.2f mm below lip" % [stock,worn])
	for index_uv in [Vector2.ZERO,Vector2.ONE,Vector2(.537,.5),Vector2(.506,.235),Vector2(.57,.754)]:
		var expected:Vector2=(Vector2(1400,325)+index_uv*Vector2(3000,2000))/Vector2(4500,3000)
		require(survey.point(index_uv).is_equal_approx(survey.sheet_point(expected)),"Chart registration at "+str(index_uv))
	var space:=desk.get_world_3d().direct_space_state
	for j in 8:
		for i in 12:
			var uv:=Vector2((i+.47)/12.,(j+.52)/8.)
			var target:=survey.to_global(survey.sheet_point(uv))
			var ray_axis:=Vector3(0.,1.,.85 if target.z>.525 else 0.)
			var query:=PhysicsRayQueryParameters3D.create(target+ray_axis*.1,target-ray_axis*.1)
			var hit:=space.intersect_ray(query)
			require(not hit.is_empty() and hit.collider.get_meta("action","")=="atlas" and hit.position.distance_to(target)<.00025,"Hit survey at "+str(uv))
	for uv in [Vector2(.5,.5),Vector2(.81,.51),Vector2(.6,.86)]:
		var target:=survey.to_global(survey.point(uv))
		var ray:=PhysicsRayQueryParameters3D.create(camera.position,target+(target-camera.position)*.04)
		var hit:=space.intersect_ray(ray)
		require(not hit.is_empty() and hit.collider==survey.body,"Reach field map from the desk")
	var print_rect:=Rect2()
	var first:=true
	for vertex in survey.vertices:
		var projected:=camera.unproject_position(survey.to_global(vertex))
		if first:
			print_rect=Rect2(projected,Vector2.ZERO)
			first=false
		print_rect=print_rect.expand(projected)
	print("Desk projection ",print_rect," / tabletop range ",snappedf(minimum,.0001)," to ",snappedf(maximum,.0001)," m")

func inspect_print(strokes:PackedVector3Array) -> void:
	# Use the production wax geometry for all four index presets. Free
	# pencil positions are intentionally allowed to cross any lettering.
	var dots:=PackedVector2Array()
	for p in strokes:
		var uv:=Vector2(.5+p.x/survey.width,.5+p.z/survey.depth)
		dots.append(uv*survey.FIELD_DOTS-survey.INDEX_DOTS.position)
	var stock:Image=survey.STOCK.get_image()
	if stock.is_compressed(): stock.decompress()
	var reduction:=Vector2(stock.get_size())/survey.FIELD_DOTS
	for label in PLATE_LABELS:
		var printed:Rect2=PLATE_LABELS[label]
		var bounds:=printed.grow(4.)
		var clean:=true
		for dot in dots:
			if bounds.has_point(dot):
				clean=false
				break
		require(clean,"Clear wax around "+label)
		# Confirm the shipped print still has dark type and pale knockouts
		# in the expected place, even across folds and the reservoir wash.
		var origin:=(printed.position+survey.INDEX_DOTS.position)*reduction
		var size:=Vector2i(printed.size*reduction)
		var dark:=0
		var light:=0
		for y in size.y:
			for x in size.x:
				var level:=stock.get_pixel(int(origin.x)+x,int(origin.y)+y).get_luminance()
				if level<.33: dark+=1
				if level>.59: light+=1
		require(dark>size.x*size.y*.14 and light>size.x*size.y*.31,"Letter contrast for "+label)

func inspect_wax() -> void:
	# Sample the real mesh edges between vertices. Checking just the drawn
	# points cannot detect a chord dipping through a fold between them.
	var pins:=LANDMARKS.duplicate(true)
	pins.append_array([[.0,1.],[.333,.0],[.401,.535],[.657,.574],[.923,.878]])
	survey.sync(pins)
	var data:=survey.pencil.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var chart:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var index:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	require(chart.size()==vertices.size(),"Each wax vertex registered to the survey")
	if chart.size()!=vertices.size(): return
	var least:=INF
	var air:=-INF
	var shoulder:=-INF
	var samples:=0
	for i in range(0,index.size(),3):
		for j in 3:
			var a:=index[i+j]
			var b:=index[i+(j+1)%3]
			var uv:=(chart[a]+chart[b])*.5
			var mark:=(vertices[a]+vertices[b])*.5
			var delta:=Vector2(1./survey.COLUMNS,1./survey.ROWS)*.01
			var stock:=survey.sheet_point(uv)
			var across:=survey.sheet_point(uv+Vector2(delta.x,.0))-stock
			var down:=survey.sheet_point(uv+Vector2(.0,delta.y))-stock
			var gap:=(mark-stock).dot(down.cross(across).normalized())
			least=minf(least,gap)
			air=maxf(air,gap)
			if a%3!=1 and b%3!=1: shoulder=maxf(shoulder,gap)
			samples+=1
	require(least>.00002 and shoulder<.0005 and air<.00075,"Tight wax contact with no clipped edges")
	print("Wax • %d edge samples • %.3f–%.3f mm above the folded stock • shoulders %.3f mm"%[samples,least*1000.,air*1000.,shoulder*1000.])
	var peak:=Vector2(.401,.535)
	var tip:=survey.stroke(peak,.5)
	var ink:=survey.live.mesh.surface_get_arrays(0)
	var line:PackedVector3Array=ink[Mesh.ARRAY_VERTEX]
	require(tip.distance_to(survey.to_global(line[-2]))<.00002,"Nib travels through the centre of the active ribbon")
	survey.shadow(true,tip)
	for layer in [survey.live,survey.pencil]:
		var wax:ShaderMaterial=layer.material_override
		require(wax.get_shader_parameter("hand_active") and wax.get_shader_parameter("hand_tip")==tip,"Writing hand shades live and finished marks")
	survey.shadow(false)
	require(not survey.ink.get_shader_parameter("hand_active"),"Removing the hand releases the wax shadow")
	survey.finish_stroke()
	survey.sync([])

func markings() -> void:
	var pins:=LANDMARKS.duplicate(true)
	survey.sync(pins)
	require(survey.marks.size()==4 and survey.pencil.visible,"Draw four indexed marks")
	var lines:Mesh=survey.pencil.mesh
	var strokes:PackedVector3Array=lines.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	inspect_print(strokes)
	var per_mark:=strokes.size()/pins.size()
	for i in pins.size():
		var target:=survey.point(Vector2(pins[i][0],pins[i][1]))
		var center:=Vector3.ZERO
		for j in per_mark:
			center+=strokes[i*per_mark+j]
		center/=per_mark
		require(center.distance_to(target)<.005,"Ink encloses landmark "+str(i))
	survey.sync(pins)
	require(lines==survey.pencil.mesh,"No rebuild with unchanged coordinates")
	pins[3][0]+=.02
	survey.sync(pins)
	require(lines!=survey.pencil.mesh and survey.marks[3].x>.65,"Respond to moved pin")
	for j in range(4,24):
		pins.append([j/24.,j/24.])
	survey.sync(pins)
	require(survey.marks.size()==24,"Full marker tin")
	survey.sync([])
	require(survey.marks.is_empty() and not survey.pencil.visible,"Lift markers")
	survey.sync(LANDMARKS)

func blocker(at:Vector3,extent:Vector3,yaw:float,id:String) -> void:
	var body:=StaticBody3D.new()
	body.position=at
	body.rotation.y=yaw
	body.set_meta("action",id)
	var box:=BoxShape3D.new()
	box.size=extent
	var collider:=CollisionShape3D.new()
	collider.shape=box
	body.add_child(collider)
	desk.add_child(body)

func dispatcher_checks() -> void:
	# The player's real ray is a different length from the rig's short probes.
	# Check it from both normal postures with neighbouring equipment present.
	var actor:=preload("res://dispatcher.gd").new()
	desk.add_child(actor)
	actor.set_physics_process(false)
	blocker(Vector3(0,.38,0),Vector3(2.65,.76,1.05),0,"")
	blocker(survey.KEY_ORIGIN,Vector3(survey.KEY_HALF.x*2.,.036,survey.KEY_HALF.y*2.),survey.KEY_TURN,"crt")
	blocker(survey.LOG_ORIGIN+Vector3.UP*.007,Vector3(.22,.014,.285),survey.LOG_TURN,"notes")
	await physics_frame
	await physics_frame
	for eye in [Vector3(0,1.015,1.085),Vector3(0,1.51,1.24)]:
		actor.camera.global_position=eye
		for sample in LANDMARKS:
			var uv:=Vector2(sample[0],sample[1])
			actor.camera.look_at(survey.to_global(survey.point(uv)))
			var found:=actor.ray_target()
			require(found=="atlas","Reach %s from %s, got '%s'" % [uv,eye,found])
		for sample in [["crt",survey.KEY_ORIGIN+Vector3.UP*.018],["notes",survey.LOG_ORIGIN+Vector3.UP*.014]]:
			actor.camera.look_at(sample[1])
			require(actor.ray_target()==sample[0],"Keep %s accessible at %s" % [sample[0],eye])

func under_bus(local:Vector3) -> float:
	var toe:Vector3=survey.bus.transform*local
	var uv:=Vector2(.5+toe.x/survey.width,.5+toe.z/survey.depth)
	return toe.y-survey.sheet_point(uv).y

func inspect_loading() -> void:
	# Include each emergency approach and the tight pleat near the reservoir.
	var sites:=[survey.DEFAULT_BUS,Vector2(.537,.5),Vector2(.506,.235),Vector2(.57,.754),Vector2(.3272,.094)]
	for y in 17:
		for x in 22:
			sites.append(survey.BUS_LIMITS.position+survey.BUS_LIMITS.size*Vector2(x/21.,y/16.))
	var least:=INF
	var air:=.0
	for site in sites:
		survey.place_bus(site)
		var under:=INF
		for x in range(-36,31,4):
			for z in [-6,0,6]:
				under=minf(under,under_bus(Vector3(x,.0,z)*.001+Vector3.UP*.0031))
		require(under>.0,"3.1 mm chassis clears the folded print at "+str(site))
		least=minf(least,under)
		var highest:=-INF
		var lowest:=INF
		for axle:float in [-.022,.0293]:
			for rim:float in [-.0087,.0087]:
				var wheel:=INF
				# Rounded footprint of a 4.38 mm tyre across the axle.
				for dx:float in [-.001,.0,.001]:
					for dz:float in [-.001,.0,.001]:
						var y:=.00431-sqrt(.00438*.00438-dx*dx)
						wheel=minf(wheel,under_bus(Vector3(axle+dx,y,rim+dz)))
				highest=maxf(highest,wheel)
				lowest=minf(lowest,wheel)
		require(lowest>-.0005 and lowest<.0004,"The bus rests against the print at "+str(site))
		require(highest<.0021,"The remote axle can bridge a short pleat at "+str(site))
		if site in [survey.DEFAULT_BUS,Vector2(.537,.5),Vector2(.506,.235),Vector2(.57,.754)]:
			require(highest<.00032,"All tyres touch the incident route at "+str(site))
		air=maxf(air,highest)
	survey.place_bus(survey.DEFAULT_BUS)
	print("Bus 7 • %d placements • chassis clearance %.2f mm • peak wheel gap %.2f mm"%[sites.size(),least*1000.,air*1000.])

func inspect_casting() -> void:
	var model:MeshInstance3D=survey.bus.get_node("Stationery")
	require(get_first_node_in_group(&"desk_bus")==survey.bus,"Receiver lead can find the movable casting")
	var size:=model.get_aabb().size
	require(size.x>.075 and size.x<.078 and size.y>.024 and size.y<.026 and size.z>.022 and size.z<.028,"Die-cast marker dimensions")
	var layers:=[]
	for surface in survey.paint:
		var trim:int=surface.get_shader_parameter("trim")
		layers.append(trim)
		if trim==4:
			var paint:Texture2D=surface.get_shader_parameter("transfer")
			require(paint.get_size()==Vector2(1024,512) and paint.get_image().has_mipmaps(),"Legible district markings")
	layers.sort()
	require(layers==[0,1,2,3,4],"Yellow enamel, tyres, metal, lights and transfers")
	var rag:Texture2D=survey.paper.get_shader_parameter("rag")
	require(rag.get_size()==Vector2(512,512) and rag.get_image().has_mipmaps(),"Paper fibre relief")
	require(rag==survey.pencil.material_override.get_shader_parameter("rag"),"Wax follows the same grain")
	require(Traced.takes(survey.paper),"Paper takes the light of the room")
	for layer in survey.paint: require(Traced.takes(layer),"Bus takes the light of the room")
	var fall:Vector2=survey.paper.get_shader_parameter("fall")
	require(fall.is_finite() and fall.x<0.,"Shadow falls away from the lamp")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture=") and DisplayServer.get_name()!="headless":
			frames=arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(frames)
	setup_rig()
	await physics_frame
	await physics_frame
	inspect_sheet()
	inspect_casting()
	inspect_loading()
	inspect_wax()
	await shot("survey-hero")
	camera.position=Vector3(-.285,1.344,.925)
	camera.look_at(survey.position)
	await shot("survey-near")
	markings()
	await shot("survey-marks")
	camera.position=Vector3(-.42,1.53,.43)
	camera.look_at(survey.position)
	await shot("survey-overhead")
	await dispatcher_checks()
	desk.queue_free()
	await process_frame
	print("Field map • ",checks," checks, ",failures," failures.")
	quit(1 if failures else 0)
