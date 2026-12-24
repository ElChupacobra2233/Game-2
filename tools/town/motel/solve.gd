extends RefCounted
## What the bot of the whole night does next in the real motel (tools/town/host/bot.gd, doing()).
## One piece at a time, from what is so just now: it may come back, load, or arrive in the middle.

func solve(place: Node, _night: Object) -> Array:
	var now: String = place.call("_now")
	match now:
		"": return []
		"look": return ["wait quiet","go 0,4.7","press F","wait .5"]	# The light needs a hand, so the bottle goes down.
		"plank": return ["wait quiet","go -.1,4.7","use plank"]
		"lay": return ["go 0,-2.05","use gap","wait .5"]
		"bottle": return ["use bottle","wait .6"]
		"key","turn": return ["go 1.86,-33.1","use key9"]
		"door": return ["go 6.6,-33.2","use door6","wait 1.6"]
		"bring":
			if not place._s.open: return ["go 6.6,-33.2","use door6","wait 1.6"]
			return ["go 6.6,-35.5","wait quiet","go 7.2,-36.3","use set6"]
		"old_valve","collar","new_valve": return ["go 7.2,-36.3","use "+now,"wait .5"]
		"wait": return ["go 6.1,-36.6","wait 1"]
		"rings": return ["go 6.1,-36.6","use phone6","wait quiet"]
		"asks": return ["wait quiet","wait .3","say six_a","wait .3"]
		"answer": return ["wait quiet","wait .5"]
		"coming":
			# Nobody comes while the door stands open. The rain shuts it only behind her back.
			if place._s.open: return ["go 6.6,-35.2","use door6","go 6.1,-36.6"]
			return ["go 6.1,-36.6","look phone6","wait 1"]
		"stands": return ["go 6.6,-36.4","look door6","wait .2"]
		"gone": return ["wait quiet","go 6.6,-36.4","look phone6","wait 2.5"]
		"along": return ["wait quiet","go 6.6,-31.5","wait .3","go 3,-26","wait .3","go 0,-20.5","wait .3","go 0,-17.5","wait .3"]
		"back": return ["wait quiet","go 0,-8","wait .3","go 0,0","wait .3","go 0,10","wait .3","go 0,20.5","wait .5"]
	return []

## One mistake. Where she is just now decides which one lies at hand.
func wrong(place: Node, night: Object) -> Array:
	var now: String = place.call("_now")
	# The last one with the bottle in her arms: it has to roll away from her.
	if now=="bottle" and night.has_method("slips") and night.slips("motel")>=2:
		return ["go 3,-26","go 0,-20.5","go 0,-2.05","use bottle","wait .5","go 0,-20.5","go 1.86,-33.1","use key3","use bottle","wait .3","go 6.6,-33.2","use door6"]
	if now in ["key","turn"]: return ["go 1.86,-33.1","use key3","go 6.6,-33.2","use door6"]
	# The room asks for the old valve first. She opens the new one.
	if now=="old_valve": return ["go 7.2,-36.3","use new_valve"]
	# Not there yet: on, until one of the two is possible.
	var lines: Array = solve(place,night)
	if now in ["look","plank","lay","bottle"]:
		lines = []
		if now=="look": lines.append_array(["wait quiet","go 0,4.7","press F","wait .5"])
		if now in ["look","plank"]: lines.append_array(["go -.1,4.7","use plank"])
		if now!="bottle": lines.append_array(["go 0,-2.05","use gap","wait .5"])
		lines.append_array(["go 1.86,-33.1","use key3","go 6.6,-33.2","use door6"])
	return lines

## Across the walkway with the bottle and without a light, twice.
func deadly(_place: Node, _night: Object) -> Array:
	return ["wait quiet","go 0,-2.4","look gap","press W","wait .3","wait quiet","go 0,1","wait .5","go 0,-2.4","press W","wait .3"]
