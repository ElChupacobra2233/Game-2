extends RefCounted
## The light on her hands where none was traced: what the sky leaves, the lamps of the place,
## and what its walls send back of them. Kept as six colours, for white faces that look along
## +x, +y, +z and the other way (HELD_PLAIN in held_light.gdshaderinc).
##
## The numbers are those of storm/night.gdshaderinc and town/night_air.gdshaderinc and have
## to follow them. What stands in between is asked of the walls that she walks against. In
## every frame one ray goes to one of the lamps and one into one of WAYS directions: there it
## finds the sky or a wall, and that wall is asked which lamps it sees.

const Storm := preload("res://storm/night.gd")
const LOW := Vector3(.0310,.0396,.0506)
const HIGH := Vector3(.0070,.0101,.0143)
const BOLT := Vector3(.72,.88,1.)
const INDOORS := Vector3(.0042,.0050,.0060)	# What comes in through the windows at night.
const WAYS := 20
const PAINT := .45		# What a wall gives back,
const FLOOR := .16		# and a wet floor.
const SLOW := .12		# Seconds for whatever changes because she moves.
const FAINT := .0004
const FAR := 40.
const AXES: Array[Vector3] = [Vector3.RIGHT,Vector3.UP,Vector3.BACK,Vector3.LEFT,Vector3.DOWN,Vector3.FORWARD]
## The lamps of the station's yard: where, how bright, which way, where the shade cuts them off.
const YARD := [
	[Vector3(-3.98,5.262,-38.),Vector3(46.,17.6,2.6),Vector3(0.,-1.,0.),Vector2(-.05,.34)],
	[Vector3(-13.,3.76,3.65),Vector3(24.,11.,2.5),Vector3(0.,-1.,0.),Vector2(-.03,.40)],
	[Vector3(15.6,4.16,-12.),Vector3(11.6,18.,16.4),Vector3(0.,-1.,0.),Vector2(-.03,.40)],
	[Vector3(-.79,3.65,16.408),Vector3(24.,13.6,5.),Vector3(0.,-1.,0.),Vector2(-.03,.40)],
	[Vector3(-.46,2.66,-2.02),Vector3(5.8,7.3,6.1),Vector3(0.,-.78,-.626),Vector2(.02,.72)]]

## A lamp that burns: one of the open air with its shade, or one of the renderer with its reach.
class Lamp:
	var number := 0
	var at := Vector3.ZERO
	var power := Vector3.ZERO
	var aim := Vector3.DOWN
	var shade := Vector2(-3.,-2.)
	var size := .2
	var reach := 0.
	var falls := 0.

	## What it gives at p to a white face that looks at it. Nearer than least it gets no brighter.
	func gives(p: Vector3, least := .02) -> Vector3:
		var far := maxf(p.distance_to(at),least)
		if reach>0.:
			var end := maxf(0.,1.-pow(far/reach,4.))
			return power*(end*end*pow(far,-falls))
		return power*(smoothstep(shade.x,shade.y,(p-at).dot(aim)/far)/(PI*(far*far+size*size)))

var faces := PackedVector4Array()
var _of: Object
var _bulbs: Array = []		# Lamps of the renderer that stand in the place.
var _lamps: Array[Lamp] = []
var _sees := {}				# Whether the last ray came through to each lamp, by its number,
var _seen := {}				# and the same without a jump.
var _ways := PackedVector3Array()
var _weigh := PackedFloat32Array()	# How much each direction counts for each of the six faces,
var _above := PackedFloat32Array()	# and how much of that is sky.
var _free := PackedFloat32Array()	# 1 for a direction in which there is only sky.
var _back := PackedVector3Array()	# What the wall sends that is found in another one.
var _sky := PackedFloat32Array()	# Both, for the six faces and without a jump.
var _round := PackedVector3Array()
var _way := -1
var _ask := 0

