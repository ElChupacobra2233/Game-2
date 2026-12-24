extends RefCounted
## What a player does next in the cells, for the test of the whole night
## (tools/town/host/bot.gd). One stretch at a time; [] when nothing is left here.

# With the height in the middle: go keeps the old one, and the cells lie lower.
const IN := ["go 1.45,0.01,-1.3","go 1.4,0.01,-2.6","go 1.1,0.01,-4.3"]
const DOWN := ["go -1.4,0.01,-4.6","go -1.4,-0.95,-7.9"]
const UP := ["go -1.4,-0.95,-7.9","go -1.4,0.01,-4.6","go 1.1,0.01,-4.3","go 1.4,0.01,-2.6"]

func solve(place, night) -> Array:
	var s: Dictionary = place.s
	var feet: Vector3 = place.here()
	if not place.called(): return []
	if place.over():
		if feet.z>7.: return []
		return ["wait quiet","go 1.45,0.01,-.6","use front","wait 1.4","go 1.45,-0.15,2.2","go 1.3,-0.15,7.3"]
	if s.out: return UP+["wait quiet","go 1.45,0.01,-1.6","use cable","wait 5"]
	if s.turned: return ["wait 2","wait quiet"]
	if not s.gate:
		if s.key!="blank": return IN+["go .75,0.01,-4.4","use key_blank","wait 1"]
		return ["go -1.2,0.01,-4.5","use gate","wait 5"]
	if not "lock" in s.said: return DOWN+["go -1.4,-0.95,-10.6","use cell_two","wait 1","wait quiet"]
	match int(s.iron):
		0:
			if not "release" in s.said: return ["go -1.4,-0.95,-13.6","use release","wait 1","wait quiet"]
			return UP+["go 1.4,0.01,.1","use iron","wait 2"]
		1: return IN+DOWN+["go -1.4,-0.95,-13.6","use release","wait 1"]
	return ["go -1.4,-0.95,-13.6","use release","wait 11","wait quiet"]

## One mistake: a key that does not fit, or the lock that Dell has called bent.
func wrong(place, _night) -> Array:
	var s: Dictionary = place.s
	if not s.gate:
		# Each wrong key costs once, and nothing while Kit still says what the last one has cost.
		for key in ["cells","front","boiler"]:
			if not "no_"+key in s.said: return IN+["go .75,0.01,-4.4","use key_"+key,"go -1.2,0.01,-4.5","use gate","wait 1","wait quiet"]
	return DOWN+["go -1.4,-0.95,-10.6","use cell_two","wait 1","wait quiet","use cell_two"]

## Up to her death, the whole way in one: all that is right, up the steps, and down
## again twice, though the river stands on them.
func deadly(_place, _night) -> Array:
	return IN+["go .75,0.01,-4.4","use key_blank","wait 1","go -1.2,0.01,-4.5","use gate","wait 5"]+DOWN \
		+["go -1.4,-0.95,-10.6","use cell_two","wait 1","wait quiet","go -1.4,-0.95,-13.6","use release","wait 1","wait quiet"]+UP \
		+["go 1.4,0.01,.1","use iron","wait 2"]+IN+DOWN+["go -1.4,-0.95,-13.6","use release","wait 1","use release","wait 11","wait quiet"] \
		+["go -1.4,-0.95,-7.9","go -1.4,0.01,-4.6","wait 5","wait quiet","go -1.4,-0.95,-7.6","wait 3","go -1.4,-0.95,-7.6","wait 1"]
