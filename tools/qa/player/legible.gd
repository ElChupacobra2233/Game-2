extends "first.gd"
## Check the complete spoken demo through the normal accessibility controls.
const ESSENTIAL_SOUNDS := {
	"bus_river_0":"crossing bell", "bus_river_2":"Children cry", "bus_river_4":"twice",
	"bus_saved_3":"air horn", "medic_blocked_0":"air horn", "relay_shock_0":"electrical hum",
	"bus_river_3":"Metal scrapes. Two clicks."
}
const TIMED := ["bus_river_3","cal_aftermath_1","behind_0"]
var sound_only := "--sound-cues" in OS.get_cmdline_user_args()
var sounds := {}
var layout := ""
var deadline := 0
var observed := {}
var sampled := 0
var overlays := {}

func choose_accessibility() -> bool:
	if not await select_action("settings"): return false
	if pad: await navigate(JOY_BUTTON_RIGHT_SHOULDER,3)
	elif not await select_action("tab|3"): return false
	if not check(game.menu.category==3,"Reach the accessibility category"): return false
	for item in ["flash_reduce","stay","contrast"]:
		if not await select_action("toggle|"+item): return false
		if not check(game.prefs[item],"Enable "+item): return false
	var size: HSlider = game.menu.widgets.caption_size
	if pad:
		await navigate(JOY_BUTTON_DPAD_DOWN,2)
		if not check(size.has_focus(),"Reach caption size by controller"): return false
		await navigate(JOY_BUTTON_DPAD_RIGHT,12)
	else:
		var bounds := size.get_global_rect()
		await click(Vector2(bounds.end.x-2,bounds.get_center().y))
	if not check(game.prefs.caption_size==34 and game.prefs.subtitles,"Use the largest captions"): return false
	if sound_only:
		if not await select_action("toggle|subtitles"): return false
		if not check(not game.prefs.subtitles,"Disable speech captions only"): return false
	await capture("legible-options")
	if not await select_action("back"): return false
	var saved: Dictionary = game.record.read("settings")
	if not check(game.menu.active=="title" and saved.get("caption_size")==34,"Save the largest caption size"): return false
	for key in ["stay","contrast","flash_reduce","subtitles"]:
		if not check(saved.get(key)==game.prefs[key],"Save "+key): return false
	return true

# Count only the part of a button that can actually be seen in a scroll view.
func visible_part(b: Control) -> Rect2:
	var area := b.get_global_rect()
	var parent := b.get_parent()
	while parent and area.has_area():
		if parent is Control and parent.clip_contents:
			area=area.intersection(parent.get_global_rect())
		parent=parent.get_parent()
	return area

