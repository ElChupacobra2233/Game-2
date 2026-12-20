extends "play.gd"
## Enter through the desk, check the source at the wall, then restore at the
## chair. All positions, views and flags are consequences of player inputs.
const TARGETS:={
	"Ridge":Vector2(.506,.235), "Pine":Vector2(.64,.381),
	"Quarry":Vector2(.57,.754), "Cider":Vector2(.537,.50)
}

var live:bool="--live" in OS.get_cmdline_user_args()
var standing:bool="--standing" in OS.get_cmdline_user_args()
var forecast:bool="--forecast" in OS.get_cmdline_user_args()
var flat:bool="--flat" in OS.get_cmdline_user_args()
var brief:bool="--art" in OS.get_cmdline_user_args()

func default_controls() -> bool: return not flat

func aim_field(area:String) -> bool:
	var field=game.papers.survey
	var target:Vector3=field.to_global(field.point(TARGETS[area]))
	await glance(target-game.player.camera.global_position)
	return check(game.player.target=="atlas","Aim at "+area+" on the folded survey")

func reconcile(places:Array) -> bool:
	await frames(4)
	var markers:Array=game.items.markers
	var survey=game.papers.survey
	if not check(markers.size()==places.size(),"Pin count on the chart"): return false
	if not check(survey.marks.size()==places.size(),"Matching marks on field survey"): return false
	if not check(game.station._pinboard.get_child_count()==places.size(),"Matching tacks on the wall"): return false
	for i in places.size():
		var uv:=Vector2(markers[i][0],markers[i][1])
		check(uv.distance_to(TARGETS[places[i]])<.015,"Correct location "+places[i])
		check(survey.marks[i].is_equal_approx(uv),"Desk mark tracks "+places[i])
		var thumbtack:Vector3=game.station._pinboard.get_child(i).position
		var spot:=Vector2(.5+thumbtack.x/2.37,.5-thumbtack.y/1.58)
		check(spot.is_equal_approx(uv),"Wall tack tracks "+places[i])
	var expected:String=places[-1] if places.size() else "none"
	return check(game.shift.state.pin==expected,"Most recent mark is "+expected)

func steer_field(point:Vector2) -> bool:
	var view=game.field_view
	for i in 240:
		var delta:Vector2=point-view.cursor
		if delta.length()<.002: break
		var amount:=Vector2(delta.x,delta.y/1.5)*45.
		if amount.length()<.51: amount=amount.normalized()*.51
		axis(JOY_AXIS_LEFT_X,clampf(amount.x,-1,1))
		axis(JOY_AXIS_LEFT_Y,clampf(amount.y,-1,1))
		await frames(1)
	axis(JOY_AXIS_LEFT_X,0.)
	axis(JOY_AXIS_LEFT_Y,0.)
	await frames(2)
	return check(view.cursor.distance_to(point)<.005,"Guide pencil to "+str(point))

func mark_field(area:String) -> bool:
	return await mark_position(TARGETS[area])

func mark_position(uv:Vector2) -> bool:
	if pad:
		if not await steer_field(uv): return false
		await use()
	else:
		await click(game.field_view.project(uv))
	return true

func mark_titles() -> bool:
	# Cider is printed south of the truss, Ridge runs to the east of
	# the spillway and the first letter of Pine is west of the motel.
	var titles:={"Cider":Vector2(.534,.546),"Ridge":Vector2(.714,.196),
		"Pine":Vector2(.609,.332),"Quarry":Vector2(.567,.721)}
	for site in titles:
		if not await mark_position(titles[site]): return false
		if not check(game.shift.state.pin==site,"Mark the printed name of "+site): return false
		if pad: await use()
		elif not await mark_position(titles[site]): return false
		if not await reconcile([]): return false
	return true

func corners() -> bool:
	var view=game.field_view
	for _i in 3:
		if pad: await press(JOY_BUTTON_DPAD_RIGHT)
		else: await tap(KEY_EQUAL)
	if not check(view.zoom>1.59,"Reach maximum index magnification"): return false
	for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var spot:Vector2=view.project(uv)
		if not check(root.get_visible_rect().grow(-8.).has_point(spot),"Reach corner "+str(uv)): return false
		if pad:
			if not await steer_field(uv): return false
			await use()
		else:
			await click(spot)
		if not check(game.items.markers.size()==1 and view.cursor.distance_to(uv)<.005,"Pin chart corner"): return false
		if not check(game.desk._writer.visible and game.desk._writer._hand.visible,"Pencil visible at margin"): return false
		await frames(30)
		if pad: await use()
		else: await click(spot)
		if not await reconcile([]): return false
	for _i in 3:
		if pad: await press(JOY_BUTTON_DPAD_LEFT)
		else: await tap(KEY_MINUS)
	return true

