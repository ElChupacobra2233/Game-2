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
	check(book.journal_size==32 and book.editor.get_theme_font_size("font_size")==32,"Restore large print "+tag)
	check(book.journal_rows.get_child(0).get_child(1).get_theme_font_size("font_size")==33,"Readable speech "+tag)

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
