extends "../walk.gd"
## walk.gd with a foot on the pedal. More commands:
##	to STOP [M]    drive there the shortest open way and stop. M: stop M metres before
##	drive S [DEG]  hold W for S seconds, looking DEG to the left
##	back S         hold S
##	turn           stop, look back, turn round in the road, look ahead
##	past ROAD M    drive until the truck is M metres along ROAD, then stop
##	wet ROAD       drive down the closed ROAD, hold W: the truck must stand before the water
##	where          print it
##	hide NAME      out of sight with all things of that name (* is allowed), to find what a thing is
##	trip N         put the ladder where the trip of that number finds it
##	obey [S]       do what the hints say and nothing else, until she stops at
##	               somebody's by herself or is home. S: no longer than that
##	hold S         hold W, look straight ahead, never let go. Ends where she stops
##	nothing TEXT   the goal must not have this in it any more
##	told TEXT      the next hint must be this one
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
		"hide": for it in town.place.find_children(rest,"Node3D",true,false): it.visible = false
		"trip": town.place.side.ladder(rest.to_int()); town.place.side.chair(rest.to_int())
		"obey": await _obey(rest.to_float() if rest else 400.)
		"hold":
			player.face(0.,-.04)
			_key(player.keys.forward,true)
			for i in int(rest.to_float()*60.):
				await _tick()
				if _d().halted: break
			_key(player.keys.forward,false)
			await _wait(1.)
		"nothing":
			if rest in town.goal().to_lower(): fail("The goal still is \"%s\"" % town.goal())
			return
		"told":
			var got: Array = town.place.hints()
			if not rest in got: fail("The hints are %s, not %s" % [got,rest])
			return
		"tune":	# tune water open .3: one number of every finish on that shader
			var bits := rest.split(" ",false)
			for it: MeshInstance3D in town.find_children("*","MeshInstance3D",true,false):
				var m = it.material_override
				if m is ShaderMaterial and m.shader.resource_path.get_file().get_basename()==bits[0]: m.set_shader_parameter(bits[1],bits[2].to_float())
			return
		"haze":
			var v := rest.split_floats(" ")
			town.place.air.haze(v[0],v[1],v[2],v[3])
			return
		"park":	# park X,Y,Z DEGREES: the truck as it stands before a place, to look at
			var v := rest.replace(","," ").split_floats(" ")
			preload("res://town/people/people.gd").truck(town.place,Vector3(v[0],v[1],v[2]),deg_to_rad(v[3]),{"solid":false})
			await _wait(.2)
			return
		"eyes":
			player.face(deg_to_rad(rest.get_slice(" ",0).to_float()),deg_to_rad(rest.get_slice(" ",1).to_float()) if " " in rest else 0.)
			await _wait(.1)
			return
		"board": night.board(rest); town.place._seats(); town.place._stops()
		_:
			await super(command)
			return
	if town.where!="ride":
		print("      %-14s in the %s" % [command,town.where if town.where else "station"])
		return
	print("      %-14s %s %s %.0f m, %.1f m/s, near \"%s\", aboard %s" % [command,_d().road,"out" if _d().way>0 else "back",_d().where(),_d().speed,town.place.near,town.place.aboard()])

func _d(): return town.place.drive

func _story() -> RefCounted: return Night.new()

class Night extends Stub:
	func full() -> bool: return not state.get("aboard",[]).is_empty() or has("lost")
	func board(who: String) -> void:
		if not state.has("aboard"): state.aboard = []
		state.aboard.append(who)
		print("BOARD ",who)

func _hold(key: Key, seconds: float, look: float) -> void:
	player.face(look,-.04)
	_key(key,true)
	await _wait(seconds)
	_key(key,false)

const LOOK := {"way_left":1.2,"way_right":-1.2,"way_on":0.,"way_back":2.7,"ride_first_1":1.2}

func _obey(limit: float) -> void:
	var t := 0.
	var place = town.place
	while t<limit and town.where=="ride" and town.place==place and not place._home:
		if (_d().halted or place._drowned>=0.) and t>2.: break
		var said: Array = place.hints()
		var word: String = said[0] if said else ""
		var back: bool = word=="way_back" and _d().turning==0
		player.face(LOOK.get(word,0.) if _d().turning==0 else 0.,-.04)
		_key(player.keys.forward,not (back and _d().speed>.3) and not (_d().speed<.05 and fmod(t,.8)<.1))
		await _tick()
		t += 1./60.
	if place._home:
		for i in 240:
			await _tick()
			if town.where!="ride": break
	else: await _halt()
	_key(player.keys.forward,false)
	print("WALK  obeyed for %.0f s" % t)
	if t>=limit and limit>=400.: fail("It leads nowhere")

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
			for l in [0.,1.2,-1.2]:
				var n: Array = _d().pick(_d().road,_d().way,l)
				if n and n[0]==wanted: look = l; break
		player.face(look,-.04)
		# Straight on at a crossing, and on from a place, take a second push.
		if _d().speed<.02 and fmod(t,1.)<.05: _key(player.keys.forward,false)
		elif fmod(t,1.)>.1: _key(player.keys.forward,true)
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
	var water: float = _d().closed[road].x
	await _past(road,water-30.)
	var most := 0.
	_key(player.keys.forward,true)
	for i in 900:
		await _tick()
		if _d().turning>0: break
		most = maxf(most,_d().where())
		if _d().speed<.05 and most>water-_d().STAND-3.: _key(player.keys.forward,false); break
	var short: float = water-_d().where()
	if _d().road!=road or short<_d().STAND-4. or short>_d().STAND+5.: fail("Water on %s at %.0f, the truck stands at %.0f on %s" % [road,water,_d().where(),_d().road])
	else: print("WALK  %s: stands %.1f m before the water" % [road,short])
	_key(player.keys.forward,false)
	player.face(0.,-.04)
	await _wait(.3)
