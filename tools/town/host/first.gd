extends "shots.gd"
## Photographs what she can look at in the version that ends at the south door, from the
## title to its last page. No box of plain gray may be in any of these. bot.gd has to play
## it first, the looks are made of the saves that it keeps:
##
##	HWH_FIRST_PART=1 ENDING=first KEEPS=1 DATA=first run.sh bot.gd 600
##	HWH_FIRST_PART=1 SHOW=1 DATA=first KEEP=1 PICTURES=/some/folder run.sh first.gd 2400
##
## ONLY=desk,window takes only pictures with one of these in their names.

const Plain := preload("res://town/hub_plain.gd")
var _between: Vector3 = (Plain.THINGS.flashlight[0]+Plain.THINGS.handset[0])*.5	# The two hang side by side.
## A name, the step that she is at, where she stands (or in the chair), what she looks at,
## and whether her light burns.
var LOOKS := [
	["inside_the_front_door","ring:intro_first",Vector3(0.,.005,6.9),Vector3(0.,1.2,0.),false],
	["desk_first_ring","ring:intro_first",Vector3(.1,.005,2.6),Vector3(-.1,.75,-.4),false],
	["speaker_key","use:speaker",null,"speaker",false],
	["map_wall","look:map",Vector3(.6,.005,1.4),"map",false],
	["sheet","use:sheet",null,"sheet",false],
	["truck_in_the_window","look:window",null,Vector3(2.9,.8,-2.4),false],
	["lights_just_gone","use:flashlight",null,Vector3(.35,1.,-1.2),false],
	["flashlight_and_radio","use:flashlight",Vector3(.25,.005,_between.z),_between,false],
	["back_of_the_room_dark","did:torch",Vector3(-.2,.005,5.1),Vector3(.15,.95,0.),true],
	["line_room_shut","ring:cal_ten",Vector3(-.35,.005,4.3),Vector3(1.05,1.15,5.75),true],
	["hall_and_south_door","",Vector3(.1,.005,4.4),Vector3(0.,1.15,8.),true],
	["pane_of_the_south_door","",Vector3(.05,.005,7.05),Vector3(.02,1.45,8.),false]]

func at_step(event: String) -> String:
	var last := ""
	for each in JSON.parse_string(FileAccess.get_file_as_string("user://steps.json")):
		if event!="" and event_of(each.step).begins_with(event): return each.slot
		last = each.slot
	if event!="": fail("no save of "+event)
	return last
func wanted(what: String) -> bool:
	var only := OS.get_environment("ONLY")
	return only=="" or Array(only.split(",")).any(func(part): return part in what)
func run():
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.ui_ready: await process_frame
	await seconds(3.)
	if wanted("title"): await picture("title")
	else: _shots += 1
	for look in LOOKS:
		if not wanted(look[0]):
			_shots += 1
			continue
		g._load_slot(at_step(look[1]),"town")
		night = g.shift
		await seconds(1.)
		if look[2]!=null:
			if g.player.seated:
				g.player.get_up()
				await seconds(1.4)
			g.player.position = look[2]
		elif not g.player.seated:
			g.player.take_seat()
			await seconds(2.2)
		if look[4]!=g.player.torch.visible and (night.state.torch or not look[4]): g.player.torch.visible = look[4]
		await frames(3)
		aim(look[3] if look[3] is Vector3 else g.host._shape(look[3]).global_position)
		await seconds(1.2)
		if look[2]!=null and g.player.position.distance_to(look[2])>.05: note("%s: she cannot stand there, she is at %.2v" % [look[0],g.player.position])
		await picture(look[0])
	if wanted("the_last_page"):
		g._load_slot(at_step(""),"town")
		night = g.shift
		await seconds(1.)
		g.host.use("door")
		await seconds(6.)
		await picture("the_last_page")
	g._shut()
	await create_timer(1.).timeout
