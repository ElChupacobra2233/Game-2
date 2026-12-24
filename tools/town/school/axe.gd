extends SceneTree
## The fire axe in the school (docs/town/HELD.md), in the whole game with the hands of town/held
## switched on, with real keys and real clicks.
##
##	godot --headless --fixed-fps 60 --path game --audio-driver Dummy -s ../tools/town/school/axe.gd
##	DISPLAY=:44 godot --fixed-fps 60 --resolution 1920x1080 --path game --audio-driver Dummy -s ../tools/town/school/axe.gd -- --pictures=DIR
##
## ONLY=1,20 in the environment takes those whose names begin so.
## The last line is AXE  ok or AXE  NOT OK, and the exit code follows it.

const DOOR := Vector3(-14.72,.50,11.68)
const AT_DOOR := Vector3(-14.15,-.17,11.68)
const AT_CASE := Vector3(-11.2,-.53,-.45)
const CASE := Vector3(-11.25,1.02,-1.25)
var g
var night
var held
var place
var bad := 0
var pictures := ""
var said: Array[String] = []

func _init() -> void:
	OS.set_environment("HWH_HELD","1")
	for each in OS.get_cmdline_user_args(): if each.begins_with("--pictures="): pictures = each.get_slice("=",1)
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("        " if ok else "FAIL    ",what)

func secs(seconds: float) -> void:
	var left := seconds
	while left>0.:
		await process_frame
		left -= root.get_process_delta_time()

func stand(at: Vector3, to: Vector3) -> void:
	g.player.position = place.to_global(at)
	g.player.velocity = Vector3.ZERO
	for i in 3: await physics_frame
	look(to)
	for i in 3: await physics_frame
	await secs(.05)

func look(to: Vector3) -> void:
	var d: Vector3 = place.to_global(to)-g.player.camera.global_position
	g.player.face(atan2(-d.x,-d.z),atan2(d.y,Vector2(d.x,d.z).length()))

func click() -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = Vector2(640,360)
		Input.parse_input_event(e)
		await secs(.03)

func press_e() -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = KEY_E; e.physical_keycode = KEY_E
		e.pressed = down
		Input.parse_input_event(e)
		await secs(.03)

func blow() -> void:
	await click()
	await secs(1.3)		# The real axe takes 1.05.

func picture(name_: String, wait := .6) -> void:
	var only := OS.get_environment("ONLY")
	if pictures=="" or only!="" and not Array(only.split(",")).any(func(part): return name_.begins_with(part)): return
	await secs(maxf(0.,wait-.05))
	RenderingServer.render_loop_enabled = true	# Only for this. Without a graphics card a picture takes seconds.
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(pictures+"/"+name_+".png")
	RenderingServer.render_loop_enabled = false

func quiet(most := 30.) -> void:
	var left := most
	while left>0. and (g.dialogue.busy() or night.busy()):
		if g.dialogue.busy(): g.dialogue.skip()
		await process_frame
		left -= 1./60.

func settled() -> void:
	for i in 1200:
		if g.town.shade<=0. and not g.town.travelling: break
		await process_frame
	place = g.town.place

func fresh(data := {}) -> void:
	g.town._kept.erase("school")
	night.quiet(); night.offer({})
	night.state.flags.erase("owen_axe"); night.state.flags.erase("school_done")
	night.flag("school_called"); night.flag("school_power")
	night.state.aboard.erase("owen")
	held.restore({})
	check(g.town.land("ride>school",{"live":false,"greeted":true,"hummed":true,"rolled":true}.merged(data,true)),"she is in the school")
	if not g.town.place:
		print("AXE  NOT OK, there is no school"); quit(1); await secs(9.)
	await settled()
	await quiet()
	g.player.seated = false
	g.modal = ""
	night.state.torch = true
	g.player.torch.visible = true
	await secs(.2)

