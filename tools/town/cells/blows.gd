extends SceneTree
## What the iron bar meets in the sheriff's office and who answers it, in the whole game with
## the hands of town/held switched on and with real clicks.
##
##	godot --headless --fixed-fps 60 --path game --audio-driver Dummy -s ../tools/town/cells/blows.gd
##
## The last line is BLOWS  ok or BLOWS  NOT OK, and the exit code follows it.

var g
var night
var held
var place
var low := 0.
var bad := 0
var clock := 0.
var knocks: Array[float] = []	# When somebody has answered.
var _left := 0
var _nearer := 0

func _init() -> void:
	OS.set_environment("HWH_HELD","1")
	_run.call_deferred()

func _process(dt: float) -> bool:
	clock += dt
	if is_instance_valid(place):
		var left: int = place._answer.size()
		if left<_left or left==0 and _left==0 and int(place.s.nearer)>place.NEARER.size() and _nearer<=place.NEARER.size(): knocks.append(clock)
		_left = left
		_nearer = int(place.s.nearer)
	return false

func check(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("        " if ok else "FAIL    ",what)

func secs(seconds: float) -> void:
	for i in ceili(seconds*60.): await process_frame

func stand(at: Vector3, to: Vector3) -> void:
	g.player.position = place.to_global(at)
	g.player.velocity = Vector3.ZERO
	for i in 3: await physics_frame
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

func strike(howoften: int) -> void:
	for i in howoften:
		await click()
		await secs(.55)

func pad(button: JoyButton) -> void:
	for down in [true,false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		await secs(.03)

## Until so many answers have come, at most so long.
func answers(howmany: int, most := 12.) -> void:
	var end := clock+most
	while knocks.size()<howmany and clock<end: await process_frame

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
	check(held!=null and g.town.land("ride>cells"),"she stands in the yard of the sheriff's office")
	for i in 900:
		if not g.town.travelling: break
		await process_frame
	place = g.town.place
	low = place.LOW+.02
	for i in 1200:
		if not g.dialogue.busy() and not night.busy() and g.town.shade<=0.: break
		if g.dialogue.busy(): g.dialogue.skip()
		await process_frame
	g.player.seated = false
	g.modal = ""
	night.state.torch = true
	place.s.iron = 1
	held.take("iron")
	await secs(1.2)

	_what_is_struck()
	await _by_clicks()
	await _of_what()
	await _who_answers()
	g.queue_free()
	await preload("../qa/silent.gd").wait(self)
	print("BLOWS  %s  %d wrong" % ["NOT OK" if bad else "ok",bad])
	quit(1 if bad else 0)

## A click on something of use is no blow, except where the bar is of more use than the hand.
func _what_is_struck() -> void:
	place.s.said.clear()
	place.s.gate = false
	for row: Array in [["",true],["pipe",true],["cell_one",true],["cell_two",false],["cell_three",false],["gate",false],["front",false],["box",false],["keys",false],["iron",false],["release",false]]:
		check(place.strikes(row[0])==row[1],"%s: %s" % [row[0] if row[0] else "nothing of use","a blow" if row[1] else "the hand"])
	place.s.said.append_array(["lock","three"])
	place.s.gate = true
	for each in ["cell_two","cell_three","gate"]: check(place.strikes(each),"%s: a blow when there is nothing more to be said or opened" % each)
	place.s.gate = false

func _by_clicks() -> void:
	place.s.nearer = 9
	await stand(Vector3(-1.4,low,-9.),Vector3(-2.1,.2,-9.))
	check(g.player.target=="" ,"she looks at the bare wall")
	check("swing" in g.host._first(),"as long as she has not swung it she is told how: %s" % [g.host._first()])
	check(g.hud.first_row.visible,"and that stands on the screen")
	night.state.held = {"right":"knife"}
	check("swing" not in g.host._first(),"with the knife nobody tells her")
	night.state.held = {"right":"iron"}
	await click()
	check(held._swings>=0.,"a click there is a blow")
	check("swing" not in g.host._first(),"and from then on she knows")
	await secs(.6)
	await stand(Vector3(-1.4,low,-9.),Vector3(-2.03,.72,-9.))
	check(g.player.target=="pipe","she looks at the pipe")
	await click()
	check(held._swings>=0.,"a click on it is a blow and not a knock with the hand")
	await secs(.6)
	g.prefs.hands = false
	place.s.nearer = 0
	await secs(.6)
	var soon: int = place._todo.size()
	await click()
	check(held._swings<0. and place._todo.size()>soon,"without hands on the screen it is a knock as ever")
	g.prefs.hands = true
	place._todo.clear()
	await secs(.6)
	# On a controller there is a button for each: A does what stands under the cross.
	await pad(JOY_BUTTON_A)
	check(held._swings<0. and place._todo.size()>0,"A on a controller is a knock with the hand")
	place._todo.clear()
	await secs(.6)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(held._swings>=0.,"and RB the blow")
	await secs(.6)
	place._todo.clear()
	place.s.nearer = 9
	await secs(1.)
	await stand(Vector3(-1.4,low,-9.),Vector3(-2.1,.2,-9.))
	for button: JoyButton in [JOY_BUTTON_A,JOY_BUTTON_RIGHT_SHOULDER]:
		await pad(button)
		check(held._swings>=0. and g.player.target=="","where there is nothing of use both strike (%d)" % button)
		await secs(.7)
	await stand(Vector3(1.45,0.,-1.),Vector3(1.45,1.1,.2))
	check(g.player.target=="front","she looks at the front door from inside")
	await click()
	check(held._swings<0. and place._door>0.,"a click pushes it and is no blow")
	await click()
	check(held._swings<0.,"nor is one more while the leaf still moves")
	for i in 600:
		if place._door==0.: break
		await process_frame
	await secs(.3)

## The sound of what the claw meets, by a real look at it.
func _of_what() -> void:
	for row: Array in [["the side of the desk",Vector3(.95,0.,-3.8),Vector3(.45,.45,-3.6),"blow_steel"],
			["a filing cabinet",Vector3(-1.8,0.,-4.35),Vector3(-2.3,1.,-4.4),"blow_steel"],
			["the wastebasket",Vector3(-1.75,0.,-3.1),Vector3(-1.3,.36,-3.25),"blow_steel"],
			["the counter",Vector3(-1.,0.,-.8),Vector3(-1.,.6,-1.47),"blow_wood"],
			["the pipe",Vector3(-1.5,low,-9.5),Vector3(-2.03,.72,-9.6),"blow_pipe"],
			["its lower edge",Vector3(-1.5,low,-9.5),Vector3(-2.03,.64,-9.6),"blow_pipe"],
			["its upper edge",Vector3(-1.5,low,-9.5),Vector3(-2.03,.80,-9.6),"blow_pipe"],
			["the wall 17 cm above it",Vector3(-1.5,low,-9.5),Vector3(-2.1,.90,-10.1),"blow_wall"],
			["the wall 17 cm below it",Vector3(-1.75,low,-9.5),Vector3(-2.1,.54,-9.9),"blow_wall"],
			["the bars of the first cell",Vector3(-1.3,low,-8.35),Vector3(-.7,.4,-8.0),"blow_bars"],
			["the fence, east",Vector3(8.1,place.YARD,5.),Vector3(8.7,1.2,5.),"blow_wood"],
			["the fence, west",Vector3(-5.4,place.YARD,5.),Vector3(-6.,1.2,5.),"blow_wood"],
			["the brick front",Vector3(-2.,place.YARD,.9),Vector3(-2.6,1.6,.3),"blow_wall"]]:
		await stand(row[1],row[2])
		var met := _meets()
		check(met.has("collider"),"%s is in reach" % row[0])
		if not met.has("collider"): continue
		var sound: String = place._sounds_of(place.to_local(met.position),met.collider)
		check(sound.begins_with(row[3]),"%s: %s" % [row[0],sound])
	await stand(Vector3(1.5,place.YARD,8.4),Vector3(1.5,1.2,9.2))
	var road := _meets()
	check(not road.has("collider") or not place.struck("iron",road.position,road.collider),"over the road there is nothing to strike")

func _meets() -> Dictionary:
	var eye: Camera3D = g.player.camera
	var ask := PhysicsRayQueryParameters3D.create(eye.global_position,eye.global_position-eye.global_basis.z*held.BLOWS.iron.reach)
	ask.exclude = [g.player.get_rid()]
	return eye.get_world_3d().direct_space_state.intersect_ray(ask)

func _who_answers() -> void:
	place._blows.clear()
	place.s.nearer = 0
	knocks.clear()
	await stand(Vector3(-1.4,low,-9.),Vector3(-2.1,.2,-9.))
	await strike(5)
	check(knocks.is_empty(),"nobody answers while she strikes")
	await answers(2)
	check(knocks.size()==2 and int(place.s.nearer)==1,"then somebody begins")
	await strike(2)
	await answers(9,16.)
	await secs(3.)
	check(knocks.size()==9,"five blows and two into the answer: 5+1 and 2+1 answers (%d)" % knocks.size())
	check(int(place.s.nearer)==2,"the second answer comes from nearer")
	if knocks.size()==9:
		var least := 9.
		for i in range(1,9): least = minf(least,knocks[i]-knocks[i-1])
		check(least>.35,"no two at once (%.2f s between the closest)" % least)
		check(knocks[6]-knocks[5]>=place.QUIET-.05,"%.2f s of silence between the two answers" % (knocks[6]-knocks[5]))

	knocks.clear()
	await strike(3)
	await answers(1)
	night.say("cells_three")
	await secs(.2)
	check(night.busy(),"somebody speaks into it")
	var before := knocks.size()
	while night.busy(): await process_frame
	check(knocks.size()==before,"nobody knocks as long as somebody speaks")
	await answers(4)
	check(knocks.size()==4 and int(place.s.nearer)==3,"afterwards the rest of it comes")

	knocks.clear()
	await stand(Vector3(-1.4,low,-7.6),Vector3(-2.1,.2,-7.6))
	await strike(1)
	await stand(Vector3(-1.4,0.,-4.6),Vector3(-1.4,1.4,-2.))
	await secs(4.)
	check(knocks.is_empty() and int(place.s.nearer)==3,"the last one waits as long as she is upstairs")
	await stand(Vector3(-1.4,low,-9.),Vector3(-2.1,.2,-9.))
	await answers(1)
	check(knocks.size()==1 and int(place.s.nearer)==4,"and comes when she is down there again")
	knocks.clear()
	await strike(3)
	await secs(5.)
	check(knocks.is_empty() and place._blows.is_empty(),"after that nobody answers any more")

	place.s.nearer = 0
	place.s.said.erase("three")
	await strike(2)
	var end := clock+15.
	while not night.busy() and clock<end:
		place._speak_of_three()
		await process_frame
	check(night.busy() and knocks.size()==3,"whoever speaks of the third cell hears the answer out")
	if knocks: check(clock-knocks[-1]>=place.QUIET-.05,"and begins %.2f s after its last knock" % (clock-knocks[-1]))
