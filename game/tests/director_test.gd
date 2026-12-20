extends SceneTree
var fired := []
var failed := 0
var total := 0

func _init() -> void:
	call_deferred("run")

func check(value:bool, label:String) -> void:
	total+=1
	if not value:
		failed+=1
		push_error(label)

func run() -> void:
	var shift := preload("res://sim/shift.gd").new()
	var director := preload("res://director.gd").new()
	var player := preload("res://dispatcher.gd").new()
	root.add_child(player)
	player.set_physics_process(false)
	var items := {"receiver":"","frequency":"155.7","cabinet":true}
	director.sound.connect(func(id): fired.append(id))
	shift.tick(960)
	director.frame(50,shift,player,items,"",false)
	check(fired.is_empty(),"No distraction during ring")
	shift.act("red")
	shift.act("hangup")
	shift.act("dial:2174")
	shift.act("bus_hazard")
	shift.act("crossing:Cider")
	shift.act("bus_warn")
	shift.act("hangup")
	player.target = "window"
	director.frame(15,shift,player,items,"",false)
	check(fired==["creak"],"Out of sight creak")
	director.frame(15,shift,player,items,"",false)
	check(fired.size()==1,"No repetition")
	shift.tick(360)
	shift.act("red")
	shift.act("hangup")
	player.position.z=3.6
	director.frame(5,shift,player,items,"",false)
	for _i in 4: director.footfall(shift,player.position)
	director.frame(.66,shift,player,items,"",false)
	check(fired.size()==1,"Trailing step delayed")
	director.frame(.02,shift,player,items,"",false)
	check(fired.back()=="wet_step","Trailing step")
	shift.act("breaker")
	director.frame(15,shift,player,items,"",false)
	check(items.frequency=="150.9","Power cut picks up the old line")
	shift.tick(570)
	shift.act("red")
	shift.act("hangup")
	player.position.z=1.24
	director.frame(20,shift,player,items,"",false)
	check(not items.cabinet,"File cabinet shifted while looking away")
	items.cabinet=true
	var other := preload("res://director.gd").new()
	other.restore(director.memory)
	other.frame(20,shift,player,items,"",false)
	check(items.cabinet,"Restore latches")
	print("Director ",total," checks, ",failed," failures")
	quit(int(failed>0))
