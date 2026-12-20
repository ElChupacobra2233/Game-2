extends SceneTree
## Test the physical and controller writing paths against the same TextEdit.
## tools/qa/player/notes_pad.gd covers the complete station and save system.
const Papers=preload("res://ui/documents.gd")
const Hud=preload("res://ui/hud.gd")
const Board=preload("res://ui/note_keys.gd")
const REFS=["directory","map","photo","roster","evidence","timecard","archive"]
const TASK="Find the railroad crossing near the packing sheds. Check the evacuation list before calling."
var book:=Papers.new()
var speech:=Hud.new()
var checks:=0
var failures:=0
var last_note:=""

func _init() -> void:
	run.call_deferred()

func expect(value:bool,detail:String) -> void:
	checks+=1
	if value:return
	failures+=1
	push_error(detail)

func pressed(id:JoyButton) -> void:
	for state in [true,false]:
		var event:=InputEventJoypadButton.new()
		event.button_index=id
		event.pressed=state
		var handled:=book.note_input(event)
		if state:expect(handled,"Handle "+str(id))

func start(text:String="",saved:Dictionary={}) -> void:
	book.journal(text,["23:47   Shift opened."],TASK,"23:48:14",false,REFS,[],false,saved)
	if not book.note_keys:book.write_notes(true)
	await process_frame
	await process_frame
	expect(book.editor.has_focus(),"Editor retains native keyboard focus")
	expect(book.note_keys.visible and not book.journal_scroll.visible,"Log rolls away only while writing")

func verify_layout() -> void:
	await start("Pine Rest 6211\nBuckets of rocks  /  3 rooms")
	var tray:=book.note_keys
	for i in tray._caps.size():
		var ink:Color=Color.WHITE if i>=3 else book.INK
		var text:=ink.srgb_to_linear().get_luminance()
		for edge in [Board.KEY_LIGHT,Board.KEY_BASE]:
			var face:=tray._caps[i].bg_color.blend(edge).srgb_to_linear().get_luminance()
			var ratio:=(maxf(text,face)+.05)/(minf(text,face)+.05)
			expect(ratio>=4.5,"Key legend contrast on finish "+str(i))
	for row in 6:
		for col in range(0,10,2 if row==5 else 1):
			var key:=tray._rect(col,row)
			var caption:=tray._letter(col,row)
			var face:Font=book.BOLD if row==5 else book.MONO
			var size:=18 if row==5 else 22
			var width:=face.get_string_size(caption,HORIZONTAL_ALIGNMENT_CENTER,-1,size).x
			expect(width<key.size.x-5.,"Fit legend "+caption)
			expect(Rect2(Vector2.ZERO,tray.size).encloses(key),"Complete key "+caption)
			tray.cursor=Vector2i(col,row)
			pressed(JOY_BUTTON_DPAD_RIGHT)
			pressed(JOY_BUTTON_DPAD_LEFT)
			expect(tray.cursor==Vector2i(col,row),"Horizontal round trip "+caption)
			pressed(JOY_BUTTON_DPAD_UP)
			pressed(JOY_BUTTON_DPAD_DOWN)
			expect(tray.cursor==Vector2i(col,row),"Vertical round trip "+caption)
	var seen:={}
	tray.cursor=Vector2i.ZERO
	for row in 6:
		for col in (5 if row==5 else 10):
			var letter:=tray._letter(tray.cursor.x,tray.cursor.y)
			seen[letter]=true
			pressed(JOY_BUTTON_DPAD_RIGHT)
		pressed(JOY_BUTTON_DPAD_DOWN)
	expect(seen.size()==55,"Reach every key from one position")
	expect(tray.cursor==Vector2i.ZERO,"Wrap back to first digit")
	var line:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://sim/lines.json")).handover[1]
	for dims:Vector2i in [Vector2i(1280,720),Vector2i(1280,800),Vector2i(1024,768),Vector2i(1920,1080)]:
		root.size=dims
		await process_frame
		await process_frame
		for fs in [0,23,34]:
			speech.controls(preload("res://controls.gd").names(preload("res://controls.gd").STANDARD),fs==34,true)
			speech.frame(.1,"","","","",true,false)
			speech.caption(line.speaker,line.text if fs else "",maxi(fs,18))
			book.reserve(62.+2.5*fs if fs else 0.)
			await process_frame
			await process_frame
			speech.place_caption()
			var board:=tray.get_global_rect()
			var hint:=book.journal_help.get_global_rect()
			var detail:="%s / caption %d"%[dims,fs]
			expect(root.get_visible_rect().grow(.5).encloses(board),"Tray inside viewport "+detail)
			expect(root.get_visible_rect().grow(.5).encloses(hint),"Help inside viewport "+detail)
			expect(not speech.prompt_bg.visible,"Hide free-view prompts while writing "+detail)
			expect(book.journal_help.get_minimum_size().x<=1240.,"Whole controller hint fits "+detail)
			expect(not book.editor.get_global_rect().intersects(board),"Write outside keys "+detail)
			expect(not book.journal_task.get_global_rect().intersects(board),"Read task "+detail)
			for b in book.actions:
				if b.is_visible_in_tree():expect(not b.get_global_rect().intersects(board),"Clear "+b.text+" "+detail)
			if fs:
				var cap:=speech.caption_bg.get_global_rect()
				expect(not cap.intersects(board) and not cap.intersects(hint),"Leave captions visible "+detail)
			expect(book.editor.has_focus(),"Layout never interrupts typing "+detail)
	pressed(JOY_BUTTON_B)
	expect(book.journal_write.has_focus() and book.journal_scroll.visible,"Return to the Write button with B")
	book.reserve(0.)
	speech.caption("","",22)

