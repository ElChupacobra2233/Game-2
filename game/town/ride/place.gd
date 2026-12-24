extends "res://town/place.gd"
## The truck on the ring road. drive.gd moves it, cab.gd is what the driver sees
## of it, roadside.gd is what stands beside the road. This file knows the night:
## which roads the river has taken, where one can get out, who waits for a ride,
## and what is said on the way.

const Drive := preload("res://town/ride/drive.gd")
const Cab := preload("res://town/ride/cab.gd")
const Roadside := preload("res://town/ride/roadside.gd")
const PLAN := "res://town/ride/road.json"

## Where one can get out: road, metres, the name in the prompt, how near is near,
## and the turnout: metres to the right of the middle of the road.
const STOPS := {
	"yard":["lot",50.,"the station",16.,0.],
	"cells":["first",153.,"the sheriff's office",20.,6.],
	"school":["school",318.,"Bellwether Elementary",18.,6.],
	"motel":["fire",226.,"Fire 2",18.,6.],
	"exchange":["poles",52.,"the old exchange",20.,-6.],
	"kit":["lane",182.,"the end of Kit's lane",18.,5.],
	"house":["bench",832.,"the last house on West Bench",18.,5.],
}
## Which way the truck stands when one comes out of a place.
const START := {"yard":["lot",-1,46.],"school":["school",-1],"cells":["first",-1],"motel":["fire",-1],
	"exchange":["poles",1],"kit":["lane",-1],"house":["bench",-1]}
## Roads the river takes: the flag that brings it, the metres between which it
## stands, and whom it lets out once more: then it stands behind the turnout.
const FLOODS := {
	"cider":["",100.,224.,""],"school":["school_done",70.,349.,"school"],"fire":["motel_done",80.,254.,"motel"],
	"highway":["motel_done",90.,692.,""],"lane":["kit_done",62.,204.,"kit"],
}
## Who stands on the road to be fetched. Lyle at his mailbox belongs to Kit's place.
const WAITING := {"sol":["motel_done"]}
const MEET := {"sol":["levee",160.,1,1.75]}
## The low road before the old exchange once June has called: half its length, the
## depth in the middle, and how near the steps the engine drowns.
const LOW := 34.
const DEEP := 1.02
const DROWN := 9.
const ROLLS := 7.		# Metres that the truck rolls by itself on the first trip of all
const ON_THE_WAY := {
	"owen":["ride_owen"],"alice":["ride_alice"],"ora":["ride_ora"],"dell":["ride_dell","ride_dell_2"],"lyle":["ride_lyle"],
}

static func halt(id: String) -> Dictionary:
	var stop: Array = STOPS[id]
	return {"id":id,"road":stop[0],"at":stop[1],"bay":stop[4],"way":0}

static func flood(id: String, came: String) -> Vector2:
	var it: Array = FLOODS[id]
	return Vector2(STOPS[it[3]][1]+16. if came==it[3] and came else it[1],it[2])

var drive: Drive
var cab: Cab
var side: Roadside
var truck: Node3D
var plan := {}
var trips := 0
var said := {}
var near := ""			# the stop one could get out at now
var _driven := 0.		# metres since getting in
var _back := false		# restored from a save in the middle of the road
var _came := ""
var _look := 0.
var _still := 0.
var _bob := 0.
var _roll := 0.
var _pitch := 0.
var _was := 0.
var _engine := -1
var _idle := -1
var _tyres := -1
var _dirt := -1
var _strokes := 0
var _tops := 0
var _ticks := 0
var _way := 0			# Which way she last rolled, for the gears
var _braked := false
var _since := 0.		# Seconds in the truck
var _stir := 24.		# Until somebody moves under the blanket
var _meeting := ""
var _pressed := false
var _dead := false		# No bottle, no engine
var _held := 0.			# Seconds with the foot down
var _asked := 0.		# Seconds at a crossing without a choice
var _drowned := -1.	# Seconds since the water got into the engine
var _home := false		# Turned into the lot: the rest is black

