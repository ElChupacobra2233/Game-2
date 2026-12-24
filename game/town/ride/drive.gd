extends RefCounted
## The truck on its rails. The road steers: this keeps to the right lane, takes
## the way the driver looks at a crossing, stops there if he looks into none, pulls
## in where somebody waits, turns round at the end of a road or where somebody
## stops and looks back, and knows the way. No picture in here, so a test can
## drive the whole night in a second.

const LANE := 1.75
const CORNER := 12.		# metres a crossing takes out of each road that meets there
const SEAM := 3.
const TOP := 13.9		# 50 km/h
const KNOWN := 17.5		# on a road driven twice already
const PULL := 2.6
const BRAKE := 4.2
const BACK := 2.4
const STAND := 15.		# in front of a barricade
const GLANCE := .35		# radians: from here on somebody looks into another road
const PULL_IN := 27.	# metres from the lane to a turnout
const TURN := 120.		# what turning round counts, in metres, when the way is chosen
const END := 1.			# seconds before she turns round at the end of a road

var roads := {}
var links := {}			# node -> [[road, way]] leading away from it
var closed := {}		# "road" -> Vector2, the metres from its beginning between which the water stands
var halts: Array[Dictionary] = []	# {id, road, at, bay, way}: she stops there by herself. bay is
						# metres right of the middle, 0 to stop in the lane, way 0 for both ways.
var halted := ""		# where she stands because of one of them
var shut := []			# side roads the truck does not turn into now
var refused := false	# somebody looked into one of them
var known := {}			# road -> times driven to its end
var rail: PackedVector3Array
var far: PackedFloat32Array
var road := ""			# the road below the wheels, or the one a corner leads to
var way := 1
var corner := false
var turning := 0		# 1..3, the three moves of turning round
var s := 0.
var speed := 0.
var sign_ := 0.			# -1 left, 1 right: the lamp that blinks
var at := Vector3.ZERO
var head := Vector3.FORWARD
var odometer := 0.
var _offset := Vector3.ZERO	# what is left of a turn, driven out over the next metres
var _twist := 0.
var _from := 0.			# metres of the road at which the rail begins and ends
var _to := 0.
var _skip := ""			# a halt that is behind her, or that somebody drives on from
var _pulled := ""
var _held_down := true	# forward was pressed in the last step
var _straight := false	# pressed again at a crossing with a road straight ahead
var _ended := 0.
var lead := ""			# the road it takes when nobody looks into one. "" is none: it stops

func _init(plan: Dictionary) -> void:
	for id in plan:
		var line := PackedVector3Array()
		for p in plan[id].line: line.append(Vector3(p[0],p[1],p[2]))
		roads[id] = {"from":plan[id].from,"to":plan[id].to,"line":line,"far":measure(line)}
		links.get_or_add(plan[id].from,[]).append([id,1])
		links.get_or_add(plan[id].to,[]).append([id,-1])

static func measure(line: PackedVector3Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.])
	for i in range(1,line.size()): out.append(out[-1]+line[i].distance_to(line[i-1]))
	return out

static func along(line: PackedVector3Array, lengths: PackedFloat32Array, d: float) -> Array:
	var i := clampi(lengths.bsearch(d),1,line.size()-1)
	var a := line[i-1]
	var b := line[i]
	var t := clampf((d-lengths[i-1])/maxf(lengths[i]-lengths[i-1],.0001),0.,1.)
	# Ease the heading from piece to piece, so that nothing jerks at a joint.
	var h := (b-a).normalized()
	var other := h
	if t<.5 and i>1: other = (a-line[i-2]).normalized()
	elif t>=.5 and i<line.size()-1: other = (line[i+1]-b).normalized()
	return [a.lerp(b,t),h.lerp(other,absf(t-.5)).normalized()]

func length(id: String) -> float: return roads[id].far[-1]

## A point beside the middle of a road: metres from its beginning, metres to the right.
func beside(id: String, d: float, right := 0.) -> Transform3D:
	var p: Array = along(roads[id].line,roads[id].far,d)
	var flat := Vector3(p[1].x,0.,p[1].z).normalized()
	return Transform3D(Basis.looking_at(flat),p[0]+flat.cross(Vector3.UP)*right)

func _ends(id: String, node: String) -> float:
	# Where only two roads meet, a stop lies beside the road, not a crossing.
	return CORNER if links[node].size()>2 else SEAM if links[node].size()==2 else 0.

