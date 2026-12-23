extends "res://../tools/town/host/bot.gd"
## The whole night of host/bot.gd with the real school in it and gray rooms for the
## rest. She answers again after a load, which hangs up on everybody (state.cut).
##	tools/town/school/whole.sh shut|open|out [SAVES]	a load at every step, and in the school
##	at the cupboard: shut before the first knock, and open with Owen in it

## EARLY=1: she picks up before it rings, and has to be put through.
var EARLY := OS.get_environment("EARLY")!=""

func use(id: String):
	# What the next place is made of.
	if ">" in id: g.town.plain_places = not ">school" in id
	await super(id)

## SECOND=1: before she drives to the school she takes the second answer.
func act(step: Array):
	if night.state.list=="school" and night.offered.size()>1 and OS.get_environment("SECOND")!="":
		note("answers %s" % [night.offered])
		await key(KEY_2)
		return
	# The phone rings a little after the story has come to it.
	if step and step[0]=="ring" and night.ringing=="" and night.state.cut=="":
		var since := Time.get_ticks_msec()
		if EARLY and step[1]=="beige" and not g.town.away(): await use("beige")
		while night.ringing=="" and not night.busy() and not night.state.spoken and Time.get_ticks_msec()-since<40000: await secs(.1)
		note("rang after %.1f s%s" % [(Time.get_ticks_msec()-since)/1000.,", with the receiver in her hand" if EARLY else ""])
		if night.busy() or night.state.spoken: return
	# The clock on the wall runs through the night, or he waits for a minute to pass.
	if step and (step[0]=="until" or step[0]=="call" and step[1]=="_run_clock"):
		var at := "%s:%s" % [night.state.list,night.state.step]
		for i in 600:
			if at!="%s:%s" % [night.state.list,night.state.step]: return
			await secs(.1)
		fail("a minute at %s and nothing goes on" % at)
	if night.state.cut!="" and not night.offered:
		for i in 300:
			if night.ringing!="" or night.state.cut=="": break
			await secs(.1)
		if night.state.cut!="": await answer(night.state.cut)
	else: await super(step)

## Once at every step. A load ends a call that she has dialled, and she dials again.
var _tried := {}
func save_and_load(here: String):
	_saved = here
	if g.town.travelling or _tried.has(here): return
	_tried[here] = true
	var dialled: bool = night.state.contact!="" and night.state.list=="handover"
	if g.town.where=="school": g.town.plain_places = false
	if not g._save("manual"): return fail("could not save at "+here)
	var before := [night.state.duplicate(true),g.town.where,g.player.position]
	await frames(3)
	g._load_slot("manual")
	night = g.shift
	await frames(8)
	var cut: bool = night.state.cut!="" or dialled
	for key_ in before[0]:
		if key_ in ["stood","water","seated","door_reply","cut"] or cut and key_=="contact" or dialled and key_ in ["step","spoken"]: continue
		if night.state.get(key_)!=before[0][key_]:
			fail("after a load at %s %s is %s and was %s" % [here,key_,str(night.state.get(key_)).left(80),str(before[0][key_]).left(80)])
	if g.town.where!=before[1]: fail("after a load at %s she is at %s and was at %s" % [here,g.town.where,before[1]])
	if g.player.position.distance_to(before[2])>.05: fail("after a load at %s she stands %.2f m away" % [here,g.player.position.distance_to(before[2])])

func town():
	if g.town.where!="school" or night.has("school_done"):
		await super()
		return
	note("the school")
	var began := Time.get_ticks_msec()
	await stand(15.25,-1.9)
	await use("switch")
	await stand(8.6,0.)
	await secs(.5)
	await said("school_roll")
	await stand(-14.2,11.7)
	await loaded("cupboard shut")
	await use("door_3")
	await said("owen_who")
	if not night.offered: fail("Owen asks and there is no answer to choose")
	await key(KEY_1)
	await said("owen_ask")
	await loaded("he has asked for the rabbit")
	await stand(-9.5,10.4)
	await use("card")
	await stand(-14.2,11.7)
	await use("door_3")
	await said("owen_yes")
	if not night.has("school_drawing"): fail("no drawing")
	await secs(1.8)
	if not find("owen"): fail("he is not in the open cupboard")
	await loaded("cupboard open")
	if not find("owen"): fail("he is gone after a load with the cupboard open")
	await use("owen")
	await secs(2.6)
	if g.town.travelling: fail("still black after lifting him")
	if not g.town.place.carried: fail("she does not carry him")
	await loaded("on her back")
	await stand(9.,0.)
	await secs(.5)
	await said("school_everybody")
	await stand(18.,0.)
	for i in 40:
		if not night.has("school_done"): await secs(.1)
	if not night.has("school_done"): fail("school_done is not set at the way out")
	await stand(9.2,20.9)
	note("the school took %.1f s with everything skipped" % ((Time.get_ticks_msec()-began)/1000.))

func loaded(what: String):
	await quiet()
	if OS.get_environment("SAVES")=="" and not "cupboard" in what: return
	var data: String = str(g.town.place.dump())
	await save_and_load("school, "+what)
	if g.town.place and str(g.town.place.dump())!=data: fail("after a load, %s, the place says\n  %s\nand said\n  %s" % [what,g.town.place.dump(),data])
	note("loaded, "+what)

func stand(x: float, z: float):
	g.player.position = g.town.place.position+Vector3(x,.005 if x>13. else -.165,z)
	await secs(.5)

## Until this scene has been heard, everything skipped.
func said(scene: String):
	await secs(.3)
	await quiet()
	if g.host.queued(scene): fail(scene+" still waits")
