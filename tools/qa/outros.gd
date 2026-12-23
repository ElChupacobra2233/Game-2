extends SceneTree
## Bring each real route to its last decision, then verify the host's
## transition. The long-form input drivers test the walk to the door.
var game
var checks := 0
var errors := 0
var capture := DisplayServer.get_name()!="headless"
var target := ProjectSettings.globalize_path("res://../build/epilogue")
var vo := []
var shots := {}
var selected := PackedStringArray()
const LATE := {
	"long_book":{},
	"staffed":{"last":["on","patch:5:6","patch:6:5"]},
	"chorus":{"warning":["patch:6:3"],"last":[]},
	"low_count":{"roll":[],"slope":["telemetry:0"]},
	"county_line":{"copy":["unplug:5"]},
	"lost_station":{"roll":[],"warning":[],"last":[]},
	"late_relief":{"self":["open"],"lights":["off","patch:5:6"],"copy":["unplug:5"]}
}
const PROBES := {
	"nine_minutes":{"bolt":.63,"lot":.76,"chair":.54},
	"first_entry":{"form":.78,"phone":.60},
	"carbon":{"form":.75},
	"low_water":{"attendance":.81,"clock":.61},
	"relief":{"desk":.79,"hall":.52},
	"staffed":{"radio":.70,"desk":.65},
	"chorus":{"desk":.70},
	"roll_call":{"phone":.71,"desk":.40},
	"county_line":{"chair":.62},
	"late_relief":{"desk":.71},
	"lost_station":{"hall":.71},
	"folding_chairs":{"beige":.70,"photo":.76},
	"long_book":{"form":.83},
}
# What is heard once the last voice has gone, and how often. The nine marks
# have no voice before them.
const ANSWERS := {"nine_minutes":["sit",1],"relief":["sit",1],"late_relief":["graphite",3],
	"roll_call":["cassette_stop",1],"first_entry":["disconnect",1],"lost_station":["disconnect",1],
	"low_water":["graphite",9]}
var known := []
var heard := []
var hush := 0.
var breath := 0.

func _init() -> void:
	call_deferred("run")

