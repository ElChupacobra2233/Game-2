extends RefCounted
## Walks home for tools/town/host/bot.gd: pole after pole, waits for each name, answers.
func solve(place, _night) -> Array:
	var roll: Array = place.names()
	if place._over<roll.size():
		var at: Vector3 = place.road.beside(place._along(place.MOST-roll.size()+place._over)-1.5,0.)
		return ["go %.2f,%.2f,%.2f" % [at.x,at.y+.05,at.z],"wait .3","wait quiet"]
	if not place._told: return ["say here","wait quiet"]
	return []
