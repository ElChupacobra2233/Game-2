extends "res://town/place.gd"
## The truck on the ring road. drive.gd moves it, cab.gd is what the driver sees
## of it, roadside.gd is what stands beside the road. This file knows the night:
## which roads the river has taken, where one can get out, who waits for a ride,
## and what is said on the way.

const Drive := preload("res://town/ride/drive.gd")
const Cab := preload("res://town/ride/cab.gd")
const Roadside := preload("res://town/ride/roadside.gd")
const PLAN := "res://town/ride/road.json"

## Where one can get out: road, metres, the name on the sign, how near is near.
const STOPS := {
	"yard":["lot",48.,"the station",20.],
	"cells":["first",294.,"the sheriff's office",22.],
	"school":["school",66.,"Bellwether Elementary",18.],
	"motel":["packing",115.,"the packing sheds",24.],
	"exchange":["levee",408.,"the old exchange",24.],
	"kit":["lane",181.,"Kit's house",18.],
	"house":["bench",436.,"the last house on West Bench",18.],
}
## Which way the truck stands when one comes out of a place for the first time.
const START := {
	"yard":["lot",-1,44.],"school":["school",-1,30.],"cells":["first",-1,290.],"motel":["packing",1,108.],
	"exchange":["levee",1,402.],"kit":["lane",-1,60.],"house":["bench",-1,430.],
}
## Water over a road: metres from its beginning, and the flags that bring it.
const FLOODS := {
	"cider":[62.,[]],"school":[44.,["school_done"]],
	"highway":[500.,["motel_done","cells_done"]],"lane":[118.,["kit_done"]],
}
const WAITING := {"sol":["motel_done","motel"],"lyle":["kit_done","mailbox"]}
const PEOPLE := ["owen","alice","ora","sol","dell","lyle"]
const ON_THE_WAY := {
	"owen":["ride_owen","ride_owen_2"],"alice":["ride_alice"],"ora":["ride_ora"],
	"dell":["ride_dell","ride_dell_2"],"lyle":["ride_lyle"],
}

var drive: Drive
var cab: Cab
var side: Roadside
var truck: Node3D
var plan := {}
var trips := 0
var said := {}
var parked := {}		# stop -> how the truck was left there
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
var _tyres := -1
var _meeting := ""

func build() -> void:
	_palette()
	plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	drive = Drive.new(plan.roads)
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_color = Color("7d93ad")
	environment.ambient_light_energy = .5
	environment.fog_enabled = true
	environment.fog_density = .008
	environment.fog_light_color = Color("0c141c")
	environment.background_color = Color("141b24")
	for id in FLOODS:
		if FLOODS[id][1].all(func(f: String) -> bool: return night.has(f)): drive.closed[id] = FLOODS[id][0]
	side = Roadside.new(); add_child(side)
	truck = Node3D.new(); add_child(truck)
	cab = Cab.new(); truck.add_child(cab)
	cab.make(self)
	named("door","Get out")
	_engine = loop("engine")
	_tyres = loop("tyres")
	loop("rain_roof")

func enter(door: String) -> Dictionary:
	_came = door.get_slice(WAY,0)
	if not _back:
		if _came in ["yard","station"]: trips += 1; _came = "yard"
		var start: Array = START.get(_came,START.yard)
		var left: Dictionary = parked.get(_came,{})
		if left and not drive.closed.has(left.road): drive.place(left.road,int(left.way),float(left.at))
		else: drive.place(start[0],start[1],start[2])
		_driven = 0.
		if not door.ends_with("station>ride"): play("door")
	_back = false
	side.make(self)
	dress(self)
	_seats()
	_place_truck(0.)
	return {"at":drive.at,"yaw":0.,"pitch":-.04,"torch":false}

func drives() -> bool: return true

func seat() -> Transform3D:
	return truck.transform*Transform3D(Basis.IDENTITY,Cab.EYE+Vector3(0.,_bob,0.))

func steer(forward: float, side_: float, dt: float) -> void:
	_look = wrapf(player.store().yaw,-PI,PI)
	drive.steer(forward,side_,_look,dt)
	_driven += absf(drive.speed)*dt
	_still = _still+dt if forward==0. and absf(drive.speed)<.1 else 0.
	_place_truck(dt)

func _place_truck(dt: float) -> void:
	truck.transform = drive.pose()
	if dt<=0.: return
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
	var turn: float = clampf(_bend()*2.6,-4.,4.) if drive.turning==0 else drive._hand*3.4*Drive.MOVES[drive.turning-1][0]
	cab.frame(dt,drive.speed,turn,drive.sign_,.75)
	cab.hour(_minutes())
	var v := clampf(absf(drive.speed)/16.,0.,1.)
	level(_engine,lerpf(-14.,-5.,v))
	level(_tyres,lerpf(-50.,-6.,sqrt(v)))
	side.frame(dt)
	_find_stop()
	_talk()
	_meet()

