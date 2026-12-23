extends "receiver.gd"
## Play a contact sheet by dialing the actual district number.
func exercise_scene()->void:
	if pad: await press(JOY_BUTTON_A)
	else: await tap(KEY_ENTER)
	await frames(350)
	if not check(game.player.seated and game.mode=="play","Start in the chair"): return
	if not await interact("beige"): return
	await frames(39)
	var dial = game.desk._dialer
	if not check(game.modal=="dial" and is_instance_valid(dial._index),"Reached physical keypad"): return
	expose("guide")
	var digits := ""
	for k in "6211":
		var target := int(k)-1
		if pad:
			var delta := Vector2i(target%3,target/3)-Vector2i(dial._focus%3,dial._focus/3)
			await navigate(JOY_BUTTON_DPAD_RIGHT if delta.x>0 else JOY_BUTTON_DPAD_LEFT,absi(delta.x))
			await navigate(JOY_BUTTON_DPAD_DOWN if delta.y>0 else JOY_BUTTON_DPAD_UP,absi(delta.y))
			await press(JOY_BUTTON_A)
		elif digits.length()<=2:
			var pixel: Vector2 = dial._camera.unproject_position(dial._keytop(target))
			await click(pixel)
		else: await tap(KEY_KP_1)
		digits+=k
		await frames(1)
		if not check(game.console.digits==digits,"Entered "+digits): return
		var pos: Vector3 = dial._index.global_position
		check(dial._struck==target and pos.distance_to(dial._keytop(target))<.0002,"Finger seated on "+k)
		check(dial._travel[target]>.95,"Cap down "+k)
		if digits.length()<4: expose("digit"+digits)
		await frames(6)
		if digits.length()==3: expose("release")
		await frames(8)
		check(dial._travel[target]==0. and dial._index.global_position.distance_to(dial._keytop(target))>.012,"Spring returned and finger raised from "+k)
	await frames(60)
	check(dial._struck==-1 and dial._index.visible,"Finger aside when no digit follows")
	await place_call()
	check(game.modal=="call" and game.items.number==digits,"Connected "+digits)
	check(not dial._index.visible,"Finger withdrawn after CALL")
