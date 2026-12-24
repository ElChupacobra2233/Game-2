extends RefCounted
## The way through Kit's house for the test of the whole night (tools/town/host/bot.gd).
## Gives what a player does next, from the state of the night and not from a counter.

func solve(place, night) -> Array:
	if not night.has("kit_called") or "lyle" in night.state.aboard or "lyle" in night.state.guests: return []
	if night.busy(): return ["wait quiet"]
	if night.offered.has("kit_sit"): return ["say kit_sit"]
	var feet: Vector3 = place.here()
	if night.has("kit_done"):
		# He stands before the headlight. Nobody gets nearer than five metres.
		return ["go -.3,0,20","wait .5","wait quiet","go -.3,0,24.2","wait 3"]
	if not night.has("kit_car"): return ["go .3,-.93,-6.2","look car","wait .3"]
	if not night.has("kit_gate"): return ["go -1.5,0,1","use gate","wait 1.7"]
	if not night.has("kit_pot"): return ["go -7.35,.36,-.4","use pot_3","wait .5"]
	if not night.has("kit_key"): return ["go -7.35,.36,-.4","use house_key"]
	if not night.has("kit_door"): return ["go -7.35,.36,.95","use kitchen_door","wait 2"]
	if not night.has("kit_stove"): return ["go -9.35,.4,-.5","use stove","wait 1.8"]
	if not night.has("kit_pad") or place._holds: return ["go -10.4,.4,-.25","use pad","wait 1"]
	if not night.has("kit_cup"): return ["go -10.4,.4,-.25","use cup","wait 2.8"]
	if not night.has("kit_exchange_key"): return ["go -10.4,.4,-.25","use exchange_key"]
	if not night.has("kit_answered"): return ["go -9.6,.4,.7","use wall_phone","wait .3"]
	if feet.x<-3.6: return ["go -7.3,.36,.95","wait .3","go -3.2,0,.95","wait .5"]
	return ["wait .5"]

## One mistake: a wrong pot while the key is not found, later the burner without a pilot.
func wrong(_place, night) -> Array:
	if not night.has("kit_key"):
		for i in [1,2,4,5]:
			if not night.has("kit_wrong_pot_%d" % i): return ["go -7.35,.36,%.2f" % [-1.8,-1.33,-.86,-.39,.08][i-1],"use pot_%d" % i,"wait .5"]
	return ["go -9.6,.4,-.45","use burner_left","wait 10"]

## Twice past the broken rail.
func deadly(_place, _night) -> Array:
	return ["go 1.,-.93,-6.6","wait .5","go 1.,-1.7,-7.95","wait 4","go 1.,-.93,-6.6","go 1.,-1.7,-7.95","wait 1"]
