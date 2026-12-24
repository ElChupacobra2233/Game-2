extends RefCounted
## How a player gets Alice out, one stretch at a time, for tools/town/host/bot.gd.
## The first answer on the screen is the right one in this house.

var _listened := false		# at the telephone in the kitchen

func solve(place, night) -> Array:
	if not night.has("house_called") or night.has("house_done"): return []
	var did: Dictionary = place.did
	var up := "go -2.41,%.2f,-1.4" % place.UPPER
	var kitchen := "go .3,%.2f,-4.9" % place.FLOOR
	if night.busy(): return ["wait quiet"]
	if not did.get("screen",false):
		return ["go 1.2,-8.8","use screen","wait .8","go .92,%.2f,-6.9" % place.FLOOR,"wait 3"]
	if not did.get("platter",false): return ["wait .5"]
	if not _listened and not did.get("knob",false):
		_listened = true
		return ["go -1.0,%.2f,-6.15" % place.FLOOR,"use extension","wait quiet","wait 1.5","wait quiet"]
	if not did.get("knob",false) or not did.get("prove",false): return [up,"use knob","wait .5"]
	if not did.get("half",false) and place._knows(): return _with_the_knife(place,kitchen,up)
	if not did.get("half",false): return [kitchen,"use chart","use white","use cutter",up,"use gap","wait quiet"]
	if not did.get("curtain",false): return ["go .3,%.2f,-1.5" % place.FLOOR,"use curtain","wait 2"]
	if not did.get("told",false): return [up,"use knob","wait .5"]
	if not did.get("open",false): return ["wait 1"]
	return ["go -.2,%.2f,-2.4" % place.FLOOR,"wait 2"]

## One stretch at a time: whatever is missing next. She carries it upstairs, which is the
## longer way. With HWH_WAYS=board it stays on the breadboard.
func _with_the_knife(place, kitchen: String, up: String) -> Array:
	var stays := "board" in OS.get_environment("HWH_WAYS")
	if place.pill=="half":
		if place.knife!="hand": return [up,"use gap","wait quiet"]
		if stays: return [kitchen,"use board","wait .5"]
		return [up,"wait .5","wait quiet","use gap","wait 1.8"]
	if place.knife=="hand": return [kitchen,"use white","use board","wait 1.3"]
	if place.knife=="landing": return [up,"use knife","wait .8"]
	if place.knife=="board": return [kitchen,"use knife","wait .8"]
	return [kitchen,"use chart","go .42,%.2f,-6.22" % place.FLOOR]+([] if place.did.get("drawer",false) else ["use drawer","wait 2"])+["use knife","wait .8"]

## One mistake: the yellow pill, though the chart says that it is for mornings.
func wrong(place, night) -> Array:
	if night.busy(): return ["wait quiet"]+wrong_(place)
	return wrong_(place)

func wrong_(place) -> Array:
	var up := "go -2.41,%.2f,-1.4" % place.UPPER
	var out := []
	if not place.did.get("screen",false): out += ["go 1.2,-8.8","use screen","wait .8","go .92,%.2f,-6.9" % place.FLOOR,"wait 4"]
	if not place.did.get("prove",false): out += [up,"use knob","wait quiet","say county","wait quiet"]
	return out+["go .3,%.2f,-4.9" % place.FLOOR,"use yellow",up,"use gap","wait quiet"]
