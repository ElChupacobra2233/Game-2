extends SceneTree
# Drives the town without a picture, and asks for the way from everywhere.
#   godot --headless --path game -s ../tools/town/ride/drive_test.gd
const Drive := preload("res://town/ride/drive.gd")
const Ride := preload("res://town/ride/place.gd")
const LOOK := {"way_left":1.2,"way_right":-1.2,"way_on":0.}
var plan := {}
var bad := 0
var shown := 0
func check(ok: bool, what: String) -> void:
	if not ok: bad += 1
	if not ok and shown<40 or ok: print(("ok    " if ok else "FAIL  ")+what)
	if not ok: shown += 1

func _init() -> void:
	plan = JSON.parse_string(FileAccess.get_file_as_string("res://town/ride/road.json")).roads
	_steer()
	_words()
	_obey()
	_again()
	print("Drive: %d failed" % bad)
	quit(1 if bad else 0)

func truck(id: String, way: int, at: float, closed := {}, stops := []) -> Drive:
	var d := Drive.new(plan)
	d.closed = closed
	for stop in stops: d.halts.append(Ride.halt(stop))
	d.place(id,way,at)
	return d

func hold(d: Drive, seconds: float, look := 0., forward := 1.) -> void:
	for i in int(seconds*60.): d.steer(forward,0.,look,1./60.)

func _steer() -> void:
	# Out of the lot and round the ring, both ways, looking where the hints say.
	for first in [1.2,-1.2]:
		var d := truck("lot",-1,45.)
		var jump := 0.; var twist := 0.; var t := 0.; var seen := []; var last := ""; var since := 0.
		while t<600. and seen.size()<7:
			var look: float = first if d.road=="lot" else 0.
			if d.road!="lot":
				for l in [0.,1.2,-1.2]:
					var n := d.pick(d.road,d.way,l)
					if n and n[0] in ["first","highway","levee","poles","home"]: look = l; break
			var was: Vector3 = d.at; var h: Vector3 = d.head
			d.steer(0. if d.speed<.05 and fmod(t,1.)<.1 else 1.,0.,look,1./60.)
			jump = maxf(jump,d.at.distance_to(was)-absf(d.speed)/60.); twist = maxf(twist,h.angle_to(d.head)*60.)
			t += 1./60.
			if d.road!=last: seen.append("%s %.0fs"%[d.road,t-since]); since = t; last = d.road
		print("round: ",seen,"  %.0f s, %.0f m"%[t,d.odometer])
		check(seen.size()==7,"comes round")
		check(jump<.12,"no jump (%.3f m)"%jump)
		check(twist<1.6,"no jerk (%.2f rad/s)"%twist)
	# Turn round on every road, stopped at two spots, over either shoulder.
	var worst := 0.
	for id in plan:
		if plan[id].line.size()<25: continue
		for share in [.35,.6]:
			for look in [2.6,-2.6]:
				var d := truck(id,1,0.)
				d.place(id,1,share*d.length(id))
				var was: Vector3 = d.at; var steps := 0
				while (steps==0 or d.turning>0) and steps<3000: d.steer(1.,0.,look,1./60.); steps += 1
				check(d.way==-1 and d.turning==0 and d.road==id and d.at.distance_to(was)<16.,"turns round on "+id) if d.way!=-1 or d.road!=id or d.at.distance_to(was)>=16. else null
				worst = maxf(worst,d.beside(id,d.where()).origin.distance_to(d.at))
				var a: Vector3 = d.at
				hold(d,.5)
				if a.distance_to(d.at)<.1: check(false,"drives on after turning on "+id)
	check(worst<6.,"turning stays on the road and its shoulder (%.1f m from the middle)"%worst)
	# Water: a look at it, then she turns by herself.
	var wet := {"highway":Vector2(560.,700.)}
	var d := truck("highway",1,400.,wet)
	var nearest := 0.
	for i in 1200:
		d.steer(1.,0.,0.,1./60.)
		if d.turning>0: break
		nearest = maxf(nearest,d.where())
	check(absf(nearest-(560.-Drive.STAND))<1.5 and d.turning>0,"stops before the water and turns (%.1f)"%nearest)
	hold(d,14.)
	check(d.way==-1 and d.where()<540.,"and drives away from it (%.0f)"%d.where())
	d = truck("highway",-1,760.,wet)
	nearest = 999.
	while d.turning==0 and nearest>600.: d.steer(1.,0.,0.,1./60.); nearest = minf(nearest,d.where())
	check(absf(nearest-(700.+Drive.STAND))<1.5,"and from the other side (%.1f)"%nearest)
	d = truck("bench",1,300.)
	hold(d,120.)
	check(d.way==-1 or d.road!="bench","turns round at the end of West Bench")
	var e := Drive.new(plan); e.restore(d.dump())
	check(e.at.distance_to(d.at)<.3,"comes back from a save (%.2f)"%e.at.distance_to(d.at))
	d = truck("first",1,100.); hold(d,5.,0.,-1.)
	check(d.where()<95. and d.where()>75.,"backs up slowly")
	# Crossings.
	d = truck("home",1,30.); hold(d,20.)
	check(d.road=="home" and d.speed<.05 and d.asks(),"stops at a crossing when nobody looks (%s %.0f)"%[d.road,d.where()])
	d.steer(0.,0.,0.,1./60.); hold(d,4.)
	check(d.road=="bench","and goes straight on when told again (%s)"%d.road)
	d = truck("first",1,300.); hold(d,20.)
	check(d.road=="first" and d.asks(),"waits at the highway")
	d.steer(0.,0.,0.,1./60.); hold(d,3.)
	check(d.road=="first","does not guess where nothing lies ahead")
	hold(d,4.,.6)
	check(d.road=="school","and turns left when somebody looks there")
	d = truck("poles",1,600.); hold(d,30.)
	check(d.road=="poles","does not shoot past our lot")
	d = truck("highway",1,600.,{"cider":Vector2(100.,224.)}); hold(d,30.,.4)
	check(d.road=="fire","a small look left is Fire 2, not the bridge (%s)"%d.road)
	# Places.
	for id in Ride.STOPS:
		var stop: Array = Ride.STOPS[id]
		for way in ([1] if stop[1]>plan[stop[0]].line.size()*3.-60. or stop[0]=="lot" else [1,-1]):
			d = truck(stop[0],way,stop[1]-way*minf(120.,stop[1]-1. if way>0 else 999.),{},[id])
			hold(d,40.)
			check(d.halted==id and absf(d.where()-stop[1])<1.5 and d.speed<.05,"turns in at %s, way %d (%.1f of %.1f)"%[id,way,d.where(),stop[1]])
			check(absf((d.at-d.beside(stop[0],stop[1]).origin).length()-absf(stop[4]))<.4 or stop[4]==0.,"stands in its turnout")
			var was: Vector3 = d.at
			hold(d,1.,0.,0.); hold(d,4.)
			check(d.at.distance_to(was)>2. or id=="yard","and drives on from "+id)

