extends "desk_test.gd"
## Offline input and geometry tests. The full host tests are in player/field.gd.
const View=preload("res://art/field_view.gd")
const CIDER:=Vector2(.537,.5)
const WEST:=Vector2(.334,.464)
const PINE:=Vector2(.64,.38)
var view:=View.new()
var items:={"markers":[]}
var prefs:={"guide":true,"hands":true,"sway":1.}
var writer_tip:=Vector3.ZERO
var down:=false
var writing:=false
var page:=""
var closed:=false

func new_pin(uv:Vector2) -> void:
	for pin in items.markers:
		if Vector2(pin[0],pin[1]).distance_to(uv)<.023:
			items.markers.erase(pin)
			survey.sync(items.markers,items.field)
			return
	if items.markers.size()<24: items.markers.append([uv.x,uv.y])
	survey.sync(items.markers,items.field)

func hand(tip:Vector3,contact:bool,active:bool) -> void:
	writer_tip=tip
	down=contact
	writing=active

func pointer(pos:Vector2,pressed:bool=true,button:int=MOUSE_BUTTON_LEFT) -> void:
	var event:=InputEventMouseButton.new()
	event.position=pos
	event.pressed=pressed
	event.button_index=button
	view.handle(event)
	view.advance(.0166667)

func click(pos:Vector2) -> void:
	pointer(pos)
	pointer(pos,false)

func key(id:int,pressed:bool=true) -> bool:
	var event:=InputEventKey.new()
	event.physical_keycode=id
	event.pressed=pressed
	var result:=view.handle(event)
	view.advance(.0166667)
	return result

func pad(id:int) -> void:
	var event:=InputEventJoypadButton.new()
	event.button_index=id
	event.pressed=true
	require(view.handle(event),"Handle pad button "+str(id))
	view.advance(.0166667)

func stick(axis:int,amount:float) -> void:
	var event:=InputEventJoypadMotion.new()
	event.axis=axis
	event.axis_value=amount
	require(view.handle(event),"Handle pad axis "+str(axis))
	view.advance(.0166667)

func drag(pos:Vector2) -> void:
	var event:=InputEventMouseMotion.new()
	event.position=pos
	event.relative=Vector2(5,3)
	view.handle(event)
	view.advance(.0166667)

func tick(seconds:float) -> void:
	for i in roundi(seconds*60.): view.advance(1./60.)

