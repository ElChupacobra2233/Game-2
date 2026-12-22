extends "watch.gd"
## Open Fitch's service message during the live watch. Keep both intervals
## private all the way to the final call, even through a save and restore.
const PLATE := preload("res://world/entry_contact.gd").CENTER
var assisted := "--assisted" in OS.get_cmdline_user_args()
var inside: Array[float] = []
var outside: Array[float] = []
var invitations := 0
var whisper := -1.0

func observe_contact() -> void:
	game.dialogue.heard.connect(func(id: String):
		if id=="self_0": whisper=game.shift.time
	)
	game.director.entry.text_arrived.connect(func(): invitations+=1)
	game.director.entry.strike.connect(func(index: int):
		inside.append(game.shift.time)
		check(inside.size()==index,"Inside contact "+str(index))
	)
	game.director.entry.reply.connect(func(index: int):
		outside.append(game.shift.time)
		check(outside.size()==index,"Outside contact "+str(index))
		if index==1:
			check(whisper>0 and absf(outside[0]-whisper-3.)<.034,"First outside tap three seconds after the whisper")
		if index==3:
			await frames(2)
			check(game.hud.alert.visible and game.hud.alert.text=="[ A third knock outside. ]","Caption the last outside knock without explaining it")
			await snapshot("entry-outside")
	)

func wait_invitation() -> bool:
	await dismiss()
	if not check(game.modal=="" and game.items.receiver=="","Stand away from the CRT for Fitch"): return false
	for _i in 60*240:
		if game.director.entry.data.stage!="idle": break
		await process_frame
	if not check(game.director.entry.data.stage=="invited" and invitations==1,"One service message arrives without standby"): return false
	if not check(game.shift.time>=2047.5 and game.shift.time<2048.1,"Fitch waits for quiet after 00:21"): return false
	await frames(15)
	check(game.hud.alert.visible and "Fitch" in game.hud.alert.text,"Caption identifies the sender")
	await snapshot("entry-chime")
	return await terminal()

func read_service() -> bool:
	if not await select_action("act|entry"): return false
	if not check(game.modal=="entry" and "DOOR MIKE" in game.console.screen_text.text,"Read Fitch’s service request"): return false
	await snapshot("entry-message")
	if not await select_action("act|entry:ask"): return false
	if not check("FOURTEEN" in game.console.screen_text.text and control("act|entry:ask")==null,"Read the address only once"): return false
	await quicksave()
	if not await select_action("act|entry:arm"): return false
	if not check(game.director.entry.data.stage=="armed","Arm the inside plate"): return false
	await load_manual()
	await frames(15)
	if not check(game.modal=="entry" and game.equipment_view=="crt" and game.director.entry.data.stage=="invited","Restore the service screen before arming"): return false
	if not check("FOURTEEN" in game.console.screen_text.text and focus()=="act|entry:arm","Restore the follow-up and first available action"): return false
	await snapshot("entry-restored")
	if not await select_action("act|entry:arm"): return false
	if not await select_action("act|entry:go"): return false
	return check(game.modal=="" and game.equipment_view=="","Step away from the CRT")

func reach_door() -> bool:
	if not await walk(0,6.8): return false
	if not await look_at_object("door"): return false
	if not await look_at_object("peephole"): return false
	await glance(PLATE-game.player.camera.global_position)
	if not check(game.player.target=="strike","Aim at the contact plate beside the door"): return false
	await frames(35)
	await snapshot("entry-aim")
	if pad: await use()
	else: await click(root.get_visible_rect().get_center())
	await frames(42)
	if not check(game.modal=="strike" and game.hud.plate.visible and game.player.cinematic,"Inspect the contact plate"): return false
	if not check(("Y  Assisted" if pad else "Click") in game.hud.plate_help.text,"Device-specific plate controls"): return false
	await snapshot("entry-plate")
	return true

func hit(number: int) -> void:
	if pad: await press(JOY_BUTTON_A)
	elif number==2: await tap(KEY_E)
	else: await click(root.get_visible_rect().get_center())

func record_taps() -> bool:
	if assisted:
		if pad: await press(JOY_BUTTON_Y)
		else: await tap(KEY_F)
		for _i in 150:
			if inside.size()==3: break
			await process_frame
	else:
		await hit(1)
		if not check(inside.size()==1,"Register the first tap"): return false
		await quicksave()
		await dismiss()
		if not check(game.modal=="" and game.director.entry.data.taps.is_empty(),"Leave the plate to discard a partial pattern"): return false
		await load_manual()
		await frames(3)
		if not check(game.modal=="strike" and game.director.entry.data.taps.size()==1,"Restore the partial pattern at the plate"): return false
		for _i in 60:
			if game.shift.time-inside[0]>=.44: break
			await process_frame
		await hit(2)
		if not check(inside.size()==2,"Register the second tap"): return false
		await frames(6)
		await snapshot("entry-second")
		for _i in 120:
			if game.shift.time-inside[1]>=1.32: break
			await process_frame
		await hit(3)
	await frames(32)
	if not check(inside.size()==3 and game.director.entry.data.stage=="local","Record three contacts with unequal spacing"): return false
	check(inside[1]-inside[0]<.65 and inside[2]-inside[1]>1.15,"Keep a short gap and a long gap")
	await snapshot("entry-local")
	await dismiss()
	if not check(game.modal=="" and not game.player.cinematic,"Leave the plate without opening the door"): return false
	if not await look_at_object("peephole"): return false
	if not await look_at_object("door"): return false
	return await walk(0,1.24)

func retain_copy() -> bool:
	if not await terminal(): return false
	if not await select_action("act|entry"): return false
	var taps: Array=game.director.entry.data.taps
	var gaps := "%d / %d ms"%[roundi(1000*(taps[1]-taps[0])),roundi(1000*(taps[2]-taps[1]))]
	if not check(gaps in game.console.screen_text.text and "REMOTE  0" in game.console.screen_text.text,"Read the local intervals • "+gaps): return false
	await snapshot("entry-local-report")
	var route := "monitor" if pad else "cut"
	if not await select_action("act|entry:"+route): return false
	if not check(game.director.entry.data.route==route and game.director.entry.data.stage=="filed","Set outside circuit • "+route): return false
	await snapshot("entry-filed")
	if not await select_action("act|back_log"): return false
	await dismiss()
	return check(game.modal=="" and game.items.receiver=="","Return to watch")

func change_view(id: String) -> bool:
	if id!="self": return await super.change_view(id)
	if not await wait_invitation(): return false
	if not await read_service(): return false
	if not await reach_door(): return false
	if not await record_taps(): return false
	if not await retain_copy(): return false
	if not await walk(-2.57,1.24): return false
	return await interact("window")

func last_call() -> bool:
	if not await super.last_call(): return false
	if not check(inside.size()==3 and outside.size()==3 and invitations==1,"One reply to one contact test"): return false
	for i in [1,2]:
		var gap:=inside[i]-inside[i-1]
		var answer:=outside[i]-outside[i-1]
		print("Contact interval %d • %.3fs inside, %.3fs outside"%[i,gap,answer])
		check(absf(gap-answer)<.034,"Return interval "+str(i)+" within two fixed frames")
	return check(game.profile.earned.has("CONTACT"),"Recognize the returned rhythm")

func exercise_scene() -> void:
	observe_contact()
	await super.exercise_scene()
