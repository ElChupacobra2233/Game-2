extends "first.gd"
## No standby or speech skipping. The same controls as first.gd, with a live
## deadline while the dispatcher checks notes, the terminal or a window.
const ALARMS := {"bus":960.0,"medic":1320.0,"relay":1890.0,"self":2460.0}
var echoes := ""
var first_echo := -1.0
var waiting := 0.0

func hear_clip(clip: String) -> void:
	if not clip.begins_with("echo_") or game.modal=="pair": return
	if first_echo<0.: first_echo=game.shift.time
	echoes += clip.trim_prefix("echo_")
	check(game.items.receiver=="" and not game.dialogue.busy() and game.shift.ringing=="","Hear the idle digits without masking an emergency")

func mark_line(id: String, who: String, words: String) -> void:
	super.mark_line(id,who,words)
	if id in ["fire_safe_0","relay_cleared_0"]:
		var eta: float = game.shift.state.medic_eta if id=="fire_safe_0" else game.shift.state.relay_eta
		check(absf(game.shift.time-eta)<.1,"Dispatch hears the crew arrive on time • "+id)

func handover() -> bool:
	details=true
	game.director.pair.tone.connect(hear_clip)
	return await super.handover()

func change_view(id: String) -> bool:
	if id=="medic": return check(game.modal=="crt","Keep the revised bus recording on the terminal")
	await dismiss()
	if id=="bus":
		if pad: await press(JOY_BUTTON_BACK)
		else: await tap(KEY_TAB)
		if not check(game.modal=="notes","Review handover in the notebook"): return false
		if not pad:
			await click(game.documents.editor.get_global_rect().get_center())
			if not check(game.documents.editor.has_focus(),"Focus the notes editor"): return false
			await type_text("pine rest 3")
			check(game.items.notes=="pine rest 3","Record the available rooms")
		if not await select_action("listen_log"): return false
		return check(game.documents.log_voices,"Review the call log before midnight")
	if id=="self":
		if not await walk(-2.57,1.24): return false
		if not await interact("window"): return false
		return check(game.modal=="window","Wait for Tess at the west window")
	return check(game.modal=="","Leave the receiver down during the return signal")

## Cal rings into the long wait for the exchange. Nobody touches the phone.
func callers() -> Array:
	return ["medic","relay"]

func reach_report(id: String) -> bool:
	if not check(control("act|advance")!=null,"Standby is available before "+id): return false
	if not await change_view(id): return false
	var start := elapsed()
	var longest := 0
	var silence := 0
	var position: String = game.modal
	var stamp: float = ALARMS[id]
	var bells := {}
	for _i in 60*600:
		if game.shift.ringing!="" and game.shift.called_back=="" or game.shift.time>stamp+.2: break
		if game.shift.called_back!="":
			var from: float = bells.get(game.shift.called_back,[game.shift.time])[0]
			bells[game.shift.called_back]=[from,game.shift.time]
			if game.modal!=position or game.hud.objective.visible and "telephone" in game.hud.objective.text:
				return check(false,"A ring-back changes nothing in front of her")
		if game.dialogue.busy() or game.director.pair.playing or game.shift.ringing!="": silence=0
		else:
			silence+=1
			longest=maxi(silence,longest)
		await process_frame
	waiting+=elapsed()-start
	print("Before %s • %.1fs with no interaction, %.1fs longest gap between dialogue and line tones" % [id,elapsed()-start,longest/60.])
	if not check(game.shift.ringing=="red" and absf(game.shift.time-stamp)<.1,"Exact red alarm for "+id): return false
	if not check(bells.keys()==(["2174"] if id=="relay" else []),"Who rang meanwhile: "+str(bells)): return false
	for who in bells:
		print("  %s rang from %.1f to %.1f, and nobody answered" % [who,bells[who][0],bells[who][1]])
		check(absf(bells[who][1]-bells[who][0]-39.5)<.1 and str(game.shift.history).count("LINE 1   /   %s   /   no answer" % who)==1,"One ring and one row for "+who)
	if not check(game.modal==position and not game.standing_by,"Alarm leaves the current view intact"): return false
	await frames(12)
	check(game.hud.bell.is_visible_in_tree() and "RED" in game.hud.bell.text,"Visible ringing over "+position)
	await snapshot("alarm-over-"+id)
	if id=="bus" and not pad: check(game.items.notes=="pine rest 3","The call did not clear the notes")
	if id=="relay":
		check(echoes=="2174","The beige line repeats Cal’s four digits by itself")
		check(absf(first_echo-game.director.pair.reel.stamp-540.)<.1,"Exactly nine minutes from the first digit")
	if id=="self":
		for cue in ["fire_safe_0","relay_cleared_0"]:
			check(spoken.count(cue)==1,"Exactly one arrival report • "+cue)
	if not game.modal.is_empty(): await dismiss()
	if id=="self" and not await walk(0,1.24): return false
	return check(game.modal=="","Free to answer the "+id+" call")

func exercise_scene() -> void:
	await super.exercise_scene()
	if failures: return
	check(elapsed()>=1740 and elapsed()<1810,"Uninterrupted alarm schedule plus closing scene")
	print("No standby • %.1fs waiting for the four alarms across %.1fs of fixed frames" % [waiting,elapsed()])
