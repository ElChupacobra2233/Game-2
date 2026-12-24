extends RefCounted
## What a player does next in the school. For tools/town/host/bot.gd, which asks again
## until nothing is left. Only from what the place itself knows, so that it also goes
## on after a load.

const FLOOR := -.535
const NURSERY := -.165

func solve(place, _night) -> Array:
	if place.done: return []	# The bot takes the truck by itself.
	if place.carried: return ["go 9,%s,0" % FLOOR,"wait 1","wait quiet","go 14,.005,0","wait .5","go 18,.005,0","wait 1","wait quiet","wait .5"]
	if place.opened: return ["go -14.2,%s,11.7" % NURSERY,"use owen","wait 2.6"]
	if place.live: return ["go 15.25,.005,-1.9","use switch"]
	if not place.rolled: return ["go 8.6,%s,0" % FLOOR,"wait 1","wait quiet"]
	if place.passed: return ["wait quiet","wait 1"]
	match place.talk:
		0: return ["go -14.2,%s,11.7" % NURSERY,"use door_3","wait .5","wait quiet"]
		1: return ["wait quiet","go -14.2,%s,11.7" % NURSERY,"wait .3","say dispatch","wait .5","wait quiet"]
	if not place.card: return ["wait quiet","go -9.5,%s,10.4" % NURSERY,"use card"]
	return ["go -14.2,%s,11.7" % NURSERY,"use door_3","wait .5","wait quiet","wait 2"]

## One mistake: hammering at his door once he has asked for the name. The first time he only
## asks again, the second time Kit says where the name is. The live water is a warning and then her death, it costs no minute.
func wrong(place, _night) -> Array:
	var out := []
	if place.live: out += ["go 15.25,.005,-1.9","use switch","wait .5"]
	if not place.rolled: out += ["go 8.6,%s,0" % FLOOR,"wait 1","wait quiet"]
	out += ["wait quiet","go -14.2,%s,11.7" % NURSERY]
	if place.talk==0: out += ["use door_3","wait .5","wait quiet"]
	if place.talk<2: out += ["say dispatch","wait .5","wait quiet","wait .5","wait quiet"]
	for i in 2-mini(place.pressed,2): out += ["use door_3","wait .5","wait quiet"]
	return out+["use door_3","wait .5"]

## The live water twice. Only as long as the power is on.
func deadly(place, night) -> Array:
	if not place.live: return []
	return _wade() if night.has("shocked") else _wade()+["wait quiet","wait 7.2"]+_wade()

func _wade() -> Array: return ["go 14.2,.005,0","wait .5","go 13.03,.005,0","wait .6"]