func guides() -> void:
	# A remapped interact key can be much longer than the default E.
	# Keep the rest of the buttons stationary on a live device change.
	for binding in [KEY_E,KEY_BRACKETRIGHT,KEY_PAGEDOWN,KEY_APOSTROPHE]:
		prefs.keys_map={"use":binding}
		view.enter(camera,survey,hand,{},false,prefs)
		var boxes:=view.hotspots.duplicate()
		require(boxes[0].end.x<186. and boxes[1].position.x>600.,"Room for the two times between tools")
		for is_pad in [false,true]:
			view.use_pad=is_pad
			for carrying in [false,true]:
				view.held=carrying
				var legends:=view._labels()
				for i in legends.size():
					var width:=view.Styles.BOLD.get_string_size(legends[i],HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
					require(width<=boxes[i].size.x-8.,"Unclipped label "+legends[i])
					require(view._hit_bar(boxes[i].get_center())==i,"Point to "+legends[i])
				require(view.hotspots==boxes,"All seven actions stay in place")
		view.held=false
		view.leave()
	prefs.erase("keys_map")

func projections() -> void:
	# Every known site and >1600 points on the folded sheet at each scale.
	for level in 3:
		for uv in [CIDER,PINE,WEST,Vector2(.506,.235),Vector2(.57,.754),Vector2(.355,.893)]:
			var mark:Vector2=uv
			require(view.locate(view.project(mark)).distance_to(mark)<.001,"Exact projection at "+str(uv))
		for j in 34:
			for i in 48:
				var uv:=Vector2((i+.47)/48.,(j+.53)/34.)
				var r:=view.locate(view.project(uv))
				require(r.distance_to(uv)<.002,"Pick folded site %s at %.1f × (got %s)"%[uv,view.zoom,r])
		pointer(view.project(CIDER),true,MOUSE_BUTTON_WHEEL_UP)
		pointer(view.project(CIDER),true,MOUSE_BUTTON_WHEEL_UP)
	require(is_equal_approx(view.zoom,1.6),"Clamp zoom")
	for i in 4: key(KEY_MINUS)
	require(is_equal_approx(view.zoom,1.),"Return to native projection")
	click(Vector2(-180,-310))
	require(items.markers.is_empty(),"Miss does not mark off the page")

func parked_marks() -> void:
	var saved:=items
	var sounds:=[]
	var record:=func(id:String): sounds.append(id)
	view.cue.connect(record)
	for level in [1.,1.6]:
		for site:Vector2 in [CIDER,PINE,Vector2(.506,.235),Vector2(.57,.754)]:
			items={"markers":[],"field":{"cursor":[.19,.34],"bus":[site.x,site.y],"zoom":level}}
			survey.sync([],items.field)
			view.enter(camera,survey,hand,items,false,prefs)
			var roof:=camera.unproject_position(survey.bus.to_global(Vector3(-.005,.024,0)))
			var hood:=camera.unproject_position(survey.bus.to_global(Vector3(.032,.014,0)))
			var ground:=view.project(site)
			require(view._bus_hit(roof) and view._bus_hit(hood),"Pick both heights of the casting")
			drag(roof)
			key(KEY_E)
			require(survey.marks==PackedVector2Array([site]),"Point at the roof and mark the wheels by key")
			click(hood)
			require(survey.marks.is_empty(),"Tap the hood to erase the same pin")
			sounds.clear()
			pointer(roof)
			drag(roof+Vector2.ONE)
			pointer(roof+Vector2.ONE,false)
			require(survey.marks==PackedVector2Array([site]) and survey.bus_at==site,"Small tap movement still marks under the bus")
			require(sounds==["wax"],"A roof tap only sounds the wax")
			click(ground)
			require(survey.marks.is_empty(),"Erase at road level")
			var road:=site+Vector2(0,.063)
			click(view.project(road))
			require(survey.marks.size()==1 and survey.marks[0].distance_to(road)<.002,"Uncovered road remains selectable")
			click(view.project(road))
			pointer(roof)
			view.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			pointer(roof,false)
			require(not view.held and not survey.carried and survey.marks.is_empty(),"Focus loss cancels a roof press")
			sounds.clear()
			pointer(roof)
			drag(roof+Vector2(15,0))
			pointer(roof,false)
			require(survey.marks.is_empty() and sounds==["click","bus_pin"],"Out-and-back drag sounds the axle once")
			pointer(roof)
			key(KEY_RIGHT)
			tick(.13)
			key(KEY_RIGHT,false)
			key(KEY_PLUS if level<1.5 else KEY_MINUS)
			var nudged:=survey.bus_at
			pointer(roof,false)
			require(nudged.x>site.x and survey.bus_at.distance_to(nudged)<.002,"Keep a keyboard nudge through zoom and mouse release")
			view.leave()
	view.cue.disconnect(record)
	items=saved
	survey.sync([])

func margin() -> void:
	var saved:=items
	items={"markers":[],"field":{"cursor":[.37,.008]}}
	view.enter(camera,survey,hand,items,false,prefs)
	key(KEY_UP)
	key(KEY_UP,false)
	require(writing and is_zero_approx(view.cursor.y),"Stop on the paper edge")
	key(KEY_UP)
	key(KEY_RIGHT)
	tick(.24)
	require(writing and view.cursor.x>.45,"Slide diagonally along upper margin")
	key(KEY_RIGHT,false)
	tick(.16)
	key(KEY_UP,false)
	require(not writing and not view.over_chart,"Rest beyond the top edge")
	key(KEY_UP)
	key(KEY_UP,false)
	require(not writing,"Outward nudge leaves the pencil resting")
	pad(JOY_BUTTON_A)
	require(writing and survey.marks==PackedVector2Array([view.cursor]),"Mark from the edge with a controller")
	key(KEY_ENTER)
	stick(JOY_AXIS_LEFT_X,1.)
	tick(1.4)
	stick(JOY_AXIS_LEFT_X,0.)
	require(not writing and view.cursor==Vector2.RIGHT,"Rest at the corner")
	key(KEY_E)
	require(writing and survey.marks==PackedVector2Array([Vector2.RIGHT]),"Mark the exact corner by key")
	view.leave()
	items=saved
	survey.sync([])

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture=") and DisplayServer.get_name()!="headless":
			frames=arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(frames)
	setup_rig()
	root.add_child(view)
	view.pin_at.connect(new_pin)
	view.request_page.connect(func(id:String): page=id)
	view.close_requested.connect(func(): closed=true)
	await physics_frame
	await physics_frame
	var pose:=camera.transform
	var fov:=camera.fov
	guides()
	parked_marks()
	margin()
	view.enter(camera,survey,hand,items,false,prefs)
	tick(.1)
	require(camera.global_position.is_equal_approx(view.EYE) and camera.fov==view.ANGLE,"Camera over survey")
	require(writing and not down and survey.bus_at==survey.DEFAULT_BUS,"Pencil and die-cast bus ready")
	await shot("field-native")
	projections()
	tick(7.)
	var hit:=view.project(CIDER)
	click(hit)
	require(items.markers.size()==1 and survey.marks.size()==1,"Physical click pins Cider")
	require(down and writing and survey.live.mesh!=null and survey.pencil.mesh==null,"Start the wax stroke exactly once")
	tick(.42)
	require(writer_tip.distance_to(survey.to_global(survey.point(CIDER)))>.029,"Hand moves with wax tip")
	await shot("field-writing")
	tick(.22)
	require(not down and survey.live.mesh==null and survey.pencil.mesh!=null,"Completed stroke replaces live edge")
	click(hit)
	require(items.markers.is_empty(),"Second click lifts corresponding wall pin")
	click(hit)
	key(KEY_M)
	require(view.held and survey.carried and not writing and survey.live.mesh==null,"Picking up bus interrupts hand, retaining circle")
	var start:=survey.bus_at
	key(KEY_RIGHT)
	tick(.15)
	key(KEY_RIGHT,false)
	key(KEY_ENTER)
	require(survey.bus_at.x>start.x and not survey.carried,"Move and set bus by keyboard")
	var pick:=view.project(survey.bus_at)-Vector2(0,15)
	pointer(pick)
	require(view.dragging and survey.carried,"Mouse picks bus by roof")
	var release:=view.project(PINE)-Vector2(0,15)
	drag(release)
	pointer(release,false)
	require(not survey.carried and survey.bus_at.distance_to(PINE)<.002,"Roof grab offset preserved")
	require(items.markers.size()==1,"Moving bus leaves tacks intact")
	var saved:=items.duplicate(true)
	for test in [[KEY_T,"text"],[KEY_Q,"crossings"],[KEY_SPACE,"map"]]:
		key(test[0])
		require(page==test[1],"Keyboard alternate "+test[1])
	require(not key(KEY_F5),"Quick save available to host")
	key(KEY_ESCAPE)
	require(closed,"Close requested by keyboard")
	view.leave()
	require(not writing and camera.transform.is_equal_approx(pose) and camera.fov==fov,"Return exact view, hand hidden")
	require(items==saved,"Leaving keeps saved model")
	survey.sync([])
	view.enter(camera,survey,hand,saved,true,prefs)
	items=saved
	survey.sync(items.markers,items.field)
	require(view.cursor.distance_to(PINE)<.002 and survey.bus_at.distance_to(PINE)<.002,"Restore bus and cursor")
	pad(JOY_BUTTON_X)
	stick(JOY_AXIS_LEFT_X,-.85)
	tick(.21)
	stick(JOY_AXIS_LEFT_X,0.)
	pad(JOY_BUTTON_A)
	require(survey.bus_at.x<PINE.x and not survey.carried,"Controller drops marker")
	stick(JOY_AXIS_LEFT_Y,.9)
	tick(.23)
	stick(JOY_AXIS_LEFT_Y,0.)
	pad(JOY_BUTTON_A)
	require(items.markers.size()==2 and down,"Pad draws second loop")
	stick(JOY_AXIS_RIGHT_Y,-1.)
	tick(.26)
	stick(JOY_AXIS_RIGHT_Y,0.)
	require(view.zoom>1.2,"Controller zoom")
	for test in [[JOY_BUTTON_Y,"text"],[JOY_BUTTON_DPAD_UP,"crossings"],[JOY_BUTTON_RIGHT_SHOULDER,"map"]]:
		page=""
		pad(test[0])
		require(page==test[1],"Controller alternate "+test[1])
	closed=false
	pad(JOY_BUTTON_B)
	require(closed,"Controller closes while drawing")
	view.leave()
	require(survey.live.mesh==null and survey.marks.size()==2,"Interrupted mark survives")
	prefs.hands=false
	prefs.sway=0.
	view.enter(camera,survey,hand,items,true,prefs)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_A)
	require(items.markers.size()==2 and not writing and not down and survey.live.mesh==null,"Instant, hand-free marks")
	prefs.keys_map={"use":KEY_J}
	require(not key(KEY_E) and items.markers.size()==2,"Retire the unbound interact key")
	require(key(KEY_J) and items.markers.size()==1,"Mark with the rebound key")
	require(key(KEY_J,false) and items.markers.size()==1,"Key release cannot draw twice")
	prefs.erase("keys_map")
	view.leave()
	view.enter(camera,survey,hand,{"field":{"zoom":"bad","cursor":null,"bus":[NAN,5.]}},false,prefs)
	require(view.cursor==view.NEUTRAL and survey.bus_at==survey.DEFAULT_BUS and view.zoom==1.,"Legacy and malformed state defaults")
	view.leave()
	view.queue_free()
	desk.queue_free()
	await process_frame
	print("Survey viewer • ",checks," checks, ",failures," failures.")
	quit(1 if failures else 0)
