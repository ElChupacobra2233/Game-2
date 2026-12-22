extends "campaign.gd"
## A fixed successful route through the production campaign. The operator knows
## the puzzle solutions and uses only the schedule's normal standby option.
const RESPONSES := {
	"grange": ["4170","yard"],
	"spur": ["6550","drag"],
	"camp": ["4419","trail"],
	"wren": ["6211","ice"],
	"ward": ["3103","stairs"],
	"masons": ["4170","hall"],
	"ident": ["4170","ear"],
	"rescue": ["2174","bus"],
	"hush": ["154.3","verify"],
	"roll": ["2174","bus"]
}
const LOSSES := {
	"long_book":0, "staffed":0, "chorus":0, "county_line":0,
	"relief":3, "lost_station":7, "low_count":13
}
var attended: Array[String] = []
var branches := "--branches" in OS.get_cmdline_user_args()

func effect_text(id: String) -> bool:
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	if not check(game.documents.reading,"Text reading for "+id): return false
	var label: Label = game.documents.reader.get_child(0).get_child(0)
	check(label.text==game.documents.transcripts[id],"Read the matching transcript for "+id)
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	return check(not game.documents.reading,"Return to "+id)

func file_effects() -> bool:
	if not await interact("cabinet"): return false
	if not await select_action("act|effects"): return false
	var subject := ["carbon","wren","booth","sol"]
	for i in subject.size():
		var id: String = subject[i]
		if i!=0:
			if pad: await switch_page(true)
			elif i==1: await tap(KEY_RIGHT)
			elif i==2: await tap(KEY_3)
			elif not await select_action("supplement|"+id): return false
		if not check(game.modal==id and game.documents.active==id and game.items.files.has(id),"File the original copy of "+id): return false
		if not check(game.documents.sheet.texture==load("res://art/"+id+".png") and control("revision|"+id)==null,"No revised version on first viewing of "+id): return false
		await capture("file-"+id)
		if not await effect_text(id): return false
	await dismiss()
	if not await interact("cabinet"): return false
	return check(game.modal=="" and not game.items.cabinet,"Return the effects envelope to the cabinet")

func changed_effects() -> bool:
	if pad: await press(JOY_BUTTON_BACK)
	else: await tap(KEY_TAB)
	if not check(game.modal=="notes","Check the night log after the inquest"): return false
	for item in ["roster","archive","map","directory","photo","evidence"]:
		check(control("review|"+item)!=null,"Notebook still links to "+item)
	await capture("all-references")
	if game.items.cards.size()==2:
		if not await select_action("review|timecard"): return false
		if not check(game.documents.active=="timecard_late" and control("card_copy|timecard")!=null,"Review both time stamps on the seventh journal tab"): return false
		await dismiss()
		if not check(game.modal=="notes","Return to the night log from the time card"): return false
	if not await select_action("review|evidence"): return false
	var revised := {"sol":"sol_late","wren":"wren_late","carbon":"carbon_named"}
	for id in revised:
		var result: String = revised[id]
		if id!="sol":
			if pad: await navigate(JOY_BUTTON_DPAD_LEFT,2 if id=="wren" else 1)
			elif not await select_action("supplement|"+id): return false
		if not check(game.modal==result and game.documents.active==result and game.items.files.has(result),"Recover "+result+" after the relevant incident"): return false
		check(game.items.files[id]!=game.items.files[result],"Keep separate times for "+id)
		await capture("file-"+result)
		if not await select_action("revision|"+id): return false
		if not check(game.documents.active==id and game.documents.sheet.texture==load("res://art/"+id+".png"),"Earlier copy still available for "+id): return false
		if id=="carbon":
			await quicksave()
			await dismiss()
			await dismiss()
			await load_manual()
			if not check(game.reference_open and game.modal==id and game.documents.active==id,"Restore the redacted sheet alongside the recovered names"): return false
		if not await select_action("revision|"+result): return false
		if not check(game.documents.active==result and game.documents.sheet.texture==load("res://art/"+result+".png"),"Return to the revised "+id): return false
		if not await effect_text(result): return false
	await dismiss()
	if not check(game.modal=="notes","Put down the file and return to the log"): return false
	if not await select_action("review|photo"): return false
	check(game.documents.active=="photo_late" and game.documents.approach=="orchard","The orchard route remains visible through the log")
	await dismiss()
	await dismiss()
	return check(game.modal=="" and game.items.files.size()==7,"Leave the archive with both versions of the evidence")

