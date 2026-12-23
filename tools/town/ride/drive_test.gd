extends SceneTree
# Drives the ring and both spurs without a picture.
#   godot --headless --path game -s ../tools/town/ride/drive_test.gd
const Drive := preload("res://town/ride/drive.gd")
var bad := 0
func check(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print(("ok    " if ok else "FAIL  ")+what)
func _init() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://town/ride/road.json")).roads
	# Look -1 right, 0 ahead, 1 left at the named node.
	for round_ in [["clockwise",{"gate":1.}],["against",{"gate":-1.}]]:
		var d := Drive.new(plan)
		d.place("lot",-1,45.)
		var t := 0.; var seen := []; var last := ""; var jump := 0.; var twist := 0.; var since := 0.
		while t<600.:
			var node := d.goal_node()
			var look: float = round_[1].get(node,0.) if d.road=="lot" else 0.
			# Stay on the ring at every fork.
			if d.road!="lot":
				for l in [0.,1.,-1.,1.6,-1.6]:
					var n: Array = d.choose(l,0.)
					if n and n[0] in ["first","highway","levee","poles","home"]: look = l; break
			var was: Vector3 = d.at; var h: Vector3 = d.head
			d.steer(1.,0.,look,1./60.)
			jump = maxf(jump,d.at.distance_to(was)-absf(d.speed)/60.); twist = maxf(twist,h.angle_to(d.head)*60.)
			t += 1./60.
			if d.road!=last:
				seen.append("%s %.0fs"%[d.road,t-since]); since = t; last = d.road
				if seen.size()>6: break
		print(round_[0],": ",seen,"  %.0f s, %.0f m"%[t,d.odometer])
		check(seen.size()>6 and d.road==String(seen[1]).get_slice(" ",0),round_[0]+" comes round")
		check(jump<.12,"no jump (%.3f m)"%jump)
		check(twist<1.6,"no jerk (%.2f rad/s)"%twist)
	# Turn round on every road, stopped at three spots.
	var worst := 0.
	for id in plan:
		if plan[id].line.size()<15: continue
		for share in [.35,.6]:
			for look in [2.6,-2.6]:
				var d := Drive.new(plan)
				d.place(id,1,share*d.length(id))
				var was: Vector3 = d.at; var steps := 0
				while (steps==0 or d.turning>0) and steps<3000: d.steer(1.,0.,look,1./60.); steps += 1
				if d.way!=-1 and d.turning==0 and d.road==id or d.at.distance_to(was)>16.: check(false,"turns round on "+id)
				var side: float = d.beside(id,d.where()).origin.distance_to(d.at)
				worst = maxf(worst,side)
				var a: Vector3 = d.at
				for i in 30: d.steer(1.,0.,0.,1./60.)
				if a.distance_to(d.at)<.1: check(false,"drives on after turning on "+id)
	check(worst<6.,"turning stays on the road and its shoulder (%.1f m from the middle)"%worst)
	# Water, dead ends, saves.
	var d := Drive.new(plan)
	d.closed = {"highway":560.}
	d.place("highway",1,400.)
	for i in 4500: d.steer(1.,0.,0.,1./60.)
	check(absf(d.where()-551.)<1.5 and d.speed<.05,"stops before the water (%.1f)"%d.where())
	d.place("bench",1,300.)
	for i in 4500: d.steer(1.,0.,0.,1./60.)
	check(d.where()>d.length("bench")-5.,"stops at the end of West Bench (%.1f of %.1f)"%[d.where(),d.length("bench")])
	var e := Drive.new(plan); e.restore(d.dump())
	check(e.at.distance_to(d.at)<.05,"comes back from a save")
	d.place("first",1,100.)
	for i in 300: d.steer(-1.,0.,0.,1./60.)
	check(d.where()<95. and d.where()>75.,"backs up slowly")
	d.place("lot",-1,10.)
	for turn in [[1.,"home"],[-1.,"poles"]]: check(d.choose(turn[0],0.)[0]==turn[1],"out of the lot to "+turn[1])
	check(d.choose(0.,0.).is_empty(),"does not guess where nothing lies ahead")
	d.place("first",1,300.)
	for i in 1500: d.steer(1.,0.,0.,1./60.)
	check(d.road=="first" and d.speed<.05 and d.asks(),"waits at the highway (%.1f)"%d.where())
	for i in 400: d.steer(1.,0.,1.2,1./60.)
	check(d.road=="school","and turns left when told")
	d.place("home",1,30.)
	for i in 700: d.steer(1.,0.,0.,1./60.)
	check(d.road=="first","follows the ring north by itself (%s)"%d.road)
	print("Drive: %d failed"%bad)
	quit(1 if bad else 0)