func _init() -> void:
	faces.resize(6)
	_sky.resize(6)
	_round.resize(6)
	_free.resize(WAYS)
	_back.resize(WAYS)
	for i in WAYS:
		var y := 1.-(2.*i+1.)/WAYS
		_ways.append(Vector3(cos(i*2.39996)*sqrt(1.-y*y),y,sin(i*2.39996)*sqrt(1.-y*y)))
	for a in 6:
		var all := Vector2.ZERO
		var row: Array[Vector2] = []
		for way in _ways:
			var w := maxf(0.,AXES[a].dot(way))
			row.append(Vector2(w,maxf(0.,way.y) if a==4 else w if way.y>0. else 0.))
			all += row[-1]
		for w in row:
			_weigh.append(w.x/all.x)
			_above.append(w.y/all.y)

## How much of it is open over her, 0 under a roof.
func sky() -> float: return _sky[1]
## A porch has a roof as well, but the night stands beside it. A window does not count.
func outside() -> float: return smoothstep(.13,.33,(_sky[0]+_sky[2]+_sky[3]+_sky[5])*.25)

## p is where the hands are, eye a point beside them that is in no wall. but holds the bodies
## that hide nothing.
func look(place: Object, p: Vector3, eye: Vector3, dt: float, space: PhysicsDirectSpaceState3D, but: Array[RID] = []) -> void:
	var fresh := place!=_of or _way<0
	if fresh:
		_of = place
		_way = 0
		_seen.clear()
		_sees.clear()
		_bulbs = place.find_children("*","OmniLight3D",true,false) if place else []
	_find()
	if space:
		for i in WAYS if fresh else 1: _feel(eye,space,but)
		for i in _lamps.size() if fresh else mini(1,_lamps.size()):
			_ask = (_ask+1)%_lamps.size()
			_sees[_lamps[_ask].number] = 1. if _through(eye,_lamps[_ask].at,space,but) else 0.
	var soon := 1. if fresh else 1.-exp(-dt/SLOW)
	# From wall to wall it goes round more than once, and out where there is none.
	var shut := WAYS as float
	for free in _free: shut -= free
	var again := 1./(1.-PAINT*shut/WAYS)
	for key in _sees: _seen[key] = lerpf(_seen.get(key,_sees[key]),_sees[key],soon)
	for a in 6:
		var open := 0.
		var back := Vector3.ZERO
		for i in WAYS:
			open += _free[i]*_above[a*WAYS+i]
			back += _back[i]*(_weigh[a*WAYS+i]*again)
		_sky[a] = lerpf(_sky[a],open,soon)
		_round[a] = _round[a].lerp(back,soon)
		var sum := _dome(AXES[a])*_sky[a]+INDOORS*(1.-_sky[a])+_round[a]
		for lamp in _lamps:
			var share: float = maxf(0.,AXES[a].dot((lamp.at-p).normalized()))*float(_seen.get(lamp.number,0.))
			if share>0.: sum += lamp.gives(p)*share
		faces[a] = Vector4(sum.x,sum.y,sum.z,0.)

## What is to be found in the next direction: the sky, or a wall and the lamps on it.
func _feel(eye: Vector3, space: PhysicsDirectSpaceState3D, but: Array[RID]) -> void:
	var i := _way
	_way = (_way+1)%WAYS
	_free[i] = 0.
	_back[i] = Vector3.ZERO
	var hit := _ray(eye,eye+_ways[i]*FAR,space,but)
	if hit.is_empty():
		var roof := _roof(eye,_ways[i])
		if roof>FAR:
			_free[i] = 1.
			return
		hit = {"position":eye+_ways[i]*roof,"normal":Vector3.DOWN}
	var at: Vector3 = hit.position+hit.normal*.03
	for lamp in _lamps:
		var light: Vector3 = lamp.gives(at,.5)*maxf(0.,hit.normal.dot((lamp.at-at).normalized()))
		if maxf(light.x,maxf(light.y,light.z))>FAINT and _through(at,lamp.at,space,but): _back[i] += light
	_back[i] *= FLOOR if hit.normal.y>.7 else PAINT