func opening() -> bool:
	if not await enter_extended(): return false
	if not await binder(): return false
	if not await walk(2.18,2.04): return false
	if branches and not await file_effects(): return false
	if not await interact("archive"): return false
	check(game.modal=="archive","Read the 1965 register")
	await dismiss()
	if not await interact("map"): return false
	await dismiss()
	if not await walk(0,1.24): return false
	if not await prepare_shift(): return false
	if not await answer_red("bus"): return false
	if not await dial("2174"): return false
	if not await warn_cal(): return false
	await dismiss()
	if not await advance("medic"): return false
	if not await answer_red("medic"): return false
	if not await radio("154.3","fire_run"): return false
	if not await answer_back("medic",720): return false
	if not await advance("relay",["2174"]): return false
	if not only_cal(): return false
	if not await answer_red("relay"): return false
	if not await interact("photo"): return false
	if not await tag_exchange(): return false
	if not await radio("155.7","relay_police"): return false
	if not await answer_back("relay",720): return false
	if not await wait_for_report(): return false
	return check(game.shift.chapter==2 and game.shift.state.casualties==0,"All three opening rescues carried forward")

func wait_for_report() -> bool:
	var before: float = game.shift.time
	if not await interact("crt"): return false
	if control("act|advance")==null:
		print("Unexpected blocked forecast ",game.shift.state.active," / ",game.shift.objective)
		await capture("blocked")
		return check(false,"Normal standby offered after intervention")
	if not await select_action("act|advance"): return false
	await frames(3)
	return check(game.shift.time>before+1,"Terminal advances to next report")

func open_line_log() -> bool:
	if pad: await press(JOY_BUTTON_BACK)
	else: await tap(KEY_TAB)
	if not check(game.modal=="notes" and game.items.receiver=="beige","Consult notes without hanging up"): return false
	if not await select_action("listen_log"): return false
	var log_rows: VBoxContainer = game.documents.journal_rows
	check(game.documents.log_voices and log_rows.get_child_count()>3,"Transcript includes earlier callers")
	if pad:
		axis(JOY_AXIS_RIGHT_Y,1)
		await frames(22)
		axis(JOY_AXIS_RIGHT_Y,0)
	else:
		await click(game.documents.journal_scroll.get_global_rect().get_center(),MOUSE_BUTTON_WHEEL_DOWN)
	check(game.documents.journal_scroll.scroll_vertical>0,"Read earlier transcript lines")
	await capture("grange-transcript")
	await quicksave()
	await dismiss()
	if not check(game.modal=="call" and game.items.number=="4170","Return to Grange line from journal"): return false
	await dismiss()
	await load_manual()
	if not check(game.modal=="notes" and game.documents.log_voices,"Restore live voice log"): return false
	await dismiss()
	return check(game.modal=="call" and game.items.number=="4170","Return to Grange conversation after restoring")

func order(id: String, number: String, response: String) -> bool:
	var action := "order:"+id+":"+response
	if number.contains("."):
		return await radio(number,action)
	if not await dial(number): return false
	if id=="grange" and not await open_line_log(): return false
	if not await select_action("act|"+action): return false
	await dismiss()
	return check(game.shift.state.orders.get(id,{}).get("id")==response,"Sent "+action)

func breaker() -> bool:
	var old: bool = game.shift.power
	if not await walk(2.10,1.28): return false
	if not await interact("breaker"): return false
	check(game.shift.power!=old,"Physical breaker changes power")
	return await walk(0,1.24)

func set_gate(n: int) -> bool:
	if not await enter_line_room(): return false
	if not await work_at("telemetry"): return false
	if pad:
		await navigate(JOY_BUTTON_DPAD_RIGHT,posmod(n-game.shift.state.panel.gate,4))
		await use()
	else:
		await gate_key(n)
		await gate_key(4)
	if not check(game.shift.state.panel.gate==n,"Route spillway key "+str(n+1)): return false
	await dismiss()
	return await leave_line_room()

