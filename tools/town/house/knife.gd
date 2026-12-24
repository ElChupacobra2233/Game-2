extends SceneTree
## Alice Dunn's house with a knife in it, in the whole game with the hands of town/held
## switched on, with real keys and clicks: up to her door with it, left on the breadboard,
## a blow against her door, a save and a load at every step, a night saved without it,
## leaving with it in the hand, and the same without hands on the screen.
##
##	godot --headless --fixed-fps 60 --path game --audio-driver Dummy -s ../tools/town/house/knife.gd
##
## The last line is KNIFE  ok or KNIFE  NOT OK, and the exit code follows it.

var g
var night
var held
var place
var bad := 0
var said: Array[String] = []		# every scene since it was last emptied
var _last := ""
const UP := Vector3(-2.41,2.96,-1.4)
const LOW := Vector3(.30,.38,-4.80)
const SINK := Vector3(.46,.38,-6.22)

func _init() -> void:
	OS.set_environment("HWH_HELD","1")
	_run.call_deferred()

func _process(_dt: float) -> bool:
	if night:
		var now: String = night.works.saying[0].scene if night.works.saying else ""
		if now!=_last and now!="": said.append(now)
		_last = now
	return false

func check(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("        " if ok else "FAIL    ",what)

func secs(seconds: float) -> void:
	for i in ceili(seconds*60.): await process_frame

func stand(at: Vector3, to: Vector3) -> void:
	g.player.position = place.to_global(at)
	g.player.velocity = Vector3.ZERO
	await physics_frame
	await look(to)

func look(to: Vector3) -> void:
	for i in 2: await physics_frame
	var d: Vector3 = place.to_global(to)-g.player.camera.global_position
	g.player.face(atan2(-d.x,-d.z),atan2(d.y,Vector2(d.x,d.z).length()))
	for i in 3: await physics_frame
	await secs(.05)

func click() -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = Vector2(640,360)
		Input.parse_input_event(e)
		await secs(.03)

func key() -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = KEY_E
		e.physical_keycode = KEY_E
		e.pressed = down
		Input.parse_input_event(e)
		await secs(.03)

func pad(button: JoyButton) -> void:
	for down in [true,false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		await secs(.03)

## Look at the middle of what is called so, and say whether it is what she sees.
func at_thing(id: String) -> bool:
	for node: CollisionObject3D in place.find_children("*","CollisionObject3D",true,false):
		if str(node.get_meta("action",""))!=id or node.get_child(0).disabled: continue
		await look(place.to_local(node.get_child(0).global_position))
		if g.player.target==id: return true
	return false

func use(id: String, shown := "") -> void:
	var there := await at_thing(id)
	check(there,"she looks at "+id+("" if there else ", and it is "+g.player.target))
	if shown: check(g.town.word(id)==shown,"it is called \"%s\" (%s)" % [shown,g.town.word(id)])
	await key()

func quiet(most := 25.) -> void:
	for i in int(most*60.):
		if not night.busy(): break
		if g.dialogue.busy(): g.dialogue.skip()
		await process_frame
	await secs(.1)

## The house at the moment in which she has asked for a proof.
func begin(data := {}) -> void:
	if g.town.where!="": g.town.land("ride>station")
	g.town._kept.erase("house")
	night.state.held = {}
	night.state.slips = {}
	night.state.list = ""
	night.state.flags = night.state.get("flags",[])
	if not g.town.land("ride>house",{"did":{"screen":true,"platter":true,"stair5":true,"knob":true,"prove":true},"pill":"","stair":12}.merged(data,true)): check(false,"she cannot get there")
	await here_again()

func here_again() -> void:
	for i in 900:
		if not g.town.travelling and g.town.shade<=0.: break
		await process_frame
	place = g.town.place
	g.player.seated = false
	g.modal = ""
	night.state.torch = true
	await quiet()
	await secs(.5)
	said.clear()

## Everything as it was after a save and a load.
func again(what: String) -> void:
	var was := [place.dump(),held.holds(),place.goal(),place.hints(),place.pill]
	var data: Dictionary = bytes_to_var(var_to_bytes(g.town.dump()))
	night.state.held = {"right":"iron"}		# a word that is not to be trusted
	check(g.town.restore(data),"loaded: "+what)
	await here_again()
	var now := [place.dump(),held.holds(),place.goal(),place.hints(),place.pill]
	check(was==now,"the same after it"+("" if was==now else ": %s / %s" % [was,now]))
	await secs(.5)

func _run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	while not g.ui_ready: await process_frame
	g.begin_night()
	for i in 900:
		if g.open_town and g.in_game and g.mode=="play" and not g.town.travelling: break
		await process_frame
	night = g.shift
	held = g.town.held
	g.prefs.hands = true		# A run that broke off may have left it otherwise.
	check(held!=null and held.knows("knife"),"there is a knife in this night")
	if not night.has("house_called"): night.flag("house_called")
	await _in_order()
	await _upstairs()
	await _at_the_table()
	await _against_the_door()
	await _old()
	await _away()
	await _afterwards()
	await _without_hands()
	await _odd_orders()
	await _the_third()
	g.queue_free()
	await preload("../qa/silent.gd").wait(self)
	print("KNIFE  %s  %d wrong" % ["NOT OK" if bad else "ok",bad])
	quit(1 if bad else 0)

func open_and_take() -> void:
	await stand(SINK,Vector3(1.1,1.42,-6.23))
	await use("drawer","Drawer")
	await secs(2.)
	check(place.did.get("drawer",false) and absf(place._drawer.position.x-(place.FACE-place.OPEN))<.001,"the drawer is open")
	check(place.here().x<.60,"and has not caught her (x %.2f)" % place.here().x)
	await use("knife","Knife")
	await secs(.6)
	check(held.holds()=="knife" and not place._knife.visible,"the knife is in her hand and no more in the drawer")

## In the call she was at the handle of the door before she was at the drawer.
func _in_order() -> void:
	print("First her door, then the drawer")
	await begin({"did":{"screen":true,"platter":true,"stair5":true}})
	await stand(SINK,Vector3(1.1,1.42,-6.23))
	var there := await at_thing("drawer")
	check(not there,"nothing under the cross at the drawer")
	place._pull()
	check(not place.did.has("drawer"),"and it does not open")
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await use("knob","Alice's door")
	check(place.did.get("knob",false) and "house_knob" in said,"she has tried the handle")
	await quiet()
	await open_and_take()

func _upstairs() -> void:
	print("Upstairs with it")
	await begin()
	var before: Dictionary = place.dump()
	check(not before.has("knife") and not before.did.has("drawer"),"nothing of it stands in the save before it has happened")
	check(place.hints()[2]=="house_prove_3_knife","he knows of the drawer")
	await stand(LOW,place.BOARD)
	await use("board","Breadboard")
	check(place.pill=="","a tap on the board cuts nothing")
	await use("white")
	await use("board")
	await secs(.6)
	check(place.pill=="whole","without the knife the tablet stays whole")
	await open_and_take()
	await again("the knife in her hand")
	await stand(LOW,place.BOARD)
	await use("board","Cut the white tablet in half")
	check(is_equal_approx(place.CUT,held.PRESS.lasts*held.PRESS.lands) and place._cut>=0. and place.pill=="whole","the knife is on its way down")
	for i in 90:
		if place.pill=="half": break
		await process_frame
	var edge: Vector3 = held._blow()*held.Poses.RIGHT.knife*held.PRESS.at
	var off := (edge/-edge.z).distance_to(held._under(place.to_global(place.TABLET)))
	check(place.pill=="half" and off<.015,"one cut, and the edge is on the tablet when it parts (%.4f beside it)" % off)
	await secs(1.)
	check(held._swings<0. and place._cut<0.,"her hand is back, and she has the halves")
	check(place.hints()[2]=="house_prove_3" and place.goal()=="Show Alice you're no burglar.","nothing else is asked of her downstairs")
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await secs(.4)
	check("house_knife" in said,"Alice asks for it by herself: %s" % [said])
	check(place.goal()=="Lay the knife down." and place.hints()[0]=="house_knife_1","that is what is to be done now")
	await quiet()
	await secs(1.)
	check(said.count("house_knife")==1 and not "house_knife_again" in said,"she says it once")
	await again("asked to lay it down")
	check(place.did.asked and not "house_knife_again" in said,"she has not forgotten, and does not say it a second time")
	await quiet()
	await stand(UP+Vector3(0,-1.6,-2.4),Vector3(-2.4,2.6,-6.))
	await secs(.3)
	check(place.goal()=="Show Alice you're no burglar." and place.hints()[0]=="house_prove_1","on the way down it is a knife to cut with again")
	said.clear()
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await secs(.4)
	check("house_knife_again" in said,"whoever comes back with it hears it again")
	await quiet()
	await use("gap","Lay the knife down")
	check(place.knife=="landing" and held.holds()=="" and place._knife.visible,"it lies on the landing")
	await secs(.2)
	await key()
	check(place.pill=="half","a moment she listens")
	check(place._parts.knife.get_child(0).disabled,"nobody takes it up again")
	await secs(1.6)
	await again("the knife on the landing")
	await stand(UP,Vector3(-1.94,2.99,-1.1))
	await use("gap","Push the half tablet under")
	check(place.did.get("half",false),"the half goes under the door")
	await secs(.2)
	check("house_half" in said,"and she says what she has always said")
	await quiet()
	await again("the half pushed under")
	check(not place._must_lay() and "curtain" in place.goal(),"the evening goes on")

func _at_the_table() -> void:
	print("Left on the board")
	await begin()
	await open_and_take()
	await stand(LOW,place.BOARD)
	await use("board","Lay the knife down")
	check(place.knife=="board" and held.holds()=="","it lies on the board")
	await secs(.6)
	await again("the knife on the board")
	await stand(LOW,place.BOARD)
	await use("knife","Knife")
	await secs(.1)
	check(heard("knife_lift") and not heard("knife_take"),"off the wood it does not sound like a drawer full of others")
	await secs(.9)
	check(held.holds()=="knife","and is taken up again")
	await use("white")
	await use("board")
	await secs(1.3)
	await use("board","Lay the knife down")
	check(place.pill=="half" and place.knife=="board","half a tablet, and the knife stays there")
	said.clear()
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await secs(.6)
	check(said.is_empty(),"nobody asks for a knife")
	await use("knob","Push the half tablet under")
	await secs(.2)
	check("house_half" in said,"Well. No burglar ever brought me half a pill.")
	await quiet()

func _against_the_door() -> void:
	print("Against her door")
	await begin()
	await open_and_take()
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await secs(.2)
	await click()
	check(held._swings<0. and place.knife=="hand" and night.busy(),"while she speaks a click is no blow, and lays nothing down")
	check(g.town.word("knob")=="Alice's door" and g.town.word("gap")=="Under the door","nor does it say so there")
	await quiet()
	await secs(.3)
	check(place.knife=="landing" and held.holds()=="","but it is not lost: there it lies as soon as she has said the last word")
	await begin()
	await open_and_take()
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await secs(.2)
	await quiet()
	await secs(.5)
	var minutes: int = night.slips("house")
	# From now on a click does what stands under the cross. The button that only strikes does nothing.
	check(g.town.word("knob")=="Lay the knife down","now her door is called \"Lay the knife down\" (%s)" % g.town.word("knob"))
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(held._swings<0. and place.knife=="hand","nobody is lured into a blow")
	await click()
	await secs(.3)
	check(held._swings<0. and place.knife=="landing" and night.slips("house")==minutes,"a click lays it down before her door")
	await secs(1.8)
	# Whoever takes it up again there may raise it against the door.
	await stand(UP,place.ON_LANDING)
	await use("knife","Knife")
	await secs(.6)
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await secs(.4)
	check(held.holds()=="knife" and not night.busy(),"taken up again, and nobody asks a third time")
	check(g.town.word("knob")=="Alice's door","it is only her door now (%s)" % g.town.word("knob"))
	await again("taken up again before her door")
	check(place._errand and not "house_knife_again" in said,"and nobody asks after a load either")
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await secs(.2)
	await click()
	check(held._swings>=0. and place.knife=="hand","a click is a blow")
	await secs(.4)
	check(place._hush>3. and night.slips("house")==minutes and not night.busy(),"silence behind the door, and he says nothing either")
	await click()
	await secs(2.6)
	check(night.slips("house")==minutes+1 and night.busy(),"then he says what it has cost (%d)" % night.slips("house"))
	await secs(.3)
	check(night.slips("house")==minutes+1,"a second one into the silence costs nothing more")
	await quiet()
	await secs(4.2)
	check(place._hush<=0.,"after that they go on")
	await stand(LOW,Vector3(.72,1.09,-4.8))
	await click()
	await secs(.6)
	check(night.slips("house")==minutes+1,"nor does one against the table")
	for row: Array in [["wall",UP,Vector3(-2.95,4.2,-1.4)],["china",Vector3(.75,.38,-7.),Vector3(1.12,1.22,-7.)],["cloth",Vector3(.75,.38,-6.9),Vector3(1.12,.8,-6.9)],
			["steel",Vector3(.65,.38,-5.5),Vector3(1.04,.9,-5.5)],["wood",Vector3(.45,.38,-4.8),Vector3(1.0,1.10,-4.8)],["cloth",Vector3(-.6,.38,-2.),Vector3(-1.2,.8,-2.)]]:
		await stand(row[1],row[2])
		var eye: Camera3D = g.player.camera
		var ask := PhysicsRayQueryParameters3D.create(eye.global_position,eye.global_position-eye.global_basis.z*1.3)
		ask.exclude = [g.player.get_rid()]
		var met := eye.get_world_3d().direct_space_state.intersect_ray(ask)
		var what: String = place._met_what(place.to_local(met.position),met.collider) if met else "nothing"
		check(what==row[0],"%s at %s (%s)" % [row[0],row[2],what])
	# With a whole one she has nothing to push. It is laid down there, and one can come for it again.
	await stand(UP,Vector3(-1.94,2.99,-1.1))
	await quiet()
	await secs(.3)
	await use("gap","Lay the knife down")
	await secs(1.8)
	check(place.knife=="landing","laid down without a cut")
	check(place.hints()[2]=="house_prove_3" and place.goal()!="Lay the knife down.","he does not send her to the drawer for it")
	await use("knife","Knife")
	await secs(.6)
	check(held.holds()=="knife" and place.goal()!="Lay the knife down.","she takes it up to cut something")
	await stand(LOW,place.BOARD)
	await secs(.3)
	await use("white")
	await use("board")
	await secs(1.3)
	check(place.pill=="half","no dead end")

	# What she may say to her door is offered in the kitchen, too.
	await begin({"did":{"screen":true,"platter":true,"stair5":true,"knob":true,"prove":true,"half":true,"curtain":true}})
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await use("knob","Alice's door")
	await secs(.3)
	check(night.offered.has("boots"),"she may tell her of the boots")
	await open_and_take()
	said.clear()
	await use_answer("boots")
	check("house_knife" in said and place.did.get("asked",false),"said with the knife in her hand it is Alice who asks")
	await quiet()
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await secs(.3)
	check(place.goal()=="Lay the knife down." and not said.count("house_knife")>1,"and she does not ask it twice in the same words")
	await quiet()
	# A save in the black after a load is no farewell.
	g.town.travelling = true
	check(place.dump().get("knife","")=="hand","saved while it is black it is in her hand")
	g.town.travelling = false
	await stand(LOW,place.BOARD)
	await use("board","Lay the knife down")
	await secs(1.)
	check(not place._parts.knife.get_child(0).disabled,"on the board it can be taken")
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await use("knob","Alice's door")
	await secs(.3)
	await use_answer("boots")
	await quiet()
	check(place.did.get("told",false) and place._parts.knife.get_child(0).disabled,"after she has told of the boots nobody takes it any more")
	place._rest = 0.
	place._at_the_board()
	await secs(.1)
	check(place.knife=="board" and held.holds()=="" and heard("knife_tap") and not heard("knife_lift"),"nor from the board, and there it does not sound as if she did")

## Everything is over with the third one: it goes black at once, even while the pocket recorder runs, and
## until then nobody behind that door begins to murmur again.
func _the_third() -> void:
	print("The third one")
	await begin()
	await open_and_take()
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await secs(.2)
	await quiet()
	await secs(.5)
	await use("knob","Lay the knife down")
	await secs(1.8)
	await stand(UP,place.ON_LANDING)
	await use("knife","Knife")
	await secs(.6)
	night.state.slips = {"house":2}
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await secs(.4)
	await click()
	await secs(.4)
	check(place._hush>3. and night.replay(),"she has struck, and the recorder runs")
	var past := 0.
	while not night.lost("alice") and past<8.: await process_frame; past += root.get_process_delta_time()
	check(night.lost("alice") and night.replaying=="","she is lost (%.1f s), and the recorder is silent" % past)
	check(not night.replay() and night.replaying=="","nor does it start again now")
	past = 0.
	var murmurs := false
	while g.town.shade<1. and past<40.:
		await process_frame
		past += root.get_process_delta_time()
		var loops: Dictionary = g.sound.there._loops
		if loops.has(place._talk) and not loops[place._talk].ends and loops[place._talk].goal>.01: murmurs = true
	check(past<8.,"black after %.1f s" % past)
	check(not murmurs,"and nobody murmurs until then")
	for i in 900:
		if not g.town.travelling and g.town.shade<=0.: break
		await process_frame
	await quiet()

## What nobody does who plays it in the order in which it is meant.
func _odd_orders() -> void:
	print("Odd orders")
	await begin()
	await open_and_take()
	await stand(LOW,place.BOARD)
	await use("white")
	await use("board")
	await secs(1.3)
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await secs(.3); await quiet(); await secs(.4)
	await use("gap","Lay the knife down")
	await secs(1.8)
	check(place.pill=="half" and place.knife=="landing","she has the half, and the knife lies on the landing")
	await stand(LOW,Vector3(.92,1.14,-4.67))
	for bottle: String in ["white","yellow"]:
		await use(bottle)
		check(place.pill=="half","the %s bottle does not take the half from her" % bottle)
	await stand(UP,Vector3(-1.94,2.99,-1.1))
	await use("gap","Push the half tablet under")
	check(place.did.get("half",false),"no dead end")
	await quiet()

	# The other bottle while the edge comes down.
	await begin()
	await open_and_take()
	await stand(LOW,place.BOARD)
	await use("white")
	await use("board")
	for i in 60:
		if place._cut>=.1: break
		await process_frame
	check(place._cut>=.1 and place._cut<place.CUT and place.pill=="whole","the edge comes down (%.2f)" % place._cut)
	place.use("yellow")
	check(place.pill=="whole","both hands are on the board, the yellow bottle has to wait (%s)" % place.pill)
	await secs(1.2)
	check(place.pill=="half","then she has half of the white one")
	place.use("yellow")
	check(place.pill=="half","and keeps it")
	await quiet()

	# On the board before the drawer has come to rest.
	await begin()
	await stand(SINK,Vector3(1.1,1.42,-6.23))
	await use("drawer","Drawer")
	for i in 120:
		if not place._parts.knife.get_child(0).disabled: break
		await process_frame
	await use("knife","Knife")
	for i in 60:
		if place._rest<=0.: break
		await process_frame
	await look(place.BOARD+Vector3(0.,.012,0.))
	await use("board","Lay the knife down")
	check(place.knife=="board" and place._slide>0.,"quick hands: it is on the board while the drawer still comes out (%.2f)" % place._slide)
	await secs(2.)
	var off: float = place._knife.position.distance_to(place.BOARD+Vector3(.045,place.BOARD_TOP,.085))
	check(off<.02,"and lies there two seconds later (%.2f m beside it)" % off)

	# The telephone in the kitchen, with both hands full.
	await begin()
	await open_and_take()
	g.player.torch.visible = true
	await secs(.8)
	check(held._up.x>.9 and held._up.y>.9,"light and knife")
	await stand(Vector3(-1.,.36,-6.15),place.PHONE)
	await use("extension")
	await secs(.8)
	check(place.did.get("lifted",false) and held._up.x<=0. and held._up.y<=0.,"with the receiver at her ear no third hand is seen %s" % held._up)
	await click()
	check(held._swings<0.,"and she strikes nothing with it")
	await stand(LOW,place.BOARD)
	await secs(1.2)
	check(not place.did.get("lifted",false) and held.holds()=="knife" and held._up.x>.9 and held._up.y>.9,"on the cord again: both are back %s" % held._up)
	await quiet()

	# A stab, and the night is saved before he has said what it costs.
	for late: float in [.5,1.8]:
		await begin()
		await open_and_take()
		await stand(UP,Vector3(-1.86,4.1,-1.1))
		await secs(.2); await quiet(); await secs(.5)
		await use("knob","Lay the knife down")
		await secs(1.8)
		await stand(UP,place.ON_LANDING)
		await use("knife","Knife")
		await secs(.6)
		await stand(UP,Vector3(-1.86,4.1,-1.1))
		await secs(.2)
		var paid: int = night.slips("house")
		await click()
		for i in 60:
			if place._hush>0.: break
			await process_frame
		await secs(late)
		check(place._hush>place.HE_TOO and night.slips("house")==paid,"struck, and he has not said yet what it costs")
		var data: Dictionary = bytes_to_var(var_to_bytes(g.town.dump()))
		check(g.town.restore(data),"loaded %.1f s after it" % late)
		await here_again()
		check(night.slips("house")==paid+1,"it is counted all the same (%d)" % (night.slips("house")-paid))
		check(not place.dump().has("struck"),"and only once")

	# Somebody who drives out there once more after bringing her home.
	night.flag("house_done")
	check(place.goal()=="Get back in the truck.","nobody is waiting here any more: %s" % place.goal())
	night.state.flags.erase("house_done")

func heard(id: String) -> bool:
	return g.sound.there.get_children().any(func(each) -> bool: return (each is AudioStreamPlayer3D or each is AudioStreamPlayer) and each.playing and each.stream and each.stream.resource_path.ends_with(id+".ogg"))

func use_answer(id: String) -> void:
	check(g.host._choose(g.host.answers().keys().find(id)),"she says: "+id)
	await secs(.3)

func _old() -> void:
	print("Nights saved without it")
	for row: Array in [[{},"whole"],[{},"half"],[{},"yellow"],[{"half":true},""],[{"half":true,"curtain":true},""]]:
		await begin({"did":{"screen":true,"platter":true,"knob":true,"prove":true}.merged(row[0]),"pill":row[1]})
		check(place.pill==row[1] and held.holds()=="" and place.dump()=={"did":place.did,"pill":row[1],"stair":12},"%s %s is what it was" % [row[0],row[1]])
		if row[1]=="half":
			await stand(UP,Vector3(-1.94,2.99,-1.1))
			await use("gap","Push the half tablet under")
			check(place.did.get("half",false),"and goes on")

func _away() -> void:
	print("Away with it")
	await begin()
	await open_and_take()
	g.town.go("house>ride")
	for i in 900:
		if g.town.where=="ride" and not g.town.travelling: break
		await process_frame
	check(g.town.where=="ride" and held.holds()=="","in the truck she has no knife (%s)" % g.town.where)
	g.town.go("ride>house")
	await secs(.2)
	await here_again()
	check(g.town.where=="house" and place.knife=="board" and held.holds()=="","and finds it on the board")

func _afterwards() -> void:
	print("When it is too late")
	await begin()
	await open_and_take()
	night.flag("house_lost")
	place.ninth()
	await secs(.3)
	check(held.holds()=="" and place._knife.visible and place._knife.get_parent()==place._drawer,"it lies in the open drawer")
	check(place._parts.knife.get_child(0).disabled,"and is of no use")
	if night.state.has("done"): night.state.done.erase("house_lost")
	for each in night.state:
		if night.state[each] is Dictionary: night.state[each].erase("house_lost")
		elif night.state[each] is Array: night.state[each].erase("house_lost")
	check(not night.has("house_lost"),"(back to the night before)")

func _without_hands() -> void:
	print("Without hands on the screen")
	g.prefs.hands = false
	await begin()
	await open_and_take()
	await stand(LOW,place.BOARD)
	await use("white")
	await use("board")
	await secs(1.3)
	check(place.pill=="half","cut without a hand to be seen")
	await stand(UP,Vector3(-1.86,4.1,-1.1))
	await secs(.3)
	await quiet()
	await at_thing("knob")
	await click()
	check(place.knife=="landing","a click lays it down, and is no blow")
	await secs(1.8)
	await use("gap")
	check(place.did.get("half",false),"and the half goes under the door")
	g.prefs.hands = true
