extends "ride.gd"
## The real night.gd from the first ring to the walk home, with every road really driven:
## six trips in a row. She does what the hints say. A load in the middle of every drive
## and one on the walk. What happens inside the places is only reported as done.
##	xvfb-run godot --path game --disable-render-loop --fixed-fps 60 --audio-driver Dummy -s ../tools/town/ride/real.gd

const Story := preload("../test_story.gd")

class Seat extends Story.Desk:
	var there
	func _town(): return there
	func heard(scene: String) -> void:
		super(scene)
		there.heard(scene)

var desk
var trips := 0
var loads := 0
var rungs := []
var roll := []

func run() -> void:
	player = load("res://dispatcher.gd").new()
	root.add_child(player)
	player.cinematic = false; player.walking = true; player.sway = 0.
	town = load("res://town/town.gd").new()
	root.add_child(town)
	town.bind(player)
	desk = Seat.new(Story.Real.new())
	desk.there = town
	night = desk.night
	town.night = night
	town.arrived.connect(func(to: String) -> void: desk.night.act("there:"+to if to else "home"))
	night.act("begin")
	var plan := []
	var idle := 0.
	for i in 400000:
		await _tick()
		if town.travelling or desk.speaking() or night.busy() or night.jumping():
			idle = 0.
			continue
		if plan.is_empty():
			idle += 1./60.
			plan = _plan(idle)
			if idle>400.:
				fail("Nothing goes on. List %s, place %s" % [night.state.list,town.where])
				break
			if plan.is_empty(): continue
			idle = 0.
		var next: String = plan.pop_front()
		if next=="enough": break
		await _play(next)
		if fails>2: break
	print("REAL  %d trips, %d loads, guests %s, flags %s" % [trips,loads,night.state.guests,night.state.flags.keys()])
	print("REAL  roll ",roll)
	if trips<6: fail("Only %d trips" % trips)
	print("WALK  %s: %d failures" % ["ok" if fails==0 else "NOT OK",fails])
	town.clear()
	await process_frame
	desk.leave(); desk.there = null; desk = null; night = null
	town.free(); player.free()
	quit(1 if fails else 0)

func _tick() -> void:
	await physics_frame
	if not is_instance_valid(town): return
	desk.tick(1./60.)
	town.frame(1./60.)

func _plan(idle: float) -> Array:
	if night.ringing and desk.receiver!=night.ringing: return ["home"] if town.where else [night.ringing]
	if night.state.list=="": return _roam()
	var step: Array = night._step()
	match step[0] if step else "":
		"ask":
			if not night.state.spoken: return []
			var want: String = step[2].get_slice("|",0)
			return ["go:"+want.trim_prefix("there:")] if want.begins_with("there:") else [want]
		"offer": return ["say:"+night.offered.keys()[0]] if night.offered else []
	return ["enough"] if night.state.list=="door" and "walk_you" in desk.asked and idle>30. else []

func _roam() -> Array:
	if night.state.aboard: return ["go:ride","drive"]
	var open: Array = night._open_calls()
	if open:
		var place: String = open[0]
		if town.where=="" and not night.has(place+"_pinned"): return ["pin:"+night.PLACES[place].area.get_slice("|",0)]
		if "motel" in open and not night.has("bottle_full"): return ["flag:bottle_full"]
		return ["go:ride","drive"]
	if night.has("exchange_done"): return ["walk"]
	if town.where: return ["go:"]
	return ["did:sit"] if night.state.queue else []

func _play(what: String) -> void:
	var rest := what.substr(what.find(":")+1) if ":" in what else ""
	match what.get_slice(":",0):
		"flag": night.flag(rest)
		"go":
			if town.where==rest: return
			if desk.receiver: desk.do("hangup")
			town.land((town.where if town.where else "station")+">"+(rest if rest else "station"))
			night.act("there:"+rest if rest else "home")
			for i in 4: await _tick()
		"home": await _play("go:")
		"job": _job(rest)
		"drive": await _drive()
		"walk": await _walk()
		_: desk.do(what)

## What the place does for the night, and nobody plays here.
func _job(place: String) -> void:
	if place=="kit": night.flag("exchange_key")
	night.clack(6)
	night.flag(place+"_done")
	# Sol gets in on the road, Lyle where Kit's lane ends.
	for who in night.PLACES[place].who:
		if who not in ["sol","lyle"]: night.board(who)

func _drive() -> void:
	var place = town.place
	trips += 1
	if place._came=="yard":
		rungs.append(place.side._ladder.position)
	var want: Array = place.waiting()
	print("TRIP  %d from %s, wanted %s, aboard %s, hints %s, trip number %d" % [trips,place._came,want,place.aboard(),place.hints(),place.trips])
	await _obey(14.)
	if town.where=="ride" and town.place._drowned<0.: await _reload()
	for i in 6:
		if town.where!="ride": return
		await _obey(300.)
		if town.where!="ride": return
		if town.place._drowned>=0.: await _wait(1.)
		if town.place.near in want: break
		if town.place._meeting or _d().halted=="sol":
			for k in 1800:
				await _tick()
				if not town.place._meeting and not desk.speaking() and k>60: break
			print("TRIP  met. Aboard ",town.place.aboard())
			want = town.place.waiting()
	if town.where!="ride": return
	var to: String = town.place.near
	if not to in want: return fail("Trip %d ended near \"%s\", wanted %s" % [trips,to,want])
	town.use("door")
	for i in 400:
		await _tick()
		if town.where!="ride" and not town.travelling: break
	print("TRIP  %d arrived at %s" % [trips,town.where])
	if town.where!=("" if to=="yard" else to): return fail("The door did not lead there")
	if to=="yard": return
	for i in 1200:
		await _tick()
		if not desk.speaking() and not night.busy(): break
	_job(to)
	# Out again, and home with whoever has been found.
	if to=="exchange": return
	await _play("go:ride")
	await _drive()

func _reload() -> void:
	loads += 1
	var bytes: PackedByteArray = desk.save()
	var was: Dictionary = town.dump()
	desk.fetch(bytes)
	night = desk.night
	town.night = night
	if not town.valid(was): fail("The save would be refused")
	if not town.restore(was.duplicate(true)): fail("The place did not come back")
	for i in 6: await _tick()
	if str(town.dump().data)!=str(was.data): fail("Another drive after the load:\n  %s\n  %s" % [was.data,town.dump().data])

func _walk() -> void:
	roll = night.roll()
	await _play("go:poles")
	for x in [80.,55.,30.,5.,-20.,-45.,-70.]:
		await _do("go %.0f,0" % x)
		for i in 900:
			await _tick()
			if i>30 and not desk.speaking() and not night.busy(): break
		if x==5.: await _reload()
	var said: Array = desk.asked.filter(func(id): return id.begins_with("walk_") and id!="walk_here")
	if said!=roll: fail("He read %s and not %s" % [said,roll])
	if night.offered: night.act("say:"+night.offered.keys()[0])
	print("REAL  after the last pole: list %s, offered %s" % [night.state.list,night.offered.keys()])
