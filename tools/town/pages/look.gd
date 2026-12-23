extends "../host/bot.gd"
## The pages over the real station: title, pause, keys, settings, book and notebook, and
## the wall map with the largest type and high contrast. Takes the save of the step with
## the first pin, which bot.gd keeps (KEEPS=1), from the data folder. Headless it only
## goes through them. ONLY=settings_0,keys,book takes these three.
##	PICTURES=/some/folder godot --path game --resolution 1280x720 --disable-render-loop --fixed-fps 15 --audio-driver Dummy -s ../tools/town/pages/look.gd
var only := Array(OS.get_environment("ONLY").split(",",false))
func picture(what: String):
	if only and what not in only: return
	await frames(3)
	print("PAGE  ",what,": ",_reads().left(700))
	if DisplayServer.get_name()=="headless": return
	var folder := OS.get_environment("PICTURES")
	DirAccess.make_dir_recursive_absolute(folder)
	for i in 2:
		await process_frame
		RenderingServer.force_draw()
	root.get_texture().get_image().save_png(folder.path_join(what+".png"))
	note("PICTURE "+what)
func _reads() -> String:
	var out := []
	for page: Control in [g.menu,g.documents,g.hud]:
		for each in page.find_children("*","Label",true,false)+page.find_children("*","Button",true,false):
			if not each.is_queued_for_deletion() and each.is_visible_in_tree() and each.text!="" and each.modulate.a>.05: out.append(each.text.replace("\n"," "))
	return " | ".join(out)
func sheet(id: String, what: String):
	if only and what not in only: return
	g.use(id,false)
	await frames(45)
	if g.modal!=id: fail("%s is not open" % id)
	await picture(what)
	if id=="notes":
		g._panel_command("listen_log")
		await picture("notebook_said")
	g._close()
	await frames(8)
func run():
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.ui_ready: await process_frame
	await frames(20)
	await picture("title")
	for each in JSON.parse_string(FileAccess.get_file_as_string("user://steps.json")):
		if event_of(each.step)!="pin:Cider": continue
		g._load_slot(each.slot,"town")
		break
	night = g.shift
	await frames(12)
	await quiet()
	await frames(45)
	g._pause()
	await picture("pause")
	g._command("help")
	await picture("keys")
	g._command("help_page|1")
	await picture("keys_later")
	g._command("back")
	g._command("settings")
	for i in 5:
		g._command("tab|%d" % i)
		await picture("settings_%d" % i)
	g._command("back")
	if g.mode!="play": g._resume()
	await sheet("directory","book")
	await sheet("notes","notebook")
	g.prefs.contrast = true
	g.prefs.caption_size = 34
	g._apply()
	await sheet("map","map_large")
	note("end: fails %d" % fails)
	g._shut()
	await create_timer(1.).timeout
	quit(int(fails>0))