func take_axe() -> void:
	await stand(AT_CASE,CASE)
	check(g.player.target=="axe","she looks at the case")
	await press_e()
	check(place.pane and place.axe==0 and held.holds()=="","one key breaks the pane")
	await press_e()
	check(place.axe==0,"a quick second one does nothing, the glass still falls")
	await secs(.6)
	await press_e()
	check(place.axe==1 and held.holds()=="axe","a second one takes the axe")
	await secs(.5)

## No more than the budget of tools/town/qa/places.py, whatever has happened to the door.
func cost(state: String) -> void:
	var sum := 0
	for node in place.find_children("*","GeometryInstance3D",true,false):
		if not node.is_visible_in_tree() or node==place._made.get("axe"): continue	# That one belongs to town/held.
		var mesh: Mesh = node.mesh if node is MeshInstance3D else node.multimesh.mesh if node is MultiMeshInstance3D and node.multimesh else null
		if mesh: sum += mesh.get_faces().size()/3*(node.multimesh.instance_count if node is MultiMeshInstance3D else 1)
	# places.py looks at the school with his door shut, and 13,000 for the boy have always come on top.
	check(sum<=(177000 if place.opened else 160000),"%s: %d triangles" % [state,sum])

func save_and_load(state: String) -> void:
	cost(state)
	var before: Dictionary = place.dump()
	var flag: bool = night.has("owen_axe")
	g._save("axe_test"); g._load_slot("axe_test")
	night = g.shift
	for i in 8: await process_frame
	await settled()
	var after: Dictionary = place.dump()
	check(before.recursive_equal(after,2) and night.has("owen_axe")==flag,"%s: the same after a save and a load%s" % [state,"" if before==after else " %s / %s"%[before,after]])
	check((held.holds()=="axe")==(place.axe==1),"%s: and her hand holds what it should" % state)
	await secs(.4)

func _run() -> void:
	if pictures: RenderingServer.render_loop_enabled = false
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	while not g.ui_ready: await process_frame
	g.begin_night()
	for i in 900:
		if g.open_town and g.in_game and g.mode=="play" and not g.town.travelling: break
		await process_frame
	night = g.shift
	held = g.town.held
	g.prefs.hands = true
	check(held!=null and held.knows("axe"),"the hands know the axe")
	if pictures: await _pictures()
	else:
		await _with_the_axe()
		await _by_the_quiet_way()
		await _one_blow_and_away()
		await _what_is_struck()
		await _without_hands()
		await _word_and_arms()
	await _from_where_she_stands()
	await _old_and_leaving()
	g.queue_free()
	await preload("../qa/silent.gd").wait(self)		# The mixer lets go of what sounded in its own time.
	print("AXE  %s  %d wrong" % ["NOT OK" if bad else "ok",bad])
	quit(1 if bad else 0)

