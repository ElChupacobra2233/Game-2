extends "../walk.gd"
## walk.gd with a foot on the pedal. More commands:
##	to STOP [M]    drive there the shortest open way and stop. M: stop M metres before
##	drive S [DEG]  hold W for S seconds, looking DEG to the left
##	back S         hold S
##	turn           stop, look back, turn round in the road, look ahead
##	past ROAD M    drive until the truck is M metres along ROAD, then stop
##	wet ROAD       drive down the closed ROAD, hold W: the truck must stand before the water
##	where          print it
##	eyes DEG [DEG] look so far to the left and up, from the seat
##	board WHO      somebody is in the truck

func _do(command: String) -> void:
	var word := command.get_slice(" ",0)
	var rest := command.substr(word.length()).strip_edges()
	match word:
		"to": await _to(rest.get_slice(" ",0),rest.get_slice(" ",1).to_float() if " " in rest else 0.)
		"past": await _past(rest.get_slice(" ",0),rest.get_slice(" ",1).to_float())
		"drive":
			await _hold(player.keys.forward,rest.get_slice(" ",0).to_float(),deg_to_rad(rest.get_slice(" ",1).to_float()) if " " in rest else 0.)
		"back": await _hold(player.keys.backward,rest.to_float(),0.)
		"turn": await _turn()
		"wet": await _wet(rest)
		"where": pass
		"eyes":
			player.face(deg_to_rad(rest.get_slice(" ",0).to_float()),deg_to_rad(rest.get_slice(" ",1).to_float()) if " " in rest else 0.)
			await _wait(.1)
			return
		"board": night.board(rest); town.place._seats()
		_:
			await super(command)
			return
	print("      %-14s %s %s %.0f m, %.1f m/s, near \"%s\", aboard %s" % [command,_d().road,"out" if _d().way>0 else "back",_d().where(),_d().speed,town.place.near,town.place.aboard()])

func _d(): return town.place.drive

func _story() -> RefCounted: return Night.new()

class Night extends Stub:
	func board(who: String) -> void:
		if not state.has("aboard"): state.aboard = []
		state.aboard.append(who)
		print("BOARD ",who)

func _hold(key: Key, seconds: float, look: float) -> void:
	player.face(look,-.04)
	_key(key,true)
	await _wait(seconds)
	_key(key,false)

func _halt() -> void:
	_key(player.keys.forward,false)
	for i in 600:
		if absf(_d().speed)<.02: break
		await _tick()
	player.face(0.,-.04)

func _turn() -> void:
	await _halt()
	var way: int = _d().way
	_key(player.keys.forward,true)
	for i in 1800:
		player.face(2.7 if _d().turning==0 else 0.,-.04)
		await _tick()
		if _d().way!=way: break
	if _d().way==way: fail("It does not turn round")
	await _halt()

## Roads from here to there that no water stands on. [] when there are none.
func _route(from: String, to: String) -> Array:
	var reach := {from:[]}
	var open := [from]
	while open:
		open.sort_custom(func(a,b) -> bool: return _sum(reach[a])<_sum(reach[b]))
		var at: String = open.pop_front()
		if at==to: return reach[at]
		for link in _d().links[at]:
			if _d().closed.has(link[0]) and link[0]!="lane": continue
			var r: Dictionary = _d().roads[link[0]]
			var next: String = r.to if link[1]>0 else r.from
			if not reach.has(next) or _sum(reach[next])>_sum(reach[at])+_d().length(link[0]):
				reach[next] = reach[at]+[link[0]]
				open.append(next)
	return []

func _go_on(done: Callable, aim: Callable, limit := 400.) -> bool:
	var t := 0.
	_key(player.keys.forward,true)
	while t<limit:
		if done.call(): break
		var look := 0.
		var wanted: String = aim.call()
		if wanted and not _d().corner:
			for l in [0.,.8,-.8,1.6,-1.6]:
				var n: Array = _d().choose(l,0.)
				if n and n[0]==wanted: look = l; break
		player.face(look,-.04)
		await _tick()
		t += 1./60.
	await _halt()
	return t<limit

func _to(stop: String, before: float) -> void:
	var place = town.place
	var goal: Array = place.STOPS[stop]
	var node: String = _d().roads[goal[0]].to
	var started: float = _d().odometer
	# Ahead or behind: whichever is shorter, and turn if it lies behind.
	var ahead := _length(_route(_d().goal_node(),node))
	var back := _behind()
	if _d().goal_node()!=node and (back==node or _whole(_route(back,node))+20.<ahead): await _turn()
	var spot: Vector3 = place.spot(stop)
	var least := [INF]
	var ok: bool = await _go_on(func() -> bool:
		var far: float = spot.distance_to(_d().at)
		var brake: float = _d().speed*_d().speed/8.4
		return far<before+maxf(4.,brake+2.)
	,func() -> String:
		var route := _route(_d().goal_node(),node)
		return route[0] if route else "")
	if not ok: fail("Never got to "+stop)
	elif before==0. and place.near!=stop: fail("Stopped at %s and cannot get out there" % stop)
	print("WALK  %s after %.0f m" % [stop,_d().odometer-started])

## A way that begins with going back over the road below the wheels is none.
func _length(route: Array) -> float: return 9999. if route.is_empty() or route[0]==_d().road else _sum(route)

func _whole(route: Array) -> float: return _sum(route) if route else 9999.

func _sum(route: Array) -> float:
	var sum := 0.
	for id in route: sum += _d().length(id)
	return sum

func _behind() -> String: return _d().roads[_d().road].from if _d().way>0 else _d().roads[_d().road].to

func _past(road: String, metres: float) -> void:
	var end := String(_d().roads[road].from)
	var other := String(_d().roads[road].to)
	if _d().road!=road and not _d().goal_node() in [end,other]:
		if _behind() in [end,other] or minf(_whole(_route(_behind(),end)),_whole(_route(_behind(),other)))+20.<minf(_length(_route(_d().goal_node(),end)),_length(_route(_d().goal_node(),other))): await _turn()
	if _d().road==road and (metres-_d().where())*_d().way<0.: await _turn()
	if not await _go_on(func() -> bool: return _d().road==road and not _d().corner and absf(_d().where()-metres)<3.+_d().speed*_d().speed/8.4
	,func() -> String:
		var a := _route(_d().goal_node(),end)
		var b := _route(_d().goal_node(),_d().roads[road].to)
		if _d().goal_node() in [end,_d().roads[road].to]: return road
		return a[0] if _length(a)<=_length(b) else b[0]): fail("Never got to %s %.0f" % [road,metres])

func _wet(road: String) -> void:
	if not _d().closed.has(road):
		fail(road+" is not closed")
		return
	var water: float = _d().closed[road]
	await _past(road,water-25.)
	await _hold(player.keys.forward,12.,0.)
	await _halt()
	var short: float = water-_d().where()
	if _d().road!=road or short<0. or short>25.: fail("Water on %s at %.0f, the truck stands at %.0f on %s" % [road,water,_d().where(),_d().road])
	else: print("WALK  %s: stands %.1f m before the water" % [road,short])