func pencil_contact(drawing:bool) -> bool:
	var survey=game.papers.survey
	var rig=game.desk._writer
	var view=game.field_view
	if not check(is_instance_valid(rig) and rig.visible and rig._down==drawing,"Pencil pressure state"): return false
	var point:Vector3=rig._rig.get_node("Pencil").global_position
	var shadow:Vector3=survey.paper.get_shader_parameter("hand_tip")
	if not check(shadow.distance_to(point)<.00008,"Contact shadow follows the physical nib"): return false
	# A native pointer can round to a physical pixel on mouse release. The
	# stroke belongs to the mark already accepted at button-down.
	var mark:Vector2=survey.marks[-1]
	if not check(mark.distance_to(view.cursor)<.005,"Cursor stays beside the accepted pin"): return false
	if drawing:
		var n:=clampi(roundi(view.stroke_time/view.DRAW_TIME*survey.SEGMENTS),1,survey.SEGMENTS)
		var end:Vector3=survey.to_global(survey._sample(mark,n,.0,survey.radius_limit(mark)))
		return check(end.distance_to(point)<.00005,"Wax ends at the nib")
	var offset:Vector3=point-survey.stroke_end(mark)
	return check(Vector2(offset.x,offset.z).length()<.0001 and offset.y>.0013 and offset.y<.0024,"Hold the pencil just over the last stroke")

func glass_point(glass:MeshInstance3D,arrays:Array,cell:Vector2) -> Vector2:
	# Invert the rounded screen in desk/phosphor.gdshader, then evaluate
	# the actual glass triangle under a character in the two-line log.
	var cells:Vector2=game.desk._display.get_shader_parameter("cells")
	var offset:=(cell/cells*2.-Vector2.ONE)/Vector2(1.086,1.153)
	var xy:=offset
	for i in 5: xy=offset/(1.+.022*xy.length_squared())
	var uv:=xy*.5+Vector2(.5,.5)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var texels:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	for j in range(0,indices.size(),3):
		var u:=indices[j]
		var v:=indices[j+1]
		var w:=indices[j+2]
		var a:=texels[u]
		var b:=texels[v]-a
		var c:=texels[w]-a
		var d:=b.cross(c)
		if absf(d)<1.e-10: continue
		var x:float=(uv-a).cross(c)/d
		var y:float=b.cross(uv-a)/d
		if x>=-.001 and y>=-.001 and x+y<=1.001:
			var point:=points[u]*(1.-x-y)+points[v]*x+points[w]*y
			return game.player.camera.unproject_position(glass.to_global(point))
	return Vector2.INF

func clock_clearance(opening:=true) -> bool:
	var view=game.field_view
	var screen:=Rect2(Vector2.ZERO,view.size)
	var controls:Rect2=view.hotspots[1].merge(view.hotspots.back())
	var cells:Vector2=game.desk._display.get_shader_parameter("cells")
	if opening and not check(view._bar_active(),"Inspect clock with guides expanded"): return false
	for glass in game.desk.find_children("*","MeshInstance3D",true,false):
		if not glass.is_visible_in_tree() or glass.mesh==null: continue
		for i in glass.mesh.get_surface_count():
			if glass.get_active_material(i)!=game.desk._display: continue
			var arrays:Array=glass.mesh.surface_get_arrays(i)
			for row in 2:
				var area:=Rect2()
				for col in [.18,8.5,13.,17.82]:
					for h in [.14,.86]:
						var p:=glass_point(glass,arrays,Vector2(col,cells.y-2+row+h))
						if not p.is_finite(): return check(false,"Both times printed on the glass")
						area=area.expand(p) if area.has_area() else Rect2(p,Vector2.ONE)
				if not check(screen.encloses(area) and area.position.y>=16.,"Clock row %d inside camera"%row): return false
				if not check(not view.hotspots.front().intersects(area) and not controls.intersects(area) and not view.help_rect.intersects(area),"Clock row %d clear of prompts"%row): return false
			return true
	return check(false,"Find the physical CRT")

