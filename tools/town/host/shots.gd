extends "bot.gd"
## Photographs the saves that bot.gd has kept (KEEPS=1), one picture for every
## step, with the thing in sight that he speaks of.
##
##	KEEPS=1 UNTIL=house DATA=steps run.sh bot.gd
##	SHOW=1 SIZE=1920x1080 DATA=steps KEEP=1 PICTURES=/some/folder run.sh shots.gd 2400
##
## ONLY=door,sheet takes only pictures with one of these in their names. The first
## picture takes five minutes, every other one twenty seconds.
const NAMES := {"ring:intro_first":"first_ring","offer:yes":"answer_him","use:speaker":"speaker_key","look:map":"wall_map",
	"use:sheet":"sheet_under_the_lamp","ring:bus_river":"red_phone","pin:Cider":"find_the_bridge","dial:2174":"call_bus_7",
	"offer:which":"warn_him","look:window":"look_out","use:flashlight":"flashlight_by_the_hall","did:torch":"turn_on_the_light",
	"use:handset":"hand_radio","help":"call_him","there:yard":"front_door","place:box_lift":"yard_call_box",
	"place:window_seen":"your_window","place:truck_key":"coin_return","place:pipe":"loose_pipe","ring:cal_ten":"phone_rings_inside",
	"offer:go":"what_to_tell_cal","ring:owen_red":"red_phone_again","pin:School":"first_pin",
	"look:glass":"look_at_the_door","call:_knock":"he_knocks","call:_run_clock":"the_morning","use:door":"open_the_door"}
func seconds(s: float):
	for i in ceili(s*float(OS.get_environment("FPS") if OS.get_environment("FPS")!="" else "15")): await process_frame
func picture(what: String):
	var folder := OS.get_environment("PICTURES")
	_shots += 1
	DirAccess.make_dir_recursive_absolute(folder)
	for i in 2:
		await process_frame
		RenderingServer.force_draw()
	var file := "%s/%02d_%s.png" % [folder,_shots,what]
	root.get_texture().get_image().save_png(file)
	print("%6.1f  PICTURE %s   (%d MB, of it %d for textures)" % [Time.get_ticks_msec()/1000.,file.get_file(),_megabytes(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576])
	if g.in_game: print("        goal: %s | caption: %s | word: %s | answers: %s" % [g.host.goal(),g.hud.speech.text.left(80),g.player.target,str(g.shift.offered.keys())])
## What the whole program holds.
func _megabytes() -> int:
	for line in FileAccess.get_file_as_string("/proc/self/status").split("\n"):
		if line.begins_with("VmRSS"): return line.to_int()/1024
	return 0
func subject(step: Array) -> String:
	if step.is_empty(): return "door" if not g.town.away() else ""
	match step[0]:
		"ring": return step[1]
		"ask":
			var first: String = step[2].get_slice("|",0)
			var what := first.get_slice(":",1)
			match first.get_slice(":",0):
				"use","look","place": return what
				"pin": return "map"
				"dial": return "directory"
				"there": return "door"
	return ""
func run():
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.ui_ready: await process_frame
	await seconds(1.)
	var only := Array(OS.get_environment("ONLY").split(",",false))
	if only.is_empty() or "title" in only: await picture("title")
	else: _shots += 1
	var done := {}
	for each in JSON.parse_string(FileAccess.get_file_as_string("user://steps.json")):
		var event := event_of(each.step)
		var name_: String = NAMES.get(event if not event.begins_with("offer:") else event.get_slice(",",0),"")
		if name_=="" or done.has(name_):
			# Under way, and what comes a second time: called after what is to do.
			if each.goal=="" or (event!="" and only.is_empty()): continue
			name_ = "%s_%s" % [each.at if each.at else "station",each.goal.to_lower().trim_suffix(".").replace(" ","_").validate_filename()]
		done[name_] = true
		if not only.is_empty() and not only.any(func(part): return part in name_):
			_shots += 1
			continue
		g._load_slot(each.slot,"town")
		night = g.shift
		await seconds(.8)
		# A load puts the receiver down, and then they call again.
		for i in 60:
			if night.state.get("cut","")=="" and (night.offered or not event.begins_with("offer:")): break
			if night.ringing!="": await use(night.ringing)
			if g.dialogue.busy() and event.begins_with("offer:"): g.dialogue.skip()
			await seconds(.2)
		if event=="ring:intro_first": await picture("inside_the_front_door")
		await pose(each.step,event)
		await seconds(.8)
		if event=="call:_run_clock":
			# The hands need twelve seconds to ten to seven.
			while night.dawn<.97 and event_of(night._step())==event: await process_frame
		await picture(name_)
		if event=="pin:School":
			g._panel_command("read")
			await seconds(.2)
			g._panel_command("pin|School")
			await seconds(.2)
			g._panel_command("read")
			await seconds(.6)
			await picture("the_school_is_marked")
	g._shut()
	await create_timer(1.).timeout
func pose(step: Array, event: String):
	if night.offered:
		if g.modal=="" and not g.town.away(): aim(find("red" if g.items.receiver=="red" else "beige").global_position)
		return
	var what := subject(step)
	if event in ["look:glass","call:_knock"]:
		if g.player.seated:
			g.player.get_up()
			await seconds(1.4)
		g.player.position = Vector3(.1,.005,5.2)
		g.player.face(PI,-.02)
		return
	if event in ["call:_run_clock","use:door"]: what = "window"
	if what=="" : return
	if what=="door" and not g.town.away():
		if g.player.seated:
			g.player.get_up()
			await seconds(1.4)
		g.player.position = Vector3(.1,.005,6.3)
		g.player.face(PI,-.05)
		return
	var node := find(what)
	if not node:
		fail("nothing called "+what)
		return
	var at := node.global_position
	for shape in node.find_children("*","CollisionShape3D",true,false): at = shape.global_position
	aim(at)
	await frames(4)
	if g.player.target!=what:
		await reach(what)
		aim(at)
	if what=="map":
		await key(KEY_E)
		await seconds(.5)
