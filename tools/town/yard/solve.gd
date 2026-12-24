extends RefCounted
## What a player does next in the real yard: for the players in tools/town/host (bot.gd, wrong.gd,
## monkey.gd). [] when nothing is left to do here but to leave.

func solve(place, night) -> Array:
	var wants: String = night.waits_for()
	if "place:box_lift" in wants: return _into_the_box(place)+["use receiver"]
	if "place:window_seen" in wants: return _into_the_box(place)+["look %.2f,%.2f,%.2f" % [place.HATCH.x,place.HATCH.y,place.HATCH.z]]
	if "place:truck_key" in wants: return _into_the_box(place)+["use coin"]
	if "place:pipe" in wants: return ["use downspout"]
	if "place:south_door" in wants: return ["use yard>station"]
	if "motel" in night._open_calls() and not night.state.aboard and not night.has("bottle_full"): return _the_bottle(place)
	if place._with=="down": return ["use bottle_down"]
	return []

func _into_the_box(place) -> Array:
	var lines := ["go -5.9,-.6,1.3","use booth_door","wait .8"] if place._door_to<.5 else []
	return lines+["go -7.5,-.21,1.22"]

## A knock on the one that does not ring, and once more to take it.
func _the_bottle(place) -> Array:
	var lines := ["go -3.66,-.3,10.3","use shed_door","wait .9"] if place._shed_to<.5 else []
	return lines+["go -3.9,-.24,13.","use bottle_%d" % place.FULL,"wait .8","use bottle_%d" % place.FULL]
