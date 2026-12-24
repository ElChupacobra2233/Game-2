extends "res://../tools/town/host/bot.gd"
## What the hunt of 24 December found in the school, docs/town/HUNT.md, in the whole game:
## the card that was only read, a save at the live water, Kit's hints, the mirror.
##	tools/town/school/hunt.sh		about a minute, no picture
const DOOR := "go -14.2,-.165,11.7"
var _done := false
func check(so: bool, what: String):
	if so: note("ok      "+what)
	else: fail(what)
func town():
	if g.town.where!="school" or _done: return await super()
	_done = true
	await _hunt()
	g.in_game = false	# Nothing after that is wanted.
func all(lines: Array):
	for line: String in lines: await doing(line)
func again(slot: String):
	g._load_slot(slot)
	night = g.shift
	await frames(8)
	await _until(func(): return g.town.shade<=0. and not g.town.travelling)
func says(wanted: Array, when: String):
	var there: Array = g.town.place.hints()
	check(there==wanted,"%s: goal '%s', hints %s" % [when,g.host.goal(),there])
func eyes(at: Vector3, seconds: float):
	aim(g.town.place.to_global(at))
	await settle()
	await secs(seconds)
func _hunt():
	var Plan = g.town.place.Plan
	await all(["go 18,.005,0","go 14.6,.005,0","wait .5","wait quiet"])
	g._save("hunt_dry")
	# goals_a-9: nobody has called yet.
	await all(["go 15.25,.005,-1.9","use switch","wait .5","wait quiet"])
	await says(["school_find_2","school_find_3"],"before the roll")
	await all(["go 8.6,-.535,0","wait 1","wait quiet"])
	await says(["school_find_1","school_find_2","school_find_3"],"after the roll")
	await all([DOOR,"use door_3","wait .5","wait quiet"])
	await says(["owen_who"],"he asks who it is")
	await key(KEY_T)
	await secs(.5)
	await quiet()
	check(night.offered.size()==2,"the answers are still there after a hint: %s" % [night.offered.keys()])
	await all(["go -9.6,-.165,9.4","wait .3"])
	await says(["school_find_3"],"she has gone away from his question")
	await all([DOOR,"wait .3","say dispatch","wait .5","wait quiet","wait .5","wait quiet"])
	await says(["owen_ask_1","owen_ask_2","owen_ask_3"],"he has asked for the name")
	g._save("hunt_asked")
	# goals_a-1: a glance from the far side of the room is not reading.
	await all(["go -14.2,-.165,9.4"])
	await eyes(Plan.CARD,1.2)
	check(not ("read" in g.town.place and g.town.place.read),"from %.1f m it cannot be read" % g.town.place.here().distance_to(Plan.CARD))
	await all(["go -9.6,-.165,10.4"])
	await eyes(Plan.CARD,1.2)
	await says(["owen_ask_3"],"the card is read and hangs there")
	check(not g.town.place.card,"she has not taken it")
	g._save("hunt_read")
	await again("hunt_read")
	await all([DOOR])
	# In the middle of what Kit says about it.
	await key(KEY_T)
	await _until(func(): return night.busy())
	check(night.busy(),"Kit speaks")
	await all(["use door_3"])
	check(not g.town.place.passed,"the card waits for him")
	await all(["wait .5","wait quiet","wait .5","wait quiet"])
	check(g.town.place.passed and night.slips("school")==0,"read, saved, loaded, knocked: passed %s, mistakes %d" % [g.town.place.passed,night.slips("school")])
	await all(["wait 2","use owen","wait 2.6"])
	check(g.town.place.carried,"and Owen can be taken")
	# Taken in the hand, as before.
	await again("hunt_asked")
	await all(["go -9.5,-.165,10.4","use card"])
	# A night from before "read" was kept.
	var old: Dictionary = g.town.place.dump()
	old.erase("read")
	g.town.place.read = false
	g.town.place.restore(old)
	check(g.town.place.card and g.town.place.read,"an older save with the card in her hand goes on")
	await says(["owen_ask_3"],"the card is in her hand")
	# Knocking without the name: he asks, Kit says where to look, and only then it costs.
	await again("hunt_asked")
	await all([DOOR])
	var cost := []
	for i in 5:
		await all(["use door_3","wait .5","wait quiet"])
		cost.append(night.slips("school"))
		if g.town.place.gone or not night.state.lost.is_empty(): break
	check(cost==[0,0,1,2,3],"mistakes after each knock: %s, lost %s" % [cost,night.state.lost])
	# saves-2: a save at the live water after the first shock.
	await again("hunt_dry")
	await all(["go 14.2,.005,0","wait .5","go 13.03,.005,0","wait .6","wait quiet"])
	check(night.has("shocked") and night.state.deaths==0,"the first shock costs nothing")
	g._save("hunt_wet")
	await all(["wait 1"])
	for i in 2:
		await again("hunt_wet")
		await secs(2.)
		check(night.state.deaths==0 and g.town.where=="school","loaded at the live water, %.2f: deaths %d, at '%s'" % [g.town.place.here().x if g.town.place else 0.,night.state.deaths,g.town.where])
	if g.town.where!="school" or night.state.deaths: return
	await all(["wait 7.5","go 14.2,.005,0","wait .5","go 13.03,.005,0","wait .6"])
	check(night.state.deaths==1,"the second step into it still kills: deaths %d" % night.state.deaths)
