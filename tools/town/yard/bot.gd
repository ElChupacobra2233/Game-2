extends "../host/bot.gd"
## The bot of tools/town/host in the real yard, everything else as it is there:
##	SAVES=1 ENDING=out UNTIL=home tools/town/yard/bot.sh
## In the shed, with the bottle in her arms, it saves and loads once more.

func in_yard() -> bool: return g.town.where=="yard" and not g.town.place.has_method("open_steps")

func stand(at: Vector3, look: Vector3) -> void:
	g.player.position = at
	await frames(3)
	aim(look)
	await frames(3)

func into_box() -> void:
	if g.town.place._door_to<.5:
		await stand(Vector3(-5.9,-.6,1.3),Vector3(-7.1,1.,1.3))
		await use("booth_door")
		await secs(.8)
	await stand(Vector3(-7.5,-.21,1.22),Vector3(-7.9,.9,1.3))

func steps(word: String):
	if not in_yard(): return await super(word)
	match word:
		"box_lift":
			await into_box()
			await use("receiver")
		"window_seen":
			await into_box()
			aim(g.town.place.HATCH)
			await secs(1.)
		"truck_key":
			await into_box()
			await use("coin")
		"pipe": await use("downspout")
		"south_door": await use("yard>station")
		_: fail("the yard does not know "+word)
	await secs(.3)

func town():
	if not in_yard(): return await super()
	if "motel" in night._open_calls() and not night.state.aboard and not night.has("bottle_full"): return await bottle()
	return await super()

func bottle() -> void:
	if g.town.place._shed_to<.5:
		await stand(Vector3(-3.66,-.3,10.3),Vector3(-3.66,.9,11.3))
		await use("shed_door")
		await secs(.9)
	await stand(Vector3(-3.9,-.24,13.),Vector3(-3.94,.2,14.28))
	# Whoever comes with the light on must not lose the bottle to it.
	if not g.player.torch.visible: await key(KEY_F)
	for i in 2: await use("bottle_2")
	if g.player.torch.visible: fail("the light stays on with the bottle in her arms")
	if not night.has("bottle_full"): return fail("no full bottle in the shed")
	await save_and_load("shed, bottle in her arms")
	if not g.town.place._carries(): fail("after a load in the shed her arms are empty")
	# Light, and the bottle stands. E, and she has it again.
	await key(KEY_F)
	await frames(6)
	if g.town.place._with!="down": fail("the light does not set the bottle down")
	await save_and_load("shed, bottle set down")
	if g.town.place._with!="down": fail("after a load the bottle does not stand where she left it")
	await use("bottle_down")
	if not g.town.place._carries(): fail("she cannot pick the bottle up again")

## Between two calls the story takes a breath before the next phone rings.
func answer(line: String):
	for i in 120:
		if night.ringing==line or g.town.away(): break
		await secs(.1)
	await super(line)

## The clock runs to the morning, somebody walks away: that takes as long as it takes.
func at_the_door(what: String):
	var ending := OS.get_environment("ENDING") if OS.get_environment("ENDING")!="" else "shut"
	if what in ["_knock","_opened","_in_the_wall"]: return await super(what)
	var here := "%s:%s" % [night.state.list,night.state.step]
	for i in 600:
		if night.ending!="" or here!="%s:%s" % [night.state.list,night.state.step]: return
		await secs(.1)
	fail("%s lasts longer than a minute (%s)" % [what,ending])

## Both receivers are down after a load: an open call rings again (INTERFACE.md, Saves).
## So what belongs to the call may differ, nothing else, and she picks it up once more.
var _tried := []
func save_and_load(here: String):
	# In the last step the night is over already.
	if g.town.travelling or here in _tried or (night._step() and str(night._step()[1]).begins_with("_end")): return
	_tried.append(here)
	var was: Dictionary = night.state.duplicate(true)
	var before := [g.town.where,g.player.position,night.goal()]
	_saved = here
	if not g._save("manual"): return fail("could not save at "+here)
	await frames(3)
	g._load_slot("manual")
	night = g.shift
	await frames(8)
	var cut := str(night.state.cut)
	# A number she had dialled herself she has to dial once more.
	var again: bool = night.state.list==was.list and night.state.step<was.step and night._step()[0]=="ask" and str(night._step()[2]).begins_with("dial:")
	for what in was:
		if what in ["stood","water","seated","door_reply"] or ((cut!="" or again) and what in ["contact","cut","spoken","answer"]) or (again and what=="step"): continue
		if night.state.get(what)!=was[what]: fail("after a load at %s %s is %s and was %s" % [here,what,str(night.state.get(what)).left(80),str(was[what]).left(80)])
	if g.town.where!=before[0]: fail("after a load at %s she is at %s and was at %s" % [here,g.town.where,before[0]])
	if g.player.position.distance_to(before[1])>.05: fail("after a load at %s she stands %.2f m away" % [here,g.player.position.distance_to(before[1])])
	if cut=="" and not again and night.goal()!=before[2]: fail("after a load at %s the goal is '%s' and was '%s'" % [here,night.goal(),before[2]])
	if cut!="":
		await answer(cut)
		if night.state.cut!="": fail("the call that was cut at %s cannot be taken again" % here)
