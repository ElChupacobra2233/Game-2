extends RefCounted
## The truck on its rails. The road steers: this keeps to the right lane, takes
## the way the driver looks at a crossing, brakes for corners and for the end of
## the road, and turns round where somebody stops and looks back. No picture in
## here, so a test can drive the whole night in a second.

const LANE := 1.75
const CORNER := 12.		# metres a crossing takes out of each road that meets there
const SEAM := 3.
## Where the ring bends at a crossing it still is the main road.
const MAIN := {"st":{"first":"home","home":"first"},"exchange":{"poles":"levee"}}
const TOP := 13.9		# 50 km/h
const KNOWN := 17.5		# on a road driven twice already
const PULL := 2.6
const BRAKE := 4.2
const BACK := 2.4
const STAND := 9.		# in front of a barricade

var roads := {}
var links := {}			# node -> [[road, way]] leading away from it
var closed := {}		# "road" -> metres from its beginning at which the water stands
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
	_take(_lane(id,w))
	# The same share of the lane as of the road, so that where() gives it back.
	var a := _ends(id,roads[id].from)
	var share := inverse_lerp(a,length(id)-_ends(id,roads[id].to),metres)
	s = clampf(share if w>0 else 1.-share,0.,1.)*far[-1]
	_stand()

func _take(line: PackedVector3Array) -> void:
	rail = line
	far = measure(line)

## Metres from the beginning of the road. In a corner, where the corner leads.
func where() -> float:
	var r: Dictionary = roads[road]
	if corner: return 0. if way>0 else length(road)
	var share := s/far[-1]
	if way<0: share = 1.-share
	return lerpf(_ends(road,r.from),length(road)-_ends(road,r.to),share)

func goal_node() -> String: return roads[road].to if way>0 else roads[road].from

static func _yaw(v: Vector3) -> float: return atan2(-v.x,-v.z)

## Where the driver would go next. look: radians left of straight ahead.
func choose(look: float, side: float) -> Array:
	var node := goal_node()
	var heading := _yaw(along(rail,far,far[-1])[1])
	var want := heading+clampf(look,-1.9,1.9)
	if side!=0.: want = heading-signf(side)*1.5
	elif absf(look)<.35:
		# The main road goes on by itself, and so does one that lies straight ahead.
		var on: String = MAIN.get(node,{}).get(road,"")
		for link in links[node]:
			if link[0]!=on: continue
			return [on,link[1],angle_difference(heading,_yaw(beside(on,0. if link[1]>0 else length(on)).basis.z*-link[1]))]
		want = heading
	var best := []
	var least := INF
	var no := INF
	for link in links[node]:
		if link[0]==road: continue
		var out: Vector3 = beside(link[0],_ends(link[0],node) if link[1]>0 else length(link[0])-_ends(link[0],node)).basis.z*-link[1]
		var off := absf(angle_difference(want,_yaw(out)))
		if link[0] in shut and link[1]>0:
			no = minf(no,off)
			continue
		if side==0. and absf(look)<.35 and links[node].size()>2 and (off>.5 or closed.has(link[0])): continue
		if off<least: least = off; best = [link[0],link[1],angle_difference(heading,_yaw(out))]
	if (side!=0. or absf(look)>=.35) and no<least and no<1.:
		refused = true
		return []
	return best

## How far one can still roll, and how fast at the end of it.
func _room() -> Vector2:
	if turning>0: return Vector2(far[-1]-s,0.)
	var left := far[-1]-s
	if corner: return Vector2(left,TOP if absf(_bend)<.3 else 5.5+3.*float(absf(_bend)<.6))
	if closed.has(road):
		var c: float = closed[road]
		var d := c-where() if way>0 else where()-c
		if d>-1.: return Vector2(d-STAND,0.)
	if links[goal_node()].size()<2: return Vector2(left-3.,0.)
	return Vector2(left,_corner_speed())

## Whether it stands at a crossing and does not know where to.
func asks() -> bool:
	return not corner and turning==0 and _next.is_empty() and links[goal_node()].size()>2 and far[-1]-s<30.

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
	_next = [] if corner or turning>0 else choose(look,side)
	if turning>0: return _manoeuvre(forward,dt)
	if forward>0. and speed<.4 and absf(look)>2.1 and (not corner or far[-1]<4.*SEAM):
		_begin_turn(-1. if look<0. else 1.)
		return
	var room := _room()
	var most := KNOWN if known.get(road,0)>=2 else TOP
	most = minf(most,sqrt(maxf(0.,room.y*room.y+2.*BRAKE*.6*maxf(0.,room.x))))
	if room.x<=.05 and room.y==0.: most = 0.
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
			_take(_lane(road,way))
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
	_hand = hand; turning = 1; speed = 0.; _held = where()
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
	return {"at":where(),"odometer":odometer,"road":road,"way":way}

func restore(data: Dictionary) -> void:
	odometer = float(data.get("odometer",0.))
	if roads.has(data.get("road","")): place(data.road,int(data.way),float(data.at))