func build() -> void:
	_palette()
	plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	drive = Drive.new(plan.roads)
	side = Roadside.new(); add_child(side)
	truck = Node3D.new(); add_child(truck)
	cab = Cab.new(); truck.add_child(cab)
	cab.make(self)
	named("door","Get out")
	# Every way leads through the one door. No body of its own, only the names.
	for id in STOPS: ways.append({"id":"ride>"+("station" if id=="yard" else id),"node":truck,"half":Vector3.ZERO,"walk":false,"armed":false})
	# Silent until _noises() says how loud each of them is. That is not before the picture comes back.
	_engine = loop("engine",Vector3.INF,12.,-60.)
	_idle = loop("engine_idle",Vector3.INF,12.,-60.)
	_tyres = loop("tyres",Vector3.INF,12.,-60.)
	_dirt = loop("gravel",Vector3.INF,12.,-60.)
	loop("rain_roof")
	loop("heater")
	loop("radio_bed")

func enter(door: String) -> Dictionary:
	_came = door.get_slice(WAY,0)
	if _came=="station": _came = "yard"
	for id in FLOODS:
		if FLOODS[id][0]=="" or night.has(FLOODS[id][0]): drive.closed[id] = flood(id,_came)
	if not _back:
		if _came=="yard": trips += 1
		var start: Array = START.get(_came,START.yard)
		drive.place(start[0],start[1],start[2] if start.size()>2 else STOPS[_came][1])
		drive._skip = _came
		if start.size()<3: drive.aside(STOPS[_came][4])
		_driven = 0.
	# Whoever comes out of Kit's lane has met Lyle there: he gets in with her.
	if _came=="kit" and night.has("kit_done") and not night.has("lyle_in"):
		night.flag("lyle_in")
		night.board("lyle")
	_back = false
	# It stands there for good. Whoever gets in again can only get out again.
	if _came=="exchange" and night.has("truck_lost"): _drowned = 60.
	_dead = _came=="yard" and _calls("motel") and not night.has("bottle_full")
	side.make(self)
	dress(self)
	_seats()
	_stops()
	drive.settle()
	near = drive.halted
	_place_truck(0.)
	return {"at":drive.at,"yaw":0.,"pitch":-.04,"torch":false}

func drives() -> bool: return true

func seat() -> Transform3D:
	return truck.transform*Transform3D(Basis.IDENTITY,Cab.EYE+Vector3(0.,_bob,0.))

func steer(forward: float, side_: float, dt: float) -> void:
	_look = wrapf(player.store().yaw,-PI,PI)
	if _dead and forward!=0.:
		if not _pressed:
			play("handle")
			if not night.busy(): night.say("ride_no_bottle")
		forward = 0.
		_pressed = true
	elif forward==0.: _pressed = false
	if _home: forward = 0.
	if _drowned<0. and low() and near=="exchange" and drive.road=="poles" and not drive.corner and absf(drive.where()-STOPS.exchange[1])<DROWN: _drown()
	if _drowned>=0.: forward = 0.
	if forward>0. and drive.speed>.5 and not said.has("pedal"):
		_held += dt
		if _held>=3.: said.pedal = true
	drive.lead = ""
	if _first():
		# The first time she rolls to the way out by herself and blinks where it goes. The
		# lamp that blinks is also the way she takes, unless the driver looks into another.
		if _since>1.4 and _driven<ROLLS: forward = maxf(forward,.3)
		if waiting(): drive.lead = drive.leads(STOPS[waiting()[0]][0],STOPS[waiting()[0]][1])
	drive.steer(forward,side_,_look,dt)
	_driven += absf(drive.speed)*dt
	_still = _still+dt if forward==0. and absf(drive.speed)<.1 else 0.
	_place_truck(dt)

func _place_truck(dt: float) -> void:
	truck.transform = drive.pose()
	truck.position.y -= _depth()
	if dt>0.: _springs(dt)
	var way := -truck.basis.z
	side.air.headlights(truck.transform*Cab.LAMP,Vector3(way.x,way.y-.004,way.z).normalized(),0. if _home else 760.*_lamps_left(),0.)
	side.air.shelter(truck.transform,Vector3(.95,.80,1.66),Vector3(0.,1.2,.72))