func _with_the_axe() -> void:
	print("The whole way with the axe")
	await fresh()
	await stand(AT_CASE,CASE)
	await press_e()
	check(place._mirror.eye.cull_mask&held.LAYER==0 and place._mirror.eye.cull_mask&1!=0,"the water does not draw her arms")
	await save_and_load("the pane is broken")
	await stand(AT_CASE,CASE)
	await press_e()
	check(held.holds()=="axe" and not place.told,"the axe is in her hand and nobody has said anything yet")
	await secs(1.)
	check(place.told and night.busy(),"then he says that she will not need it")
	await quiet()
	await save_and_load("the axe in her hand")
	await secs(1.2)
	check(not night.busy(),"he does not say it twice")
	# He is just asking who it is.
	await stand(AT_DOOR,DOOR)
	await press_e()
	await secs(.3)
	check(place.talk==1 and night.busy(),"E still knocks, and he answers")
	await click()
	check(held._swings>=0.,"a click is a blow")
	await secs(.7)
	check(place.blows==1 and night.has("owen_axe"),"the first blow has landed")
	check(not night.busy() and night.offered.is_empty(),"whoever spoke in there breaks off, and nothing is asked any more")
	check(place.goal()=="Get Owen out." and place.hints().is_empty(),"goal and hints")
	await secs(.6)
	await press_e()
	await secs(.4)
	check(place.blows==1 and not night.busy() and night.offered.is_empty(),"nobody answers a knock")
	var slips: int = night.slips("school")
	await save_and_load("one blow")
	await stand(AT_DOOR,DOOR); await secs(.4)
	await blow()
	check(place.blows==2 and not place.opened,"the second")
	await save_and_load("two blows")
	await stand(AT_DOOR,DOOR); await secs(.4)
	await blow()
	check(place.blows==3 and place.opened and not place.passed,"the third opens it")
	check(place._made.owen_ears.visible and not place._made.owen.visible,"he holds his ears")
	check(place.goal()=="Get Owen out.","the goal stays")
	check(night.slips("school")==slips,"no mistake was counted")
	# Whoever goes on clicking does not have him in her arms before she has seen him.
	for title in ["half a second","a second and a half"]:
		await stand(AT_DOOR,Vector3(-14.9,.2,11.45))
		check(g.player.target!="owen","%s later there is only something to see" % title)
		await click(); await secs(.1)
		check(not place.carried and held._swings<0.,"and a click does nothing")
		await press_e(); await secs(.5)
		check(not place.carried,"nor does the key")
	await secs(1.2)
	check(g.player.target=="owen","then she can take him")
	await save_and_load("the door is down")
	await stand(AT_DOOR,Vector3(-14.9,.2,11.45))
	check(g.player.target=="owen","she can reach him")
	await press_e()
	await secs(2.6)
	check(place.carried and place.axe==2 and held.holds()=="","she carries him, the axe lies there")
	check(place._made.drawing_axe.visible and place._made.blanket.visible and not place._made.drawing.visible,"the other drawing lies under the blanket")
	check(place.light_at is Transform3D and (-place.light_at.basis.z).y<-.55,"the light hangs on her belt")
	await save_and_load("Owen in her arms")
	await stand(Vector3(4.,-.53,0.),Vector3(12.,1.,0.))
	await secs(.4)
	check(place.last and night.busy(),"is that everybody")
	var row: Array = night.works.saying.map(func(e): return e.scene)
	check("school_everybody_axe" in row and "school_everybody" not in row,"and Owen says nothing to it: %s" % [row])
	await quiet()
	await stand(Vector3(18.,.01,0.),Vector3(18.,1.,10.))
	await secs(.4)
	check(place.done and "owen" in night.state.aboard and night.has("school_done"),"he counts as aboard")
	await _until_the_truck("on her belt")
	await save_and_load("the end")
	await _until_the_truck("on her belt, after a load")
	g.town.land("school>ride"); await settled()
	g.town.land("ride>school"); await settled(); await quiet()
	await secs(.5)
	check(place.done and not place.arms_full() and place.light_at==null,"another time nobody is in her arms")

func _by_the_quiet_way() -> void:
	print("The quiet way with the axe in her hand")
	await fresh()
	await take_axe()
	await secs(1.); await quiet()
	await stand(AT_DOOR,DOOR)
	await press_e(); await secs(.3); await quiet()
	check(place.talk==1 and not night.offered.is_empty(),"he asks who it is")
	g.town.place.use("say:dispatch")
	night.offer({})
	await secs(.3); await quiet(); await secs(.3); await quiet()
	check(place.talk==2,"he asks for the name")
	await stand(AT_DOOR,place.Plan.DRAWING)
	check(g.player.target!="drawing","nothing lies before his door yet (%s)" % g.player.target)
	place._take_card(); place._set_out()
	await stand(AT_DOOR,DOOR)
	await press_e(); await secs(.3); await quiet(); await secs(1.6)
	check(place.passed and place.opened and place.blows==0 and not night.has("owen_axe"),"the card has opened his door")
	cost("the quiet way, his door open")
	check(place._made.owen.visible and not place._made.owen_ears.visible and place._made.drawing_back.visible,"he sits there as ever, the drawing has come out")
	check(not place.strikes("door_3"),"nobody strikes at an open door")
	await stand(AT_DOOR,place.Plan.DRAWING)
	check(g.player.target=="drawing","his drawing can be taken hold of (%s)" % g.player.target)
	await stand(AT_DOOR,Vector3(-14.9,.2,11.40))
	await press_e(); await secs(2.6)
	check(place.carried and place.axe==2 and not place._made.drawing_axe.visible,"she carries him, the axe lies there")
	look(Vector3(-11.8,1.,10.)); await secs(1.2)
	check(place.light_at is Transform3D and (-place.light_at.basis.z).y>-.4,"he holds the light")
	await stand(Vector3(4.,-.53,0.),Vector3(12.,1.,0.))
	await secs(.4)
	check("school_everybody" in night.works.saying.map(func(e): return e.scene),"and answers")
	await quiet()
	await stand(Vector3(18.,.01,0.),Vector3(18.,1.,10.))
	await secs(.6)
	await _until_the_truck("over her shoulder")