func inspect_atlas() -> bool:
	var view=game.field_view
	var model=game.papers.survey
	if not check(view.visible and game.modal=="atlas" and game.player.cinematic,"Inspect the physical survey"): return false
	if not check(view.camera.global_position.distance_to(view.EYE)<.005,"Camera stays over desk after entry"): return false
	if not check(game.papers.clipboard.model.get_node("Pencil").visible==not game.prefs.hands,"Pencil leaves clipboard"): return false
	if not await reconcile([]): return false
	if forecast and not clock_clearance(): return false
	if not forecast: await capture("chart")
	await frames(380)
	if not await mark_field("Cider"): return false
	await frames(22)
	if not check(model.live.mesh!=null and model.inking.distance_to(TARGETS.Cider)<.006,"Draw visible loop on the sheet"): return false
	if not pencil_contact(true): return false
	if not forecast: await capture("writing")
	await frames(12)
	if not await reconcile(["Cider"]): return false
	if not pencil_contact(false): return false
	if forecast:
		var face:String=game.desk._display._last
		if not check(face.contains("00:03") and face.contains("00:12"),"Actual clock beside Cal’s future call"): return false
		if not check(game.shift.state.records.bus=="bus_river","Pencil cannot dispatch a bus"): return false
	await capture("forecast" if forecast else "cider")
	if brief and forecast:
		for step in 4:
			if pad: await press(JOY_BUTTON_DPAD_RIGHT)
			else: await tap(KEY_EQUAL)
			if step<2 and not clock_clearance(false): return false
			if step==1:
				if not await reconcile(["Cider"]) or not pencil_contact(false): return false
				await capture("compare")
				if pad: await press(JOY_BUTTON_LEFT_SHOULDER)
				else: await tap(KEY_H)
				if not clock_clearance(): return false
				await capture("compare_help")
				if pad: await press(JOY_BUTTON_LEFT_SHOULDER)
				else: await tap(KEY_H)
				if not check(not view._bar_active(),"Dismiss the tool strip while the print stays put"): return false
		if not check(view.zoom>1.59,"Close print from the marked call"): return false
		if not await reconcile(["Cider"]) or not pencil_contact(false): return false
		await capture("near")
	if brief: return true
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	if not check(game.modal=="map" and game.documents.reading and game.documents.typescript.text.contains("Nov. 16, 1965"),"Large-print survey notes"): return false
	await dismiss()
	if not await aim_field("Cider"): return false
	await use()
	if pad: await press(JOY_BUTTON_DPAD_UP)
	else: await tap(KEY_Q)
	if not check(game.modal=="map" and game.documents.active=="crossings","Read crossing sketches"): return false
	await dismiss()
	if not await aim_field("Pine"): return false
	await use()
	if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
	else: await tap(KEY_SPACE)
	if not check(game.modal=="map" and game.documents.active=="map","Flat map from desk"): return false
	await dismiss()
	if not await aim_field("Cider"): return false
	await use()
	if not await mark_field("Cider"): return false
	if not await reconcile([]): return false
	if not await mark_titles(): return false
	var destination:=Vector2(.25,.68)
	if pad:
		await press(JOY_BUTTON_X)
		if not await steer_field(destination): return false
		await press(JOY_BUTTON_A)
	else:
		var pick:Vector2=view.project(model.bus_at)-Vector2(0,12)
		var drop:Vector2=view.project(destination)-Vector2(0,12)
		mouse(pick,MOUSE_BUTTON_LEFT,true)
		await frames(2)
		if not check(view.dragging and model.carried,"Lift miniature by roof"): return false
		for i in 12:
			motion(pick.lerp(drop,(i+1.)/12.),(drop-pick)/12.,MOUSE_BUTTON_MASK_LEFT)
			await frames(2)
		mouse(drop,MOUSE_BUTTON_LEFT,false)
		await frames(2)
	if not check(not model.carried and model.bus_at.distance_to(destination)<.005,"Bus comes to rest at chosen position"): return false
	if not await reconcile([]): return false
	if pad: await press(JOY_BUTTON_DPAD_RIGHT)
	else: await click(view.project(destination),MOUSE_BUTTON_WHEEL_UP)
	if not check(view.zoom>1.1,"Magnify print"): return false
	if not await corners(): return false
	var chosen:=[]
	for area in TARGETS:
		if not await mark_field(area): return false
		chosen.append(area)
		if not await reconcile(chosen): return false
	await capture("pins")
	await quicksave()
	if not check(view.visible and game.modal=="atlas","Save in place"): return false
	return true

