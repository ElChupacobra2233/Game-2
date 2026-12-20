extends "receiver.gd"
## A radio check through the actual camera. Sample the switch and the tuning wheel.
func planted(n:int)->bool:
	var hand = game.desk._vhf._reach
	if not check(hand!=null and hand.visible and hand.target==n,"Visible hand reaches target "+str(n)): return false
	return check(hand.age>=hand.LAND and hand.age<hand.RELEASE,"Settled finger at target "+str(n))

func exercise_scene()->void:
	if pad: await press(JOY_BUTTON_A)
	else: await tap(KEY_ENTER)
	await frames(350)
	if not check(game.player.seated and game.mode=="play","Start in the chair"): return
	if not await interact("radio"): return
	await frames(24)
	var radio_set = game.desk._vhf
	if not check(game.modal=="radio" and radio_set.focused,"Reached physical set"): return
	expose("guide")
	if "--guide" in OS.get_cmdline_user_args(): return
	if not pad:
		for k in [0,1,2,3]:
			var at:Vector2 = radio_set._camera.unproject_position(radio_set._keys[k].global_position)
			await click(at)
			await frames(2)
			if not check(game.items.frequency==FREQUENCIES[k],"Preset "+str(k)): return
			if not planted(k): return
			expose("key"+str(k))
			await frames(24)
		await tap(KEY_Q)
		check(game.items.frequency==FREQUENCIES[2],"Turn the wheel down")
		await frames(2)
		if not planted(4): return
		expose("down")
		await frames(21)
	if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
	else: await tap(KEY_E)
	check(game.items.frequency==FREQUENCIES[3],"Turn the wheel up")
	await frames(2)
	if not planted(4): return
	expose("up")
	await frames(5)
	expose("release")
	await frames(19)
	check(not radio_set._reach.visible,"Free sight line after release")
	await dismiss()
	check(game.modal=="","Return to the desk")