func _lane(id: String, w: int) -> PackedVector3Array:
	var r: Dictionary = roads[id]
	var a := _ends(id,r.from)
	var b: float = length(id)-_ends(id,r.to)
	var out := PackedVector3Array()
	var n := maxi(2,int((b-a)/3.))
	for i in n+1:
		var d := lerpf(a,b,float(i if w>0 else n-i)/n)
		out.append(beside(id,d,LANE*w).origin)
	return out

func place(id: String, w: int, metres: float) -> void:
	road = id; way = w; corner = false; turning = 0; speed = 0.; _offset = Vector3.ZERO; _twist = 0.
	halted = ""; _pulled = ""; _straight = false; _ended = 0.
	_whole_lane()
	# The same share of the lane as of the road, so that where() gives it back.
	s = clampf(inverse_lerp(_from,_to,metres),0.,1.)*far[-1]
	_stand()

## Stand beside the lane, so many metres to the right of the middle of the road.
func aside(right: float) -> void:
	_offset = beside(road,where(),right).origin-beside(road,where(),LANE*way).origin
	_stand()

func _whole_lane() -> void:
	_take(_lane(road,way))
	var a := _ends(road,roads[road].from)
	var b := length(road)-_ends(road,roads[road].to)
	_from = a if way>0 else b
	_to = b if way>0 else a

func _take(line: PackedVector3Array) -> void:
	rail = line
	far = measure(line)

## Metres from the beginning of the road. In a corner, where the corner leads.
func where() -> float:
	if turning>0: return _held
	if corner: return 0. if way>0 else length(road)
	return lerpf(_from,_to,s/far[-1])

func goal_node() -> String: return roads[road].to if way>0 else roads[road].from

static func _yaw(v: Vector3) -> float: return atan2(-v.x,-v.z)

## The roads that leave a crossing for whoever comes to it along this one: road,
## way, radians to the left.
func exits(id: String, w: int) -> Array:
	var node: String = roads[id].to if w>0 else roads[id].from
	var inside := _ends(id,node)
	var heading := _yaw(-beside(id,length(id)-inside if w>0 else inside).basis.z*w)
	var out := []
	for link in links[node]:
		if link[0]==id: continue
		var d: float = _ends(link[0],node)
		out.append([link[0],link[1],angle_difference(heading,_yaw(-beside(link[0],d if link[1]>0 else length(link[0])-d).basis.z*link[1]))])
	return out

## Which of them somebody means who looks so many radians to the left. [] if none.
func pick(from_road: String, w: int, look: float) -> Array:
	var want := 0. if absf(look)<GLANCE else signf(look)*clampf(absf(look),1.,1.9)
	var best := []
	var least := INF
	for out in exits(from_road,w):
		var off := absf(angle_difference(want,out[2]))
		if want==0. and off>.5: continue
		if want!=0. and out[2]*want<=0.: continue
		if off<least: least = off; best = out
	return best

## Where the driver would go next. look: radians left of straight ahead.
func choose(look: float, side: float) -> Array:
	var best := pick(road,way,look if side==0. else -signf(side)*1.5)
	if best and best[0] in shut and best[1]>0:
		refused = true
		return []
	return best

## What the driver would have to do to get there: the scene that says so, and the
## metres. "" when no road leads there. Aim is a road and metres on it.
func guide(to_road: String, at_: float) -> Array:
	var here := where()
	var on := _onward(road,way,here,to_road,at_)
	var back := _onward(road,-way,here,to_road,at_)
	if on[0]==INF and back[0]==INF: return ["",INF]
	if back[0]+TURN<on[0]: return ["way_back",back[0]]
	if on[1]=="": return ["way_on",on[0]]
	return [_word(road,way,on[1]),on[0]]

## The next road on the way there, "" where she would have to turn round.
func leads(to_road: String, at_: float) -> String:
	return "" if guide(to_road,at_)[0]=="way_back" else _onward(road,way,where(),to_road,at_)[1]

func _word(from_road: String, w: int, to_road: String) -> String:
	var ahead := pick(from_road,w,0.)
	if ahead and ahead[0]==to_road: return "way_on"
	for out in exits(from_road,w):
		if out[0]==to_road: return "way_left" if out[2]>0. else "way_right"
	return ""