func mark_live_line() -> void:
	var directory:=captures
	captures=""
	if not await prepare_shift(): return
	captures=directory
	if not await interact("red"): return
	if not check(game.items.receiver=="red" and game.shift.state.read.has("bus"),"Live distress call"): return
	await frames(32)
	if not await aim_field("Cider"): return
	var source:Vector3=game.player.camera.global_position
	await use()
	await frames(3)
	var device:="map" if flat else "atlas"
	if not check(game.modal==device and game.items.receiver=="red" and game.dialogue.busy(),"Consult map without interrupting Cal"): return
	if flat:
		if not await mark_paper(TARGETS.Cider): return
	else:
		if not await mark_field("Cider"): return
	if not await reconcile(["Cider"]): return
	if not check(game.dialogue.busy() and game.items.receiver=="red","Dispatch pencil keeps recording live"): return
	await capture("live-mark")
	await quicksave()
	var stored:Dictionary=game.record.read(save_prefix+"manual")
	if not check(stored.items.receiver=="red" and stored.view.modal==device,"Manual save includes off-hook device and map"): return
	var count:int=game.items.log.size()
	await dismiss()
	if not check(game.modal=="" and game.items.receiver=="red" and game.dialogue.busy(),"Put paper down, keep listening"): return
	check(game.player.camera.global_position.distance_to(source)<.005,"Return to the same side of the desk")
	await load_manual()
	await frames(6)
	if not check(game.modal==device and game.items.receiver=="red" and game.dialogue.busy(),"Restore inside a live call"): return
	if not await reconcile(["Cider"]): return
	check(game.items.log.size()>=count-1 and game.items.log.size()<=count+1,"No repeated briefing or transcript after restore")
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	if not check(game.modal=="map" and game.documents.reading and game.items.receiver=="red","Read accessible index while talking"): return
	await capture("live-transcript")
	await dismiss()
	if not check(game.modal=="" and game.items.receiver=="red","Return to line from typescript"): return
	if not await aim_field("Quarry"): return
	await use()
	if pad: await press(JOY_BUTTON_DPAD_UP)
	else: await tap(KEY_Q)
	if not check(game.documents.active=="crossings" and game.items.receiver=="red","Consult the road drawings without hanging up"): return
	await dismiss()
	if not check(game.items.receiver=="red" and game.modal=="","Receiver survives each viewer"): return
	await skip_speech()
	await dismiss()
	check(game.modal=="" and game.items.receiver=="" and not game.player.cinematic,"Deliberate hang-up after using the survey")
	check(game.shift.state.pin=="Cider" and game.shift.state.records.bus=="bus_river","Reading alone does not avert the incident")

func exercise_scene() -> void:
	if pad: await press(JOY_BUTTON_A)
	else: await choose("new")
	await frames(430)
	if not check(game.in_game and game.player.seated,"New shift at the chair"): return
	if standing:
		if pad: await press(JOY_BUTTON_DPAD_DOWN)
		else: await tap(KEY_C)
		await frames(32)
		check(not game.player.seated,"Rise for standing survey")
	if live:
		await mark_live_line()
		return
	if forecast:
		var directory:=captures
		captures=""
		if not await prepare_shift(): return
		if not await answer_red("bus"): return
		captures=directory
	if not brief: await capture("seat")
	for area in TARGETS:
		if not await aim_field(area): return
	if not brief: await capture("paper")
	await use()
	await frames(5)
	var selected:=TARGETS.keys()
	if not flat:
		if not await inspect_atlas() or brief: return
	else:
		if not check(game.modal=="map" and game.documents.active=="map","Flat control preference"): return
		if not await reconcile([]): return
		if pad: await press(JOY_BUTTON_Y)
		else: await tap(KEY_T)
		check(game.documents.reading and game.documents.typescript.text.contains("Nov. 16, 1965"),"Read the older survey note")
		if pad: await press(JOY_BUTTON_Y)
		else: await tap(KEY_T)
		for area in TARGETS:
			if not await mark_paper(TARGETS[area]): return
		if not await reconcile(selected): return
		await capture("pins")
		await quicksave()
	var stored:Dictionary=game.items.get("field",{}).duplicate(true)
	var saved_lens:Transform3D=game.player.camera.global_transform
	var saved_fov:float=game.player.camera.fov
	await dismiss()
	if not await aim_field("Cider"): return
	await capture("ink")
	if not await interact("notes"): return
	if not check(game.modal=="notes","Open adjacent clipboard"): return
	await dismiss()
	if not await interact("crt"): return
	await dismiss()
	if not await walk(1.94,1.27) or not await interact("map"): return
	if not check(game.documents.active=="map" and not game.player.seated,"Check field marks after standing and walking to the wall"): return
	if not await reconcile(selected): return
	for area in ["Quarry","Cider","Pine","Ridge"]:
		if not await mark_paper(TARGETS[area]): return
		selected.erase(area)
		if not await reconcile(selected): return
	await dismiss()
	await load_manual()
	if not check(game.modal==("map" if flat else "atlas") and game.player.seated!=standing,"Restore the chart at the desk"): return
	if not await reconcile(TARGETS.keys()): return
	if not flat:
		var field=game.field_view
		var expected:=Vector2(stored.bus[0],stored.bus[1])
		check(game.papers.survey.bus_at.distance_to(expected)<.0001,"Restore miniature")
		check(absf(field.zoom-stored.zoom)<.001 and field.cursor.distance_to(TARGETS.Cider)<.005,"Restore zoom and pointer")
		check(field.visible and field.camera.global_transform.is_equal_approx(saved_lens),"Reopen the same close perspective")
		check(absf(field.camera.fov-saved_fov)<.001,"Restore the survey lens")
	await dismiss()
	check(game.papers.clipboard.model.get_node("Pencil").visible and not game.player.cinematic,"Return pencil and player control")
	for area in TARGETS:
		if not await aim_field(area): return
