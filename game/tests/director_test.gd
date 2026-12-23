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
	for _i in 6: director.footfall(shift,player.position)
	check(not director.memory.has("pursuit"),"No extra step on the way to the video cart")
	player.position.z=5.1
	director.frame(5,shift,player,items,"",false)
	for _i in 4: director.footfall(shift,player.position)
	director.frame(.66,shift,player,items,"",false)
	check(fired.size()==1,"Trailing step delayed")
	director.frame(.02,shift,player,items,"",false)
	check(fired.back()=="wet_step","Trailing step")
	shift.act("breaker")
	director.frame(15,shift,player,items,"",false)
	check(fired.back()=="wet_step","No overlay on a recent footstep")
	director.frame(16,shift,player,items,"",false)
	check(items.frequency=="155.7" and fired.back()=="static","Power cut leaves the working channel usable")
	shift.tick(570)
	shift.act("red")
	shift.act("hangup")
	player.position.z=1.24
	director.frame(32,shift,player,items,"",false,true)
	check(items.cabinet,"No movement during standby or the silent interval")
	director.frame(20,shift,player,items,"",false)
	check(not items.cabinet,"File cabinet shifted while looking away")
	items.cabinet=true
	var other := preload("res://director.gd").new()
	other.restore(director.memory)
	other.frame(20,shift,player,items,"",false)
	check(items.cabinet,"Restore latches")
	var fresh:=preload("res://director.gd").new()
	var story:=preload("res://sim/shift.gd").new()
	story.tick(960.)
	for event in ["red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]: story.act(event)
	player.target=""
	fresh.frame(65,story,player,items,"",false)
	player.target="window"
	fresh.frame(.18,story,player,items,"",false)
	check(not fresh.memory.has("answered"),"Only time spent actually looking")
	fresh.frame(4.,story,player,items,"",false)
	player.camera.rotation.x=-.3
	fresh.frame(1.3,story,player,items,"",false)
	check(not fresh.memory.has("answered"),"Pitch releases the gaze")
	fresh.frame(4.,story,player,items,"",false)
	check(fresh.memory.has("answered"),"Deliberate window pause")
	player.camera.rotation.x=.0
	for archived in [false,true]:
		var target:=Vector3(2.86 if archived else 2.21,.985,3.44)
		player.camera.look_at(target)
		check(not fresh._drawer_hidden(player.camera,archived),"Observed tray")
		player.camera.look_at(player.camera.global_position+Vector3.FORWARD)
		check(fresh._drawer_hidden(player.camera,archived),"Tray behind operator")
	var waiting:=preload("res://director.gd").new()
	waiting.postpone(39.)
	player.target=""
	story.state.read.relay=true
	story.state.relay_result="saved"
	player.camera.look_at(Vector3(.811,1.48,7.172))
	waiting.frame(10.,story,player,items,"",false)
	check(waiting.at_clock==.0 and not waiting.memory.has("punched"),"A watched clock stays unchanged")
	player.camera.look_at(player.camera.global_position+Vector3.FORWARD)
	waiting.frame(8.91,story,player,items,"",false)
	check(not waiting.memory.has("punched"),"Allow nine seconds away")
	waiting.frame(.1,story,player,items,"",false,true)
	check(waiting.at_clock==.0,"A pause resets unattended time")
	waiting.frame(9.1,story,player,items,"",false,false,true)
	check(waiting.memory.has("punched") and waiting.memory.hold>9.,"Physical stamp is independent of audio cooldown")
	check(waiting.quiet==.0,"The power-cut hush does not count toward the next sound")
	story.state.campaign=true
	story.state.coat={"stage":"floor"}
	for hushed in [false,true]:
		var hall:=preload("res://director.gd").new()
		hall.sound.connect(func(id): fired.append(id))
		fired.clear()
		hall.frame(.1,story,player,items,"",false,false,hushed)
		check(hall.memory.has("returned"),"Paper arrives on time even in silence")
		check(fired==([] if hushed else ["slip"]),"A slide is audible only in a quiet room")
		hall.frame(.1,story,player,items,"",false)
		check(fired.size()==(0 if hushed else 1),"No late or duplicate slide")
	_two_readers(preload("res://sim/shift.gd").new())
	_beside_the_glass(preload("res://sim/shift.gd").new())
	_on_the_step(preload("res://sim/shift.gd").new())
	_on_the_receiver(preload("res://sim/shift.gd").new())
	_in_the_window(preload("res://sim/shift.gd").new())
	_boots_and_calls(preload("res://sim/shift.gd").new(),player,items)
	_window_and_calls(preload("res://sim/shift.gd").new(),player,items)
	_door_and_visitor(preload("res://sim/shift.gd").new(),player)
	print("Director ",total," checks, ",failed," failures")
	quit(int(failed>0))

## The second shadow on the relief register.
func _two_readers(shift) -> void:
	var director := preload("res://director.gd").new()
	fired.clear()
	director.sound.connect(func(id): fired.append(id))
	director.caption.connect(func(id): fired.append(id))
	check(director.shoulder(40.,shift,"archive",false)==0.,"Nobody comes before the first call has changed")
	shift.state.changed=1
	check(director.shoulder(40.,shift,"map",false)==0.,"Only the register has a second reader")
	director.shoulder(13.,shift,"archive",false)
	check(director.shoulder(5.,shift,"archive",true)==0. and is_equal_approx(director.register,13.),"A voice or a bell holds it off")
	shift.power=false
	check(director.shoulder(5.,shift,"archive",false)==0.,"No shadow without the ceiling light")
	shift.power=true
	check(not director.memory.has("shoulder"),"The moment is still to come")
	check(director.shoulder(1.5,shift,"archive",false)>0. and director.memory.has("shoulder"),"The shadow comes after fourteen quiet seconds")
	check(director.memory.hold>9.,"Other cues wait until it is over")
	check(director.shoulder(9.,shift,"archive",true)==1.,"It stays as long as the page does")
	check(director.shoulder(.1,shift,"",false)==0.,"It goes with the page")
	check(director.shoulder(60.,shift,"archive",false)==0.,"It comes once a night")
	var loaded := preload("res://director.gd").new()
	loaded.restore(director.memory)
	check(loaded.shoulder(60.,shift,"archive",false)==0.,"A saved night remembers it")
	check(fired.is_empty(),"It makes no sound and has no caption")

## Whoever leans on the south door shows in one lightning.
func _beside_the_glass(shift) -> void:
	var director := preload("res://director.gd").new()
	fired.clear()
	director.sound.connect(func(id): fired.append(id))
	director.caption.connect(func(id): fired.append(id))
	shift.horror=1
	check(not director.beside(60.,shift,true,false),"Nobody before the wet prints have come in")
	shift.horror=4
	check(not director.beside(60.,shift,true,false),"Nobody once the night has gone further")
	shift.horror=2
	check(not director.beside(60.,shift,false,false),"Only whoever looks")
	check(not director.beside(3.3,shift,true,false) and not director.beside(.1,shift,true,true) and director.leaning==0.,"A voice, a bell or another flash starts the look again")
	shift.state.chapter=2
	check(not director.beside(60.,shift,true,false),"Only in the first night")
	shift.state.chapter=1
	check(not director.beside(3.3,shift,true,false) and not director.memory.has("beside"),"She has to look for a while")
	check(director.beside(.2,shift,true,false) and director.memory.has("beside"),"Then it lightens")
	check(director.memory.hold>9.,"Other cues wait until it is over")
	director.memory.hold=0.
	check(not director.beside(60.,shift,true,false),"Once")
	var loaded := preload("res://director.gd").new()
	loaded.restore(director.memory)
	loaded.memory.hold=0.
	check(not loaded.beside(60.,shift,true,false),"A saved night remembers that too")
	check(fired.is_empty(),"No sound goes with it, and no caption")

## Boots that block the light under the south door while nobody is at the glass.
func _on_the_step(shift) -> void:
	var director := preload("res://director.gd").new()
	fired.clear()
	director.sound.connect(func(id): fired.append(id))
	director.caption.connect(func(id): fired.append(id))
	var eye := Camera3D.new()
	root.add_child(eye)
	var desk := func(): eye.look_at_from_position(Vector3(0.,1.2,.9),Vector3(0.,1.,-3.))
	var hall := func(from:=Vector3(.02,1.5,4.2)): eye.look_at_from_position(from,Vector3(0.,.4,7.9))
	desk.call()
	shift.horror=1
	director.step(1.,shift,eye)
	check(director.boots==0.,"Nobody before the wet prints have come in")
	shift.horror=2
	hall.call()
	director.step(1.,shift,eye)
	check(director.boots==0.,"Nothing changes under the door while she looks at it")
	director.step(1.,shift,null)
	check(director.boots==0.,"Nor while she has her eye to the glass")
	desk.call()
	director.memory.hold=3.
	director.step(1.,shift,eye)
	check(director.boots==0.,"Another cue holds it off")
	director.memory.hold=0.
	director.step(1.,shift,eye)
	check(director.boots==1. and not director.memory.has("boots"),"They come behind her back")
	hall.call(Vector3(1.6,1.5,.9))
	for i in 9: director.step(.3,shift,eye)
	check(director.boots==1. and not director.memory.has("boots"),"The wall is in the way from there")
	hall.call(Vector3(0.,1.2,.9))
	director.step(.5,shift,eye)
	desk.call()
	director.step(.1,shift,eye)
	check(director.boots==1. and not director.memory.has("boots"),"A glance in passing does not count")
	hall.call()
	for i in 40: director.step(.5,shift,eye)
	check(director.boots==1. and director.memory.has("boots"),"They stay for as long as she looks")
	check(director.memory.hold>9.,"Other cues wait until it is over")
	desk.call()
	director.step(.1,shift,eye)
	check(director.boots==0.,"They have gone when she looks away")
	director.memory.hold=0.
	for i in 40: director.step(.5,shift,eye)
	hall.call()
	director.step(1.,shift,eye)
	check(director.boots==0.,"Once")
	var loaded := preload("res://director.gd").new()
	loaded.restore(director.memory)
	loaded.memory.hold=0.
	desk.call()
	loaded.step(1.,shift,eye)
	check(loaded.boots==0.,"A saved night remembers that too")
	# Whoever does come to the glass brings boots of his own.
	var late := preload("res://director.gd").new()
	late.step(1.,shift,eye)
	check(late.boots==1.,"Another night, another pair")
	shift.state.seen.knocked=shift.time
	late.step(1.,shift,eye)
	check(late.boots==0. and not late.memory.has("boots"),"They make way for somebody at the glass")
	late.step(1.,shift,eye)
	check(late.boots==0.,"And do not come after him")
	check(fired.is_empty(),"No sound goes with it, and no caption")
	eye.queue_free()

## Somebody at the pane of the south door, but only as the window at the desk shows it.
func _in_the_window(shift) -> void:
	var Director := preload("res://director.gd")
	var director := Director.new()
	fired.clear()
	director.sound.connect(func(id): fired.append(id))
	director.caption.connect(func(id): fired.append(id))
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.fov = 44.5
	var seat := Vector3(0.,1.015,1.095)
	var out := func(): eye.look_at_from_position(seat,seat+Vector3(0.,-.061,-.998))
	var down := func(): eye.look_at_from_position(seat,Vector3(-.4,.75,.1))
	var round_ := func(): eye.look_at_from_position(seat,Vector3(0.,1.3,7.9))
	var look := func(director,seconds:float,modal:=""):
		for i in roundi(seconds*10.): director.glimpse(.1,shift,eye,modal)
	var gone := func(director)->bool: return director.behind==0. and director.stood<0.
	out.call()
	check(director.last.unseen(eye,Director.WICKET),"From the chair the real pane is behind her")
	shift.power=false
	shift.state.changed=1
	shift.horror=1
	look.call(director,60.)
	check(gone.call(director),"Nobody before the wet prints have come in")
	shift.horror=4
	look.call(director,60.)
	check(gone.call(director),"Nobody once the night has gone further")
	shift.horror=2
	director.mirrors=false
	look.call(director,60.)
	check(gone.call(director) and director.outlook==0.,"Nobody without reflections in the windows")
	director.mirrors=true
	down.call()
	look.call(director,60.)
	check(gone.call(director) and director.outlook==0.,"Nobody while the pane is not in the window before her")
	eye.look_at_from_position(Vector3(1.6,1.5,2.),Vector3(1.4,1.4,-3.))
	look.call(director,60.)
	check(gone.call(director),"Nobody where the wall hides the hall from the window")
	out.call()
	look.call(director,5.)
	check(gone.call(director) and director.outlook>4.,"She has it before her for a while first")
	shift.ringing="red"
	look.call(director,5.)
	shift.ringing=""
	look.call(director,3.5)
	check(gone.call(director),"Not within a few seconds of a bell")
	director.memory.hold=2.
	look.call(director,1.)
	director.memory.hold=0.
	look.call(director,3.5)
	check(gone.call(director),"Nor of anything else")
	look.call(director,.8)
	check(director.behind>0. and director.behind<.5 and not director.memory.has("behind"),"Then it grows dark there")
	look.call(director,1.)
	check(director.behind==1. and director.memory.has("behind"),"Within a second")
	check(director.memory.hold>9.,"Other cues wait until it is over")
	look.call(director,4.)
	check(director.behind==1.,"It stays for some seconds")
	look.call(director,5.)
	check(gone.call(director),"And goes by itself")
	director.memory.hold=0.
	look.call(director,200.)
	check(gone.call(director),"Once")
	var loaded := Director.new()
	loaded.restore(director.memory)
	loaded.memory.hold=0.
	for i in 900: loaded.glimpse(.1,shift,eye)
	check(loaded.behind==0.,"A saved night remembers that too")
	# She turns round at once.
	director = Director.new()
	look.call(director,7.5)
	check(director.behind==1.,"Another night")
	round_.call()
	look.call(director,.1)
	check(gone.call(director),"The real pane is empty")
	# It came while she was reading.
	director = Director.new()
	out.call()
	look.call(director,20.,"notes")
	check(director.behind==1. and not director.memory.has("behind"),"Behind a page it waits")
	shift.ringing="red"
	look.call(director,.1,"notes")
	check(gone.call(director) and not director.memory.has("behind"),"Not if a bell makes her look up")
	shift.ringing=""
	look.call(director,20.,"notes")
	look.call(director,.1)
	check(director.behind==1.,"It is there when she looks up")
	look.call(director,9.)
	check(gone.call(director) and director.memory.has("behind"),"And has gone after some seconds")
	# By lamplight it takes its time.
	director = Director.new()
	shift.power=true
	look.call(director,60.)
	check(gone.call(director) and director.outlook>4.,"With the lamps on it takes longer")
	look.call(director,26.)
	check(director.behind>0.,"But it comes")
	shift.state.seen.knocked=shift.time
	look.call(director,.1)
	check(gone.call(director),"It makes way for somebody at the glass")
	director.memory.erase("behind")
	look.call(director,200.)
	check(gone.call(director),"And does not come after him")
	shift.state.seen.erase("knocked")
	director.glimpse(9.,shift,null,"peephole")
	check(gone.call(director),"Nor while she has her eye to the glass")
	check(fired.is_empty(),"No sound goes with it, and no caption")
	eye.queue_free()

## The marks of wet fingers on the red receiver.
func _on_the_receiver(shift) -> void:
	var director := preload("res://director.gd").new()
	fired.clear()
	director.sound.connect(func(id): fired.append(id))
	director.caption.connect(func(id): fired.append(id))
	var eye := Camera3D.new()
	root.add_child(eye)
	var seat := func(): eye.look_at_from_position(Vector3(0.,1.22,.75),Vector3(.32,.86,.3))
	var turned := func(): eye.look_at_from_position(Vector3(0.,1.22,.75),Vector3(0.,1.2,8.))
	var hall := func(): eye.look_at_from_position(Vector3(.02,1.5,4.2),Vector3(0.,.4,7.9))
	hall.call()
	director.grasp(60.,shift,eye,"")
	check(director.fingers==0.,"Nobody touches it before it has rung for the first time")
	shift.horror=1
	director.absent=0.
	director.grasp(20.,shift,eye,"")
	turned.call()
	director.grasp(20.,shift,eye,"")
	check(director.fingers==0. and director.absent==0.,"She has to be away from the desk, and for a while")
	hall.call()
	director.grasp(20.,shift,eye,"")
	eye.look_at_from_position(Vector3(.02,1.5,3.),Vector3(.32,.86,.3))
	director.grasp(20.,shift,eye,"")
	check(director.fingers==0.,"Nothing changes on it while it is in sight")
	hall.call()
	director.memory.hold=3.
	director.grasp(1.,shift,eye,"")
	check(director.fingers==0.,"Another cue holds it off")
	director.memory.hold=0.
	shift.ringing="beige"
	director.grasp(1.,shift,eye,"")
	shift.ringing=""
	director.grasp(1.,shift,eye,"beige")
	check(director.fingers==0.,"Never in a call")
	director.grasp(1.,shift,eye,"")
	check(director.fingers==1. and not director.memory.has("fingers"),"It happens behind her back")
	shift.ringing="red"
	director.grasp(1.,shift,eye,"")
	check(director.fingers==0. and not director.memory.has("fingers"),"A call that comes first leaves nothing to find")
	shift.ringing=""
	director.grasp(1.,shift,eye,"")
	check(director.fingers==1.,"The next time away will do")
	eye.look_at_from_position(Vector3(.02,1.5,3.),Vector3(.32,.86,.3))
	for i in 9: director.grasp(.3,shift,eye,"")
	check(director.fingers==1. and not director.memory.has("fingers"),"From across the room there is nothing to see")
	seat.call()
	director.grasp(.5,shift,eye,"")
	turned.call()
	director.grasp(.1,shift,eye,"")
	check(director.fingers==1. and not director.memory.has("fingers"),"A glance in passing does not count")
	seat.call()
	for i in 40: director.grasp(.5,shift,eye,"")
	check(director.fingers==1. and director.memory.has("fingers"),"The marks stay for as long as she looks")
	check(director.memory.hold>9.,"Other cues wait until it is over")
	turned.call()
	director.grasp(.1,shift,eye,"")
	check(director.fingers==director.ONE_LEFT,"At the next look one print is left")
	director.memory.hold=0.
	hall.call()
	for i in 40: director.grasp(5.,shift,eye,"")
	check(director.fingers==director.ONE_LEFT,"Once, and that one does not dry")
	var loaded := preload("res://director.gd").new()
	loaded.restore(director.memory)
	loaded.memory.hold=0.
	check(loaded.fingers==loaded.ONE_LEFT,"A saved night remembers the print")
	loaded.grasp(60.,shift,eye,"")
	check(loaded.fingers==loaded.ONE_LEFT,"And that it has been")
	# Her own hand closes on them if she takes the receiver before she has looked.
	var late := preload("res://director.gd").new()
	late.grasp(60.,shift,eye,"")
	check(late.fingers==1.,"Another night, another hand")
	seat.call()
	late.grasp(.1,shift,eye,"red")
	check(late.fingers==late.ONE_LEFT and late.memory.has("fingers"),"Whoever takes hold of it wipes it dry")
	var early := preload("res://director.gd").new()
	shift.horror=4
	hall.call()
	early.grasp(60.,shift,eye,"")
	check(early.fingers==0.,"Nobody once the night has gone further")
	check(fired.is_empty(),"No sound goes with it, and no caption")
	eye.queue_free()

## Nobody stands on the step while she is on the telephone or the radio.
func _boots_and_calls(shift,player,items:Dictionary) -> void:
	shift.horror=2
	var desk := func(): player.camera.look_at_from_position(Vector3(0.,1.2,.9),Vector3(0.,1.,-3.))
	var hall := func(): player.camera.look_at_from_position(Vector3(0.,1.2,.9),Vector3(0.,.4,7.9))
	for busy in ["a bell","a receiver","a voice"]:
		var director := preload("res://director.gd").new()
		var run := func(on:bool):
			shift.ringing="red" if on and busy=="a bell" else ""
			items.receiver="red" if on and busy=="a receiver" else ""
			for i in 12: director.frame(.1,shift,player,items,"",on and busy=="a voice")
		desk.call()
		run.call(true)
		check(director.boots==0.,"Nobody comes to the step during "+busy)
		run.call(false)
		check(director.boots==1.,"But after it")
		run.call(true)
		hall.call()
		run.call(true)
		check(director.boots==0. and not director.memory.has("boots"),"Whoever turns round during %s finds nobody" % busy)
		desk.call()
		run.call(false)
		hall.call()
		run.call(true)
		check(director.boots==1. and director.memory.has("boots"),"In front of her they stay, whatever begins")
	shift.ringing=""
	items.receiver=""

## Nor at the pane in the window.
func _window_and_calls(shift,player,items:Dictionary) -> void:
	shift.horror=2
	shift.power=false
	shift.state.changed=1
	player.camera.fov=44.5
	player.camera.look_at_from_position(Vector3(0.,1.015,1.095),Vector3(0.,.954,.097))
	for busy in ["a call","a voice","a wait at the terminal"]:
		var director := preload("res://director.gd").new()
		var run := func(on:bool,seconds:float):
			items.receiver="beige" if on and busy=="a call" else ""
			for i in roundi(seconds*10.):
				if director.stood>=0.: return
				director.frame(.1,shift,player,items,"",on and busy=="a voice",on and busy=="a wait at the terminal")
		run.call(true,30.)
		check(director.stood<0. and director.outlook==0.,"Nobody in the window during "+busy)
		run.call(false,8.)
		check(director.stood>=0.,"But after it")
	items.receiver=""

## The door of the line room comes half way on her third time at the board. A
## save opened there does not count, and nothing moves in the visitor's minutes.
func _door_and_visitor(shift,player) -> void:
	var Director := preload("res://director.gd")
	var night := {"chapter":5,"active":["self"]}
	shift.state.merge(night,true)
	player.position=Vector3(3.05,0.,5.9)
	player.camera.look_at_from_position(Vector3(3.05,1.5,5.9),Vector3(6.,1.5,5.9))
	var director := Director.new()
	var visit := func():
		director.ajar(shift,player,false,true)
		director.ajar(shift,player,true,true)
	for i in 4: visit.call()
	check(not director.memory.has("ajar"),"Not while somebody is at the front door")
	shift.state.active=[]
	director.restore()
	visit.call()
	for i in 4:
		director.restore(director.memory)
		director.ajar(shift,player,true,true)
	check(director.memory.boards==1 and not director.memory.has("ajar"),"Loading at the board is no visit")
	for i in 2: visit.call()
	check(director.memory.has("ajar"),"Her third time is")