## Behind the kitchen door the school is done with, and he is not in his seat yet.
func _until_the_truck(light: String) -> void:
	await stand(Vector3(18.,.01,3.),Vector3(18.,1.,10.))
	await secs(.4)
	check(place.done and place.arms_full() and held._up.length()<.02,"outside he is still in both her arms %s" % held._up)
	check(place.light_at is Transform3D,"the light stays "+light)

func _one_blow_and_away() -> void:
	print("One blow, then away and back")
	await fresh()
	await take_axe()
	check(not place.told or night.busy(),"he speaks of it")
	await stand(AT_DOOR,DOOR); await secs(.3)
	await blow()
	check(place.blows==1,"one blow")
	g.town.land("school>ride"); await settled()
	check(held.holds()=="","the axe has not come along")
	g.town.land("ride>school"); await settled(); await quiet()
	check(place.blows==1 and place.axe==2 and place.lies==1 and held.holds()=="","it waits at the kitchen door")
	check(place.goal()=="Get Owen out.","the goal")
	await stand(Vector3(17.45,.01,2.2),place.LEANS[1].origin)
	check(g.player.target=="axe","she sees it there: "+str(g.player.target))
	await press_e(); await secs(.1)
	check(_heard("axe_up"),"one hears that she takes it up")
	await secs(.5)
	check(held.holds()=="axe","and takes it up again")
	await stand(AT_DOOR,DOOR); await secs(.3)
	await blow(); await blow()
	check(place.opened and place.blows==3,"the third blow is always possible")
	print("The ninth minute")
	place.ninth()
	check(held.holds()=="" and place.axe==2,"it is out of her hand")
	check(place._made.blanket.visible and place._made.drawing_axe.visible and not place._made.drawing_back.visible and not place._made.owen_ears.visible,"blanket and drawing, nobody else")
	place.ninth()
	check(place.goal()=="Get back in the truck.","and nothing is wanted any more")
	for n in [1,2]:
		await fresh({"blows":n,"axe":1,"pane":true})
		place.ninth()
		check(place._made["split_%d"%n].rotation.y<-1.5 and place._made.drawing_axe.visible,"after %d blows the split door stands open" % n)

