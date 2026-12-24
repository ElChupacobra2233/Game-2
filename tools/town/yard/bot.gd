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
	await use("bottle_2")
	if g.town.place.words.bottle_2!="Take this bottle": fail("the bottle does not say what a second press does")
	await secs(.8)
	await use("bottle_2")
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
