extends "campaign.gd"
## Enter and edit a dispatch note without a physical keyboard, then switch
## between controls during the same edit. No fake save or simulated voice.
func default_controls() -> bool:
	return true

func keyboard(tag:String) -> bool:
	var book=game.documents
	var tray=book.note_keys
	if not check(game.modal=="notes" and tray and tray.is_visible_in_tree(),"Show controller keys "+tag): return false
	check(book.editor.has_focus() and not book.journal_scroll.visible,"Editor retains the caret "+tag)
	check(root.get_visible_rect().encloses(tray.get_global_rect()),"Whole tray visible "+tag)
	return check("B / Esc" in book.journal_help.text and "Erase" in book.journal_help.text,"Display dismissal and erase controls "+tag)

func folded(tag:String) -> bool:
	var book=game.documents
	if not check(game.modal=="notes" and not book.note_keys.visible,"Fold keys away "+tag):return false
	check(book.journal_scroll.visible and book.journal_toggle.visible,"Show log again "+tag)
	return check(focus()=="write_notes" and not book.editor.has_focus(),"Return focus to Write "+tag)

func stick(code:JoyAxis,direction:float) -> void:
	axis(code,direction)
	await frames(5)
	axis(code,0.)
	await frames(5)

func digit(n:int) -> void:
	var tray=game.documents.note_keys
	var signed_distance:=posmod(n-1-int(tray.cursor.x)+5,10)-5
	await navigate(JOY_BUTTON_DPAD_RIGHT if signed_distance>0 else JOY_BUTTON_DPAD_LEFT,absi(signed_distance))
	await press(JOY_BUTTON_A)

func exercise_scene() -> void:
	if not check(pad,"Use --pad for the controller route"):return
	if "--extended" in OS.get_cmdline_user_args():
		if not await enter_extended():return
	else:
		await press(JOY_BUTTON_A)
	await frames(410)
	if not await interact("tape"):return
	await frames(20)
	await press(JOY_BUTTON_BACK)
	if not check(game.modal=="notes" and focus()=="close","Open log with View"):return
	await press(JOY_BUTTON_DPAD_UP)
	await navigate(JOY_BUTTON_DPAD_LEFT,2)
	if not await activate("write_notes") or not keyboard("at handover"):return
	var book=game.documents
	var tray=book.note_keys
	if not check(game.hud.caption_bg.visible and not tray.get_global_rect().intersects(game.hud.caption_bg.get_global_rect()),"Type clear of Kit’s voice"):return
	var sentence:String=game.dialogue.current.id
	await stick(JOY_AXIS_LEFT_X,.32)
	check(tray.cursor==Vector2i.ZERO,"Resist small stick movement")
	await stick(JOY_AXIS_LEFT_X,.9)
	if not check(tray.cursor==Vector2i(1,0),"Move to 2 with the left stick"):return
	await press(JOY_BUTTON_A)
	for n in [1,7,4]: await digit(n)
	await press(JOY_BUTTON_Y)
	await digit(9)
	await press(JOY_BUTTON_X)
	if not check(game.items.notes=="2174 " and game.dialogue.current.get("id","")==sentence,"Type and correct a number without skipping the briefing"):return
	await navigate(JOY_BUTTON_DPAD_LEFT,2)
	await navigate(JOY_BUTTON_DPAD_DOWN,3)
	await press(JOY_BUTTON_A) # M
	await press(JOY_BUTTON_Y)
	await press(JOY_BUTTON_X)
	if not check(game.items.notes=="2174 M","Controller letter, space and backspace"):return
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	check(book.journal_size==20,"Enlarge text without closing the keypad")
	await capture("writing")
	await navigate(JOY_BUTTON_DPAD_DOWN,2)
	await press(JOY_BUTTON_A) # Return
	await navigate(JOY_BUTTON_DPAD_RIGHT,2)
	await press(JOY_BUTTON_A) # Aa
	await navigate(JOY_BUTTON_DPAD_UP,3)
	await press(JOY_BUTTON_DPAD_RIGHT)
	await press(JOY_BUTTON_A) # s
	await press(JOY_BUTTON_DPAD_RIGHT)
	await press(JOY_BUTTON_A) # d
	if not check(game.items.notes=="2174 M\nsd","New line and lower case"):return
	await stick(JOY_AXIS_RIGHT_X,-1.)
	if not check(book.editor.get_caret_column()==1,"Place caret inside a word"):return
	await navigate(JOY_BUTTON_DPAD_RIGHT,2)
	await press(JOY_BUTTON_A) # g
	if not check(game.items.notes=="2174 M\nsgd","Insert without replacing following text"):return
	await press(JOY_BUTTON_X)
	await stick(JOY_AXIS_RIGHT_Y,-1.)
	check(book.editor.get_caret_line()==0,"Right stick up reaches prior line")
	await stick(JOY_AXIS_RIGHT_Y,1.)
	check(book.editor.get_caret_line()==1 and book.editor.get_caret_column()==1,"Right stick down restores original line")
	var saved:Dictionary=tray.bookmark()
	await quicksave()
	if not keyboard("after pause and save"):return
	await press(JOY_BUTTON_A)
	check(game.items.notes.ends_with("sgd"),"Key after pause reaches the editor")
	await load_manual()
	if not keyboard("after load"):return
	tray=book.note_keys
	check(tray.bookmark()==saved and tray.lower,"Restore selected key and case")
	check(book.editor.get_caret_column()==1 and book.editor.get_caret_line()==1,"Restore caret inside the word")
	check(game.items.notes=="2174 M\nsd","Load written lines")
	await capture("restored")
	await dismiss()
	if not folded("with B"):return
	if not await activate("write_notes") or not keyboard("again"):return
	await type_text("pe")
	check(book.editor.has_focus() and not tray.visible and game.mode=="play","Hardware keyboard takes over without a shortcut")
	check(game.items.notes=="2174 M\nsped","Keep the first keyboard character")
	await press(JOY_BUTTON_A)
	if not keyboard("after using the physical keyboard"):return
	await tap(KEY_ESCAPE)
	if not folded("with Escape"):return
	if not await activate("write_notes") or not keyboard("with mouse present"):return
	var key:Vector2=tray.get_global_transform_with_canvas()*tray._rect(0,0).get_center()
	await click(key)
	check(game.items.notes=="2174 M\nspe1d","Click a digit at the caret")
	await click(tray.get_global_transform_with_canvas()*tray._rect(8,5).get_center())
	if not folded("using Done"):return
	await dismiss()
	check(game.modal=="" and game.items.notes=="2174 M\nspe1d","Leave the journal with edits intact")
	await frames(10)
	check(game.papers.clipboard.leaf._input==game.items.notes,"Physical white duty log follows controller edits")

	# Starting a fresh visit to Write must not insert in front of the last note.
	await press(JOY_BUTTON_BACK)
	await press(JOY_BUTTON_DPAD_UP)
	await navigate(JOY_BUTTON_DPAD_LEFT,2)
	if not await activate("write_notes") or not keyboard("on a fresh visit"):return
	check(book.editor.get_caret_line()==1 and book.editor.get_caret_column()==5,"Start after previous notes on a new visit")
	await press(JOY_BUTTON_A)
	check(game.items.notes=="2174 M\nspe1d1","Append the next digit to the last line")
	await dismiss()
	if not folded("on a fresh visit"):return
	await dismiss()
	check(game.modal=="","Leave notebook with B")