## Every state of the closed roads.
func _waters() -> Array:
	var out := []
	for mask in 32:
		var closed := {"cider":Ride.flood("cider","")}
		var i := 0
		for id in ["school","fire","highway","lane","bench"]:
			if mask&(1<<i) and id!="bench": closed[id] = Ride.flood(id,"")
			i += 1
		if not mask&16: out.append(closed)
	return out

## Whoever does what he says at the next crossing gets nearer, from everywhere,
## to everything, whatever is closed.
func _words() -> void:
	var asked := 0
	var none := 0
	for closed: Dictionary in _waters():
		for goal in Ride.STOPS:
			var stop: Array = Ride.STOPS[goal]
			if closed.has(stop[0]): continue
			for id in plan:
				for way in [1,-1]:
					for share in [.02,.3,.5,.8,.98]:
						var d := truck(id,way,0.,closed)
						var at: float = share*d.length(id)
						d.place(id,way,at)
						if closed.has(id) and d.where()>closed[id].x-9. and d.where()<closed[id].y+9.: continue
						var got := d.guide(stop[0],stop[1])
						asked += 1
						# On the far side of the water only a boat helps.
						if got[0]=="":
							none += 1
							if not (closed.has(id) and d.where()>closed[id].y and id!="highway"): check(false,"no way from %s %.0f to %s"%[id,d.where(),goal])
							continue
						if got[0]=="way_back":
							d.place(id,-way,d.where())
							var other := d.guide(stop[0],stop[1])
							if other[0]=="way_back" or other[1]>got[1]+1.: check(false,"turned round on %s for %s, and then: %s"%[id,goal,other])
							continue
						if d.road==stop[0] and (stop[1]-d.where())*d.way>=0. and absf(got[1]-absf(stop[1]-d.where()))<.1:
							if got[0]!="way_on": check(false,"it lies ahead on %s, and he says %s"%[id,got[0]])
							continue
						var next := d.pick(id,way,LOOK[got[0]])
						if next.is_empty(): check(false,"%s on %s to the %s leads nowhere (to %s)"%[got[0],id,way,goal]); continue
						var rest: float = (d.length(id)-d.where() if way>0 else d.where())
						d.place(next[0],next[1],0. if next[1]>0 else 9999.)
						var after := d._onward(next[0],next[1],0. if next[1]>0 else d.length(next[0]),stop[0],stop[1])
						if absf(after[0]+rest-got[1])>1.: check(false,"%s on %s %d for %s: %.0f m became %.0f"%[got[0],id,way,goal,got[1],after[0]+rest])
	check(asked>5000,"asked for the way %d times, %d of them from behind water"%[asked,none])

