extends "bot.gd"
## She stands still and does nothing: what is there to see and to hear in the
## station, in the lot, in the truck, at a place and at the end, when somebody
## knocks, second by second? From the saves that bot.gd has kept (KEEPS=1).
## FPS=30 makes a minute pass in a few seconds.
const WHERE := {"station":"pin:Cider","lot":"place:box_lift","truck":":0@ride","place":":0@school","knock":"call:_knock"}
const LASTS := 75.
func run():
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.ui_ready: await process_frame
	var saves: Array = JSON.parse_string(FileAccess.get_file_as_string("user://steps.json"))
	for where in WHERE:
		var found := saves.filter(func(each): return event_of(each.step)==WHERE[where] or each.name.begins_with(WHERE[where]))
		if found.is_empty():
			fail("no save for "+where)
			continue
		g._load_slot(found[0].slot,"town")
		night = g.shift
		print("== ",where,"  (",found[0].name,")")
		var t := 0.
		var last := ""
		var heard := false
		while t<LASTS:
			var bell: String = g.hud.bell.text
			var says: String = g.hud.speech.text if g.hud.caption_bg.visible else ""
			var goal: String = ("GOAL in front: " if g.hud.front_goal.modulate.a>.5 else "goal: ")+g.host.goal()
			var keys_: String = " ".join(g.hud.key_row.find_children("*","Label",true,false).filter(func(l): return not l.is_queued_for_deletion()).map(func(l): return l.text))
			var now := " | ".join([goal,keys_,bell,says].filter(func(part): return part!=""))
			if now!=last: print("  %5.1f s  %s" % [t,now])
			last = now
			if t>=10. and not heard:
				heard = true
				print("  %5.1f s  playing: %s" % [t,", ".join(_playing())])
			await process_frame
			t += g.get_process_delta_time()
	note("end: fails %d" % fails)
	g._shut()
	await create_timer(1.).timeout
func _playing() -> Array:
	var out := []
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for each in root.find_children("*",kind,true,false):
			if not each.playing or each.stream==null or each.volume_db<-45.: continue
			var what: String = each.stream.resource_path.get_file().get_basename()
			out.append("%s %d" % [what if what!="" else str(each.name),roundi(each.volume_db)])
	out.sort()
	return out