func _what_is_struck() -> void:
	print("What she strikes")
	await fresh({"axe":1,"pane":true,"told":true})
	await secs(.4)
	for row: Array in [["",true],["door_1",true],["door_2",true],["door_3",true],["pipe",true],["front",true],["switch",true],["kitchen",false],["card",false],["receiver",false],["school>ride",false],["owen",false]]:
		check(place.strikes(row[0])==row[1],"%s: %s" % [row[0] if row[0] else "nothing of use","a blow" if row[1] else "the hand"])
	place._mind_axe(2.)
	for row: Array in [["the wall of the hall",Vector3(-2.,-.53,.6),Vector3(-2.,1.,1.4),"blow_wall"],
			["a classroom door",Vector3(3.4,-.53,-.5),Vector3(3.4,.3,-1.4),"blow_wood"],
			["its pane",Vector3(3.4,-.53,-.5),Vector3(3.4,1.05,-1.4),"blow_glass"],
			["the water",Vector3(0.,-.53,0.),Vector3(.3,-.5,0.),"blow_water"],
			["the pipe",Vector3(6.,-.53,-.55),Vector3(6.,1.75,-1.4),"blow_steel"],
			["the case",AT_CASE,CASE,"blow_steel"],
			["the first little door",Vector3(-14.15,-.17,9.3),Vector3(-14.8,.5,9.3),"blow_wood"],
			["the truck",Vector3(9.,.01,22.),Vector3(9.,1.1,23.),"blow_steel"]]:
		await stand(row[1],row[2])
		place.strikes("")
		await physics_frame
		var eye: Camera3D = g.player.camera
		var ask := PhysicsRayQueryParameters3D.create(eye.global_position,eye.global_position-eye.global_basis.z*held.BLOWS.axe.reach)
		ask.exclude = [g.player.get_rid()]
		var met := eye.get_world_3d().direct_space_state.intersect_ray(ask)
		check(met.has("collider"),"%s is in reach" % row[0])
		if met.has("collider"):
			var sound: String = place._sounds_of(place.to_local(met.position),met.collider)
			check(sound.begins_with(row[3]),"%s: %s" % [row[0],sound])
			check(ResourceLoader.exists("res://sound/town/school/%s.ogg"%sound),"which is there")
	var before: Dictionary = place.dump()
	await stand(Vector3(-2.,-.53,.6),Vector3(-2.,1.,1.4)); await blow()
	await stand(Vector3(-14.15,-.17,9.3),Vector3(-14.8,.5,9.3)); await blow()
	check(place.dump().recursive_equal(before,2) and not night.busy(),"and none of it costs anything or is spoken of")
	await secs(1.2)
	check(place._surf.collision_layer==0,"the water is only there for a blow")

func _without_hands() -> void:
	print("Without hands on the screen")
	g.prefs.hands = false
	await fresh({"blows":1,"axe":1,"pane":true,"told":true})
	await stand(AT_DOOR,DOOR)
	await press_e(); await secs(.2)
	check(place.blows==2,"whoever has struck once goes on with the key")
	await click(); await secs(.4)
	check(place.blows==2,"but not faster than an arm can")
	await click(); await secs(.2)
	check(place.blows==3 and place.opened,"or with a click")
	await fresh({"axe":2,"lies":1,"blows":1,"pane":true,"told":true})
	await stand(AT_DOOR,DOOR)
	await press_e(); await secs(.8); await press_e(); await secs(.2)
	check(place.blows==1,"but not while the axe lies at the kitchen door (%d)" % place.blows)
	await stand(Vector3(17.45,.01,2.2),place.LEANS[1].origin)
	check(g.player.target=="axe","there she can take it up")
	await press_e(); await secs(.6)
	await stand(AT_DOOR,DOOR)
	await press_e(); await secs(.8); await press_e(); await secs(.2)
	check(place.axe==1 and place.blows==3 and place.opened,"and then it goes on (%d)" % place.blows)
	await fresh({"axe":1,"pane":true,"told":true})
	await stand(AT_DOOR,DOOR)
	await click(); await secs(.2)
	check(place.blows==0 and place.talk==1,"before that a click is a knock")
	await fresh()
	await stand(AT_CASE,CASE)
	check(g.player.target!="axe","and nobody is given an axe that is of no use to her")
	g.prefs.hands = true
	await secs(.1)
	await stand(AT_CASE,CASE)
	check(g.player.target=="axe","until the hands are switched on again")
	await quiet()
	# Only as long as the owner has not seen it (TO_COME in town/held/held.gd): then the school is as it always was.
	held.all = false
	if not held.knows("axe"):
		for data: Dictionary in [{},{"blows":2,"axe":1,"pane":true}]:
			await fresh(data)
			check(not place._made.has("axe_case") and held.holds()=="","no axe is known, no case hangs there")
			check(place._brought==(data.size()>0),"and nothing of it is loaded unless his door is split")
			if data:
				await stand(AT_DOOR,DOOR); await press_e(); await secs(.2)
				check(place.opened,"but his door can still be opened")
		await fresh()
		check(place.dump().keys()==["back","card","carried","done","gone","greeted","hummed","last","live","opened","passed","pressed","read","rolled","seen","talk"],"the same words in the file")
	held.all = true

