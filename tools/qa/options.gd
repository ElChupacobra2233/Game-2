extends SceneTree
## Settings persistence, reassignments, sentinels, controller loss and context shortcuts.
const Keys=preload("res://controls.gd")
var g
var m
var checks:=0
var failed:=0
var output:=ProjectSettings.globalize_path("res://../build/options")
var proof:=DisplayServer.get_name()!="headless"

func _init()->void: call_deferred("run")

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func press(code:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		root.push_input(e,true)
	await process_frame

func screenshot(id:String)->void:
	await process_frame
	await process_frame
	if not proof: return
	RenderingServer.force_draw(true)
	check(root.get_texture().get_image().save_png(output.path_join(id+".png"))==OK,"Saved "+id)
	print("Saved ",id)

func assign(id:String,k:Key)->void:
	g._command("bind|"+id)
	check(m.capture_key==id,"Capture "+id)
	await press(k)
	check(m.capture_key=="" and g.prefs.keys_map[id]==k,"Assign "+id)
	check(m.widgets[id].text==Keys.name_of(k),"Visible assignment "+id)

func controls_fit()->void:
	var screen:=root.get_visible_rect()
	for item in m.actions:
		if not item.is_visible_in_tree(): continue
		var what:String=item.get_meta("command")
		check(screen.encloses(item.get_global_rect()),"Visible "+what)
		check(item.get_combined_minimum_size().y<=item.size.y,"Tall enough "+what)
	for id in m.widgets:
		var rect:Rect2=m.widgets[id].get_global_rect()
		check(screen.encloses(rect),"Visible "+str(id))
		for other in m.widgets:
			if other!=id: check(not rect.intersects(m.widgets[other].get_global_rect()),"Overlap "+str(id))

## High contrast changed over an open page changes the page.
func page_under_pause()->void:
	for id in ["directory","notes"]:
		g.use(id,true)
		if id=="notes":
			g.documents.editor.insert_text_at_caret("tw")
			await process_frame
			g.documents.editor.set_caret_column(1)
			g.documents.editor.grab_focus()
		else: g.documents.change_zoom(1.25)
		for i in 2:
			g._pause()
			g._command("settings")
			g._command("tab|3")
			g._command("toggle|contrast")
			g._command("back")
			g._resume()
			await process_frame
			check(is_instance_valid(g.documents.light)!=g.prefs.contrast,"The lamp over "+id+", high contrast %s"%g.prefs.contrast)
			check(g.modal==id and g.documents.visible,"Still open "+id)
			if id=="notes": check(g.documents.editor.has_focus() and g.documents.editor.text=="tw" and g.documents.editor.get_caret_column()==1,"Still writing, %s, %s, %d"%[root.gui_get_focus_owner(),g.documents.editor.text,g.documents.editor.get_caret_column()])
			else: check(is_equal_approx(g.documents.zoom_factor,1.25),"Still as close")
		if id=="notes":
			g.documents.editor.text=""
			g.items.notes=""
		g._close()

## Whatever key Use has, the bar over the desk map keeps its word.
func desk_map_keys()->void:
	var kept:Dictionary=g.prefs.keys_map.duplicate()
	for code in [KEY_U,KEY_SPACE,KEY_Q,KEY_T,KEY_M,KEY_H]:
		g.prefs.keys_map=Keys.STANDARD.duplicate()
		Keys.assign(g.prefs.keys_map,"use",code)
		g._apply()
		g.items.markers.clear()
		var view=g.field_view
		var name_of:=Keys.name_of(code)
		g.use("atlas")
		var legends:Array=view._labels().map(func(l): return l.get_slice("  ",0))
		check(legends.all(func(l): return legends.count(l)==1),"One word for each key, Use on %s: %s"%[name_of,legends])
		await press(code)
		match code:
			KEY_U: check(g.items.markers.size()==1,"U marks")
			KEY_SPACE,KEY_Q,KEY_T: check(g.modal=="map" and g.items.markers.is_empty(),name_of+" turns to the page")
			KEY_M: check(view.held and g.items.markers.is_empty(),"M lifts the bus")
			KEY_H: check(g.items.markers.is_empty(),"H is for the controls")
		if code==KEY_M: await press(code)
		if g.modal=="atlas" and code!=KEY_U:
			await press(KEY_ENTER)
			check(legends[0]==Keys.name_of(KEY_ENTER) and g.items.markers.size()==1,"Enter marks")
		while g.modal!="": g._close()
	g.items.markers.clear()
	g.prefs.keys_map=kept
	g._apply()

func run()->void:
	DirAccess.make_dir_recursive_absolute(output)
	g=preload("res://main.tscn").instantiate()
	g.record.directory="user://qa-options-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(g.record.directory)
	g.record.write("settings",{"master":10.,"field":-2.,"caption_size":INF,"subtitles":"false","limit":21,"drawn":-1,"resolution":.7,"keys_map":{"log":KEY_W}})
	root.add_child(g)
	m=g.menu
	var original_size:=root.size
	for size in [Vector2i(1280,800),Vector2i(1920,1080),original_size]:
		root.size=size
		await process_frame
		check(g.pressed.get_global_rect().is_equal_approx(root.get_visible_rect()),"The door's glass fills "+str(size))
	g.curtain=0
	check(g.prefs.master==1 and g.prefs.field==50 and g.prefs.limit==0 and g.prefs.drawn==0 and g.prefs.subtitles and g.prefs.caption_size==23,"Invalid settings recover")
	check(g.player.keys==Keys.STANDARD,"Duplicate binding repaired")
	check(g.menu.BOLD.fallbacks.has(g.menu.MONO),"Bundled fallback for markers")
	await screenshot("front")
	g._read_prefs({})
	g._apply()
	g._command("settings")
	for page in m.CATEGORIES.size():
		g._command("tab|"+str(page))
		check(m.category==page and root.gui_get_focus_owner()==m.first,"Initial focus "+str(page))
		if page==0:
			m.widgets.caption_size.value=34
			m.widgets.effects.value=0.
			check(AudioServer.get_bus_volume_db(g.sound._index("room")) < -90.0,"Mute rings and effects")
			check(AudioServer.get_bus_volume_db(g.sound._index("speech")) > -1.0,"Keep voice clear")
			m.widgets.effects.value=.72
			m.widgets.ambience.value=0.
			check(AudioServer.get_bus_volume_db(g.sound._index("weather")) < -90.0,"Mute ambience and score")
			check(is_equal_approx(AudioServer.get_bus_volume_linear(g.sound._index("room")),.72),"Keep bells on")
			m.widgets.ambience.value=.82
			check(not m.preview.get_global_rect().intersects(m.widgets.caption_size.get_global_rect()),"Caption preview clears options")
		if page==1:
			g._command("cycle|limit")
			check(g.prefs.limit==1 and m.widgets.limit.text=="30","Frame limit choice")
			check(Engine.max_fps==30,"The engine keeps to it")
			check(m.widgets.drawn.text=="Automatic","The computer chooses the resolution")
			for share in ["100%","90%","80%","70%","60%"]:
				g._command("cycle|drawn")
				check(m.widgets.drawn.text==share and is_equal_approx(m.DRAWN[g.prefs.drawn]*100.,float(share)),"3D resolution "+share)
				check(not g.resolution.automatic and is_equal_approx(root.scaling_3d_scale,m.DRAWN[g.prefs.drawn]),"Drawn at "+share)
			g._command("cycle|drawn")
			check(g.prefs.drawn==0 and is_equal_approx(root.scaling_3d_scale,1.),"Back to every pixel")
			check(g.resolution.automatic,"The computer chooses again")
			g._command("cycle|drawn")
			g._command("defaults")
			check(g.prefs.limit==0 and g.prefs.drawn==0,"Picture reset")
			check(Engine.max_fps==0 and g.resolution.automatic,"The engine as well")
		if page==3:
			g._command("toggle|contrast")
			g._command("toggle|stay")
			check(g.prefs.contrast and g.prefs.stay,"High contrast")
			check(g.prefs.pace and m.widgets.has("pace"),"The night passes for somebody who sits still")
			g._command("toggle|pace")
			check(not g.prefs.pace and not g.shift.passes and not g.director.vigil.on,"Or keeps its own time")
		await screenshot("options"+str(page))
		controls_fit()
	await assign("light",KEY_R)
	check(g.prefs.keys_map.turn==KEY_F,"Conflict swaps key")
	await assign("use",KEY_U)
	await assign("forward",KEY_UP)
	await assign("skip",KEY_H)
	await assign("log",KEY_J)
	await assign("pause",KEY_L)
	await assign("save",KEY_F6)
	await assign("load",KEY_F10)
	g._command("bind|turn")
	await press(KEY_1)
	check(m.capture_key=="turn" and g.prefs.keys_map.turn==KEY_F,"Keypad remains available")
	await screenshot("reserved")
	await press(KEY_ESCAPE)
	check(m.active=="settings" and m.capture_key=="","Cancel without exiting settings")
	await press(KEY_ESCAPE)
	var prefs:Dictionary=g.record.read("settings")
	check(prefs.keys_map==g.prefs.keys_map and prefs.stay and prefs.caption_size==34 and prefs.pace==false,"Save preferences")
	check(is_equal_approx(prefs.effects,.72),"Independent room level persists")
	g._read_prefs(prefs)
	g._apply()
	g._command("help")
	await screenshot("help")
	g._command("help_page|1")
	await screenshot("desk_help")
	g._command("back")
	# Nobody is told to hold what is pressed once.
	for hold in [false,true]:
		g.prefs.hold=hold
		g._apply()
		g._command("help_page|0")
		var words:Array=m.find_children("*","Label",true,false).filter(func(l): return not l.is_queued_for_deletion()).map(func(l): return l.text)
		check(("Hold Ctrl" in words)==hold and ("Ctrl" in words)!=hold and ("Hold right click" in words)==hold,"Hold buttons down %s in the help"%hold)
	g._command("back")
	g._command("credits")
	await screenshot("credits")
	g._command("back")
	g.begin()
	check(is_equal_approx(g.vignette.get_shader_parameter("fade"),1.),"Start of shift closes iris")
	g._process(.25)
	check(is_equal_approx(g.vignette.get_shader_parameter("fade"),.65),"Transition draws its intermediate state")
	for tick in 3: g._process(.25)
	check(g.curtain==0. and g.vignette.get_shader_parameter("fade")==0.,"Fully open on the first clear frame")
	g.hud.intro_timer=0
	g.hud.task_timer=0
	g.hud.shown_task=g.shift.objective
	g.hud.objective.text=g.shift.objective
	await physics_frame
	await screenshot("guidance")
	check(g.hud.keep_task and g.hud.solid_back.visible and g.hud.prompt.text.begins_with("U  "),"Prompt follows binding")
	await press(KEY_R)
	check(g.player.torch.visible and not g.player.turning,"New light key")
	await press(KEY_R)
	await press(KEY_J)
	check(g.modal=="notes","Log shortcut")
	g.documents.editor.grab_focus()
	await press(KEY_L)
	check(g.mode=="play","Typing does not pause")
	await press(KEY_TAB)
	check(g.modal=="","Tab leaves note editor")
	g.player.target="red"
	await press(KEY_U)
	check(g.items.receiver=="red","Lift receiver")
	await press(KEY_U)
	check(g.items.receiver=="","Replace receiver")
	await press(KEY_F6)
	check(g._has("manual"),"Custom save key")
	await press(KEY_F10)
	check(m.active=="confirm","Custom restore key")
	await press(KEY_ESCAPE)
	await press(KEY_ESCAPE)
	await press(KEY_L)
	check(g.mode=="pause","Pause with new key")
	await press(KEY_L)
	check(g.mode=="play","Resume with new key")
	await page_under_pause()
	await desk_map_keys()
	g.gamepad=true
	g._controller(5)
	g._controller_status(2,false)
	check(g.mode=="play","Ignore another controller")
	g._controller_status(5,false)
	check(g.mode=="pause","Pause on active controller loss")
	g._resume()
	check(g.player.device==g.documents.device and g.player.device==g.console.device,"Consistent device selection")
	for slot in ["auto","manual","checkpoint","settings","casebook"]: g.record.erase(slot)
	DirAccess.remove_absolute(g.record.directory)
	print("Options ",checks," checks, ",failed," failures")
	g.quitting=true
	await g.sound.drain()
	g.queue_free()
	await process_frame
	quit(int(failed>0))
