extends "evidence.gd"
## Optional long-shift detour through Kit's coat. No command is sent directly
## to the claim panel or the town. The two copies are compared under a lamp.
const HANGING := Vector3(-.716,1.62,6.11)
const UNDER_DOOR := preload("res://world/timeclock.gd").WET_AT
var chosen := 0

func control(id: String) -> Button:
	var panel = game.ticket
	if is_instance_valid(panel) and panel.is_visible_in_tree():
		for b in panel.actions:
			# Both the tiny cuts and side labels are buttons. The mouse uses
			# the cutout itself, while the pad follows the right-hand list.
			if pad and b.get_parent()!=panel: continue
			if b.is_visible_in_tree() and b.get_meta("command","")==id:
				return b
	return super.control(id)

func pickup_at(aim: Vector3) -> bool:
	await glance(aim-game.player.camera.global_position)
	if not check(game.player.target=="ticket","Reach the actual ticket on the coat or under the door"): return false
	await frames(12)
	await use()
	await frames(15)
	return check(game.ticket.is_visible_in_tree() and game.ticket.origin=="ticket","Pick up the ticket for inspection")

func stash() -> bool:
	await dismiss()
	await frames(18)
	return check(game.modal=="" and not game.ticket.visible,"Put down the ticket")

func turn_over() -> bool:
	var read := control("read")
	if not check(read!=null and ("[Y]" if pad else "[T]") in read.text,"Show the binding used for the transcript"): return false
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	if not check(game.ticket.reading,"Read the claim in large print"): return false
	var c: Dictionary = game.shift.state.coat
	var text := ""
	for label in game.ticket.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and "No. 582" in label.text:
			text = label.text
			check(label.get_visible_line_count()>=label.get_line_count(),"All claim text fits the page")
			break
	check("DESK COPY" in text and "upper left, lower right" in text,"Read the number, owner and chosen cuts")
	for stamp in [c.returned,c.out]:
		check((game.shift._clock(stamp,true) in text)==(c.stage=="matched"),"Time visible only after matching the receipts")
	await capture("claim-copy-"+c.stage)
	if pad:
		if not await select_action("read"): return false
	else: await tap(KEY_T)
	return check(not game.ticket.reading,"Return to the claim check")

func opening() -> bool:
	if not await super.opening(): return false
	if not await walk(.08,6.87): return false
	if not await clock_card(false): return false
	if not await walk(.03,5.99): return false
	if not await pickup_at(HANGING): return false
	check(game.shift.state.coat.stage=="blank" and control("coat:cut")==null,"Choose cuts before removing the number")
	await capture("claim-dry")
	# Two opposing punches identify this private copy.
	if not await select_action("coat:notch:0"): return false
	if pad:
		if not await select_action("coat:notch:2"): return false
	else: await tap(KEY_3)
	if not check(game.shift.state.coat.cuts==5 and control("coat:notch:0")==null,"Two corners punched, no repeated cuts"): return false
	await capture("claim-notches")
	if not await select_action("coat:cut"): return false
	if not check(game.shift.state.coat.stage=="cut","Leave the stub on the garment"): return false
	if not await stash(): return false
	return await walk(0,1.24)

func drawer() -> bool:
	if game.items.drawer:
		await glance(Vector3(.98,.6,.78)-game.player.camera.global_position)
		if not check(game.player.target=="drawer","Aim at the extended drawer handle"): return false
		await use()
		await frames(30)
		if not check(not game.items.drawer,"Close the drawer before fetching a new item"): return false
	if not await interact("drawer"): return false
	await frames(26)
	return check(game.ticket.visible and game.ticket.origin=="drawer","Retrieve a ticket from the actual desk drawer")