func _minutes() -> float: return 1427.+floorf(float(night.state.get("time",0.))/60.)

func _find_stop() -> void:
	near = ""
	for id in STOPS:
		var stop: Array = STOPS[id]
		if drive.closed.has(stop[0]) and id in ["school","kit"]: continue
		if spot(id).distance_to(drive.at)<stop[3]: near = id
	named("door","Get out at "+STOPS[near][2] if near else "Get out (nothing here)")

func spot(id: String) -> Vector3: return drive.beside(STOPS[id][0],STOPS[id][1]).origin

func use(what: String) -> bool:
	if what=="door":
		if near=="" or absf(drive.speed)>1.2:
			play("handle")
			return true
		var to := near
		parked[to] = {"road":drive.road,"way":drive.way,"at":drive.where()}
		play("door")
		town.go("ride>"+to)
		return true
	return false

# People. ---------------------------------------------------------------------

func aboard() -> Array: return night.state.get("aboard",[])

func _seats() -> void:
	var i := 0
	for who in aboard():
		cab.seat(self,who,i)
		i += 1

## Sol under the lamp, Lyle at the mailbox: somebody who stands there to be fetched.
func waits(who: String) -> bool:
	return night.has(WAITING[who][0]) and not night.has(who+"_in") and not who in aboard()

func meeting_point(who: String) -> Vector3:
	return drive.beside("packing",100.,-5.6).origin if who=="sol" else drive.beside("lane",16.,-4.6).origin

func _meet() -> void:
	if _meeting: return
	for who in WAITING:
		if waits(who) and absf(drive.speed)<.6 and meeting_point(who).distance_to(drive.at)<24.:
			_meeting = who
			night.say("sol_lamp" if who=="sol" else "lyle_lane")

func heard(scene: String) -> void:
	if not (scene=="sol_lamp" and _meeting=="sol" or scene=="lyle_lane" and _meeting=="lyle"): return
	var who := _meeting
	_meeting = ""
	night.flag(who+"_in")
	night.board(who)
	play("door_far")
	side.gone(who)
	_seats()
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
		var lines: Array = ON_THE_WAY.get(who,[])
		for i in lines.size():
			if not said.has(lines[i]):
				if _driven>70.+190.*i: _once(lines[i])
				return
	if riding: return
	if trips==1 and _came=="yard": _once("ride_first")
	var on := drive.road
	if on=="first" and drive.way>0 and drive.where()>200. and _calls("school"): _once("ride_school")
	if on=="bench" and drive.way>0 and drive.where()>40. and _calls("house"): _once("ride_alice_out")
	if on in ["packing","levee"] and _calls("motel") and spot("motel").distance_to(drive.at)<240.: _once("ride_ora_out")
	if on=="first" and drive.way>0 and drive.where()>90. and _calls("cells"): _once("ride_dell_out")
	if on in ["poles","orchard"] and _calls("kit"): _once("ride_kit_out")
	if night.has("exchange_called") and _driven>30.: _once("ride_exchange_out")
	if side.sedan and night.has("kit_called") and side.sedan.position.distance_to(drive.at)<14.: _once("car_near")

func _calls(id: String) -> bool: return night.has(id+"_called") and not night.has(id+"_done")

func goal() -> String:
	if _meeting: return ""
	for who in WAITING:
		if waits(who) and _came in ["motel","kit"]: return "Stop for the man under the lamp." if who=="sol" else "Stop for the man with the lantern."
	if aboard(): return "Drive back to the station."
	for id in ["school","house","motel","cells","kit","exchange"]:
		if _calls(id): return "Get out at "+STOPS[id][2]+"." if near==id else "Drive to "+STOPS[id][2]+"."
	return "Drive back to the station."

func hints() -> Array:
	if _calls("school") and trips<=1: return ["ride_first","ride_first_1","ride_first_2"]
	return []

# Saves. ----------------------------------------------------------------------

func dump() -> Dictionary:
	# In the order of the alphabet, as a save gives it back.
	var on: bool = not town.travelling	# Leaving the truck forgets where it was.
	return {"came":_came if on else "","drive":drive.dump() if on else {},"driven":_driven if on else 0.,"known":drive.known.duplicate(),
		"parked":parked.duplicate(true),"said":said.duplicate(),"trips":trips}

func restore(data: Dictionary) -> void:
	trips = int(data.get("trips",0))
	said = data.get("said",{}).duplicate()
	parked = data.get("parked",{}).duplicate(true)
	drive.known = data.get("known",{}).duplicate()
	if data.get("drive",{}):
		drive.restore(data.drive)
		_driven = float(data.get("driven",0.))
		_back = true