## And somebody who only does what he says gets there.
func _obey() -> void:
	var trips := 0
	var longest := 0.
	for closed: Dictionary in _waters():
		for goal in Ride.STOPS:
			var stop: Array = Ride.STOPS[goal]
			if closed.has(stop[0]): continue
			for start in [["lot",-1,45.],["bench",1,500.],["levee",-1,200.],["first",-1,200.]]:
				if (trips*7+3)%3 and closed.size()>2: trips += 1; continue
				trips += 1
				var d := truck(start[0],start[1],start[2],closed,[goal])
				var t := 0.
				while d.halted=="" and t<500.:
					var word: String = d.guide(stop[0],stop[1])[0]
					var look: float = 2.7 if word=="way_back" else LOOK.get(word,0.)
					# To turn round he stops first. At a crossing he presses again.
					var go := 1. if d.turning>0 or word!="way_back" or d.speed<.3 else 0.
					if word!="way_back" and d.speed<.05 and fmod(t,.8)<.1: go = 0.
					d.steer(go,0.,look,1./20.)
					t += 1./20.
				longest = maxf(longest,t)
				if d.halted!=goal: check(false,"%s to %s with %s closed ends at %s %.0f"%[start[0],goal,closed.keys(),d.road,d.where()])
	check(trips>0,"obeyed him on %d trips, the longest took %.0f s"%[trips,longest])

## Back to a place she has just left, and a save made in a turnout.
func _again() -> void:
	var missed := []; var moved := []
	for id in Ride.STOPS:
		if id=="yard": continue
		var stop: Array = Ride.STOPS[id]
		var way := 1 if stop[1]>40. else -1
		var d := truck(stop[0],way,clampf(stop[1]-way*60.,5.,9999.),{},[id])
		hold(d,30.)
		if d.halted!=id: missed.append(id+" at first"); continue
		var twin := truck("lot",-1,45.,{},[id])
		twin.restore(JSON.parse_string(JSON.stringify(d.dump())))
		twin.settle()
		if twin.at.distance_to(d.at)>.05 or twin.halted!=id: moved.append("%s %.2f m"%[id,twin.at.distance_to(d.at)])
		for each: Drive in [d,twin]:
			hold(each,.2,0.,0.)
			for i in 900:
				if absf(each.where()-stop[1])>16. or each.road!=stop[0]: break
				each.steer(1.,0.,0.,1./60.)
			if each.road!=stop[0]: continue		# Too near to the crossing to turn before it
			hold(each,3.,0.,0.)
			var was: int = each.way
			for i in 3000:
				each.steer(1.,0.,2.7 if each.way==was and each.turning==0 else 0.,1./60.)
				if each.halted==id: break
			if each.halted!=id: missed.append(id)
	check(missed.is_empty(),"turned back after sixteen metres, she stops there again %s"%[missed])
	check(moved.is_empty(),"a save in a turnout stands in it again %s"%[moved])
	# Just got in and not moved yet: beside the lane, and the place is behind her.
	var d := truck("bench",-1,Ride.STOPS.house[1],{},["house"])
	d.aside(Ride.STOPS.house[4]); d._skip = "house"
	var twin := truck("lot",-1,45.,{},["house"])
	twin.restore(JSON.parse_string(JSON.stringify(d.dump()))); twin.settle()
	hold(twin,3.)
	check(twin.halted=="" and absf(twin.where()-Ride.STOPS.house[1])>3.,"a save right after getting in drives on")
	twin.restore({"at":300.,"road":"bench","way":1,"odometer":5.}); twin.settle()
	check(twin.road=="bench" and twin._skip=="" and twin.halted=="","a save of the delivered version loads")