## Metres from here to there without turning round, and the next road to take.
func _onward(id: String, w: int, here: float, to_road: String, at_: float) -> Array:
	if id==to_road and (at_-here)*w>=0. and _free(id,here,at_): return [absf(at_-here),""]
	var end := length(id) if w>0 else 0.
	if not _free(id,here,end): return [INF,""]
	var cost := {[id,w]:absf(end-here)}
	var first := {[id,w]:""}
	var open := [[id,w]]
	var best := INF
	var next := ""
	while open:
		open.sort_custom(func(a,b) -> bool: return cost[a]<cost[b])
		var now: Array = open.pop_front()
		if cost[now]>=best: break
		for link in links[roads[now[0]].to if now[1]>0 else roads[now[0]].from]:
			if link[0]==now[0]: continue
			var step: String = first[now] if first[now] else link[0]
			var start := 0. if link[1]>0 else length(link[0])
			if link[0]==to_road and _free(to_road,start,at_) and cost[now]+absf(at_-start)<best:
				best = cost[now]+absf(at_-start); next = step
			var key := [link[0],link[1]]
			var sum: float = cost[now]+length(link[0])
			if _free(link[0],0.,length(link[0])) and sum<cost.get(key,INF):
				if not cost.has(key): open.append(key)
				cost[key] = sum; first[key] = step
	return [best,next]

func _free(id: String, a: float, b: float) -> bool:
	return not closed.has(id) or maxf(a,b)<closed[id].x or minf(a,b)>closed[id].y

## How far one can still roll, and how fast at the end of it.
func _room() -> Vector2:
	if turning>0: return Vector2(far[-1]-s,0.)
	var left := far[-1]-s
	if corner: return Vector2(left,TOP if absf(_bend)<.3 else 5.5+3.*float(absf(_bend)<.6))
	if closed.has(road):
		var c: Vector2 = closed[road]
		var d := c.x-where() if way>0 else where()-c.y
		if d>-1.: left = minf(left,d-STAND)
		if d>-1. and left==d-STAND: return Vector2(left,0.)
	var stop := _halt()
	if stop: return Vector2(left if _pulled else (stop.at-where())*way,0.)
	if links[goal_node()].size()<2: return Vector2(left-3.,0.)
	return Vector2(left,_corner_speed())

## The next place on this road where she stops by herself.
func _halt() -> Dictionary:
	var best := {}
	for stop in halts:
		if stop.road!=road or stop.id==_skip or stop.way!=0 and stop.way!=way or not _free(road,where(),stop.at): continue
		var d: float = (stop.at-where())*way
		if d>-.5 and (best.is_empty() or d<(best.at-where())*way): best = stop
	return best

## Leave the lane for the turnout, or come back to it.
func _pull(from_d: float, to_d: float, a: float, b: float) -> void:
	var line := PackedVector3Array()
	var n := maxi(4,int(absf(to_d-from_d)/1.5))
	for i in n+1:
		var t := float(i)/n
		line.append(beside(road,lerpf(from_d,to_d,t),lerpf(a,b,smoothstep(0.,1.,t))).origin)
	if b==LANE*way:
		# From there on the lane as it is.
		var lane := _lane(road,way)
		var lengths := measure(lane)
		var last := (length(road)-_ends(road,roads[road].to) if way>0 else _ends(road,roads[road].from))
		var d := to_d+3.*way
		while (last-d)*way>0.:
			line.append(beside(road,d,LANE*way).origin)
			d += 3.*way
		line.append(along(lane,lengths,lengths[-1])[0])
		to_d = last
	_take(line)
	_from = from_d; _to = to_d; s = 0.
	_offset = Vector3.ZERO

func _pull_in() -> void:
	var stop := _halt()
	if _skip and stop.is_empty():
		for each in halts:
			if each.id==_skip and (each.road!=road or absf(each.at-where())>10.): _skip = ""
	if stop.is_empty() or stop.bay==0. or _pulled or _offset.length()>.3: return
	var d: float = (stop.at-where())*way
	if d>PULL_IN or d<9.: return
	_pull(where(),stop.at,LANE*way,stop.bay)
	_pulled = stop.id

## Out of a turnout, or on from where she was made to stop.
func _go_on() -> void:
	_skip = halted
	halted = ""
	if _pulled=="": return
	_pulled = ""
	var room: float = (length(road)-_ends(road,roads[road].to)-where() if way>0 else where()-_ends(road,roads[road].from))
	for stop in halts:
		if stop.id==_skip: _pull(where(),where()+way*minf(PULL_IN,maxf(4.,room-1.)),stop.bay,LANE*way)

