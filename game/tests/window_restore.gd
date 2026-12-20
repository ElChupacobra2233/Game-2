extends SceneTree
## Reject corrupt visual stages without manufacturing a call or dropping
## the actual people waiting behind it. No imports from a later chapter.
const Circuit=preload("res://afterimage/window.gd")
const Voice=preload("res://dialogue.gd")
const Shift=preload("res://sim/shift.gd")
var checks:=0
var failures:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func _initialize()->void:
	var circuit:=Circuit.new()
	var voice:=Voice.new()
	var shift:=Shift.new()
	var frozen:={"stage":"avoid","source":"red","seen":"true","elapsed":3.}
	frozen.make_read_only()
	var typed:Dictionary[String,int]={"stage":1,"elapsed":2,"source":12}
	for data in [null,42,typed,frozen,{"stage":["armed"],"source":[]},{"elapsed":NAN,"stage":"pending","source":"red","seen":{}},{"stage":"look","source":"red","elapsed":-4.},{"stage":"voice","source":3},{"stage":"done","source":"invalid","elapsed":INF}]:
		var clean:=circuit.setup(data)
		check(circuit.STATES.has(clean.stage) and clean.seen==false,"Malformed direction")
		check(is_finite(clean.elapsed) and clean.elapsed>=0.,"Invalid duration")
		circuit.reconcile(shift,{"receiver":""},voice)
		check(not circuit.active() and circuit.cue().is_empty(),"Warning with no transmission")
		check(not shift.state.seen.has(circuit.WARNING),"Bad data spent an opportunity")
	circuit.setup({"stage":"voice","source":"tape","elapsed":4.1})
	voice.queue=[{"id":circuit.CLIP},{"id":"bus_river_0"}]
	circuit.reconcile(shift,{"receiver":""},voice)
	check(voice.queue.size()==1 and voice.queue[0].id=="bus_river_0","Protected dispatch")
	check(circuit.data.stage=="idle","Unspent line")
	shift.state.seen[circuit.WARNING]=1.
	circuit.setup({})
	circuit.reconcile(shift,{"receiver":""},voice)
	check(circuit.data.stage=="done" and voice.queue.size()==1,"Spent line on a partially restored desk")
	print("Window memory • ",checks," checks • ",failures," failures")
	quit(int(failures!=0))
