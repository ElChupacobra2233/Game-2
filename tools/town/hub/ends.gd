extends "../host/shots.gd"
## Photographs the last scenes of the night with its real story, out of the saves of one
## night that bot.gd has played:
##
##	KEEPS=1 ENDING=shut DATA=ends FPS=60 tools/town/host/run.sh bot.gd 900
##	PICTURES=/some/folder tools/town/hub/ends.sh
##
## ONLY=coat,open,out,shut,bolt,cork	some of the six
var hub
func part(what: String) -> bool:
	var only := OS.get_environment("ONLY").split(",",false)
	return only.is_empty() or what in only
## The save in which the story stands before this step of the last hour.
func there(event: String):
	for each in JSON.parse_string(FileAccess.get_file_as_string("user://steps.json")):
		if event_of(each.step)!=event or each.at!="": continue
		g._load_slot(each.slot,"town")
		night = g.shift
		hub = g.host.hub
		await seconds(1.5)
		if g.player.seated:
			g.player.get_up()
			await seconds(1.4)
		return
	fail("no save before "+event)
func stand(at: Vector3, to: Vector3, light := false):
	g.player.position = at
	await frames(3)
	aim(to)
	if g.player.torch.visible!=light: await key(KEY_F)
	await frames(4)
func still():
	for i in 200:
		if not g.dialogue.busy() and not night.busy() and not night.jumping(): return
		if g.dialogue.busy(): g.dialogue.skip()
		await seconds(.1)
func tell_(what: String): print("        %s: finale %s, list %s:%s, door open %s, wool %s, cord %s, lean %s, shade %.2f" % [what,night.state.finale,night.state.list,night.state.step,
	hub.south.open,hub.waiting._wool.visible,hub.ending._cord.visible,g.host._lean,g.town.shade])
const DOOR := Vector3(0.,1.45,8.)
func run():
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.ui_ready: await process_frame
	await seconds(1.)
	if part("coat"): await _coat()
	if part("open"): await _open()
	if part("out"): await _out()
	if part("shut"): await _shut()
	if part("bolt"): await _bolt()
	if part("cork"): await _cork()
	g._shut()
	await create_timer(1.).timeout
func _coat():
	await there("call:_knock")
	await still()
	await stand(Vector3(.10,.005,6.75),Vector3(0.,1.50,8.),true)
	await seconds(4.)
	await picture("coat_with")
	hub.station.threshold.pane.set_shader_parameter("oilskin",0.)
	await picture("coat_without")
	hub.station.threshold.pane.set_shader_parameter("oilskin",1.)
	await stand(Vector3(.10,.005,5.0),Vector3(0.,1.50,8.),true)
	await picture("coat_with_from_afar")
	await stand(Vector3(.10,.005,6.75),Vector3(0.,1.50,8.))
	await picture("coat_dark")
	var pane = hub.station.threshold.pane
	print("        yellow tonight: ",pane.get_shader_parameter("oilskin"))
	hub.visible = false
	print("        yellow on the title and the old nights: ",pane.get_shader_parameter("oilskin"))
	hub.visible = true
func _open():
	await there("call:_knock")
	await still()
	await stand(Vector3(.10,.005,6.3),DOOR)
	night.act("use:bolt")
	for i in 4:
		await process_frame
		tell_("bolt")
	await seconds(3.)
	await picture("opened")
	await stand(Vector3(.10,.005,3.2),Vector3(0.,1.5,-1.))
	night.act("did:turn_away")
	await seconds(12.)
	tell_("open")
	await stand(Vector3(.10,.005,5.4),DOOR)
	await picture("open_door")
	await stand(Vector3(-1.6,.005,.9),Vector3(-3.7,1.6,.24))
	await picture("open_window")
	await walk_out()
func _out():
	await there("call:_knock")
	await still()
	await stand(Vector3(.10,.005,6.3),DOOR)
	night.act("use:bolt")
	await seconds(3.)
	g.host.go("station>yard")
	for i in 200:
		if g.town.where=="yard" and not g.town.travelling: break
		await seconds(.1)
	await seconds(1.)
	tell_("out")
	var place = g.town.place
	place.use("booth_door")
	await seconds(9.5)
	g.player.position = place.to_global(Vector3(-7.5,-.21,1.22))
	await frames(4)
	aim(place.to_global(place.HATCH))
	await seconds(.5)
	await picture("out_window_ringing")
	place.use("receiver")
	await seconds(3.)
	aim(place.to_global(place.HATCH))
	await seconds(1.)
	await picture("out_window_lifted")
	tell_("out")
func _shut():
	await there("call:_in_the_wall")
	await still()
	await stand(Vector3(-.2,.005,5.2),Vector3(.93,1.45,5.27))
	await picture("before_the_cord")
	hub.use("cord")
	night.act("use:cord")
	for i in 3:
		await frames(2)
		await picture("pull_%d" % i)
		tell_("pull")
	for i in 600:
		if night.state.finale=="kit": break
		if g.dialogue.busy(): g.dialogue.skip()
		await seconds(.1)
	await seconds(1.)
	tell_("still looking at it")
	await picture("morning_at_the_cord")
	await stand(Vector3(-.2,.005,4.4),Vector3(0.,1.5,-1.))
	await seconds(1.)
	tell_("looked away")
	await stand(Vector3(.0,.005,4.7),Vector3(2.4,1.1,5.9))
	await picture("line_room_in_the_morning")
	await stand(Vector3(.10,.005,5.6),DOOR)
	await picture("morning_door_shut")
func _bolt():
	await there("use:door")
	await still()
	await seconds(10.)	# The day comes slowly, after a load as well.
	await stand(Vector3(.10,.005,6.5),DOOR)
	await picture("morning_before_the_bolt")
	tell_("before the bolt")
	night.act("use:bolt")
	if not night.state.get("door_open",false): night.state.door_open = true	# Until the story does it by itself.
	for i in 5:
		await process_frame
		tell_("bolt")
	for i in 60:
		if g.town.shade<=0.: break
		await seconds(.1)
	tell_("light again")
	await picture("morning_door_open")
	await walk_out()
	await picture("morning_as_far_as_she_gets")
func _cork():
	await there("call:_knock")
	await still()
	var board: Vector3 = hub.get_node("Brought").global_position
	await stand(Vector3(board.x,.005,board.z-1.25),board,true)
	await picture("corkboard")
	print("        her hand finds '",g.player.target,"' on the board at ",board)
func walk_out():
	await stand(Vector3(.0,.005,6.8),DOOR)
	for down in [true,false]:
		var w := InputEventKey.new()
		w.physical_keycode = KEY_W
		w.keycode = KEY_W
		w.pressed = down
		Input.parse_input_event(w)
		if down: await seconds(2.5)
	tell_("at the sill")
	print("        ",g.mode," ending '",night.ending,"' frame ",hub.south._frame.is_visible_in_tree()," eye ",g.player.camera.global_position," away ",g.town.away()," ",g.town.where)
	print("        she gets as far as ",g.player.position," in ",g.town.where if g.town.where else "station")
	if g.player.position.z>7.9 or g.town.away(): fail("she walks out")