func _ray(from: Vector3, to: Vector3, space: PhysicsDirectSpaceState3D, but: Array[RID]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from,to)
	query.exclude = but
	return space.intersect_ray(query)

## From a point to a lamp. Its own case is no wall.
func _through(from: Vector3, lamp: Vector3, space: PhysicsDirectSpaceState3D, but: Array[RID]) -> bool:
	return _ray(from,lamp+(from-lamp).limit_length(minf(.35,from.distance_to(lamp)*.5)),space,but).is_empty()

## How far it is to a roof. The rain knows those that nobody can walk against, and from a
## porch one still sees past them.
func _roof(p: Vector3, way: Vector3) -> float:
	var air: Variant = _of.get("air") if _of else null
	if way.y<.01 or not air is Node3D or not air.get("_roofs") is Array: return INF
	var at: Vector3 = _of.to_local(p)
	var to: Vector3 = _of.global_basis.inverse()*way
	var least := INF
	for roof: Array in air._roofs:
		var up: float = (roof[0].y-at.y)/to.y
		var off: Vector3 = (at+to*up-roof[0]).rotated(Vector3.UP,-float(roof[2]))
		if up>0. and absf(off.x)<roof[1].x*.5 and absf(off.z)<roof[1].y*.5: least = minf(least,up)
	return least

## What falls on a white face that looks this way under the open sky.
func _dome(n: Vector3) -> Vector3:
	var up := .5+.5*n.y
	var sum := (LOW*.16).lerp(LOW*.42+HIGH*.60,up)
	sum += Vector3(.098,.116,.136)*(Storm.bolt.y*(.22+.78*up))
	if Storm.state.x>0. and is_finite(Storm.bolt.x):
		var turned := maxf(0.,.5+.5*n.dot(Vector3(Storm.bolt.x,.55,Storm.bolt.z).normalized()))
		sum += BOLT*(Storm.state.x*(.012+.110*turned*turned)*(.30+.70*up))
	return sum

## Every lamp that burns at this moment.
func _find() -> void:
	_lamps.clear()
	if not _of: return
	var sheet: Image = _of.get("_lamps")
	if sheet:
		for i in sheet.get_width():
			var power := sheet.get_pixel(i,1)
			var more := sheet.get_pixel(i,3)
			# Neither the head lamps of a car nor what burns under water.
			if power.a<=0. or more.a>1.5: continue
			var at := sheet.get_pixel(i,0)
			var aim := sheet.get_pixel(i,2)
			var lamp := _add(1+i,Vector3(at.r,at.g,at.b),Vector3(power.r,power.g,power.b))
			if not lamp: continue
			lamp.aim = Vector3(aim.r,aim.g,aim.b)
			lamp.shade = Vector2(aim.a,more.r)
			lamp.size = at.a
	if _of.grounds() and Storm.state.y>0.:
		for i in YARD.size():
			var lamp := _add(20+i,YARD[i][0],YARD[i][1]*Storm.state.y)
			lamp.aim = YARD[i][2]
			lamp.shade = YARD[i][3]
	for i in _bulbs.size():
		if not is_instance_valid(_bulbs[i]): continue
		var bulb: OmniLight3D = _bulbs[i]
		if bulb.light_energy<=0. or not bulb.is_visible_in_tree(): continue
		var colour := bulb.light_color.srgb_to_linear()*bulb.light_energy
		var lamp := _add(40+i,bulb.global_position,Vector3(colour.r,colour.g,colour.b))
		if not lamp: continue
		lamp.reach = bulb.omni_range
		lamp.falls = bulb.omni_attenuation

## Some stand there twice, for the finishes of the open air and for those of the room. The
## first is enough.
func _add(number: int, at: Vector3, power: Vector3) -> Lamp:
	for other in _lamps:
		if other.at.distance_squared_to(at)<.25: return null
	var lamp := Lamp.new()
	lamp.number = number
	lamp.at = at
	lamp.power = power
	_lamps.append(lamp)
	return lamp