func match_tickets() -> bool:
	if not await drawer(): return false
	if not await select_action("coat:pair"): return false
	if not check(game.shift.state.coat.stage=="paired","Both copies say DESK COPY"): return false
	if not await stash(): return false
	if not game.items.lamp:
		if not await interact("lamp"): return false
		if not check(game.items.lamp,"Switch on the desk lamp"): return false
	if not await interact("lamp"): return false
	await frames(20)
	if not check(game.ticket.visible and game.ticket.origin=="lamp","Hold both tickets to the light"): return false
	var comparison_hint := false
	for label in game.ticket.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and ("D-pad" if pad else "drag") in label.text:
			comparison_hint=true
	check(comparison_hint and game.ticket.use_pad==pad,"Comparison instructions follow the active device")
	await capture("claim-light")
	if pad:
		if not await select_action("coat:align:0:0"): return false
	else:
		var frame: Transform2D = game.ticket.get_global_transform_with_canvas()
		var end: Vector2 = frame * game.ticket.CENTER
		var start: Vector2 = frame * (game.ticket.CENTER+game.ticket.delta)
		var midway := start.lerp(end,.44)
		motion(start)
		await frames(2)
		mouse(start,MOUSE_BUTTON_LEFT,true)
		await frames(2)
		motion(midway,midway-start,MOUSE_BUTTON_MASK_LEFT)
		await frames(2)
		mouse(midway,MOUSE_BUTTON_LEFT,false)
		await frames(2)
		if not check(game.shift.state.coat.stage=="paired" and game.shift.state.coat.offset!=[97,-74],"Near miss moves only the damp copy"): return false
		var off: Array = game.shift.state.coat.offset.duplicate()
		await quicksave()
		if not await stash(): return false
		await load_manual()
		if not check(game.ticket.visible and game.ticket.origin=="lamp" and game.shift.state.coat.offset==off,"Restore two misaligned tickets at the lamp"): return false
		motion(midway)
		await frames(2)
		mouse(midway,MOUSE_BUTTON_LEFT,true)
		await frames(2)
		motion(end,end-midway,MOUSE_BUTTON_MASK_LEFT)
		await frames(2)
		mouse(end,MOUSE_BUTTON_LEFT,false)
		await frames(2)
	if not check(game.shift.state.coat.stage=="matched" and game.shift.state.coat.offset==[0,0],"Match both corner cuts"): return false
	await frames(79)
	await capture("claim-matched")
	if not await turn_over(): return false
	return await stash()

func front_door() -> bool:
	if not await challenge_visitor(): return false
	var c: Dictionary = game.shift.state.coat
	if not check(c.stage=="floor" and is_equal_approx(c.out-c.returned,540.0),"The ticket under the door comes from nine minutes ahead"): return false
	await frames(50)
	if not await pickup_at(UNDER_DOOR): return false
	await capture("claim-wet")
	if not await turn_over(): return false
	if not check(game.shift.state.coat.cuts==5,"The returned copy retains exactly the chosen cuts"): return false
	if not await select_action("coat:take"): return false
	if not check(game.shift.state.coat.stage=="taken","Pick up the copy under the door"): return false
	if not await stash(): return false
	# Let the visitor's reply finish, then give the hall clock nine quiet seconds.
	for _i in 1800:
		if game.director.memory.has("punched"): break
		await frames(1)
	if not check(game.director.memory.has("punched"),"Wait for the punch in the hall after Kit’s ticket returns"): return false
	if not await clock_card(true): return false
	if not await walk(0,1.24): return false
	return await match_tickets()

func rescue_case(id: String) -> bool:
	if id=="copy":
		if not await drawer(): return false
		var wet := "kept" if pad else "sent"
		if not await select_action("coat:"+wet): return false
		if not check(game.shift.state.coat.stage==wet and game.shift.state.coat.wet==wet,"Choose who keeps the wet ticket"): return false
		if not await stash(): return false
	return await super.rescue_case(id)

func keep_warning_live() -> bool:
	if not await super.keep_warning_live(): return false
	if not await drawer(): return false
	# Each retry starts before the dry copy changes hands. Use the same
	# reachable actions to test each recipient with both wet destinations.
	var wet := "kept" if pad else "sent"
	if not check(game.shift.state.coat.stage==wet and game.shift.state.coat.dry=="","Only the wet copy has a destination yet"): return false
	var dry: String = ["kit","filed","other"][chosen % 3]
	chosen += 1
	if not check(control("coat:kit")==null and control("coat:filed")!=null and control("coat:other")!=null,"Only two destinations are available at the desk"): return false
	if dry=="kit":
		if not await stash(): return false
		if not await walk(.03,5.99): return false
		if not await pickup_at(HANGING): return false
		if not check(control("coat:filed")==null and control("coat:other")==null,"Only Kit’s pocket is available at the peg"): return false
		await capture("claim-return")
	if not await select_action("coat:"+dry): return false
	if not check(game.shift.state.coat.stage==dry and game.shift.state.coat.dry==dry and game.shift.state.coat.wet==wet,"Claim copies • "+wet+" and "+dry): return false
	await capture("claim-"+wet+"-"+dry)
	if not await stash(): return false
	if dry=="kit": return await walk(0,1.24)
	return true