func _players(id: String) -> Array:
	return g.sound.there.get_children().filter(func(each) -> bool: return (each is AudioStreamPlayer3D or each is AudioStreamPlayer) and each.playing and each.stream and each.stream.resource_path.ends_with(id+".ogg"))

func _heard(id: String) -> bool: return not _players(id).is_empty()

func _falls() -> bool: return _heard("door_falls")

## What has its name under the cross is struck by a click, from wherever she reads it. And what has just
## come down makes no sound any more once an older save is loaded.
func _from_where_she_stands() -> void:
	print("\nHow far she reaches, and a load while the door comes down")
	await fresh({"axe":1,"pane":true,"told":true})
	await secs(.4)
	await stand(Vector3(-12.4,-.17,11.68),DOOR)
	check(g.player.target=="","from two metres and a half his door has no name (%s)" % g.player.target)
	await blow()
	check(place.blows==0,"and nothing meets it")
	await stand(Vector3(-13.25,-.17,11.68),DOOR)
	check(g.player.target=="door_3","from one and a half it has")
	await secs(1.)
	# This night has only just begun, and at the desk she has nothing to play yet.
	var list: String = night.state.list
	night.state.list = ""
	check(night.replay(),"the pocket recorder runs")
	night.state.list = list
	# In a test the hours go faster than the sounds, so the last blow may still be heard.
	var old := _players("blow_air")
	await click()
	await secs(.15)
	check(_players("blow_air").all(func(each) -> bool: return each in old),"she raises it without a sound")
	await secs(.25)
	check(_players("blow_air").any(func(each) -> bool: return not each in old) and place.blows==0,"one hears it come down")
	await secs(.65)
	check(place.blows==1,"and the axe meets it")
	check(night.replaying=="","from then on nobody is heard, not even he on the recorder")
	await blow()
	g._save("axe_test")
	await blow()
	check(place.blows==3 and _falls(),"it comes down, and one hears it")
	g._load_slot("axe_test")
	night = g.shift
	for i in 4: await process_frame
	check(not _falls(),"after the load nobody hears it any more")
	await settled()
	check(place.blows==2 and place._made.split_2.visible,"it stands there again")
	await quiet()

## He says his one word into silence, however long that takes. And with both arms full, or when
## nobody waits there any more, the case is a thing on the wall.
func _word_and_arms() -> void:
	print("\nhis word, and both arms full")
	await fresh()
	night.say("school_roll")
	await secs(.3)
	await take_axe()
	await secs(1.5)
	check(night.busy() and not place.told,"while the names are read he waits")
	place._word = place.DEAR
	place._mind_axe(.5)
	check(place._word==place.DEAR,"and his pause does not begin before the last child has answered")
	await quiet(60.)
	await secs(1.3)
	check(place.told and (night.busy() or "school_axe" in night.works.get("said",["school_axe"])),"then he says it")
	await quiet()
	for row: Array in [[{"opened":true,"passed":true,"carried":true,"talk":3},"with him in her arms"],[{"opened":true,"done":true},"when nobody waits any more"]]:
		await fresh(row[0])
		await stand(AT_CASE,CASE)
		check(g.player.target!="axe","%s she has nothing to do with the case (%s)" % [row[1],g.player.target])
		place._use_axe()
		check(not place.pane and place.axe==0 and held.holds()=="","and nothing happens to it")