func check(ok:bool,which:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(which)

func show_shot(name_:String) -> void:
	for i in 3: await process_frame
	RenderingServer.force_draw(true)
	await process_frame
	RenderingServer.force_draw(true)
	var rc := root.get_texture().get_image().save_png(target.path_join(name_+".png"))
	check(rc==OK,name_+" / screenshot")
	print("Saved ",name_," ",rc)

func prepare(kind:String) -> void:
	var route = game.shift.get_script().new()
	if kind in LATE:
		# Loaded only when running the Extended tree.
		var fixture=load("res://tests/campaign_fixture.gd")
		fixture.opening(route)
		fixture.route(route,"last",LATE[kind])
		fixture.respond(route,"last",LATE[kind].get("last",fixture.BEST.last))
		fixture.until(route,route.FINISH-.125)
		game.shift.restore(route.dump())
		game.shift.tick(.125)
		check("03:32:00" in game.shift.screen,kind+" / actual stamp")
		return
	var points := ["tape","radio:155.7","checkin","map","directory","dial:6211",
		"heard:motel_1","hangup","file_count","file",960,"red","heard:bus_river_0",
		"heard:bus_river_4","heard:bus_river_5","hangup"]
	if kind!="low_water":
		points+=["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]
	points+=[1320,"red","hangup"]
	match kind:
		"folding_chairs": points+=[1512,"beige","motel_clinic","hangup"]
		"low_water": points+=["dial:3103","medic_go","hangup"]
		"carbon","roll_call": pass
		_: points+=["radio:154.3","fire_run"]
	points+=[1890,"red","hangup"]
	if kind=="no_carrier":
		points.append("breaker")
	else:
		points+=["radio:154.3","relay_guide","photo","approach:orchard","radio:155.7","relay_police"]
	var readback:=kind in ["first_entry","roll_call"]
	if readback: points+=["archive","radio:150.9","dead_air"]
	points+=[2460,"red",2464,"heard:self_0","hangup",2468]
	if kind in ["first_entry","relief","carbon"]: points.append("peephole")
	points+=[2481,"door"]
	for item in points:
		if item is String: route.act(item)
		else: route.tick(item-route.time)
	game.shift.restore(route.dump())
	var reply:String="readback" if readback else ("open" if kind=="relief" else "hold")
	game.shift.act(reply)
	var closed:="00:28:21"
	if reply=="hold":
		check(game.shift.ending=="" and closed in game.shift.screen,kind+" / bolt held ahead of the stamp")
		closed="00:37:00"
		game.shift.tick(540.)
	check(("BELLWETHER   "+closed) in game.shift.screen and "00:37:00  DISPATCH" in game.shift.screen,kind+" / actual stamp")

## One look at the film. An answer never talks over a voice or into the black.
func witness(kind:String,dt:float) -> void:
	hush = 0. if game.dialogue.busy() else hush+dt
	if game.mode=="play" and game.hud.is_visible_in_tree() and game.hud.alert.visible and game.hud.alert.text=="[ A breath, very close. ]":
		breath += dt
		check(not game.dialogue.busy(),kind+" / the breath stays up over a voice")
	for player in game.sound.get_children():
		if player in known: continue
		known.append(player)
		var id:String = player.get_meta("transient","").rstrip("_123")
		if id not in ["sit","cassette_stop","graphite","disconnect"]: continue
		heard.append(id)
		check(ANSWERS.has(kind) and ANSWERS[kind][0]==id,kind+" / unexpected "+id)
		check(kind=="low_water" or hush>=.9,kind+" / "+id+" %.2f s after a voice"%hush)
		check(game.closing.fade<.5,kind+" / "+id+" in the black")
		check(kind=="low_water" or (game.hud.caption_bg.visible and game.hud.speech.text.begins_with("[")),kind+" / no caption for "+id)

## The last stamp does not wait until the operator has put something down.
func behind(view:String,receiver:String,extended:bool) -> void:
	var which := "%s, %s receiver%s"%[view,receiver if receiver!="" else "no",", extended" if extended else ""]
	game.begin({},extended)
	prepare("county_line" if extended else "nine_minutes")
	game.items.receiver = receiver
	game._restore_view({"modal":view})
	if view=="standby": game.standing_by = true
	for i in 12: game._process(.05)
	var eye:Transform3D = game.player.camera.global_transform
	check(game.closing.running and root.get_camera_3d()==game.player.camera and game.modal=="" and game.equipment_view=="",which+" / the view closes")
	for sheet in [game.console,game.documents,game.feed,game.field_view,game.ticket]:
		if sheet==null or not sheet.is_visible_in_tree(): continue
		check(sheet.get_children().all(func(n): return n.is_queued_for_deletion() or not (n is CanvasItem and n.visible)),which+" / something in front of the picture")
	check(game.hud.instrument=="" and not game.pressed.visible,which+" / through nothing")
	for i in 6: game._process(.05)
	check(game.player.camera.global_transform.is_equal_approx(eye),which+" / a still picture")
	game.closing.skip()
	for i in 3: game._process(.05)
	check(game.mode=="ending" and game.sound._receiver=="" and game.sound._ring=="",which+" / a report over a dead room")
	game._title()
	check(not game.closing.visible and not root.disable_3d and game.sound._open=="",which+" / nothing left on the title")

func answered(kind:String) -> void:
	check(heard.size()==ANSWERS.get(kind,["",0])[1],kind+" / answers "+str(heard))
	check(not game.hud.caption_bg.visible,kind+" / a caption left over")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			target=arg.trim_prefix("--out=")
		elif arg=="--1080p":
			root.size=Vector2i(1920,1080)
		else:
			selected.append(arg)
	DirAccess.make_dir_recursive_absolute(target)
	game = preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-outro-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.set_process(false)
	await physics_frame
	game.dialogue.started.connect(func(id,_who,_line): vo.append(id))
	for kind in game.closing.CUTS:
		var full:bool = kind in LATE
		if full and not game._campaign_ready(): continue
		game.begin({},full)
		var test_id:String="relief" if kind=="late_relief" else kind
		vo.clear()
		shots.clear()
		prepare(kind)
		check(game.shift.ending_id==test_id,kind+" / simulation gave "+game.shift.ending_id)
		if game.shift.ending_id!=test_id: continue
		var poses := {}
		var stable:=true
		var placed:=true
		var private:=true
		var cradle:=true
		var latch:=true
		var original_chair:float=game.station._chair.rotation.y
		# The operator's own chair can be anywhere. She may have pushed it off
		# and gone to the door on her feet.
		var seat = game.station.operator_chair
		game.player.reset()
		game._sync()
		seat._blend = 0.
		seat._loose = Vector2(-1.21,1.62)
		seat._place(0.)
		heard.clear()
		breath = 0.
		known = game.sound.get_children()
		var breathes:bool = known.any(func(p): return p.get_meta("transient","")=="breath" and not p.is_queued_for_deletion())
		check(breathes==(kind=="roll_call"),kind+" / a breath as the film starts")
		for i in 250:
			game._process(.1)
			seat.advance(.1)
			witness(kind,.1)
			if game.mode=="ending": break
			var c=game.closing
			if c.shot in ["chair","desk"] and c.elapsed>.4:
				check(seat.position.distance_to(Vector3(0,0,1.06))<.05,kind+" / an empty chair away from the desk "+str(seat.position))
			var mark:String=kind+"_"+c.shot
			shots[c.shot]=true
			var camera:Camera3D=game.player.camera
			if not poses.has(mark): poses[mark]=[camera.global_transform,camera.fov]
			stable=stable and camera.global_transform.is_equal_approx(poses[mark][0]) and is_equal_approx(camera.fov,poses[mark][1])
			placed=placed and game.sound._listener().is_equal_approx(camera.global_position)
			private=private and not game.storm._fixed_witness and not game.station.replacement.visible and not game.video.live
			cradle=cradle and is_zero_approx(game.desk._lift_red) and is_equal_approx(game.station._chair.rotation.y,original_chair)
			if c.seconds>1.3:
				var open:bool=kind=="relief" or game.shift.state.get("door_reply","")=="open"
				latch=latch and is_equal_approx(game.station._bolt.rotation.z,-PI*.5 if open else 0.)
			if capture and PROBES.has(kind) and PROBES[kind].has(c.shot) and c.blend>=PROBES[kind][c.shot] and not shots.has(mark):
				if selected.is_empty() or mark in selected:
					await show_shot(mark)
				shots[mark]=true
		check(game.mode=="ending" and not game.dialogue.busy() and not game.closing.running,kind+" / exit")
		answered(kind)
		check(breath>=1.5 if breathes else breath==0.,kind+" / the breath is in print for %.1f s"%breath)
		check(stable,kind+" / no camera push or automatic turn within the shot")
		check(placed,kind+" / heard from where it is seen")
		check(private,kind+" / no forced figure, second dispatcher or monitor reveal")
		check(cradle,kind+" / no compulsory lifting handset or moving a chair in view")
		check(latch,kind+" / chosen bolt position through every cut")
		for cut in game.closing.CUTS[kind]:
			check(shots.has(cut[0]),kind+" / missing "+cut[0])
		if game.closing.EXTRA_LINES.has(kind):
			var key:String=game.closing.EXTRA_LINES[kind][1]+"_0"
			check(vo.count(key)==1,kind+" / did not hear "+key)
		if full: check(vo.count("c6_end_"+test_id+"_0")==1,kind+" / final voice")
		if kind=="first_entry": check(vo.count("readback_2")==1,kind+" / coat")
		if kind=="relief": check(vo.count("operator_open_0")==1,kind+" / admission")
		check(game.profile.reports.has(("night/" if full else "")+test_id),kind+" / no record")
		check(not game.storm._fixed_witness,kind+" / lot silhouette remains")
	if game._campaign_ready():
		check(game.profile.reports.size()==15,"Two different outcomes for relief")
	for extended in ([false,true] if game._campaign_ready() else [false]):
		for view in ["window","peephole","strike","watch","radio","crt","units","pair","dial","notes","map","directory","feeds","atlas","standby"]:
			behind(view,"",extended)
		behind("call","beige",extended)
		behind("","red",extended)
	# A slow audio device drags the last sentence out. The picture waits for it
	# and the answer still comes afterwards.
	for kind in ["first_entry","nine_minutes","relief"]:
		game.begin()
		prepare(kind)
		heard.clear()
		known = game.sound.get_children()
		var dragged := false
		for i in 400:
			game._process(.05)
			witness(kind,.05)
			if game.mode=="ending": break
			if not dragged and not game.dialogue.current.is_empty() and game.dialogue.queue.is_empty() and game.closing.seconds>1.:
				game.dialogue._duration += 7.
				dragged = true
			if game.dialogue.busy() and game.closing.seconds>game.closing.duration-game.closing.REST:
				check(false,kind+" / the film ran past the voice")
		check(dragged and game.mode=="ending",kind+" / a dragged voice")
		answered(kind)
	game.begin()
	prepare("low_water")
	game._process(.2)
	var key:=InputEventKey.new()
	key.keycode=KEY_SPACE
	key.pressed=true
	game._input(key)
	game._process(.02)
	check(game.mode=="ending" and game.menu.active=="ending","Skip scene")
	game._title()
	check(game.player.camera.current and not game.closing.visible,"Return to title")
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Coda checks: ",checks," errors: ",errors)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(errors>0))
