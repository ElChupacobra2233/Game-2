extends "field_test.gd"
## Numerical clearance on the real grip mesh. Does not estimate the emotional
## effectiveness of the animation or replace visual checks of the moving cuff.
const Writer=preload("res://desk/pencil/writing.gd")
var rig:=Writer.new()
var pads:=PackedVector3Array()
var sampled:=0
var low:=INF
var high:=.0

func lower_palm() -> void:
	# Keep the lowest vertex in each 5.56 mm patch. The palm shader applies
	# a small radial squeeze at the pencil, reproduced here for contact.
	var mesh:Mesh=rig._hand.mesh
	var cells:={}
	for i in mesh.get_surface_count():
		var group:PackedVector3Array=mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for p in group:
			if p.y>.028: continue
			var key:=Vector2i(roundi(p.x*180.),roundi(p.z*180.))
			if not cells.has(key) or cells[key].y>p.y: cells[key]=p
	for p in cells.values(): pads.append(p)
	require(pads.size()>240,"Grip envelope includes fingers and palm")

func ground_height(candidate:Vector3) -> float:
	var p:=survey.to_local(candidate)
	var desk_height:float=survey.global_position.y
	var uv:=Vector2(.5+p.x/survey.width,.5+p.z/survey.depth)
	if Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv):
		desk_height+=survey.sheet_point(uv).y
	elif candidate.z>=.525:
		return .4
	var v:=Vector2(candidate.x-survey.LOG_ORIGIN.x,candidate.z-survey.LOG_ORIGIN.z).rotated(survey.LOG_TURN)
	if absf(v.x)<.110 and absf(v.y)<.1425: desk_height=maxf(desk_height,survey.LOG_ORIGIN.y+.014)
	var local:=survey.bus.to_local(candidate)
	if absf(local.x)<.037 and absf(local.z)<.0091:
		desk_height=maxf(desk_height,survey.bus.to_global(Vector3(local.x,.024,local.z)).y)
	return desk_height

func contact(mark:Vector2,touch:bool) -> void:
	var target:Vector3=survey.to_global(survey.point(mark))
	var support:=survey.grip(target,touch)
	if support.y>.0:
		target.y+=maxf(.0,support.y-(.011 if touch else .0))
		touch=false
	var angle:=support.x
	high=maxf(high,angle)
	rig.place(target,touch,true,angle)
	rig.advance(.0,true,0.,true)
	var transform:Transform3D=rig._hand.global_transform
	var shaft:=Vector3(.668,.716,.201).normalized()
	for p in pads:
		if touch:
			var bend:=1.-smoothstep(.032,.061,p.x)
			p-=(p-shaft*p.dot(shaft))*.032*bend
		var pos:=transform*p
		low=minf(low,pos.y-ground_height(pos))
		sampled+=1
	if touch:
		require(target.distance_to(rig._rig.get_node("Pencil").global_position)<.0001,"Pencil tip stays on "+str(mark))

func corners() -> void:
	var home:=Vector2.ZERO
	for resolution in [Vector2i(1280,720),Vector2i(1280,800),Vector2i(1024,768),Vector2i(1920,1080)]:
		root.size=resolution
		await process_frame
		view.advance(.01)
		for level in 5:
			var safe:=camera.get_viewport().get_visible_rect().grow(-9.)
			var fov:=camera.fov
			for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
				var screen:=view.project(uv)
				require(safe.has_point(screen) and screen.y>56.,"Corner %s at %s and %.2f ×"%[uv,resolution,view.zoom])
				require(view.locate(screen).distance_to(uv)<.001,"Mouse inverse at "+str(screen))
				drag(screen)
				require(view.project(uv).distance_to(screen)<.001,"Pointer cannot move the chart")
				require(camera.fov==fov,"No lens twitch")
				var pos:=survey.to_global(survey.point(uv))
				var board:=Vector2(pos.x-survey.LOG_ORIGIN.x,pos.z-survey.LOG_ORIGIN.z).rotated(survey.LOG_TURN)
				require(absf(board.x)>.112 or absf(board.y)>.145,"Paper corner clear of clipboard")
			home=view.cursor
			key(KEY_PLUS)
		for i in 4: key(KEY_MINUS)
	require(home.distance_to(Vector2.DOWN)<.001,"Reach complete index")

func run() -> void:
	setup_rig()
	root.add_child(view)
	desk.add_child(rig)
	view.enter(camera,survey,rig.place,items,false,prefs)
	await process_frame
	lower_palm()
	for touch in [false,true]:
		low=INF
		for y in 21:
			for x in 31:
				contact(Vector2(x/30.,y/20.),touch)
		print("Minimum palm clearance • ","drawing" if touch else "hover"," ",snappedf(low*1000.,.01)," mm")
		require(low>-.001,"No visible penetration over creases or clipboard")
	require(high<.5,"Wrist compensation remains below half a radian")
	await corners()
	view.leave()
	desk.queue_free()
	view.queue_free()
	await process_frame
	print("Survey reach • ",checks," assertions over ",sampled," palm samples, ",failures," failures.")
	quit(1 if failures else 0)