func patch_line(src: int,dst: int) -> bool:
	if not await enter_line_room(): return false
	if not await walk(3.22,5.91): return false
	if not await work_at("patch"): return false
	if pad:
		var line: int = game.shift.state.patch[src-1]
		var start: int = line if line>0 else src
		await board_down(src-1)
		await use()
		await navigate(JOY_BUTTON_DPAD_DOWN if start<dst else JOY_BUTTON_DPAD_UP,absi(dst-start))
		await use()
	else:
		await board_click(-.52,src-1)
		await board_click(.61,dst-1)
	if not check(game.shift.state.patch[src-1]==dst,"Route %d to %d"%[src,dst]): return false
	await dismiss()
	if not await walk(2.18,6.08): return false
	return await leave_line_room()

func restore_tower() -> bool:
	if not await interact("crt"): return false
	if not await select_action("act|remote"): return false
	if pad:
		await navigate(JOY_BUTTON_RIGHT_SHOULDER,posmod(3-game.feed.channel,4))
	else:
		await tap(KEY_4)
	await frames(18)
	var lights: String = game.feed.description.text
	if not check(game.feed.channel==3 and lights.contains("Lower AUX lamp"),"Identify the tower lamps"): return false
	await capture("tower-diagnostic-"+str(game.shift.chapter))
	await dismiss()
	await dismiss()
	# Follow the solid or dashed line on the telephone service sheet.
	return await patch_line(5 if lights.contains("Lower AUX lamp lit") else 1,3)

func testimony() -> bool:
	# Distinguish the example time on the relief card from the first entry on Board 2.
	if not await dial("1406"): return false
	check(not game.shift.state.flags.get("code",false),"Example time rejected")
	await dismiss()
	if not await dial("0037"): return false
	check(game.shift.state.flags.get("code",false),"First entry verified")
	await dismiss()
	return await order("badge","155.7","read")

func challenge_visitor() -> bool:
	if not await walk(0,6.8): return false
	if not await interact("peephole"): return false
	await frames(80)
	await capture("dispatch-double")
	await dismiss()
	if not await interact("door"): return false
	if not await select_action("act|readback"): return false
	check(game.shift.state.door_reply=="readback","Challenge the visitor with the first entry")
	if game.modal!="": await dismiss()
	return true

func front_door() -> bool:
	if not await challenge_visitor(): return false
	return await walk(0,1.24)

func pass_message() -> bool:
	# Ordinary callbacks missed during standby can still change a later call.
	if not await interact("crt"): return false
	if not await select_action("act|mailbox"): return false
	if not await select_action("act|mail:c2_baby"): return false
	if not check(game.shift.state.messages.c2_baby.heard and game.shift.state.flags.get("word_requested",false),"Review Bea's message"): return false
	await capture("ordinary-callback")
	await skip_speech()
	if not await select_action("act|mail_back"): return false
	await dismiss()
	if not await dial("6550"): return false
	if not await select_action("act|deliver:sol"): return false
	if not check(game.shift.state.flags.get("word_delivered",false),"Pass Bea's message to the packing house"): return false
	check(control("act|deliver:sol")==null,"Delivery cannot be repeated")
	await dismiss()
	return true

func keep_warning_live() -> bool:
	# Stand by to the earlier of two overlapping deadlines. The terminal must
	# leave a window for rewiring the desk before the final report is due.
	if not await wait_for_report(): return false
	if not check(game.shift.time>=13125 and game.shift.time<13127 and "last" in game.shift.state.active,"Standby stops at 03:25:45"): return false
	return check(game.shift.state.results.get("warning")=="saved","Full warning transmitted")

func rescue_case(id: String) -> bool:
	if id in RESPONSES:
		return await order(id,RESPONSES[id][0],RESPONSES[id][1])
	match id:
		"release","slope": return await set_gate(2)
		"tower":
			if branches and not await pass_message(): return false
			return await restore_tower()
		"warning": return await restore_tower()
		"party": return await patch_line(6,4)
		"sign": return await patch_line(4,2)
		"carbon": return await patch_line(6,5)
		"badge": return await testimony()
		"gravel":
			if branches:
				return check(game.shift.state.records.gravel=="c4_gravel_brother","Bea's callback changes a later emergency")
			return await order("gravel","6550","high")
		"booth":
			if not await dial("5036"): return false
			if not await select_action("act|order:booth:wall"): return false
			await frames(6)
			if not check("zero one eight eight" in game.dialogue.current.get("text","").to_lower(),"Learn the unlisted number from Lyle"): return false
			await dismiss()
			return await order("booth","0188","sleeve")
		"register":
			return check(game.shift.state.patch[5]==5,"Maintain OLD to TAPE for the inquest")
		"return":
			if not await set_gate(0): return false
			return await order("return","4820","deny")
		"self":
			if not await front_door(): return false
			if branches: return await changed_effects()
			return true
		"lights": return await breaker()
		"copy":
			if branches: await quicksave()
			if not await breaker(): return false
			return await patch_line(5,5)
		"last":
			if not await keep_warning_live(): return false
			if not await patch_line(5,5): return false
			return await patch_line(6,6)
	return check(false,"Unknown incident "+id)

