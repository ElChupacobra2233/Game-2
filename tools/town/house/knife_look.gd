extends SceneTree
## Pictures of the knife in the house, and how many triangles and draws each takes. In the whole
## game, without the writing on the screen. It wants a display and about half a minute a picture.
##
##	LOOK_ONLY=press,cut godot --path game --audio-driver Dummy --disable-render-loop --fixed-fps 60 --resolution 1920x1080 -s ../tools/town/house/knife_look.gd
##
## LOOK_OUT is the folder, build/town/house/knife without it. LOOK_ONLY names the pictures, without it all:
## table table_near closed closed_torch closed_near door_in open open_torch open_far taken hand_table
## press cut on_board landing landing_torch landing_door landing_down
var g
var place
var dir := OS.get_environment("LOOK_OUT")
var only := OS.get_environment("LOOK_ONLY").split(",",false)
func _init():
	OS.set_environment("HWH_HELD","1")
	if dir=="": dir = ProjectSettings.globalize_path("res://").path_join("../build/town/house/knife")
	DirAccess.make_dir_recursive_absolute(dir)
	_run.call_deferred()
func secs(s: float):
	for i in ceili(s*60.): await process_frame
func stand(at: Vector3, to: Vector3):
	g.player.position = place.to_global(at)
	g.player.velocity = Vector3.ZERO
	for i in 4: await physics_frame
	var d: Vector3 = place.to_global(to)-g.player.camera.global_position
	g.player.face(atan2(-d.x,-d.z),atan2(d.y,Vector2(d.x,d.z).length()))
	await secs(.4)
func shot(name: String, at: Vector3, to: Vector3, torch := false):
	if only and not name in only: return
	g.player.torch.visible = torch
	await stand(at,to)
	for each in root.find_children("*","CanvasLayer",true,false): each.visible = false
	for each in g.get_children():
		if each is Control: each.visible = false
	RenderingServer.force_draw(true,1./60.); RenderingServer.force_draw(true,1./60.)
	root.get_texture().get_image().save_png(dir+"/"+name+".png")
	print("LOOK %s  %d triangles %d draws" % [name,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
func keep(name: String):
	if only and not name in only: return
	for each in root.find_children("*","CanvasLayer",true,false): each.visible = false
	for each in g.get_children():
		if each is Control: each.visible = false
	RenderingServer.force_draw(true,1./60.)
	RenderingServer.force_draw(true,1./60.)
	root.get_texture().get_image().save_png(dir+"/"+name+".png")
	print("LOOK ",name)
func _run():
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	while not g.ui_ready: await process_frame
	g.begin_night()
	for i in 900:
		if g.open_town and g.in_game and g.mode=="play" and not g.town.travelling: break
		await process_frame
	g.prefs.hands = true
	g.shift.flag("house_called")
	g.town.land("ride>house",{"did":{"screen":true,"platter":true,"knob":true,"prove":true},"pill":"whole","stair":12})
	for i in 900:
		if not g.town.travelling and g.town.shade<=0.: break
		await process_frame
	place = g.town.place
	g.player.seated = false
	g.modal = ""
	g.shift.state.torch = true
	await secs(1.)
	var K := Vector3(.30,.38,-4.80)
	var S := Vector3(.46,.38,-6.22)
	await shot("table",K,place.BOARD)
	await shot("table_near",Vector3(.42,.38,-4.75),place.BOARD+Vector3(-.02,0,0))
	await shot("closed",Vector3(-.3,.38,-5.6),Vector3(1.1,1.1,-6.23))
	await shot("closed_torch",Vector3(-.3,.38,-5.9),Vector3(1.1,1.05,-6.23),true)
	await shot("closed_near",S,Vector3(1.1,1.05,-6.23),true)
	await shot("door_in",Vector3(.92,.38,-7.6),Vector3(.7,1.,-5.))
	g.player.torch.visible = true
	await stand(S,Vector3(1.1,1.05,-6.23))
	place.use("drawer")
	await secs(2.2)
	await shot("open",S,Vector3(.95,1.02,-6.23))
	await shot("open_torch",S,Vector3(.95,1.02,-6.23),true)
	await shot("open_far",Vector3(-.3,.38,-5.6),Vector3(.95,1.02,-6.23),true)
	place.use("knife")
	await secs(.8)
	await shot("taken",S,Vector3(.95,1.02,-6.23),true)
	await shot("hand_table",K,place.BOARD,true)
	g.player.torch.visible = true
	await stand(Vector3(.50,.38,-4.70),place.BOARD+Vector3(-.035,.02,-.045))
	place.use("board")
	await secs(place.CUT)
	keep("press")
	await secs(.6)
	keep("cut")
	await secs(1.)
	place.use("board")
	await shot("on_board",K,place.BOARD)
	place.use("knife")
	place.did.asked = true
	place._lay_down()
	await shot("landing",Vector3(-2.41,2.96,-1.4),place.ON_LANDING)
	await shot("landing_torch",Vector3(-2.41,2.96,-1.4),place.ON_LANDING,true)
	await shot("landing_door",Vector3(-2.5,2.96,-1.75),Vector3(-2.0,3.0,-1.2))
	await shot("landing_down",Vector3(-2.41,2.0,-2.9),place.ON_LANDING)
	g._shut()
	await secs(.2)
	quit()