func inspect_frame() -> void:
	if game.mode!="play": return
	var cue: String = game.dialogue.current.get("id","")
	if cue.is_empty():
		layout=""
		return
	var view: String = game.modal+"_"+cue
	var phase: int = game.dialogue._caption_phase
	if cue in TIMED: view += "_"+str(phase)
	# Wait for two layout passes and the host’s caption reservation.
	if layout!=view:
		layout=view
		deadline=Engine.get_process_frames()+6
		return
	if deadline!=Engine.get_process_frames(): return
	var hud = game.hud
	var caption: Rect2 = hud.caption_bg.get_global_rect()
	var spoken_line: Label = hud.speech
	var speaker: String = game.dialogue.current.speaker
	var words: String = game.dialogue.current.text
	# The archive keeps the whole sentence. The live performance carries
	# speaker locations and physical sounds that change within one take.
	if cue == "behind_0":
		if phase == 1 or (phase == 2 and sound_only):
			speaker = ""
			words = "[Chair creaks at the desk.]" if sound_only else "[A chair creaks.]"
		elif phase == 0:
			speaker = "Through the door"
			words = "Give me the book."
		else:
			speaker = "At the desk"
			words = "You can go home."
	elif cue in TIMED and phase == 1:
		speaker = ""
		words = "[Metal scrapes. Two clicks.]"
	observed[cue]=true
	sampled+=1
	if sound_only and not speaker.is_empty():
		check(not hud.caption_bg.visible,"Hide spoken words • "+view)
		return
	if speaker.is_empty(): sounds[cue]=spoken_line.text
	check(hud.speaker.text==speaker.to_upper() and hud.speaker.visible==(not speaker.is_empty()),"Speaker identification • "+view)
	check(hud.caption_bg.is_visible_in_tree() and spoken_line.text==words,"Caption text • "+view)
	check(spoken_line.get_theme_font_size("font_size")==34,"Caption size • "+view)
	check(spoken_line.get_line_count()<=spoken_line.get_visible_line_count() and root.get_visible_rect().encloses(caption),"Complete caption fits • "+view)
	check(not hud.solid_back.visible and not hud.objective.visible,"No task over speech • "+view)
	for panel in [game.console,game.menu,game.documents,game.feed]:
		if not panel.is_visible_in_tree(): continue
		for b in panel.actions:
			if not b.is_visible_in_tree(): continue
			var button_area := visible_part(b)
			if not button_area.has_area(): continue
			var conflict := caption.intersection(button_area)
			if conflict.size.x>2 and conflict.size.y>2:
				print("Overlay ",view," caption ",caption," button ",button_area)
				check(false,"Caption occludes "+b.get_meta("command","")+" • "+view)
				await capture("occlusion-"+view)
				return

func guide(term: String) -> bool:
	if not check(game.hud.solid_back.visible and game.hud.keep_task,"High contrast and persistent task during "+term): return false
	return super.guide(term)

func exercise_scene() -> void:
	if not await choose_accessibility(): return
	details=true
	process_frame.connect(inspect_frame)
	await super.exercise_scene()
	process_frame.disconnect(inspect_frame)
	if failures>0: return
	for overlay in ["directory","beige","red"]:
		check(overlays.has(overlay),"Exercise speech during "+overlay+" review")
	for cue in ESSENTIAL_SOUNDS:
		check(ESSENTIAL_SOUNDS[cue] in sounds.get(cue,""),"Preserve the sound clue • "+cue)
	for cue in spoken:
		check(observed.has(cue),"Sample the foreground line • "+cue)
	print("Cue layouts ",sampled," / unique foreground lines ",observed.size()," / sound captions ",sounds.size())

func speech() -> bool:
	var clip: String = game.dialogue.current.get("id","")
	if clip=="handover_0":
		if not await interact("directory"): return false
		await frames(12)
		if not check(game.modal=="directory" and game.hud.caption_bg.visible==(not sound_only),"Look up a contact while Kit is talking"): return false
		if pad: await press(JOY_BUTTON_Y)
		else: await tap(KEY_T)
		for _i in 7:
			if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
			else: await tap(KEY_EQUAL)
		await frames(28)
		if not check(game.documents.reading and game.documents.transcript_scale==36 and game.hud.caption_bg.visible==(not sound_only),"Read at the largest transcript size during the handover"): return false
		overlays.directory=true
		await capture("large-directory")
		await dismiss()
	elif clip in ["motel_0","bus_river_0"]:
		var phone: String=game.items.receiver
		if pad: await press(JOY_BUTTON_BACK)
		else: await tap(KEY_TAB)
		if not check(game.modal=="notes","Write during "+clip): return false
		if not pad:
			await click(game.documents.editor.get_global_rect().get_center())
			var note := "room " if phone=="beige" else "bus "
			await type_text(note)
			if not check(note in game.items.notes,"Type without interrupting "+clip): return false
		if not await select_action("listen_log"): return false
		await frames(46)
		if not check(game.documents.log_voices and game.hud.caption_bg.visible==(not sound_only or clip=="bus_river_0"),"Check the voice log while the caller continues"): return false
		overlays[phone]=true
		await capture("large-log-"+phone)
		await dismiss()
		await frames(5)
		if not check(game.items.receiver==phone and game.dialogue.busy(),"Stay on the "+phone+" line"): return false
	return await super.speech()
