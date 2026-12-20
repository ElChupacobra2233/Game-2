extends RefCounted
## Short, local observations of ordinary work. No journal text, sound, input
## history, device identifiers or world coordinates persist in this record.
## Dispatch owns decisions. Only the person on the return sees these counters.
const TOOLS := ["red","beige","atlas","notes","radio","crt","tape","lamp","switch",
		"drawer","cabinet","door","peephole","strike","breaker","photo","watch","fan"]
const AREAS := ["desk","archive","west","passage","threshold","floor"]
const MOTIONS := ["","left","right","write","listen","turn"]
const SAMPLE := .125
const END := 8.85
const LEAVE := 1.37
var data := {}
var _step := .0
var _inside := 0
var _outside := 0
var _last_area := ""
var _dwell := 0
var _gone := .0

func _number(raw:Variant,limit:float) -> float:
	if raw is float or raw is int:
		return clampf(float(raw),0.,limit) if is_finite(raw) else .0
	return .0

func setup(raw:Variant = {}) -> Dictionary:
	var saved:Dictionary = raw if raw is Dictionary else {}
	data = {"gaze":[],"used":{},"visits":{},"checks":int(_number(saved.get("checks"),9999)),
		"glass":saved.get("glass") is bool and saved.glass,"area":"","last":"","film":"","time":.0,
		"logbook":saved.get("logbook") is bool and saved.logbook,
		"angle":.0,"pause":.0,"seen":saved.get("seen") is bool and saved.seen}
	for key in ["last","film"]:
		var value:Variant = saved.get(key)
		if value is String and value in MOTIONS: data[key]=value
	if data.film!="":
		data.time=_number(saved.get("time"),END)
		data.pause=_number(saved.get("pause"),1.3)
		var angle:Variant = saved.get("angle")
		if (angle is float or angle is int) and is_finite(angle):
			data.angle=clampf(float(angle),-.57,.57)
	if saved.get("area") is String and saved.area in AREAS: data.area=saved.area
	for bucket in ["used","visits"]:
		var values:Variant=saved.get(bucket)
		if not values is Dictionary: continue
		for tag in (TOOLS if bucket=="used" else AREAS):
			var count:=int(_number(values.get(tag),9999))
			if count>0: data[bucket][tag]=count
	var gaze:Variant=saved.get("gaze")
	for i in 8:
		var ticks:=int(_number(gaze[i],120000)) if gaze is Array and gaze.size()==8 else 0
		data.gaze.append(ticks)
	_step=.0
	_outside=0
	_inside=3 if data.glass else 0
	_gone=.0
	_last_area=data.area
	_dwell=0
	return data

func _count(bank:Dictionary,key:String) -> void:
	bank[key]=mini(9999,int(bank.get(key,0))+1)

func use(id:String) -> void:
	if id=="map": id="atlas"
	if id not in TOOLS: return
	_count(data.used,id)
	match id:
		"red": data.last="right"
		"beige": data.last="left"
		"notes","atlas":
			data.last="write"
			# Keep the gesture in progress even if the player leaves
			# the trolley and checks a different sheet before returning.
			if data.film=="": data.logbook=id=="notes"
		"radio","tape": data.last="listen"
		"door","peephole","strike","switch": data.last="turn"

func _area(p:Vector3) -> String:
	if p.z>5.92: return "threshold"
	if p.z>3.84: return "passage"
	if p.x< -1.51: return "west"
	if p.x>1.5: return "archive"
	if p.z<1.72: return "desk"
	return "floor"

func _through(p:Vector3,aim:Vector3) -> bool:
	# Use the centre of a deliberate look. Seeing a sliver of forest while
	# reading the desktop never counts. Both glass banks share this latch.
	if p.z>=3.96: return false
	if aim.z<-.035:
		var north:=p+aim*((-1.7-p.z)/aim.z)
		if north.y>.858 and north.y<2.142 and north.x> -2.08 and north.x<1.16: return true
	if aim.x<-.035:
		var west:=p+aim*((-3.7-p.x)/aim.x)
		if west.y>.946 and west.y<2.41 and west.z> -1.23 and west.z<1.71: return true
	return false

