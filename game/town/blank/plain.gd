extends "res://town/blank/stand_in.gd"
## Every place of the night as a gray room, with one box for each thing that the
## story waits for. It stands in for a place until that is built, and it is what
## the test of the whole night walks through: that test must not have to know how
## a real place is solved (town.plain_places). Beside the steps stand two iron boxes: a
## mistake, and something that kills her.

const PLACES := {
	"yard":{"ways":{"yard>station":"Back to the station","yard>ride":"The truck"},
		"things":{"box_lift":"Call box","window_seen":"Your window","truck_key":"Coin return","pipe":"Loose pipe",
			"bottle_full":"Full bottle","south_door":"South door"}},
	"ride":{"ways":{"ride>station":"The station","ride>school":"The school","ride>house":"West Bench","ride>motel":"Fire 2",
			"ride>cells":"The sheriff","ride>kit":"Kit's lane","ride>exchange":"The old exchange"}},
	"poles":{"ways":{"poles>yard":"The station"}},
	"school":{"ways":{"school>ride":"To the truck"},"steps":6,"who":["owen"],"dies":"shock"},
	"house":{"ways":{"house>ride":"To the truck"},"steps":6,"who":["alice"]},
	"motel":{"ways":{"motel>ride":"To the truck"},"steps":6,"who":["ora"],"dies":"fall"},
	"cells":{"ways":{"cells>ride":"To the truck"},"steps":6,"who":["dell"],"dies":"water"},
	"kit":{"ways":{"kit>ride":"To the truck"},"steps":6,"who":["lyle"],"dies":"water"},
	"exchange":{"ways":{"exchange>poles":"Along the poles"},"steps":6,"who":[]},
}

func _about() -> Dictionary: return PLACES.get(id,{"ways":{id+">station":"Back to the station"}})

func ways_out() -> Dictionary: return _about().ways

func others() -> Dictionary:
	if not _about().has("steps"): return {}
	return {"wrong":"A mistake","deadly":"Something deadly"} if _about().has("dies") else {"wrong":"A mistake"}

func tasks() -> Array:
	var about := _about()
	var steps := []
	for i in about.get("steps",0): steps.append({"id":"box_%d" % (i+1),"name":"Gray box %d" % (i+1),"goal":"Use gray box %d." % (i+1)})
	for thing in about.get("things",{}): steps.append({"id":thing,"name":about.things[thing]})
	if steps.is_empty(): return []
	return [{"called":"" if about.has("things") else id+"_called","done":id+"_done","steps":steps}]

func use(what: String) -> bool:
	var about := _about()
	if about.get("things",{}).has(what):
		if what=="bottle_full": night.flag("bottle_full")
		night.tell(what)
		return true
	if others().has(what):
		if _step().is_empty(): return true
		if what=="wrong": night.slip()
		else: night.die(about.dies)
		return true
	if not _boxes.has(what): return false
	var step := _step()
	if step.is_empty() or step.id!=what: return true
	night.flag(_mark(what))
	night.clack(1)
	if step.id==_task().steps.back().id:
		for who in about.who: night.board(who)
		night.flag(id+"_done")
	_light()
	return true

func goal() -> String: return "" if _about().has("things") else _step().get("goal","")

## What a player does here now, for the test of the whole night (tools/town/host/bot.gd).
func solve() -> Array:
	var step := {} if _about().has("things") else _step()
	return ["use "+step.id] if step else []