func _springs(dt: float) -> void:
	# A heavy car on soft springs: it squats, leans and never lies quite still.
	var push := (drive.speed-_was)/dt
	_was = drive.speed
	var ease := 1.-exp(-dt*5.)
	_pitch = lerpf(_pitch,clampf(push*.006,-.03,.03),ease)
	_roll = lerpf(_roll,clampf(_bend()*drive.speed*.012,-.035,.035),ease)
	var v := clampf(absf(drive.speed)/14.,0.,1.)
	var d := drive.odometer
	_bob = v*(.004*sin(d*1.9)+.003*sin(d*4.7+1.))+.0006*sin(Time.get_ticks_msec()*.09)
	truck.basis = truck.basis*Basis.from_euler(Vector3(_pitch+v*.003*sin(d*.8),0.,_roll+v*.004*sin(d*.57)))

func _bend() -> float:
	var ahead: Array = Drive.along(drive.rail,drive.far,minf(drive.s+7.,drive.far[-1]))
	return angle_difference(Drive._yaw(drive.head),Drive._yaw(ahead[1]))

func frame(dt: float) -> void:
	_asked = _asked+dt if drive.asks() else 0.
	var turn: float = clampf(_bend()*2.6,-4.,4.) if drive.turning==0 else drive._hand*3.4*Drive.MOVES[drive.turning-1][0]
	if _drowned>=0.: _drowned += dt
	cab.running = _drowned<0.
	cab.dials = _lamps_left()
	cab.frame(dt,drive.speed,turn,drive.sign_ if _drowned<0. else 0.,.75)
	cab.hour(_minutes())
	_since += dt
	# Over an empty seat the lamp in the roof never quite goes out.
	var rest_ := .50 if cab.alone else 0.
	cab.dome = maxf(rest_,clampf(2.8-_since,0.,1.))*(.92+.08*sin(_since*61.))
	var v := clampf(absf(drive.speed)/16.,0.,1.)
	_noises(dt,v)
	side.frame(dt)
	_find_stop()
	_talk()
	_meet()

func _noises(dt: float, v: float) -> void:
	var dirt := drive.road=="lane"
	level(_engine,lerpf(-46.,-5.,pow(v,.35)) if _drowned<0. else -60.)
	level(_idle,lerpf(-8.,-34.,pow(v,.5)) if _drowned<0. else -60.)
	level(_tyres,-60. if dirt else lerpf(-50.,-6.,sqrt(v)))
	level(_dirt,lerpf(-50.,-7.,sqrt(v)) if dirt else -60.)
	if cab.strokes!=_strokes: play("wiper",Vector3.INF,-7.)
	# At the top they turn as well. His knock has to keep clear of both.
	if cab.tops!=_tops and town.get("sound"): town.sound.beat()
	if cab.ticks!=_ticks: play("signal",Vector3.INF,-5.)
	_strokes = cab.strokes; _tops = cab.tops; _ticks = cab.ticks
	var way := signi(int(drive.speed*4.))
	if way!=0 and way!=_way:
		if _way!=0 or _since>1.: play("gear",Vector3.INF,-4.)
		_way = way
	if absf(drive.speed)>5.: _braked = false
	elif absf(drive.speed)<1.4 and not _braked and _driven>12.:
		_braked = true
		play("splash" if _in_water() else "brake",Vector3.INF,-7.)
	if aboard():
		_stir -= dt
		if _stir<0.:
			_stir = randf_range(26.,52.)
			play("blanket",Vector3.INF,-3.)

func _in_water() -> bool:
	if _depth()>.15: return true
	if not drive.closed.has(drive.road): return false
	return minf(absf(drive.closed[drive.road].x-drive.where()),absf(drive.closed[drive.road].y-drive.where()))<14.

func _minutes() -> float:
	var told: Variant = night.get("minute")
	return float(told) if told!=null else 1427.+floorf(float(night.state.get("time",0.))/60.)

## Where she stops by herself: whoever waits, our own lot, and the man in the lane.
func _stops() -> void:
	drive.halts.clear()
	for id in waiting(): drive.halts.append(halt(id))
	if not "yard" in waiting(): drive.halts.append(halt("yard"))
	for who in WAITING:
		if waits(who): drive.halts.append({"id":who,"road":MEET[who][0],"at":MEET[who][1]-MEET[who][2]*8.,"bay":0.,"way":MEET[who][2]})

