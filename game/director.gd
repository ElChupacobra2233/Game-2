extends RefCounted
## Quiet events triggered by what the player actually did. All latches live in the save.
signal sound(id:String)
signal caption(text:String)
var memory := {}
var at_clock:=0.0
var window := preload("res://afterimage/window.gd").new()
var reprise := preload("res://afterimage/echo.gd").new()
var pair := preload("res://incidents/return_pair.gd").new()
var entry:=preload("res://incidents/entry_contact.gd").new()
var quiet := 0.0
var distance := 0
var echo := -1.0
var still := 0.0
var start_yaw := 0.0

func _init() -> void:
	pair.tone.connect(sound.emit)
	pair.noise.connect(caption.emit)
	restore()

func restore(data:Dictionary={}) -> void:
	memory = data.duplicate(true)
	memory.window=window.setup(memory.get("window",{}))
	memory.echo=reprise.setup(memory.get("echo",{}))
	var held:Variant=memory.get("hold",0.)
	memory.hold=clampf(held,0.,120.) if (held is int or held is float) and is_finite(held) else 0.
	if not memory.has("pair"): memory.pair={}
	pair.setup(memory.pair)
	if not memory.has("entry"): memory.entry={}
	entry.setup(memory.entry)
	at_clock=0.
	quiet = 0
	still = 0
	distance = 0
	echo = -1

func record_gesture(shift,id:String)->void:
	reprise.record(shift,id)

func postpone(seconds:float)->void:
	quiet=0.
	memory.hold=maxf(memory.hold,seconds)

func reserve_trace(shift)->bool:
	if window.active() or window.armed() or pair.playing or memory.hold>0. or echo>=0. or shift.horror>=4 or quiet<9.: return false
	postpone(33.)
	return true

func footfall(shift,position:Vector3) -> void:
	if window.active() or window.armed() or memory.hold>0. or shift.horror<2 or shift.horror>=4 or memory.has("pursuit"):
		return
	if position.z<2:
		distance=0
		return
	distance += 1
	if distance==4 and quiet>3 and shift.state.changed>0:
		echo=0.67
		memory.pursuit=true

func frame(dt:float,shift,player,items:Dictionary,modal:String,speech:bool) -> void:
	memory.hold=maxf(0.,memory.hold-dt)
	var other:=window.active() or window.armed()
	pair.frame(dt,shift,modal=="" and items.receiver=="" and not other,modal=="pair",speech)
	if other:
		quiet=0.
		echo=-1.
		return
	var free:bool=modal=="" and not speech and items.receiver=="" and shift.ringing=="" and not pair.playing
	_payroll(dt,shift,free)
	entry.listening(shift,free,modal=="strike")
	var calm:bool = shift.ringing.is_empty() and not speech and items.receiver=="" and shift.horror<4
	quiet = quiet+dt if calm else 0.0
	if not calm:
		echo=-1
		return
	if echo>=0:
		echo-=dt
		if echo<=0:
			echo=-1
			sound.emit("wet_step")
			caption.emit("[ Another step follows yours. ]")
	if modal!="" or shift.horror==0 or shift.state.changed==0 or memory.hold>0.:
		return
	var speed:float = player.velocity.length()
	var yaw:float = player.rotation.y
	if speed>.15 or absf(angle_difference(start_yaw,yaw))>.1:
		start_yaw=yaw
		still=0
	else:
		still+=dt
	# A held gaze out the window earns a sound behind the listening position.
	if not memory.has("answered") and quiet>13 and still>5 and player.target=="window":
		memory.answered=true
		sound.emit("creak")
		caption.emit("[ Wood settles behind you. ]")
		quiet=0
	# Every dead circuit returns to the same frequency, once, after the first power cut.
	if not shift.power and shift.horror>=2 and not memory.has("tuning") and quiet>12 and player.position.z>1.8 and items.frequency!="150.9":
		memory.tuning=true
		items.frequency="150.9"
		sound.emit("static")
		caption.emit("[ A burst of static from the desk radio. ]")
		quiet=0
	# A filing cabinet closes only when it is out of sight.
	if items.cabinet and shift.horror>=3 and not memory.has("filed") and quiet>16 and not player.camera.is_position_in_frustum(Vector3(2.6,1.03,3.5)):
		items.cabinet=false
		memory.filed=true
		if items.get("tray","records")!="archive": sound.emit("drawer")
		caption.emit("[ A file drawer slides shut. ]")
		quiet=0

func _payroll(dt:float,shift,free:bool) -> void:
	if memory.has("punched"): return
	var state:Dictionary=shift.state
	if state.get("campaign",false):
		var stage:String=state.get("coat",{}).get("stage","blank")
		var slipped:bool=stage not in ["blank","cut"]
		if slipped and not memory.has("returned"):
			memory.returned=true
			if stage=="floor":
				sound.emit("slip")
				if free: caption.emit("[ Paper moves under the door. ]")
		if not slipped and state.get("door_reply","")=="" and not state.get("results",{}).has("self"): return
	else:
		if shift.horror>=4 or not state.read.has("relay") or not shift._relay_safe(): return
	at_clock=at_clock+dt if free else 0.
	if at_clock>=9.0:
		memory.punched=true