func answer_pending() -> bool:
	if game.shift.ringing=="beige":
		if not await interact("beige"): return false
		if not check(game.modal=="call" and game.items.number!="","Answer a return call"): return false
		await skip_speech()
		await dismiss()
		return true
	for id in game.shift.state.active:
		if game.shift.state.read.has(id): continue
		print("CH ",game.shift.chapter,"  ",game.clock_text(),"  ",id)
		if not check(game.shift.ringing=="red" and not id in attended,"A single red alert for "+id): return false
		if not await answer_red(id): return false
		attended.append(id)
		if not await rescue_case(id): return false
		return true
	return await wait_for_report()

func retry_last(expected: String) -> bool:
	if not await select_action("retry"): return false
	if not check(game.mode=="play" and game.shift.ringing=="red" and "last" in game.shift.state.active,"Retry from last dispatch"): return false
	if not await answer_red("last"): return false
	if expected=="chorus":
		if not await patch_line(6,3): return false
	if not await keep_warning_live(): return false
	if expected=="staffed":
		if not await patch_line(6,5): return false
		if not await patch_line(5,6): return false
	if expected=="county_line":
		# Keep the siren on the air, leaving the testimony unrecorded.
		if not await standby(): return false
	else:
		if not await wait_for_report(): return false
	return await finish_night(expected)

func alt_last(expected: String) -> bool:
	# Use the isolated save made before securing proof in chapter five.
	# This exercises actual branch restoration after a later ending and retry.
	if not await select_action("retry"): return false
	await load_manual()
	if not check(game.shift.chapter==5 and "copy" in game.shift.state.active,"Restore the earlier chapter before testimony"): return false
	if not check(game.shift.state.casualties==0 and not game.shift.state.results.has("copy"),"Later losses and reports discarded on load"): return false
	for _i in 24:
		if not game.shift.ending.is_empty(): break
		if not await standby(): return false
		await frames(4)
		if "slope" in game.shift.state.active and not game.shift.state.read.has("slope") and expected!="low_count":
			if not await answer_red("slope"): return false
			if not await set_gate(2): return false
		elif "roll" in game.shift.state.active and not game.shift.state.read.has("roll") and expected=="relief":
			if not await answer_red("roll"): return false
			if not await order("roll","2174","bus"): return false
	return await finish_night(expected)

func finish_night(expected: String) -> bool:
	if not await wait_end_card(expected): return false
	await capture("campaign-ending-"+expected)
	print("Cases after chapter one ",game.shift.state.results.size()," / ending ",game.shift.ending_id," / casualties ",game.shift.state.casualties)
	check(game.shift.state.results.size()==game.shift.book.size() and game.shift.state.active.is_empty(),"All reports settled")
	check(game.shift.state.casualties==LOSSES[expected],"Casualties reflect the chosen responses for "+expected)
	return check(game.shift.time==13500,"End at 03:32 with "+expected)

func full_shift() -> bool:
	if not await opening(): return false
	for _i in 135:
		if not game.shift.ending.is_empty(): break
		if not await answer_pending(): return false
		if not check(game.shift.state.casualties==0,"No missed deadline"): return false
	if not await finish_night("long_book"): return false
	if not check(attended.size()==game.shift.book.size(),"Answer every campaign case"): return false
	for id in attended:
		check(game.shift.state.results.get(id)=="saved","Complete "+id)
	return true

func exercise_scene() -> void:
	var ok := await full_shift()
	check(ok,"Reach the end of all six chapters")
	if ok and branches:
		for outcome in ["staffed","chorus","county_line"]:
			if not check(await retry_last(outcome),"Retry into "+outcome): return
		for outcome in ["relief","lost_station","low_count"]:
			if not check(await alt_last(outcome),"Reload into "+outcome): return