func _find_stop() -> void:
	near = ""
	for id in STOPS:
		var stop: Array = STOPS[id]
		var far := spot(id).distance_to(drive.at)
		if far<stop[3]: near = id
		if far<240. and id!="yard" and _calls(id): expect(id)
	named("door","Get out at "+STOPS[near][2] if near else "Get out (nothing here)")
	cab.wide.collision_layer = 1 if near and absf(drive.speed)<1.2 else 0
	if near=="exchange" and _early(): _once("exchange_early")
	# Into our lot, and the engine is off before one has seen the wall.
	if drive.halted=="yard" and _driven>70. and not _home:
		_home = true		# The doors and the dying engine come with the way itself.
		town.go("ride>station")

## The key is in her pocket, and June has not called yet.
func _early() -> bool: return night.has("exchange_key") and not night.has("exchange_called")

func spot(id: String) -> Vector3: return drive.beside(STOPS[id][0],STOPS[id][1]).origin

func use(what: String) -> bool:
	if WAY in what: return true		# Only the door leads out, and only where there is something.
	if what=="door":
		if near=="" or absf(drive.speed)>1.2:
			play("handle")
			return true
		var to := near
		# One rescue at a time in the truck.
		if full() and to!="yard":
			_once("ride_home_first")
			return true
		if to=="exchange" and _early():
			play("handle")
			_once("exchange_early")
			return true
		if to!="yard" and night.has_method("refuses") and night.refuses("ride>"+to):
			play("handle")
			return true
		town.go("ride>"+("station" if to=="yard" and not _dead else to))
		return true
	return false

# People. ---------------------------------------------------------------------

func aboard() -> Array: return night.state.get("aboard",[])

## Somebody sits beside her, or somebody does not. Both have to go on the sheet first.
func full() -> bool: return night.full() if night.has_method("full") else not aboard().is_empty()

func _seats() -> void:
	cab.nobody(full() and aboard().is_empty())
	drive.shut = ["school","fire","lane","bench","cider"] if full() else []
	var i := 0
	for who in aboard():
		cab.seat(self,who,i)
		i += 1

## Sol under the lamp: somebody who stands there to be fetched.
func waits(who: String) -> bool:
	return night.has(WAITING[who][0]) and not night.has(who+"_in") and not who in aboard()

## Sol has his back to her, in the middle of her lane under the one lamp.
func meeting_point(who: String) -> Transform3D:
	var it: Array = MEET[who]
	var at := drive.beside(it[0],MEET[who][1],it[3])
	var turn: float = Drive._yaw(-at.basis.z*it[2])+PI
	return Transform3D(Basis(Vector3.UP,turn),at.origin-Vector3.UP*.04)

func _meet() -> void:
	if _meeting: return
	for who in WAITING:
		if waits(who) and _driven>3. and absf(drive.speed)<.6 and meeting_point(who).origin.distance_to(drive.at)<20.:
			_meeting = who
			night.say("sol_lamp")

func heard(scene: String) -> void:
	if scene!="sol_lamp" or _meeting!="sol": return
	var who := _meeting
	_meeting = ""
	night.flag(who+"_in")
	night.board(who)
	play("door_far")
	side.gone(who)
	_seats()
	_stops()
	_driven = 0.

# What is said on the way. ----------------------------------------------------

func _once(scene: String) -> void:
	if said.has(scene): return
	said[scene] = true
	night.say(scene)

func _talk() -> void:
	if night.busy() or _meeting: return
	var riding := aboard()
	for who in riding:
		# After the axe one only hears the engine.
		var lines: Array = ON_THE_WAY.get(who,[]) if who!="owen" or not night.has("owen_axe") else []
		for i in lines.size():
			if not said.has(lines[i]):
				if _driven>70.+190.*i: _once(lines[i])
				return
	if full():
		if drive.refused: _once("ride_home_first")
		drive.refused = false
		return
	if trips==1 and _came=="yard": _once("ride_first")
	var on := drive.road
	if on=="first" and drive.way>0 and drive.where()>85. and drive.where()<150. and _calls("school"): _once("ride_school")
	if on=="bench" and drive.way>0 and drive.where()>560. and _calls("house"): _once("ride_alice_out")
	if _calls("motel") and spot("motel").distance_to(drive.at)<(420. if on=="highway" else 300.): _once("ride_ora_out")
	if on=="first" and _calls("cells") and spot("cells").distance_to(drive.at)<125.: _once("ride_dell_out")
	if on in ["poles","levee"] and _calls("kit"): _once("ride_kit_out")
	if night.has("exchange_called") and _driven>30.: _once("ride_exchange_out")