func capacity() -> void:
	var full:="Call Kit\n"+"☂".repeat(7984)+"Taylor!"
	expect(full.length()==Board.LIMIT,"Eight thousand Unicode code points")
	await start(full)
	var editor:=book.editor
	expect(book.note_heading.text=="NOTEBOOK FULL","Show capacity without typing")
	editor.set_caret_line(1)
	editor.set_caret_column(2)
	pressed(JOY_BUTTON_A)
	pressed(JOY_BUTTON_Y)
	book.note_keys._press("Return")
	expect(editor.text==full,"Never overwrite the first or last letter while full")
	editor.select(1,2,1,3)
	pressed(JOY_BUTTON_A)
	await process_frame
	await process_frame
	var expected:=full.erase(11,1).insert(11,"1")
	expect(editor.text==expected,"A replacement is allowed at the limit")
	expect(last_note==expected,"Publish the corrected text")
	editor.insert_text_at_caret("77")
	await process_frame
	await process_frame
	expect(editor.text==expected and editor.get_caret_column()==3,"Protect existing text after a paste")
	pressed(JOY_BUTTON_X)
	await process_frame
	await process_frame
	expect(book.note_heading.text=="1 LEFT" and editor.text.length()==7999,"Erasing releases capacity")
	editor.insert_text_at_caret("B\nC")
	await process_frame
	await process_frame
	expected=full.erase(11,1).insert(11,"B")
	expect(editor.text==expected and last_note==expected,"Keep only the part of a multi-line paste that fits")
	expect(editor.get_caret_column()==3 and editor.get_caret_line()==1,"Keep the caret in the original sentence")
	pressed(JOY_BUTTON_B)
	expect(book.journal_write.has_focus(),"Leave a full notebook")

func wrapped_caret() -> void:
	await start("Kit 7\n"+"Hold at the Grange. ".repeat(6)+"\nCall 154.3")
	var editor:=book.editor
	var tray:=book.note_keys
	for height in [18,32]:
		book.journal_zoom(height-book.journal_size)
		await process_frame
		await process_frame
		var wraps:=editor.get_line_wrap_count(1)
		expect(wraps>1,"Test note wraps across several rows")
		editor.set_caret_line(0)
		editor.set_caret_column(3)
		for i in wraps+1:
			tray._caret(Vector2i.DOWN)
			expect(editor.get_caret_line()==1 and editor.get_caret_wrap_index()==i,"Follow visual row "+str(i))
		tray._caret(Vector2i.DOWN)
		expect(editor.get_caret_line()==2 and editor.get_caret_column()==3,"Reach next line at the original column")
		for i in wraps+2: tray._caret(Vector2i.UP)
		expect(editor.get_caret_line()==0 and editor.get_caret_column()==3,"Return through wrapped text")
		editor.set_caret_line(2)
		editor.set_caret_column(0)
		tray._caret(Vector2i.LEFT)
		expect(editor.get_caret_column()==editor.get_line(1).length(),"Left across newline")
		tray._caret(Vector2i.RIGHT)
		expect(editor.get_caret_line()==2 and editor.get_caret_column()==0,"Right across newline")

func restoration() -> void:
	await start("Lyle\nCheck the cellar")
	expect(book.editor.get_caret_line()==1 and book.editor.get_caret_column()==16,"Continue writing at the end of a fresh note")
	book.editor.set_caret_line(1)
	book.editor.set_caret_column(4)
	book.note_keys.cursor=Vector2i(7,3)
	book.note_keys.lower=true
	var saved:=book.journal_place()
	await start(book.editor.text,saved)
	expect(book.note_keys.cursor==Vector2i(7,3) and book.note_keys.lower,"Restore case and selected key")
	expect(book.editor.get_caret_line()==1 and book.editor.get_caret_column()==4,"Restore native editor caret")
	pressed(JOY_BUTTON_A)
	expect(book.editor.text=="Lyle\nChec,k the cellar","Restored typewriter edits at the saved position")
	book.close()
	book.journal("",[],TASK,"00:10",false,[],[],false,{"note_keys":{"key":Vector2i(-10,81),"lower":92}})
	expect(book.note_keys.cursor==Vector2i(0,5) and not book.note_keys.lower,"Clamp invalid optional fields")
	book.journal("Old save",[],TASK,"00:10",false)
	expect(not book.note_keys and book.first.has_focus(),"Do not open the tray for older saves")

func run() -> void:
	root.add_child(book)
	root.add_child(speech)
	book.use_pad=true
	speech.reading=true
	speech.instrument="notes"
	book.changed_notes.connect(func(text:String):
		expect(text.length()<=Board.LIMIT,"Never publish an overlong note")
		last_note=text)
	await verify_layout()
	await capacity()
	await wrapped_caret()
	await restoration()
	print("Controller keyboard • ",checks," checks, ",failures," failures.")
	quit(1 if failures else 0)
