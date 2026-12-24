extends "shots.gd"
## Photographs what is seen when something goes wrong: a mistake, the third mistake, her own
## death, the way back, and the night that is lost. Out of the saves that bot.gd has
## kept in gray rooms.
##
##	HWH_PLAIN_PLACES=1 KEEPS=1 UNTIL=home DATA=wrong run.sh bot.gd
##	SHOW=1 HWH_PLAIN_PLACES=1 DATA=wrong KEEP=1 PICTURES=/some/folder run.sh wrong.gd 1500
##	ONLY=pin,death,ninth,night	some of the four
var only := OS.get_environment("ONLY").split(",",false)
func part(what: String) -> bool: return only.is_empty() or what in only
func there(goal: String):
	for each in JSON.parse_string(FileAccess.get_file_as_string("user://steps.json")):
		if each.goal!=goal: continue
		g._load_slot(each.slot,"town")
		break
	night = g.shift
	await seconds(1.)
	await still()
func still():
	for i in 200:
		if not g.dialogue.busy() and not night.busy() and not night.jumping(): return
		g.dialogue.skip()
		await seconds(.1)
## As soon as this is on the screen.
func when(so: Callable, most := 40.) -> bool:
	for i in ceili(most*10.):
		if so.call(): return true
		await seconds(.1)
	fail("it never comes to that")
	return false
func says(words: String) -> Callable: return func(): return words in g.hud.speech.text
func dies(how: String):
	night.die(how)
	await seconds(1.)
func run():
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.ui_ready: await process_frame
	await seconds(1.)
	if part("pin"): await _pins()
	if part("death"): await _death()
	if part("ninth"): await _ninth()
	if part("night"): await _night()
	g._shut()
	await create_timer(1.).timeout
## Three wrong pins. The third one he puts in himself.
func _pins():
	await there("Put a pin in the school, Bellwether Elementary.")
	await use("map")
	await seconds(1.5)
	for area in ["Kit","Bench","Quarry"]:
		var from: int = g.items.markers.size()
		g._pin(g.documents.TOWN_SPOTS[area])
		await seconds(1.2)
		await picture("wrong_pin_"+area)
		await still()
		print("        %s: %d pins more, last in %s, '%s', slips %s, clock %s" % [area,g.items.markers.size()-from,g.host.pins().back(),g.host.goal().replace("\n"," / "),night.state.slips,g.clock_text()])
	await seconds(1.)
	await picture("he_has_moved_it")
	if not night.has("school_pinned"): fail("nobody has put the pin in")
func _death():
	await there("Use gray box 1.")
	aim(find(g.town.place.solve()[0].trim_prefix("use ")).global_position)
	await seconds(.5)
	await picture("before")
	await use("wrong")
	await when(says("minute"))
	await seconds(1.)
	await picture("one_mistake")
	await still()
	await seconds(1.)
	await picture("one_mistake_later")
	await dies("fall")
	await picture("she_dies")
	await when(says("[Rain"))
	await picture("she_hears_it")
	await when(says("Where's"))
	await picture("and_herself")
	await still()
	await when(func(): return g.town.shade<.55)
	await picture("the_desk_comes_back")
	await when(func(): return g.town.shade<=0.)
	await picture("at_the_desk")
	print("        receiver '%s', list %s:%s, deaths %d" % [g.items.receiver,g.shift.state.list,g.shift.state.step,g.shift.state.deaths])
	night = g.shift
	await still()
	await seconds(2.)
	await still()
	await when(func(): return g.shift.state.list=="")
	await picture("nothing_has_happened_yet")
## The third mistake.
func _ninth():
	await there("Use gray box 1.")
	aim(find(g.town.place.solve()[0].trim_prefix("use ")).global_position)
	for i in 3:
		await use("wrong")
		if i==2: break
		await seconds(1.5)
		await still()
		await seconds(1.)
		await picture("goal_after_mistake_%d" % (i+1))
	await when(func(): return g.shift.state.list=="ninth")
	await when(says("cracks"))
	await picture("the_ninth_minute")
	await when(says("ninth"))
	await picture("he_has_got_him")
	await still()
	await when(func(): return g.shift.state.list=="")
	await picture("nobody_there")
## The third death.
func _night():
	await there("Use gray box 1.")
	night.state.deaths = 2
	await dies("water")
	night = g.shift
	await when(says("[A red"))
	await picture("it_rings_far_away")
	await when(func(): return not night.offered.is_empty())
	await seconds(1.)
	await picture("say_something")
	await key(KEY_2)
	await when(says("It's me"))
	await picture("it_is_me")
	await when(says("I've got you"))
	await picture("he_has_got_you")
	await when(func(): return g.menu.active=="part")
	await seconds(1.)
	await picture("somebody_hung_up")
	await press(KEY_ESCAPE)
	await seconds(.5)
	await picture("title_after_it")
