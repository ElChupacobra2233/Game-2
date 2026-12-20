extends "field.gd"
## Park the die-cast model on real destinations. Use both the paper and the
## readable index, including saves made before letting go of the miniature.

func roof() -> Vector2:
	var coach:Node3D=game.papers.survey.bus
	return game.player.camera.unproject_position(coach.to_global(Vector3(-.005,.024,0)))

func carry_to(site:String) -> Vector2:
	var view=game.field_view
	if pad:
		await press(JOY_BUTTON_X)
		if not await steer_field(TARGETS[site]): return Vector2.INF
		return view.project(TARGETS[site])
	var pick:=roof()
	var delta:Vector2=view.project(TARGETS[site])-view.project(game.papers.survey.bus_at)
	mouse(pick,MOUSE_BUTTON_LEFT,true)
	await frames()
	for i in 8:
		motion(pick+delta*((i+1.)/8.),delta/8.,MOUSE_BUTTON_MASK_LEFT)
		await frames(1)
	return pick+delta

func park(site:String,save_held:bool) -> bool:
	var view=game.field_view
	var model=game.papers.survey
	var drop:=await carry_to(site)
	if not check(view.held and model.carried and drop.is_finite(),"Lift Bus 7 toward "+site): return false
	if save_held: await quicksave()
	if pad: await use()
	else:
		mouse(drop,MOUSE_BUTTON_LEFT,false)
		await frames()
	if not save_held: await quicksave()
	await load_manual()
	await frames(6)
	if not check(game.modal=="atlas" and not view.held and not view.dragging and not model.carried,"Recover with wheels on the paper"): return false
	if not check(model.bus_at.distance_to(TARGETS[site])<.004,"Restore the parked bus at "+site): return false
	return await reconcile([])

func mark_under_bus(site:String) -> bool:
	var view=game.field_view
	if pad: await use()
	else: await click(roof())
	if not await reconcile([site]): return false
	await frames(35)
	await capture("parked-"+site)
	if pad: await use()
	else:
		# Approach the model from another district, then switch to a key.
		var prior:Vector2=view.project(Vector2(.18,.34))
		motion(prior,Vector2(-45,10))
		await frames()
		motion(roof(),roof()-prior)
		await frames()
		await use()
	if not await reconcile([]): return false
	if not await mark_field(site): return false
	if not await reconcile([site]): return false
	if not await mark_field(site): return false
	return await reconcile([])

func clear_hand() -> bool:
	var view=game.field_view
	var model=game.papers.survey
	if pad:
		axis(JOY_AXIS_LEFT_X,-1.)
		await frames(133)
		axis(JOY_AXIS_LEFT_X,0.)
	else:
		motion(Vector2(35,85),Vector2(-620,-380))
	await frames(8)
	if not check(not game.desk._writer.visible and not model.paper.get_shader_parameter("hand_active"),"Rest pencil beyond the edge to read the sheet"): return false
	if not await reconcile([]): return false
	await capture("uncovered")
	if pad:
		axis(JOY_AXIS_LEFT_X,.88)
		await frames(10)
		axis(JOY_AXIS_LEFT_X,0.)
	else:
		motion(view.project(TARGETS.Quarry),Vector2(510,250))
	await frames()
	if not check(game.desk._writer.visible,"Return the pencil from the margin"): return false
	if not await mark_field("Ridge"): return false
	await frames(420)
	if not check(game.desk._writer.visible and model.paper.get_shader_parameter("hand_active"),"No timer moves the hand off a mark"): return false
	if not await mark_field("Ridge"): return false
	return await reconcile([])

func accessible_index() -> bool:
	if pad: await press(JOY_BUTTON_START)
	else: await tap(KEY_P)
	if not await select_action("settings"): return false
	if pad:
		await press(JOY_BUTTON_LEFT_SHOULDER)
		await press(JOY_BUTTON_LEFT_SHOULDER)
	else:
		if not await select_action("tab|3"): return false
	if not await select_action("toggle|physical"): return false
	await dismiss()
	await dismiss()
	if not check(not game.prefs.physical and game.modal=="map" and game.documents.active=="map","Return to larger desk controls"): return false
	# Load a physical-survey save using accessible controls.
	await load_manual()
	if not check(game.modal=="map" and not game.documents.reading,"Recovered survey opens the paper index"): return false
	if not await mark_paper(TARGETS.Pine): return false
	if not await reconcile(["Pine"]): return false
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	if not await select_action("pin|Pine Rest"): return false
	if not await reconcile([]): return false
	if not await select_action("pin|Cider"): return false
	if not await reconcile(["Cider"]): return false
	await quicksave()
	await load_manual()
	if not check(game.modal=="map" and game.documents.reading,"Resume the accessible transcript"): return false
	return await reconcile(["Cider"])

func exercise_scene() -> void:
	if pad: await press(JOY_BUTTON_A)
	else: await choose("new")
	await frames(430)
	if not await aim_field("Cider"): return
	await use()
	if not check(game.modal=="atlas","Start on the physical map"): return
	if not await park("Cider",false): return
	if not await mark_under_bus("Cider"): return
	if not await clear_hand(): return
	if not await park("Pine",true): return
	if not await mark_under_bus("Pine"): return
	if not await accessible_index(): return
	await dismiss()
	check(game.modal=="" and not game.player.cinematic,"Return from the printed index")