## Whether it stands at a crossing and does not know where to.
func asks() -> bool:
	return not corner and turning==0 and _halt().is_empty() and _next.is_empty() and links[goal_node()].size()>2 and far[-1]-s<4. and speed<.3

var _bend := 0.
var _next := []
func _corner_speed() -> float:
	if _next.is_empty(): return 0.
	var bend := absf(_next[2])
	return 13. if bend<.25 else 8.5 if bend<.6 else 4.6

## What the bends of the next metres allow.
func _curve() -> float:
	var most := 99.
	var was: Vector3 = along(rail,far,s)[1]
	for i in 6:
		var d := s+(i+1)*7.
		if d>far[-1]: break
		var h: Vector3 = along(rail,far,d)[1]
		var bend := Vector2(was.x,was.z).angle_to(Vector2(h.x,h.z))
		was = h
		if absf(bend)>.02: most = minf(most,sqrt(3.*7./absf(bend)+2.*2.4*i*7.))
	return most

func steer(forward: float, side: float, look: float, dt: float) -> void:
	var fresh := forward>0. and not _held_down
	_held_down = forward>0.
	if turning>0: _next = []; return _manoeuvre(forward,dt)
	_next = [] if corner else choose(look,side)
	if not corner: _pull_in()
	if fresh and halted: _go_on()
	var led := lead!="" and side==0. and absf(look)<GLANCE and not corner
	if led:
		_next = []
		for out in exits(road,way):
			if out[0]==lead: _next = out
	# Nobody looks into a road: she stops, and goes straight on if told so again.
	if _next and not led and side==0. and absf(look)<GLANCE:
		if fresh and speed<.3 and far[-1]-s<4.: _straight = true
		if not _straight: _next = []
	if forward>0. and speed<.4 and absf(look)>2.1 and (not corner or far[-1]<4.*SEAM):
		_begin_turn(-1. if look<0. else 1.)
		return
	var room := _room()
	var most := KNOWN if known.get(road,0)>=2 else TOP
	most = minf(most,sqrt(maxf(0.,room.y*room.y+2.*BRAKE*.6*maxf(0.,room.x))))
	if room.x<=.05 and room.y==0.:
		most = 0.
		if not corner and speed<.1:
			var stop := _halt()
			if stop: halted = stop.id
			elif links[goal_node()].size()<2 or closed.has(road) and far[-1]-s>4.:
				# The end of a road, or water: a moment to look at it, and round.
				_ended += dt if forward>0. else 0.
				if _ended>END:
					_ended = 0.
					_begin_turn(1.)
					return
	most = minf(most,_curve())
	if forward>0.:
		speed = move_toward(speed,most*forward,dt*(PULL if speed<most else BRAKE*1.6))
	elif forward<0. and speed<=.05:
		speed = move_toward(speed,-BACK if s>.5 and not corner else 0.,dt*PULL)
	else:
		speed = move_toward(speed,0.,dt*BRAKE*(1.7 if forward<0. else 1.))
	sign_ = 0.
	if _next and absf(_next[2])>.6 and far[-1]-s<55.: sign_ = -signf(_next[2])
	elif corner and absf(_bend)>.6: sign_ = -signf(_bend)
	_roll(speed*dt)

func _roll(d: float) -> void:
	odometer += absf(d)
	s = maxf(0.,s+d)
	var fade := exp(-absf(d)*.28)
	_offset *= fade; _twist *= fade
	if s>=far[-1] and turning==0:
		if corner:
			var over := s-far[-1]
			corner = false
			_whole_lane()
			s = over
		elif links[goal_node()].size()>1: _corner()
		else: s = far[-1]
	_stand()

func _corner() -> void:
	var next := _next if _next else choose(0.,0.)
	if next.is_empty():
		s = far[-1]; speed = 0.
		return
	known[road] = known.get(road,0)+1
	_straight = false; _skip = ""; _pulled = ""; halted = ""
	var over := s-far[-1]
	var a: Array = along(rail,far,far[-1])
	var lane := _lane(next[0],next[1])
	var b: Array = along(lane,measure(lane),0.)
	road = next[0]; way = next[1]; _bend = next[2]; corner = true
	var pull: float = a[0].distance_to(b[0])*(.52 if absf(_bend)>.6 else .36)
	var line := PackedVector3Array()
	for i in 17: line.append(a[0].bezier_interpolate(a[0]+a[1]*pull,b[0]-b[1]*pull,b[0],i/16.))
	_take(line)
	s = over

