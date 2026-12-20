extends SceneTree
## Only a bounded, shaped preview of the player's journal belongs on the desk.
var desk
var page
var state := {"context":{"seen":{}},"time":940.}
var checks := 0
var errors := 0

func _init() -> void:
	call_deferred("run")

func verify(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(what)

func ink(text: String) -> void:
	state.notes = text
	desk.sync(state)
	page = desk.clipboard.leaf
	page.advance(.2)

func run() -> void:
	desk = load("res://duty/desk_papers.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	desk.sync({"notes":"PRIVATE", "title":true})
	verify(desk.clipboard.leaf==null,"Title cannot create a note surface")
	desk.sync({"notes":""})
	verify(desk.clipboard.leaf==null,"No resources on a blank first run")
	ink("12:03  /  Bus 7\r\n\nCall Cider\rTess\t1609")
	var view: SubViewport = page._view
	var paper: Node2D = page._paper
	var layout: TextParagraph = page._lines
	var texture: Texture2D = page.material_override.get_shader_parameter("letters")
	verify(page.visible and view.size==page.PAGE,"One physical writing surface")
	verify(view.disable_3d and view.transparent_bg and view.gui_disable_input,"No camera or input on the ink")
	verify(view.render_target_update_mode==SubViewport.UPDATE_ONCE,"Only draw after a change")
	verify(layout.get_line_count()==4 and layout.get_line_size(1).x==.0,"CR, CRLF and a deliberate blank line")
	verify(layout.get_line_range(2).x>layout.get_line_range(0).y,"A later row starts after the first")
	verify(page.global_basis.is_equal_approx(desk.clipboard.global_basis) and page.mesh.size.is_equal_approx(Vector2(.17,.1109)),"Angle follows the paper")
	var has_glyphs := true
	for code in range(32,127):
		has_glyphs = has_glyphs and page.PENCIL.has_char(code)
	verify(has_glyphs,"Every printable ASCII character available")
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	desk.sync(state)
	page.advance(.25)
	verify(view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"Unchanged journal skips drawing")
	for i in 1000:
		state.notes = "Field "+str(i)
		desk.sync(state)
		if i==0:
			view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	verify(page._pending and view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"A burst of edits collapses into one pending refresh")
	page.advance(.15)
	verify(not page._pending and layout.get_line_range(0).y==9,"Last edit applied")
	verify(page._view==view and page._paper==paper and page._lines==layout,"Canvas and shaper reused")
	verify(page.material_override.get_shader_parameter("letters")==texture,"The ink texture stays allocated")
	verify(page.get_child_count()==1 and view.get_child_count()==1,"No per-keystroke nodes")
	var many := "M".repeat(7995)+"2174!"
	ink(many)
	var count := layout.get_line_count()
	verify(page.visible and count>page.ROWS,"Long unbroken paste wraps by grapheme")
	verify(layout.get_line_range(count-1).y==512,"Shaping is bounded to the recent suffix")
	var bounded := true
	for i in count:
		bounded = bounded and layout.get_line_size(i).x<=layout.width+1.
	verify(bounded,"Pasted content remains inside the pencil margin")
	verify(state.notes==many,"The full journal survives preview clipping")
	ink("archive\n".repeat(990)+"last")
	verify(layout.get_line_count()==page.ROWS,"Only the last eight paragraphs are needed")
	verify(layout.get_line_range(page.ROWS-1).y==60,"Newest line included")
	ink("← 12:30\n雪 と 雨\nСкорая помощь\nآخر مكالمة ١٧\nΠοταμός\nLínea 0188\nCafé / café\n#2 • NORTH")
	verify(layout.get_line_count()==page.ROWS,"Mixed writing systems on separate rules")
	var measured := true
	for i in page.ROWS:
		measured = measured and layout.get_line_size(i).x>0. and layout.get_line_size(i).x<layout.width
	verify(measured,"Fallback scripts shaped with a measurable advance")
	ink("🚌\t📞\n"+"é".repeat(390))
	verify(page.visible and layout.get_line_count()>0,"Combining marks and supplementary characters")
	ink("   \t\n  ")
	verify(not page.visible,"Whitespace alone leaves the pad empty")
	ink("OLD SAVE")
	state.notes = "pending"
	desk.sync(state)
	state.context = {"seen":{}}
	state.notes = "NEW"
	desk.sync(state)
	verify(page.visible and layout.get_line_range(0).y==3,"Restore replaces the old ink without waiting for a typing pause")
	state.notes = "private information"
	desk.sync(state)
	state.title = true
	desk.sync(state)
	verify(not page.visible and not page._pending and page._input=="","Title clears the private preview immediately")
	var blank := layout.get_line_count()==0 or (layout.get_line_count()==1 and layout.get_line_range(0)==Vector2i.ZERO)
	verify(blank and page._record==null,"No old shaped text or save reference remains")
	state.title = false
	state.notes = ""
	desk.sync(state)
	page.advance(.5)
	verify(not page.visible,"No previous writing at start of another shift")
	print("Notes checks: %d, failures: %d" % [checks,errors])
	quit(1 if errors else 0)
