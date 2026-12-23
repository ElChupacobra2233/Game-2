extends "campaign.gd"
## Exercise a personal note, accessible log and linked paper using actual input.
## On the controller route a keyboard types the note as on a docked handheld.
var full:bool="--extended" in OS.get_cmdline_user_args()

func default_controls() -> bool:
	return true

func font_step(larger:bool) -> void:
	if pad:
		await press(JOY_BUTTON_RIGHT_SHOULDER if larger else JOY_BUTTON_LEFT_SHOULDER)
		return
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=KEY_EQUAL if larger else KEY_MINUS
		e.physical_keycode=e.keycode
		e.ctrl_pressed=true
		e.pressed=down
		send(e)
		await frames(2)

func voice_place(offset:int,tag:String) -> void:
	var book=game.documents
	await frames(6)
	if not check(game.modal=="notes" and book.log_voices,"Return to Voices "+tag): return
	check(book.journal_scroll.scroll_vertical==offset,"Same testimony at the same position "+tag)
	check(focus()=="review|directory","Focus the open reference "+tag)
	# Her handwriting has smaller letters than type of the same size.
	check(book.journal_size==32 and book.penned(32)>=38 and book.editor.get_theme_font_size("font_size")==book.penned(32),"Restore large print "+tag)
	check(book.journal_rows.get_child(0).get_child(1).get_theme_font_size("font_size")==book.penned(32),"Readable speech "+tag)

func duty_copy(written:String) -> bool:
	var book=game.documents
	var caret:=Vector2i(book.editor.get_caret_column(),book.editor.get_caret_line())
	var duty:=control("review|duty")
	if not check(duty!=null and not duty.get_global_rect().intersects(book.editor.get_global_rect()),"Carbon copy beside the writing area"): return false
	if pad:
		await press(JOY_BUTTON_DPAD_UP)
		await press(JOY_BUTTON_DPAD_LEFT)
		if not await activate("review|duty"): return false
	else:
		await tap(KEY_UP)
		await tap(KEY_LEFT)
		if not check(focus()=="review|duty","Arrow keys reach Kit’s carbon"): return false
		await tap(KEY_ENTER)
	if not check(game.modal=="duty" and game.reference_open,"Open the duplicate"): return false
	check(book.sheet.texture==load("res://art/duty.png") and absf(book.sheet.size.aspect()-1100./1390.)<.001,"Portrait aspect and carbon stock")
	await capture("duty")
	if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
	else: await tap(KEY_EQUAL)
	check(book.zoom_factor>1.,"Enlarge the report")
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	check(book.reading and "Leave one line free." in book.typescript.text and written not in book.typescript.text,"Read only the filed log")
	await quicksave()
	await dismiss()
	if not check(game.modal=="notes" and focus()=="review|duty","Return to the same tab"): return false
	await load_manual()
	if not check(game.modal=="duty" and game.reference_open and book.reading and book.zoom_factor>1.,"Resume in the enlarged carbon reader"): return false
	await dismiss()
	check(focus()=="review|duty" and not book.editor.has_focus(),"Resume on the button instead of typing")
	check(caret==Vector2i(book.editor.get_caret_column(),book.editor.get_caret_line()) and book.editor.text==written,"Preserve writing and caret while reading the carbon")
	if pad:
		await press(JOY_BUTTON_DPAD_LEFT)
		if not await activate("write_notes"):return false
	else:
		await tap(KEY_LEFT)
		if not check(focus()=="write_notes","Reach Write from the carbon copy"):return false
		await tap(KEY_ENTER)
	if not check(book.editor.has_focus(),"Start a note with the focused button"):return false
	motion(control("review|duty").get_global_rect().get_center())
	await frames(3)
	await type_text("pe")
	check(book.editor.has_focus() and book.editor.text.length()==written.length()+2 and game.mode=="play","Pointer across duty copy keeps typing")
	await tap(KEY_BACKSPACE)
	await tap(KEY_BACKSPACE)
	check(book.editor.text==written,"Keep editing after returning to the ledger")
	if pad:
		await press(JOY_BUTTON_DPAD_UP)
	else:
		for down in [true,false]:
			var event:=InputEventKey.new()
			event.physical_keycode=KEY_TAB
			event.keycode=KEY_TAB
			event.pressed=down
			event.shift_pressed=true
			send(event)
			await frames(2)
	check(focus()=="write_notes" and game.modal=="notes","Exit the editor without closing the book")
	if not pad:
		await tap(KEY_TAB)
		await tap(KEY_TAB)
		if not await select_action("review|duty"):return false
		if not check(game.modal=="duty","Mouse opens yellow carbon"):return false
		await tap(KEY_E)
		check(game.modal=="notes" and focus()=="review|duty","Use key returns to the ledger")
	return true

