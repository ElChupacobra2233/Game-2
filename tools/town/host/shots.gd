extends "bot.gd"
## Photographs the saves that bot.gd has kept (KEEPS=1), one picture for every
## step, with the thing in sight that he speaks of.
##
##	KEEPS=1 UNTIL=house DATA=steps run.sh bot.gd
##	SHOW=1 SIZE=1920x1080 DATA=steps KEEP=1 PICTURES=/some/folder run.sh shots.gd 2400
##
## ONLY=door,sheet takes only pictures with one of these in their names. The first
## picture takes five minutes, every other one twenty seconds. PLAIN=/other/folder
## takes each of them once more without a word on the glass, for a film.
const NAMES := {"ring:intro_first":"first_ring","offer:yes":"answer_him","use:speaker":"speaker_key","look:map":"wall_map",
	"use:sheet":"sheet_under_the_lamp","ring:bus_river":"red_phone","pin:Cider":"find_the_bridge","dial:2174":"call_bus_7",
	"offer:which":"warn_him","look:window":"look_out","use:flashlight":"flashlight_by_the_hall","did:torch":"turn_on_the_light",
	"help":"call_him","there:yard":"front_door","place:box_lift":"yard_call_box",
	"place:window_seen":"your_window","place:truck_key":"coin_return","place:pipe":"loose_pipe","ring:cal_ten":"phone_rings_inside",
	"offer:go":"what_to_tell_cal","ring:owen_red":"red_phone_again","offer:way":"after_owen_has_called","pin:School":"first_pin",
	"look:glass":"look_at_the_door","call:_knock":"he_knocks","call:_run_clock":"the_morning","use:door":"open_the_door"}
## Other looks at the same moment: a name, where she stands, and a point or a thing that
## she looks at.
const MORE := {
	"did:torch":[["lights_out",Vector3(-.2,.005,5.1),Vector3(.15,.95,0.)],["the_exit_sign",Vector3(0.,.005,3.6),Vector3(0.,1.5,8.)]],
	"help":[["light_in_the_hall",Vector3(0.,.005,3.6),Vector3(0.,1.1,8.)]],
	"there:yard":[["coat_in_the_beam",Vector3(.45,.005,4.35),"coat"],["yellow_coat",Vector3(.3,.005,5.1),"coat"]]}
## The answers of an offer may stand in any order.
func called(event: String) -> String:
	if not event.begins_with("offer:"): return NAMES.get(event,"")
	for answer_ in event.trim_prefix("offer:").split(","):
		if NAMES.has("offer:"+answer_): return NAMES["offer:"+answer_]
	return ""
func seconds(s: float):
	for i in ceili(s*float(OS.get_environment("FPS") if OS.get_environment("FPS")!="" else "15")): await process_frame
func picture(what: String):
	var folder := OS.get_environment("PICTURES")
	_shots += 1
	DirAccess.make_dir_recursive_absolute(folder)
	DirAccess.make_dir_recursive_absolute(OS.get_environment("PLAIN"))
	for i in 2:
		await process_frame
		RenderingServer.force_draw()
	var file := "%s/%02d_%s.png" % [folder,_shots,what]
	root.get_texture().get_image().save_png(file)
	print("%6.1f  PICTURE %s   (%d MB, of it %d for textures)" % [Time.get_ticks_msec()/1000.,file.get_file(),_megabytes(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576])
	if not g.in_game: return
	print("        goal: %s | caption: %s | word: %s | answers: %s" % [g.host.goal(),g.hud.speech.text.left(80),g.player.target,str(g.shift.offered.keys())])
	await bare("%02d_%s" % [_shots,what])
func bare(what: String):
	var folder := OS.get_environment("PLAIN")
	if folder=="": return
	g.hud.modulate.a = 0.
	for i in 2:
		await process_frame
		RenderingServer.force_draw()
	root.get_texture().get_image().save_png("%s/%s.png" % [folder,what])
	g.hud.modulate.a = 1.
	print("        and without a word on it")
## What the whole program holds.
func _megabytes() -> int:
	for line in FileAccess.get_file_as_string("/proc/self/status").split("\n"):
		if line.begins_with("VmRSS"): return line.to_int()/1024
	return 0
func subject(step: Array) -> String:
	if step.is_empty(): return "door" if not g.town.away() else ""
	match step[0]:
		"ring": return step[1] if not g.town.away() else home_way()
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
		var name_ := called(event)
		if name_=="" or done.has(name_):
			# Under way, and what comes a second time: called after what is to do.
			if each.goal=="" or (event!="" and only.is_empty()): continue
			name_ = "%s_%s" % [each.at if each.at else "station",each.goal.to_lower().trim_suffix(".").replace(" ","_").validate_filename()]
		done[name_] = true
		var wanted := func(what: String) -> bool: return only.is_empty() or only.any(func(part): return part in what)
		var others: Array = MORE.get(event,[]).filter(func(row): return wanted.call(row[0]))
		if not wanted.call(name_) and others.is_empty():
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
			# The call that she made herself has to be made once more.
			if i==8 and g.items.receiver=="" and night.goal().begins_with("Call Bus 7"): await wish("dial:2174")
			await seconds(.2)
		if event=="ring:intro_first": await picture("inside_the_front_door")
		for row in others:
			if g.player.seated:
				g.player.get_up()
				await seconds(1.4)
			g.player.position = row[1]
			await frames(3)
			aim(row[2] if row[2] is Vector3 else g.host._shape(row[2]).global_position)
			await seconds(1.)
			await picture(row[0])
		if not wanted.call(name_): continue
		await pose(each.step,event)
		await seconds(.8)
		if event=="call:_run_clock":
			# The hands need twelve seconds to ten to seven.
			while night.dawn<.97 and event_of(night._step())==event: await process_frame
		await picture(name_)
		if OS.get_environment("PLAIN")!="" and event in ["ring:bus_river","place:box_lift"]:
			# With the receiver at her ear, while somebody speaks.
			await use(night.ringing if event=="ring:bus_river" else "box_lift")
			await seconds(2.)
			await bare("red_listening" if event=="ring:bus_river" else "booth_listening")
		if event=="pin:School" and wanted.call("the_school_is_marked"):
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
