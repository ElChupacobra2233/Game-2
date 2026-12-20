extends SceneTree
## Fast rules test. From game/ use godot --headless -s ../tools/qa/known_route.gd
## For phone controls, voice and bell timing use the full foreknowledge.gd run.
const F := preload("res://tests/campaign_fixture.gd")

class Desk extends "res://campaign/campaign.gd":
	var pickups := 0
	var replays: Array[String] = []
	var last_command := -1.

	func act(id: String) -> void:
		if id == "red": pickups += 1
		if id.get_slice(":",0) in ["replay","earlier"]: replays.append(id)
		last_command = time
		super.act(id)

# There is no red pickup before each response. Only the forecast at
# DISPATCH needs to be played, for the answering knock three seconds later.
const ORDERS := {
	"tower":["patch:5:3"], "badge":["dial:0037","hangup","read"],
	"register":["inquest"], "self":["replay:self","heard:self_0","readback"],
	"warning":["patch:1:3","on"], "last":[]
}

var desk := Desk.new()
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(desk._clock(desk.time,true)+"  "+label)

func _initialize() -> void:
	F.until(desk,desk.BUS)
	F.acts(desk,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
	F.until(desk,desk.MEDIC)
	F.acts(desk,["radio:154.3","fire_run"])
	F.until(desk,desk.RELAY)
	F.acts(desk,["photo","approach:orchard","radio:155.7","relay_police"])
	for id in desk.book:
		F.until(desk,desk.book[id].at)
		check(id in desk.state.active and id not in desk.state.read, "Unread forecast "+id)
		if id == "self":
			check(desk.options("crt").has("replay:self"), "Dispatch recording available")
		for order in ORDERS.get(id,F.BEST[id]):
			check(F.command(desk,id,order), "Available order "+id+" / "+order)
		check(desk._solved(id), "Incident covered "+id)
	F.until(desk,desk.FINISH)
	var state := desk.state
	for result in [state.bus_result,state.medic_result,state.relay_result]:
		check(result == "saved", "Opening rescue")
	for id in desk.book:
		check(state.results.get(id) == "saved", "Stamped response "+id)
	check(state.records.size() == 29 and state.results.size() == 26, "All incidents stamped")
	check(desk.pickups == 0 and desk.replays == ["replay:self"] and state.read.keys() == ["self"],
		"Only the dispatch tape")
	check(desk.last_command < desk.book.last.at, "No action on the final ring")
	check(state.casualties == 0 and desk.ending_id == "long_book", "Advance preparation holds")
	print("Known route  ",JSON.stringify({
		"checks":checks, "failures":failures, "pickups":desk.pickups, "forecast_replays":desk.replays,
		"incidents":state.records.size(), "casualties":state.casualties, "ending":desk.ending_id,
		"last_action":desk._clock(desk.last_command,true)
	}))
	quit(int(failures > 0))
