extends "play.gd"
## Reach and withdrawal through the production camera with both phones.
## Capture the first frame the switch moves as well as the settled grip.

func default_controls()->bool:
	return not "--flat" in OS.get_cmdline_user_args()

func expose(id:String)->void:
	if captures.is_empty() or DisplayServer.get_name()=="headless": return
	# Render the sampled state without advancing either timer.
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	var frame:=root.get_texture().get_image()
	check(frame!=null and frame.save_png(captures.path_join(id+".png"))==OK,"Capture "+id)

func trace(key_:String)->void:
	if not await interact(key_): return
	var set_:Dictionary=game.desk._phones[key_]
	var lever:Node3D=set_.hook
	var first:=-1
	var last:=-1
	var max_height:=.0
	var row:=3
	while row<40:
		var height:float=lever.position.y-set_.closed.y
		if height>.0002 and first<0: first=row
		max_height=maxf(max_height,height)
		if row in [9,17,35]:
			expose(key_+str(row))
		await frames(1)
		row+=1
	if not check(game.items.receiver==key_,"Answered the correct line"): return
	check(set_.arm.visible,"Arm shown for "+key_)
	check(set_.lift>.999 and set_.reach>.999,"Picked up "+key_)
	check(first>=9 and first<=14 and max_height>=.0085,"Unloaded the hook at the grip")
	if key_=="red": await use()
	else: await dismiss()
	row=3
	while row<40:
		var height:float=lever.position.y-set_.closed.y
		if height<.0002 and last<0: last=row
		if row in [10,18]:
			expose(key_+"close"+str(row))
		await frames(1)
		row+=1
	print("%s switch at +%d and +%d frames, travel %.3f mm"%[key_,first,last,1000.*max_height])
	check(last>=16 and last<=22,"Receiver landed on the hook")
	check(not set_.arm.visible and not set_.lead.visible and set_.cord.visible,"Withdraw hand, restore lead")
	check(game.items.receiver.is_empty() and game.modal.is_empty(),"Returned to the room")

func exercise_scene()->void:
	if pad: await press(JOY_BUTTON_A)
	else: await tap(KEY_ENTER)
	await frames(350)
	if not check(game.player.seated and game.mode=="play","Start in the chair"): return
	await trace("red")
	await trace("beige")