func _calls(id: String) -> bool: return night.has(id+"_called") and not night.has(id+"_done")

## The places she is wanted at now. Home, if somebody sits beside her or nobody waits.
func waiting() -> Array:
	var out := ["school","house","motel","cells","kit","exchange"].filter(_calls) if not full() else []
	return out if out else ["yard"]

func goal() -> String:
	if _meeting: return ""
	# The water has killed the engine, or she stands where somebody waits for her.
	if _drowned>=0. or drive.halted==near and near!="yard" and near in waiting() and _driven>20.: return "Get out. The door is on your left."
	if _first() and near in waiting() and _still>.5: return "Get out. The door is on your left."
	# Until she has driven for three seconds, and never again in this night.
	if _first() and not said.has("pedal"):
		return "Drive. Hold {gas}. The road steers. Let go and she stops." if player.holds else "Drive. Press {gas} once. The road steers. Press it again and she stops."
	# Whoever stands at a crossing and holds on needs to know why nothing moves, and what goes on.
	if _asked>2.:
		var on: Array = drive.pick(drive.road,drive.way,0.)
		if on.is_empty() or on[0] in drive.shut and on[1]>0: return "Look left or right, and drive on."
		# Without holding, the first press only takes the foot off.
		return "Look left or right, or press {gas} %s to go straight on." % ("again" if player.holds or not drive._held_down else "twice")
	# A save from the moment in which she gets out no longer knows where she came from.
	return "Stop for the man under the lamp." if waits("sol") and (_came=="motel" or _came=="" and "ora" in aboard()) else ""

## The first drive of the night, to the school.
func _first() -> bool: return trips==1 and _came=="yard" and _calls("school")

## The river stands before the old exchange.
func low() -> bool: return night.has("exchange_called")

func _depth() -> float:
	if not low() or drive.road!="poles" or drive.corner: return 0.
	return DEEP*(1.-smoothstep(0.,1.,absf(drive.where()-STOPS.exchange[1])/LOW))

## A few metres before the steps. The lamps burn on below the water for a while.
func _drown() -> void:
	_drowned = 0.
	night.flag("truck_lost")
	play("engine_dead")

func _lamps_left() -> float:
	if _drowned<0.: return 1.
	return clampf((9.-_drowned)/3.,0.,1.)*(1. if _drowned<4. or side.air.calm() or fmod(_drowned*3.1,1.)>.22 else .35)

## The next turn to the nearest place that waits.
func hints() -> Array:
	if _dead: return ["ride_no_bottle"]
	if _drowned>=0.: return []
	if _meeting or near in waiting(): return []
	var best := ["",INF]
	for id in waiting():
		var got := drive.guide(STOPS[id][0],STOPS[id][1])
		if got[1]<best[1]: best = got
	if best[0]=="": return []
	if trips<=1 and _calls("school") and drive.road=="lot" and drive.way<0: return ["ride_first_1","ride_first_2"]
	return [best[0]]

# Saves. ----------------------------------------------------------------------

func dump() -> Dictionary:
	# In the order of the alphabet, as a save gives it back.
	# Leaving the truck forgets where it was. The black right after a load does not.
	var on: bool = not (town.travelling and player.cinematic)
	return {"came":_came if on else "","dead":on and _drowned>=0.,"drive":drive.dump() if on else {},"driven":_driven if on else 0.,"known":drive.known.duplicate(),
		"said":said.duplicate(),"trips":trips}

func restore(data: Dictionary) -> void:
	trips = int(data.get("trips",0))
	said = data.get("said",{}).duplicate()
	drive.known = data.get("known",{}).duplicate()
	if data.get("drive",{}):
		drive.restore(data.drive)
		_driven = float(data.get("driven",0.))
		if data.get("dead",false): _drowned = 60.
		_back = true
