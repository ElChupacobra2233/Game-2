extends "bot.gd"
## Photographs the saves that bot.gd has kept (KEEPS=1), one picture for every
## step, with the thing in sight that he speaks of.
##
##	KEEPS=1 UNTIL=house DATA=steps run.sh bot.gd
##	SHOW=1 SIZE=1920x1080 DATA=steps KEEP=1 PICTURES=/some/folder run.sh shots.gd 2400
##
## ONLY=door,sheet takes only pictures with one of these in their names. The first
## picture takes five minutes, every other one twenty seconds.
const NAMES := {"handover:0":"first_ring","handover:1":"answer_him","handover:2":"speaker_key","handover:4":"wall_map",
	"handover:6":"sheet_under_the_lamp","handover:10":"sixteen_minutes_gone","handover:12":"red_phone","handover:17":"find_the_bridge",
	"handover:19":"call_bus_7","handover:21":"warn_him","handover:24":"look_out","handover:30":"flashlight_by_the_hall",
	"handover:32":"turn_on_the_light","handover:34":"hand_radio","handover:36":"call_him","handover:41":"front_door",
	"handover:43":"yard_call_box","handover:45":"your_window","handover:46":"coin_return","handover:50":"loose_pipe",
	"handover:55":"phone_rings_inside","handover:56":"what_to_tell_cal","school:0":"red_phone_again","school:5":"first_pin",
	"door:17":"look_at_the_door","door:21":"he_knocks","shut:6":"the_morning","shut:9":"open_the_door"}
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
	for each in JSON.parse_string(FileAccess.get_file_as_string("user://steps.json")):
		var here: String = each.name.get_slice("@",0)
		var name_: String = NAMES.get(here,"")
		if here==":0" or name_=="":
			# Under way, and every step of the later lists: called after what is to do.
			if each.goal=="" or (here!=":0" and only.is_empty()): continue
			name_ = "%s_%s" % [each.at if each.at else "station",each.goal.to_lower().trim_suffix(".").replace(" ","_").validate_filename()]
		if not only.is_empty() and not only.any(func(part): return part in name_):
			_shots += 1
			continue
		g._load_slot(each.slot,"town")
		night = g.shift
		await seconds(.8)
		if here=="handover:21":
			await wish("dial:2174")
			await quiet()
		# A load puts the receiver down, and then they call again.
		for i in 30:
			if night.state.get("cut","")=="": break
			if night.ringing!="": await use(night.ringing)
			await seconds(.2)
		if here=="handover:0":
			await picture("inside_the_front_door")
			g.player.take_seat()
			await seconds(1.5)
		await pose(each.step,here)
		await seconds(.8)
		if here=="shut:6":
			# The hands need twelve seconds to ten to seven.
			while night.dawn<.97 and night.state.step==each.name.get_slice("@",0).get_slice(":",1).to_int(): await process_frame
		await picture(name_)
		if here=="school:5":
			g._panel_command("read")
			await seconds(.2)
			g._panel_command("pin|School")
			await seconds(.2)
			g._panel_command("read")
			await seconds(.6)
			await picture("the_school_is_marked")
	g._shut()
	await create_timer(1.).timeout
func pose(step: Array, here: String):
	if night.offered:
		if g.modal=="" and not g.town.away(): aim(find("red" if g.items.receiver=="red" else "beige").global_position)
		return
	var what := subject(step)
	if here in ["door:17","door:21"]:
		if g.player.seated:
			g.player.get_up()
			await seconds(1.4)
		g.player.position = Vector3(.1,.005,5.2)
		g.player.face(PI,-.02)
		return
	if here in ["shut:6","shut:9"]: what = "window"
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