func sample(dt:float,cam:Camera3D,modal:String,oriented:bool) -> void:
	if not is_instance_valid(cam) or not oriented: return
	# The survey and inspection lenses are placed by the station. Counting
	# their direction as an intentional look would bias every saved game.
	_step+=clampf(dt,0.,.5)
	if _step<SAMPLE: return
	var steps:=floori(_step/SAMPLE)
	_step-=steps*SAMPLE
	var free:=modal==""
	var here:=cam.global_position
	var ray:=-cam.global_basis.z
	var looking:=modal=="window" or (free and _through(here,ray))
	if looking:
		_outside=0
		_inside=mini(3,_inside+steps)
		if _inside>=3 and not data.glass:
			data.glass=true
			data.checks=mini(data.checks+1,9999)
	else:
		_inside=0
		_outside=mini(7,_outside+steps)
		if _outside>=7: data.glass=false
	if not free: return
	if absf(ray.y)<.94:
		var i:=posmod(roundi(atan2(ray.x,-ray.z)*4./PI),8)
		data.gaze[i]=mini(120000,data.gaze[i]+steps)
	var area:=_area(here)
	if area!=_last_area:
		_last_area=area
		_dwell=0
	_dwell=mini(3,_dwell+steps)
	if _dwell>=3 and area!=data.area:
		data.area=area
		_count(data.visits,area)

func _begin(state:Dictionary) -> void:
	# Repeat a real action. Recent actions break ties, including the hand
	# used for a phone. A count of visits can never choose a fictional call.
	var next:String=data.last
	var peak:=0
	for motion:String in ["left","right","write","listen","turn"]:
		var score:=0
		for tool:String in {"left":["beige"],"right":["red"],"write":["notes","atlas"],
				"listen":["radio","tape"],"turn":["door","peephole","strike","switch"]}[motion]:
			score+=int(data.used.get(tool,0))
		var weight:=2*mini(4,score)+int(data.last==motion)
		if weight>peak:
			peak=weight
			next=motion
	if next=="": next="turn"
	data.film=next
	# Preserve the direction of a familiar glance before the actor looks
	# behind her. Frequent checks make the moment of stillness longer.
	var left:float=data.gaze[7]+data.gaze[6]+data.gaze[5]
	var right:float=data.gaze[1]+data.gaze[2]+data.gaze[3]
	var bias:float=.37*(left-right)/maxf(left+right,8.)
	if data.used.get("lamp",0)>0: bias-=.095
	if data.visits.get("west",0)>1: bias+=.1
	data.angle=clampf(bias,-.57,.57)
	var route:float=.28 if state.get("bus_route","")=="Ridge" else .0
	if state.get("bus_result","")=="lost": route=.49
	data.pause=clampf(.106*mini(5,data.checks)+route+.091*mini(3,data.visits.get("passage",0)),.0,1.3)

func showing() -> bool:
	# A quick glance can be continued later. It must not reserve the
	# entire night if the player goes back to work after the first frame.
	return data.film!="" and not data.seen and _gone<LEAVE

func watch(dt:float,engaged:bool,clear:bool,state:Dictionary) -> bool:
	if data.seen or dt<=0.: return false
	if not engaged or not clear:
		if not showing(): return false
		_gone+=minf(dt,.25)
		# A switch between the tube and the large readable view isn't
		# leaving the room. After a glimpse of the coat it cannot restart.
		if _gone>=LEAVE and data.time>=4.7+data.pause:
			data.seen=true
			return true
		return false
	_gone=.0
	if data.film=="": _begin(state)
	data.time=minf(END,data.time+minf(.18,dt))
	if data.time>=END:
		data.seen=true
		return true
	return false

func screen() -> Dictionary:
	if data.film=="" or data.seen: return {}
	var t:float=data.time
	# An ordinary action, a pause, a glance down the hall. The coat only
	# closes the distance after the seated figure has stopped listening.
	var delayed:=t-clampf(t-2.52,.0,data.pause)
	var lean:=smoothstep(4.14,5.81,delayed)*(1.-smoothstep(6.13,7.41,delayed))
	return {"gesture":data.film,"glance":data.angle,"acted":delayed,"lean":lean,"logbook":data.logbook}