func _stand() -> void:
	var p := along(rail,far,s)
	at = p[0]+_offset
	head = p[1].rotated(Vector3.UP,_twist)

# Forward to the far edge, back across, forward into the other lane.
var _hand := 1.
var _held := 0.
const MOVES := [[1.,1.18],[-1.,.86],[1.,1.10]]	# way of rolling, radians turned
const TIGHT := 5.6

func _begin_turn(hand: float) -> void:
	_held = where()
	_hand = hand; turning = 1; speed = 0.
	sign_ = -hand
	_arc()

func _arc() -> void:
	# From where it stands: left lock going forward, right lock going back.
	var line := PackedVector3Array()
	var p := at
	var h := Vector3(head.x,0.,head.z).normalized()
	var move: Array = MOVES[turning-1]
	var n := 10
	_starts = _yaw(h)
	for i in n+1:
		line.append(p)
		var half := h.rotated(Vector3.UP,_hand*move[1]/n*.5)
		p += half*move[0]*TIGHT*move[1]/n
		h = h.rotated(Vector3.UP,_hand*move[1]/n)
	_take(line); s = 0.

var _starts := 0.
func _manoeuvre(forward: float, dt: float) -> void:
	var move: Array = MOVES[turning-1]
	var most := minf(2.6,sqrt(2.*2.*maxf(.02,far[-1]-s)))
	speed = move_toward(speed,most if forward>0. else 0.,dt*(PULL if speed<most else 6.))
	s = minf(far[-1],s+speed*dt)
	odometer += speed*dt
	var p := along(rail,far,s)
	at = p[0]
	head = Vector3.FORWARD.rotated(Vector3.UP,_starts+_hand*move[1]*s/far[-1])
	if s<far[-1]-.03: return
	speed = 0.
	if turning<3:
		turning += 1
		_arc()
		return
	# Whatever is left over is driven out gently in the new lane.
	var from := at
	var facing := head
	var w := -way
	place(road,w,_nearest(from))
	_offset = Vector3(from.x-at.x,0.,from.z-at.z)
	_twist = angle_difference(_yaw(head),_yaw(facing))
	sign_ = 0.
	_stand()

func _nearest(p: Vector3) -> float:
	var best := INF
	var out := _held
	for i in range(-40,41):
		var d := clampf(_held+i*.5,0.,length(road))
		var gap := beside(road,d).origin.distance_squared_to(p)
		if gap<best: best = gap; out = d
	return out

func pose() -> Transform3D: return Transform3D(Basis.looking_at(head),at)

func dump() -> Dictionary:
	# In a corner or half way round, a save begins at the start of the road it leads to.
	var at_ := clampf(where(),_ends(road,roads[road].from),length(road)-_ends(road,roads[road].to))
	# Beside the lane: how far to the right of the middle, and where she stopped by herself.
	var off := {}
	if not corner and turning==0:
		if _pulled and halted==_pulled: off = {"bay":halted}
		else:
			var right := snappedf((beside(road,where(),0.).affine_inverse()*at).x,.001)
			if absf(right-LANE*way)>.3: off = {"right":right}
			if halted: off.stands = halted	# At a stop, but not in its turnout.
		if _skip: off.skip = _skip
	return {"at":snappedf(at_,.001),"odometer":odometer,"off":off,"road":road,"way":way}

func restore(data: Dictionary) -> void:
	odometer = float(data.get("odometer",0.))
	if not roads.has(data.get("road","")): return
	place(data.road,int(data.way),float(data.at))
	var off: Dictionary = data.get("off",{})
	_skip = String(off.get("skip",""))
	if off.has("right"): aside(float(off.right))
	_bay = String(off.get("bay",""))
	_stands = String(off.get("stands",""))

## Once the halts are known: back into the turnout she stood in.
var _bay := ""
var _stands := ""
func settle() -> void:
	for stop in halts:
		if stop.id==_stands and stop.road==road: halted = _stands
		if stop.id!=_bay or stop.road!=road: continue
		_pull(stop.at-PULL_IN*way,stop.at,LANE*way,stop.bay)
		s = far[-1]; _pulled = _bay; halted = _bay
		_stand()
	_bay = ""
	_stands = ""
