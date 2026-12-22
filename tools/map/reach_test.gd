extends "field_test.gd"
## Numerical clearance on the real grip mesh. Does not estimate the emotional
## effectiveness of the animation or replace visual checks of the moving cuff.
const Writer=preload("res://desk/pencil/writing.gd")
var rig:=Writer.new()
var pads:=PackedVector3Array()
var sampled:=0
var support_gap:=INF
var heel_gap:=INF
var pad_gap:=INF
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
	# Sample the lowest resting pose on each crease as well as the stroke.
	# No motion means the tip has returned to its settled elevation.
	view.last_surface=Vector3.INF
	var target:Vector3=view._approach(survey.to_global(survey.point(mark)),touch,.01667)
	var support:=survey.grip(target,touch)
	if support.y>.0:
		target.y+=maxf(.0,support.y-(.011 if touch else .0))
		touch=false
	var angle:=support.x
	high=maxf(high,angle)
	rig.place(Vector3.ZERO,false,false)
	rig.place(target,touch,true,angle)
	rig.advance(.0,true,0.)
	sample_pads()
	if touch:
		require(target.distance_to(rig._rig.get_node("Pencil").global_position)<.0001,"Pencil tip stays on "+str(mark))

func sample_pads() -> void:
	var transform:Transform3D=rig._hand.global_transform
	support_gap=INF
	heel_gap=INF
	pad_gap=INF
	var shaft:=Vector3(.727,.647,.227).normalized()
	for p in pads:
		if rig._pressure>.0:
			var bend:=1.-smoothstep(.032,.061,p.x)
			p-=(p-shaft*p.dot(shaft))*.032*bend*rig._pressure
		var pos:=transform*p
		var gap:=pos.y-ground_height(pos)
		low=minf(low,gap)
		support_gap=minf(support_gap,gap)
		if p.x>.095: heel_gap=minf(heel_gap,gap)
		if p.x<.075: pad_gap=minf(pad_gap,gap)
		sampled+=1

func place_pen(tip:Vector3,touch:bool,active:bool,slope:=.0) -> Vector3:
	rig.place(tip,touch,active,slope)
	rig.advance(.0,true,1.)
	return rig.global_position if active else tip

func write_and_hold(rate:int) -> void:
	var dt:=1./rate
	rig.place(Vector3.ZERO,false,false)
	view.enter(camera,survey,place_pen,items,false,prefs)
	var screen:=view.project(CIDER)
	click(screen)
	var end:=survey.stroke_end(view.cursor)
	var frames_down:=0
	var min_hover:=INF
	var max_hover:=.0
	var steepest_rise:=.0
	var previous:=.0
	for i in range(5*rate):
		rig.advance(dt,true,1.)
		view.advance(dt)
		var point:Vector3=rig._rig.get_node("Pencil").global_position
		var shadow:Vector3=survey.paper.get_shader_parameter("hand_tip")
		require(shadow.distance_to(point)<.00004,"Contact shadow follows the point and its breathing arc")
		if rig._down:
			frames_down+=1
			var n:=clampi(roundi(view.stroke_time/view.DRAW_TIME*survey.SEGMENTS),1,survey.SEGMENTS)
			if view.stroke_at==view.INVALID: n=survey.SEGMENTS
			var wax:=survey.to_global(survey._sample(view.cursor,n,.0,survey.radius_limit(view.cursor)))
			require(wax.distance_to(point)<.00005,"Live nib in the wax at "+str(rate)+" fps")
		else:
			var rise:=point.y-end.y
			require(absf(point.x-end.x)<.00004 and absf(point.z-end.z)<.00004,"Release at the end of the circle")
			steepest_rise=maxf(steepest_rise,absf(previous-rise)/dt)
			previous=rise
			if i>rate:
				min_hover=minf(min_hover,rise)
				max_hover=maxf(max_hover,rise)
	sample_pads()
	print("At Cider %d Hz: support %.2f, heel %.2f, fingers %.2f mm"%[rate,support_gap*1000.,heel_gap*1000.,pad_gap*1000.])
	# The heel carries the hand. Here the fingers hang over the gutter of a fold.
	require(support_gap>.0 and pad_gap<.0046 and heel_gap<.003,"Weight on the hand after releasing the stroke")
	require(frames_down>rate*.36,"A continuous stroke")
	require(min_hover>.0013 and max_hover<.0024,"Rest 1.3–2.4 mm above the wax")
	require(steepest_rise<.094,"No jumping off the paper")
	drag(view.project(PINE))
	require(view.pen_lift>view.IDLE_LIFT,"Moving to another fold raises the point")
	click(screen)
	key(KEY_M)
	require(not survey.paper.get_shader_parameter("hand_active"),"Bus pickup clears the hand shadow")
	view.leave()
	print("Pencil at %d fps • %d contact frames • rest %.2f–%.2f mm • peak rise %.1f mm/s"%[rate,frames_down,min_hover*1000.,max_hover*1000.,steepest_rise*1000.])

func across_minibus(rate:int) -> void:
	# A parked marker can still be in the way of a different circle. The
	# low edge of the new grip must also clear the hood while travelling.
	var dt:=1./rate
	low=INF
	items.field.bus=[CIDER.x,CIDER.y]
	items.markers.clear()
	survey.sync(items.markers,items.field)
	view.enter(camera,survey,place_pen,items,false,prefs)
	for i in 53:
		view._move(Vector2(.36+i/150.,CIDER.y-.0825))
		rig.advance(dt,true,.72)
		view.advance(dt)
		sample_pads()
	# Draw next to the marker, then circle the spot directly beneath it.
	for site in [PINE,CIDER]:
		var lifted:=false
		var touched:=false
		view._move(site)
		view._mark()
		for i in ceili(rate*.66):
			rig.advance(dt,true,.72)
			view.advance(dt)
			sample_pads()
			if view.stroke_at!=view.INVALID:
				if rig._down: touched=true
				else: lifted=true
		require(lifted and touched,"Clear Bus 7 and resume at %s at %d fps"%[site,rate])
	require(low>-.001,"Fingers clear the marker roof and hood")
	print("Bus clearance at %d fps • %.2f mm"%[rate,low*1000.])
	view.leave()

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
	require(view.FULL_LIFT==Writer.HOVER,"Rig and survey air gap agree")
	lower_palm()
	for touch in [false,true]:
		low=INF
		for y in 21:
			for x in 31:
				contact(Vector2(x/30.,y/20.),touch)
		print("Minimum palm clearance • ","drawing" if touch else "hover"," ",snappedf(low*1000.,.01)," mm")
		require(low>.0,"No visible penetration over creases or clipboard")
	require(high<.5,"Wrist compensation remains below half a radian")
	await corners()
	view.leave()
	view.pin_at.connect(new_pin)
	for rate in [20,60,144]: write_and_hold(rate)
	for rate in [20,60,144]: across_minibus(rate)
	desk.queue_free()
	view.queue_free()
	await process_frame
	print("Survey reach • ",checks," assertions over ",sampled," palm samples, ",failures," failures.")
	quit(1 if failures else 0)