func _old_and_leaving() -> void:
	print("An old night, and leaving with the axe")
	var there = g.sound.there
	var spark: AudioStream = load("res://sound/town/school/spark.ogg")
	there.strike(spark,Vector3.INF,1.)
	there.strike(spark,Vector3.INF,1.).remove_meta("once")
	there.cut()
	await process_frame
	var left: int = there.get_children().filter(func(each) -> bool: return each is AudioStreamPlayer and each.stream==spark and not each.is_queued_for_deletion()).size()
	check(left==1,"after a load nobody hears any more how he was lost, only her own death rings out (%d)" % left)
	await fresh({"card":true,"read":true,"talk":2,"pressed":1})
	check(place.axe==0 and not place.pane and place.goal()=="Push the card under Owen's door.","a night saved before goes on where it was")
	await take_axe()
	await stand(Vector3(18.,.01,4.),Vector3(9.,1.,20.))
	g.town.go("school>ride")
	await secs(1.); await settled()
	check(held.holds()=="","it never leaves the school")
	check(g.town._kept.school.axe==2,"and lies there")
	await secs(4.)		# For some seconds after a change of place the old one is still being let go. Whoever quits then leaves a leak.

func _pictures() -> void:
	DirAccess.make_dir_recursive_absolute(pictures)
	await fresh()
	g.hud.visible = "--hud" in OS.get_cmdline_user_args()
	await stand(Vector3(-6.,-.53,.2),Vector3(-11.6,.9,-1.)); await picture("01_hall")
	await stand(Vector3(-11.0,-.53,-.1),CASE); await picture("02_case")
	await stand(Vector3(-11.05,-.53,-.55),CASE+Vector3(0.,-.05,0.)); await picture("03_case_near")
	place.use("axe"); await picture("04_falls",.12); await picture("05_broken",2.)
	place.use("axe"); await stand(Vector3(-11.0,-.53,-.3),CASE); await picture("06_taken",1.4)
	await quiet()
	await stand(AT_DOOR+Vector3(.12,0.,0.),DOOR); await picture("10_door")
	for n in 3:
		if n<2:
			while place.blows<=n: await blow()	# The first click after a skipped line counts for the line.
		else:
			await secs(1.3); await click()
			while not place.opened: await process_frame
			await picture("12_falling",.28)
		await picture("%d_blow"%(11+n) if n<2 else "13_open",2.)
		if n<2:
			await stand(Vector3(-13.2,-.17,11.3),DOOR); await picture("%d_blow_far"%(11+n))
			g.player.torch.visible = false; await picture("%d_blow_dark"%(11+n)); g.player.torch.visible = true
			await stand(AT_DOOR+Vector3(.12,0.,0.),DOOR)
	await stand(Vector3(-13.9,-.17,11.5),Vector3(-14.9,.25,11.42)); await picture("14_owen")
	await stand(Vector3(-12.6,-.17,10.9),Vector3(-14.9,.1,11.6)); await picture("15_owen_far")
	await stand(AT_DOOR,Vector3(-14.9,.2,11.45)); place.use("owen"); await secs(2.6)
	await stand(Vector3(-13.95,-.17,11.5),Vector3(-14.8,-.05,11.5)); await picture("20_drawing")
	await stand(Vector3(-13.95,-.17,11.5),Vector3(-14.3,-.05,10.9)); await picture("21_axe_lies")
	var i := 0
	for row: Array in [[Vector3(-12.2,-.17,9.),Vector3(-11.8,.7,5.)],[Vector3(-11.8,-.53,3.),Vector3(-11.8,.8,-1.)],[Vector3(-11.4,-.53,0.),Vector3(0.,.6,0.)],[Vector3(-4.,-.53,0.),Vector3(12.,.7,0.)],[Vector3(8.,-.53,0.),Vector3(16.,1.,0.)],[Vector3(4.,-.53,0.),Vector3(6.,-.6,0.)]]:
		await stand(row[0],row[1]); await picture("%d_back"%(22+i)); i += 1
	await fresh({"axe":2,"lies":1,"pane":true,"blows":1})
	await stand(Vector3(17.9,.01,2.9),Vector3(16.5,.3,2.2)); await picture("30_crate")