func exercise_scene() -> void:
	if full:
		if not await enter_extended(): return
	elif pad: await press(JOY_BUTTON_A)
	else: await choose("new")
	await frames(420)
	if not await interact("tape"): return
	await frames(45)
	if not await interact("notes"): return
	if not check(game.modal=="notes","Write during the handover"): return
	var book=game.documents
	var start:String=book.journal_time.text
	if pad: await click(book.editor.get_global_rect().get_center())
	var written:="10-45  motel 6 - phone cal"
	await type_text(written)
	await tap(KEY_ENTER)
	await type_text("plate 7")
	written+="\nplate 7"
	await font_step(true)
	check(book.journal_size==20,"Enlarge without typing a plus")
	await font_step(false)
	check(book.journal_size==18,"Reduce without typing a minus")
	var first: Array = book.journal_rows.get_children().filter(func(row): return row is Label and "15 NOV 1997" in row.text)
	check(first.size()==1 and first[0].get_line_count()==1,"Begin the night on one line")
	check(game.items.notes==written and book.editor.text==written,"Keep two lines, spaces, digits and literal punctuation")
	await frames(80)
	check(book.journal_time.text!=start and book.journal_time.text=="DISPATCH   /   "+game.clock_text(),"Clock advances while taking notes")
	check(book.journal_task.text==game._goal(),"Show the current dispatch task")
	await capture("writing")
	await dismiss()
	await skip_speech()
	if not await interact("directory"): return
	await dismiss()
	if pad: await press(JOY_BUTTON_BACK)
	else: await tap(KEY_TAB)
	if not await select_action("listen_log"): return
	await frames(12)
	if not pad:
		if not await select_action("notes_larger"):return
		check(book.journal_size==20,"Mouse text size")
		if not await select_action("notes_smaller"):return
		check(book.journal_size==18,"Mouse reset")
	for i in 8: await font_step(true)
	check(book.journal_size==32,"Reach the largest type")
	if pad:
		axis(JOY_AXIS_RIGHT_Y,.9)
		await frames(20)
		axis(JOY_AXIS_RIGHT_Y,0.)
	else:
		for i in 3: await click(book.journal_scroll.get_global_rect().get_center(),MOUSE_BUTTON_WHEEL_DOWN)
	await frames(5)
	var offset:=int(book.journal_scroll.scroll_vertical)
	if not check(book.log_voices and offset>0,"Read earlier testimony"): return
	await capture("voices")
	if not await select_action("review|directory"): return
	await quicksave()
	await dismiss()
	await voice_place(offset,"from the reference")
	await font_step(false)
	await dismiss()
	await load_manual()
	if not check(game.modal=="directory" and game.reference_open,"Load a linked reference"): return
	await dismiss()
	await voice_place(offset,"after a reload")
	check(game.items.notes==written and book.editor.text==written,"Reload personal notes")
	await capture("restored")
	await dismiss()
	check(game.modal=="","Close the notebook")
	if pad: await press(JOY_BUTTON_BACK)
	else: await tap(KEY_TAB)
	if not await duty_copy(written):return
	await dismiss()
	check(game.modal=="","Close the notebook after reading the duplicate")
