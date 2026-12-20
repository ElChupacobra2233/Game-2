extends SceneTree
## The glass only reports the present road. Simulate the actual phone,
## radio and rescue routes, then seek either side of the crossing.
const Shift := preload("res://sim/shift.gd")
const Storm := preload("res://storm/storm.gd")
const WARN := ["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]
const MEDIC := ["dial:3103","medic_go","hangup"]
var checks := 0
var failures := 0

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=6: push_error(label)

func _traffic(s: Shift, steady := false) -> Vector4:
	return Storm.ridge_traffic({"vehicles":s.town.vehicles,"context":s.state},s.time,steady)

func _drive(s: Shift, steps: Array) -> void:
	for step in steps: s.act(step)

func _route(name: String) -> void:
	var sim := Shift.new()
	sim.tick(Shift.BUS)
	_drive(sim,["red","hangup"])
	if name in ["direct","boots","clinic"]:
		_drive(sim,WARN)
	elif name=="escort":
		_drive(sim,["map","pin:Cider","radio:155.7","intercept"])
		_check(sim.town.vehicles["Bus 7"]=="low road","No early escort")
		_check(_traffic(sim)==Vector4.ZERO,"Forecast lit a truck that hasn't left")
	sim.tick(Shift.MEDIC-sim.time)
	_drive(sim,["red","hangup"])
	if name in ["clear","late","backup"]:
		_drive(sim,MEDIC)
		if name!="clear": _drive(sim,WARN)
	if name in ["boots","backup"]: _drive(sim,["radio:154.3","fire_run"])
	sim.tick(1499.94-sim.time)
	_check(_traffic(sim)==Vector4.ZERO,name+" entered the cut before the bridge fell")
	sim.tick(1525.25-sim.time)
	if name=="clinic": _drive(sim,["dial:6211","motel_clinic","hangup"])
	var first := _traffic(sim)
	var steady := _traffic(sim,true)
	var bus := name not in ["clear","lost"]
	var ambulance := name not in ["boots","lost"]
	_check((first.x>0.)==bus and (first.y>0.)==ambulance,name+" wrong vehicles at 00:12:25")
	if name=="clinic": _check(sim.state.medic_route=="clinic","Clinic did not open")
	if name in ["boots","backup"]:
		_check(sim.state.medic_route=="catwalk","Fire 2 was never sent")
	if name=="backup":
		_check(sim.state.ambulance_sent,"No ambulance was present before the foot route")
	var save := sim.dump()
	sim.tick(.34)
	var second := _traffic(sim)
	_check(steady.w==_traffic(sim,true).w and (not ambulance or is_equal_approx(steady.w,.67)),
			"Reduced flashes left a moving beacon")
	if ambulance: _check(absf(first.w-second.w)>.01,"Beacon stalled")
	sim.tick(1568.22-sim.time)
	var caught := _traffic(sim)
	sim.tick(97.1)
	var climbing := _traffic(sim)
	if bus and ambulance:
		_check(first.x-first.y>caught.x-caught.y,"Medic 3 never caught the bus")
		_check(caught.x>caught.y and is_equal_approx(caught.x-caught.y,climbing.x-climbing.y),
				"Medic 3 overtook the bus on the one-lane road")
	if name=="clear":
		_check(caught.y>first.y and caught.x==.0,"Clear ambulance failed to cross")
		_check(climbing==Vector4.ZERO,"Rescuer remained visible after arrival")
	sim.tick(1860.-sim.time)
	_check(_traffic(sim)==Vector4.ZERO,"Open road after the medical case")
	sim.restore(save)
	_check(_traffic(sim)==first,name+" drifted on restore")
	_check(sim.dump()==save,"Reading traffic changed the dispatch record")

func _initialize() -> void:
	for name in ["direct","escort","boots","clinic","lost","clear","late","backup"]:
		_route(name)
	for excluded in [{"title":true},{"chapter":3}]:
		excluded["vehicles"]={"Bus 7":"Ridge Cut","Medic 3":"blocked"}
		_check(Storm.ridge_traffic(excluded,1570.,false)==Vector4.ZERO,"Title or campaign inherited the blockage")
	print("Ridge traffic ",checks," checks, ",failures," failures")
	quit(int(failures>0))
