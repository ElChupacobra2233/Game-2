extends SceneTree
## Exercise the live title controls and the seated introduction separately
## from the room. -- --dir=/path saves typography proofs on a real display.
const Menu = preload("res://ui/menu.gd")
const Hud = preload("res://ui/hud.gd")
const Keys = preload("res://controls.gd")
const Shift = preload("res://sim/shift.gd")
const SIZES := [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(1280,800),Vector2i(2560,1080)]
var menu := Menu.new()
var hud := Hud.new()
var failures := 0
var checks := 0
var proofs := ""

func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir=") and DisplayServer.get_name()!="headless":
			proofs=arg.trim_prefix("--dir=")
			DirAccess.make_dir_recursive_absolute(proofs)
	run.call_deferred()

func check(ok:bool, why:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=10: push_error("%s • %s"%[root.size,why])

func save_proof(id:String) -> void:
	if proofs=="" or root.size!=SIZES[0]: return
	RenderingServer.force_draw(true)
	check(root.get_texture().get_image().save_png(proofs.path_join(id+".png"))==OK,id)

func layout() -> void:
	var boxes: Array[Rect2] = []
	for control in menu.get_children():
		if control is Button or control is Label or (control is TextureRect and control.texture==Menu.TITLE):
			var box:Rect2=control.get_global_rect()
			var description:String=str(control.text) if not control is TextureRect else "Title"
			check(root.get_visible_rect().encloses(box),description+" on screen")
			for other in boxes:
				check(not box.intersects(other),description+" has its own space")
			boxes.append(box)
			if control is Button:
				var font:Font=control.get_theme_font("font")
				var width:float=font.get_string_size(control.text,HORIZONTAL_ALIGNMENT_LEFT,-1,control.get_theme_font_size("font_size")).x
				check(width+30<=box.size.x,description+" fits on a single line with focus")

func key(code:Key) -> void:
	for down in [true,false]:
		var k:=InputEventKey.new()
		k.keycode=code
		k.physical_keycode=code
		k.pressed=down
		root.push_input(k,true)
		await process_frame

func focus() -> String:
	var item:=root.gui_get_focus_owner()
	return item.get_meta("command","") if item else ""

func offered() -> Array:
	return menu.actions.map(func(b): return b.get_meta("command"))

func titles() -> void:
	# A night that has ended keeps its place in the list. A new one comes first.
	for night in ["","open","over","closed"]:
		var saved:bool = night!=""
		var resume:bool = night in ["open","over"]
		for extended in [false,true]:
			for archive in [false,true]:
				if night=="": menu.front(false,archive,extended)
				else: menu.front(true,archive,extended,night)
				await process_frame
				layout()
				check(focus()==("continue" if night=="open" else "new"),"First action follows saved progress "+night)
				check(offered().count("continue")==int(resume) and offered().count("new")==1,"Way back / "+night)
				if resume:
					var words:Array = menu.actions.map(func(b): return b.text)
					check(words.has("Last decision")==(night=="over") and words.has("Continue demo" if extended else "Continue")==(night=="open"),"Say what it goes back to / "+night)
				if extended:
					await key(KEY_RIGHT)
					check(focus()=="campaign_menu","Adjacent extended action")
					await key(KEY_LEFT)
					check(root.gui_get_focus_owner()==menu.first,"Return from extended")
				await key(KEY_DOWN)
				check(focus()=={"open":"new","over":"continue"}.get(night,"settings"),"Vertical navigation stays in the list "+night)
				if extended and archive and saved: save_proof("returning" if night=="open" else "returning-"+night)
		if saved: menu.campaign(true,6,night)
		else: menu.campaign(false,6)
		await process_frame
		layout()
		check(focus()==("campaign_continue" if night=="open" else "campaign_new"),"Earlier Extended shift has priority "+night)
		check(offered().count("campaign_continue")==int(resume) and offered()[-1]=="back","Extended way back / "+night)
		check(menu.actions.any(func(b): return b.text=="Last decision")==(night=="over"),"Extended wording / "+night)
		if saved: save_proof("extended" if night=="open" else "extended-"+night)
	menu.clear()

func introduction() -> void:
	var binding:Dictionary=Keys.STANDARD.duplicate()
	Keys.assign(binding,"use",KEY_INSERT)
	Keys.assign(binding,"log",KEY_PAGEDOWN)
	Keys.assign(binding,"seat",KEY_PAGEUP)
	var names:=Keys.names(binding)
	var first:String=Shift.new().objective
	for pad in [false,true]:
		hud.use_pad=pad
		hud.controls(names,true,true)
		hud.seated=true
		hud.opening()
		hud.frame(1.5,"","","",first,true,true)
		check(hud.intro.visible and not hud.objective.visible and not hud.hint.visible,"Chapter opens without tutorial overlay")
		hud.frame(4.0,"","","",first,true,true)
		check("red phone" in hud.objective.text and "cassette" in first and hud.objective.visible,"First task has a physical landmark")
		check(hud.hint.visible and "Stand" in hud.hint.text and "Move" not in hud.hint.text,"Seated controls")
		check(("View" in hud.hint.text) if pad else (names.use in hud.hint.text and names.seat in hud.hint.text and names.log in hud.hint.text),"Current device and remapped keys")
		hud.seated=false
		hud.frame(.1,"","","",first,true,true)
		check("Move" in hud.hint.text and "Sit" in hud.hint.text,"Movement updates helpers")
		hud.waiting_at_crt=true
		hud.frame(.1,"crt","","",first,true,true)
		check("wait" in hud.prompt.text and hud.prompt.get_combined_minimum_size().x<=hud.prompt_bg.size.x,"Safe waiting action fits with the longest use label")
		hud.frame(.1,"crt","","",first,false,true)
		check("wait" not in hud.prompt.text and not hud.objective.visible,"Guide opt-out")
		hud.waiting_at_crt=false
		hud.frame(.1,"crt","","red",first,true,true)
		check("wait" not in hud.prompt.text,"Never offer to ignore a red call")
		hud.caption("Kit","By the way, the coffee’s fresh.",34)
		hud.frame(.1,"tape","","",first,true,true,true)
		check(not hud.hint.visible and not hud.objective.visible,"Leave large captions clear")
		hud.caption("","",34)

func crossing_record() -> void:
	# The three audible clues can land together at the top of RECENT TRAFFIC.
	var desk:=preload("res://ui/console.gd").new()
	root.add_child(desk)
	var calls:=["00:03:00   Red phone"]
	for line in ["0","4","5"]:
		calls.append("00:03:26   Bus 7   /   "+Shift.BUS_CLUES["heard:bus_river_"+line])
	desk.on_glass("BUS 7",calls,{"replay:bus":"00:12:00   BUS 7   •   PLAY"})
	for n in 3: await process_frame
	var frame:=desk.history_scroller.get_global_rect()
	var list:=desk.history_scroller.get_child(0)
	for i in 3:
		var row:Label=list.get_child(i)
		check(row.text==calls[3-i] and frame.encloses(row.get_global_rect()),"Whole traffic clue visible  "+row.text)
	check(frame.end.y<=desk.global_position.y+550.,"Traffic clears the ruled footer")
	check(desk.history_scroller.get_v_scroll_bar().visible,"Older calls remain scrollable")
	save_proof("crossing-log")
	desk.queue_free()
	await process_frame

func run() -> void:
	root.add_child(menu)
	root.add_child(hud)
	for size in SIZES:
		root.size=size
		await process_frame
		hud.hide()
		await titles()
		await crossing_record()
		hud.show()
		introduction()
	menu.queue_free()
	hud.queue_free()
	await process_frame
	print("First impression   %d checks   %d failures"%[checks,failures])
	quit(int(failures>0))
