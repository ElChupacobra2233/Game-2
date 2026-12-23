extends RefCounted
## Quiet events triggered by what the player actually did. All latches live in the save.
signal sound(id:String)
signal caption(text:String)
const Patrol := preload("res://storm/patrol.gd")
const Glass := preload("res://storm/pane.gd")
## Seconds of the shift that a sound which can wait keeps clear of the next
## thing to happen by itself.
const CLEAR := 12.
const LEANS := 3.4
## The light under the south door, and how long she looks before she has seen it.
const GAP := AABB(Vector3(-.47,.0,7.9),Vector3(.94,.06,.1))
const SEEN := .8
## The red receiver on its cradle. Whoever is past AWAY has left the desk.
const GRIP := AABB(Vector3(.24,.80,.19),Vector3(.23,.12,.21))
const AWAY := 1.8
const ABSENCE := 25.
## One print of the five does not dry.
const ONE_LEFT := .35
## The pane of the south door with a hand's breadth round it. How long she has it
## in the window at the desk before it changes: by battery, and with the lamps on
## so many times longer. It never follows closely on a bell or on anything else.
const WICKET := AABB(Vector3(-.62,1.,7.8),Vector3(1.24,1.2,.3))
const PATIENCE := 6.
const LAMPLIT := 14.
const SETTLED := 4.
const STANDS := 8.5
## Over anything else that is open she cannot see the window.
const LOOKS_UP := ["","call","dial","radio","window"]
## The air that the door of the line room turns in, and where its pins stand. Out
## of its reach nobody can be touched by it.
const SWEEP := AABB(Vector3(1.,.0,5.12),Vector3(1.02,2.2,1.14))
const PINS := Vector2(1.076,6.111)
const REACH := 1.35
var memory := {}
var routine := preload("res://afterimage/routine.gd").new()
var at_clock:=0.0
var window := preload("res://afterimage/window.gd").new()
var reprise := preload("res://afterimage/echo.gd").new()
var pair := preload("res://incidents/return_pair.gd").new()
var entry:=preload("res://incidents/entry_contact.gd").new()
var last:=preload("res://incidents/last_nine.gd").new()
var vigil:=preload("res://incidents/vigil.gd").new()
var stand_in:=preload("res://incidents/stand_in.gd").new()
var quiet := 0.0
var distance := 0
var echo := -1.0
var still := 0.0
var register := 0.0
var leaning := 0.0	# How long she has looked past them.
var boots := 0.0	# How much of the light under the door they take away.
var minded := 0.0	# How long she has looked at that.
var fingers := 0.0	# How wet the grip of the red receiver is.
var absent := 0.0	# How long she has been away from the desk.
var noticed := 0.0	# How long she has looked at the receiver.
var mirrors := true	# The windows show the room at all.
var behind := 0.0	# How much of that pane somebody takes, but only in the window.
var stood := -1.0	# For how long now.
var outlook := 0.0	# How long she has had the empty pane in the window,
var gazing := 0.0	# and how long just now, with nothing else going on.
var at_board := false	# Whether she stood at the tie lines a moment ago.
var watching := Vector3.ZERO

func _init() -> void:
	pair.tone.connect(sound.emit)
	pair.noise.connect(caption.emit)
	stand_in.caption.connect(caption.emit)
	restore()

func restore(data:Dictionary={}) -> void:
	memory = data.duplicate(true)
	memory.habits=routine.setup(memory.get("habits",{}))
	memory.window=window.setup(memory.get("window",{}))
	memory.echo=reprise.setup(memory.get("echo",{}))
	var held:Variant=memory.get("hold",0.)
	memory.hold=clampf(held,0.,120.) if (held is int or held is float) and is_finite(held) else 0.
	if not memory.has("pair"): memory.pair={}
	pair.setup(memory.pair)
	if not memory.has("entry"): memory.entry={}
	entry.setup(memory.entry)
	last.setup(memory)
	vigil.setup(memory)
	stand_in.setup(memory)
	at_clock=0.
	quiet = 0
	still = 0
	watching=Vector3.ZERO
	distance = 0
	echo = -1
	register = 0
	leaning = 0
	boots = 0
	minded = 0
	fingers = ONE_LEFT if memory.has("fingers") else 0.
	absent = 0
	noticed = 0
	behind = 0
	stood = -1
	outlook = 0
	gazing = 0
	at_board = true	# A save opened at the board is no new visit.

## Something in the room that has to be seen or heard at its own speed.
func occupied()->bool:
	return routine.showing() or window.active() or window.armed() or pair.playing or echo>=0. or entry.running()

## What happens by itself next, in the valley or in this room.
func next_moment(shift)->float:
	var next:float=minf(shift.next_moment(),entry.due(shift))
	for due in [pair.repeats_at(),Patrol.patrol_due(shift.state)]:
		if due>shift.time: next=minf(next,due)
	return next

func undisturbed(shift)->bool:
	return next_moment(shift)-shift.time>CLEAR

## The same for whoever sits still before the window at the desk, where
## somebody may be about to stand behind her. That goes by her own time and
## not by the clock on the wall, so the clock is told how far it still gets:
## it has slowed down when eight seconds are left, on its usual curve. As long
## as somebody stands there it does not run.
func next_in_sight(shift)->float:
	var next:=next_moment(shift)
	if stood>=0.: return shift.time
	if gazing<=0.: return next
	var left:=maxf(0.,maxf(SETTLED-gazing,(PATIENCE-outlook)*(LAMPLIT if shift.power else 1.)))
	var ahead:=left-vigil.CLEAR
	return minf(next,shift.time+vigil.CLEAR+(vigil.EASE*exp(ahead/vigil.EASE) if ahead>0. else ahead))

func record_gesture(shift,id:String)->void:
	reprise.record(shift,id)

func postpone(seconds:float)->void:
	quiet=0.
	memory.hold=maxf(memory.hold,seconds)

func reserve_trace(shift)->bool:
	if routine.showing() or window.active() or window.armed() or pair.playing or memory.hold>0. or echo>=0. or shift.horror>=4 or quiet<9.: return false
	postpone(33.)
	return true

func footfall(shift,position:Vector3) -> void:
	if routine.showing() or window.active() or window.armed() or memory.hold>0. or shift.horror<2 or shift.horror>=4 or memory.has("pursuit"):
		return
	# Crossing the work aisle to see a monitor is not a trip down the hall.
	if position.z<3.84:
		distance=0
		return
	distance += 1
	if distance>=4 and quiet>3 and shift.state.changed>0:
		echo=0.67
		memory.pursuit=true

## Somebody else reads the relief register too, standing behind the chair. No
## sound goes with it. A second shadow joins her own on the page, once a night,
## and there is nobody to turn round to. Returns how far it has come, 0 to 1.
func shoulder(dt:float,shift,page:String,busy:bool) -> float:
	if page!="archive" or (memory.has("shoulder") and register<=0.):
		register=0.
		return 0.
	if memory.has("shoulder"):
		register+=dt
	elif not busy and shift.power and shift.state.changed>0 and shift.horror<4 and memory.hold<=0. and not pair.playing:
		register+=dt
		if register>=14.:
			memory.shoulder=true
			postpone(24.)
	return clampf((register-14.)/7.,0.,1.)

## Somebody leans on the south door, right beside the place she has wiped clear.
## One lightning shows them in the mist, once, in the first night. The steps in
## front of her are empty before it and after, and nothing tells of it. True on
## the frame on which the lightning has to come.
func beside(dt:float,shift,looking:bool,busy:bool) -> bool:
	if not looking or busy or memory.has("beside") or shift.state.get("chapter",1)!=1 or shift.horror<2 or shift.horror>=4 or memory.hold>0. or occupied():
		leaning = 0.
		return false
	leaning += dt
	if leaning<LEANS: return false
	memory.beside = true
	postpone(24.)
	return true

## Boots on the step block the light under the south door in two places. While
## somebody is at the glass, threshold.gd takes that from the visit itself.
## Once, in a night in which nobody has come to the glass, the gaps are there
## all the same. They come while she looks elsewhere, stay for as long as she
## looks at them, and have gone when she looks again. Nobody stands there while
## a line rings or somebody talks to her. Nothing tells of it.
func step(dt:float,shift,camera:Camera3D,talking:=false) -> void:
	var hidden:bool=last.unseen(camera,GAP)
	var empty:bool=not shift.state.seen.has("knocked") and shift.ending=="" and shift.horror>=2 and shift.horror<4 and \
			shift.ringing=="" and not talking
	minded=minded+dt if boots>0. and _in_the_hall(camera,GAP.get_center()) else 0.
	if boots>0.:
		if minded>=SEEN and not memory.has("boots"):
			memory.boots=true
			postpone(24.)
		if hidden and (memory.has("boots") or not empty): boots=0.
	elif hidden and empty and not memory.has("boots") and memory.hold<=0. and not occupied(): boots=1.

## Somebody has held the red receiver with wet fingers while she was away from
## the desk, once in a night, after it has rung for the first time. Four prints
## and a thumb lie on it when she comes back, and the wood around it is dry.
## They stay for as long as she looks. At the next look they have dried, but for
## one that is there for the rest of the night. Nothing tells of it.
func grasp(dt:float,shift,camera:Camera3D,receiver:String) -> void:
	var hidden:bool=last.unseen(camera,GRIP)
	var still_on:bool=shift.ending=="" and shift.horror>=1 and shift.horror<4 and shift.ringing=="" and receiver==""
	# Her eye is at the south door whenever there is no camera to ask.
	absent=absent+dt if not camera or camera.global_position.z>AWAY else 0.
	noticed=noticed+dt if fingers==1. and _at_hand(camera,GRIP.get_center()) else 0.
	if fingers==1.:
		if noticed>=SEEN and not memory.has("fingers"):
			memory.fingers=true
			postpone(24.)
		# Her own hand dries what it takes hold of.
		if receiver=="red": memory.fingers=true
		if (hidden and (memory.has("fingers") or not still_on)) or receiver=="red":
			fingers=ONE_LEFT if memory.has("fingers") else 0.
	elif hidden and still_on and absent>=ABSENCE and not memory.has("fingers") and memory.hold<=0. and not occupied(): fingers=1.

## Whether she sits or stands near enough to a thing on the desk to make it out.
func _at_hand(camera:Camera3D,place:Vector3) -> bool:
	return camera!=null and camera.is_position_in_frustum(place) and camera.global_position.distance_to(place)<1.7

## The window at the desk shows what is behind her, as far as the pane of the
## south door. Once a night somebody stands there, but only in the window: the
## slope of a shoulder takes the lower two thirds of that small square. It comes
## while she has it before her, soonest without the lamps, or behind the page she
## is reading, where it waits until she looks up. It has gone after some seconds,
## and at once when the real pane comes near her view. That one is empty and wet.
## Nothing tells of it.
func glimpse(dt:float,shift,camera:Camera3D,modal:="",hushed:=false) -> void:
	var shown:bool=mirrors and Glass.shows(camera,last.PANE)
	var up:bool=modal in LOOKS_UP
	var empty:bool=mirrors and last.unseen(camera,WICKET) and not shift.state.seen.has("knocked") and \
			shift.ending=="" and shift.horror>=2 and shift.horror<4 and shift.state.changed>0
	var peace:bool=shift.ringing=="" and memory.hold<=0. and not hushed and not occupied()
	var met:=memory.has("behind")
	if stood>=0.:
		if up or met: stood+=dt
		elif peace: stood=1.
		else: stood=STANDS
		if not empty or stood>=STANDS:
			stood=-1.
			behind=0.
			gazing=0.
			return
		behind=smoothstep(0.,1.,stood)*(1.-smoothstep(STANDS-1.,STANDS,stood))
		if up and shown and stood>=SEEN and not met:
			memory.behind=true
			postpone(24.)
		return
	gazing=gazing+dt if shown and empty and peace and not met else 0.
	if gazing<=0.: return
	outlook+=dt/(LAMPLIT if shift.power else 1.)
	if outlook>=PATIENCE and gazing>=SETTLED and undisturbed(shift):
		stood=0.
		# Two things at once would be one too many. The other is told another time.
		vigil.phantom=INF

## The dark glass of the tie-line board holds the open doorway behind whoever
## works there. Once, late in the longer night and never before her third time at
## the board, the door has come half way when she steps up to it: the glass has it
## from the first moment, and so has the room when she turns round. It stays as it
## is from then on. It can be walked past, and nothing tells of it.
func ajar(shift,player,board:bool,free:bool) -> void:
	var arrived := board and not at_board
	at_board = board
	if not arrived or memory.has("ajar"): return
	var before:Variant = memory.get("boards",0)
	memory.boards = (clampi(before,0,99) if before is int or before is float else 0)+1
	if memory.boards<3 or shift.state.get("chapter",1)<5 or shift.ending!="" or not free or memory.hold>0. or occupied(): return
	# While somebody waits at the front door, that is the one to think of.
	if "self" in shift.state.get("active",[]): return
	if Vector2(player.position.x,player.position.z).distance_to(PINS)<REACH or not last.unseen(player.camera,SWEEP): return
	memory.ajar = true
	postpone(24.)

## Whether she can see a place in the south hall from where she is.
func _in_the_hall(camera:Camera3D,place:Vector3) -> bool:
	if not camera or not camera.is_position_in_frustum(place): return false
	var eye:=camera.global_position
	return eye.z>=4. or absf(eye.lerp(place,(4.-eye.z)/(place.z-eye.z)).x)<.89

func _drawer_hidden(camera:Camera3D,archived:bool)->bool:
	# Include the protruding handle and full travel of either drawer. Being
	# unable to see its centre is insufficient at a wide aspect ratio.
	var center:=Vector3(2.86 if archived else 2.21,.985,3.443)
	var extent:=Vector3(.316,.195,.546)
	for plane in camera.get_frustum():
		if plane.distance_to(center)>plane.normal.abs().dot(extent): return true
	return false

func frame(dt:float,shift,player,items:Dictionary,modal:String,speech:bool,occupied:=false,muted:=false) -> void:
	routine.sample(dt,player.camera,modal,player.oriented)
	memory.hold=maxf(0.,memory.hold-dt)
	var other:=window.active() or window.armed()
	var viewing:=routine.showing()
	var space:bool=not occupied and not muted and not viewing and not other and memory.hold<=0. and echo<0.
	pair.frame(dt,shift,modal=="" and items.receiver=="" and space,modal=="pair",speech)
	# The lens at the glass or the strike is not her eye. She stands at the
	# door all the same, and nothing there may move meanwhile.
	var eye:Camera3D=null if modal in ["peephole","strike"] else player.camera
	var talking:bool=speech or items.receiver!=""
	step(dt,shift,eye,talking)
	grasp(dt,shift,eye,items.receiver)
	glimpse(dt,shift,eye,modal,muted or occupied or talking)
	if shift.state.get("campaign",false):
		ajar(shift,player,modal=="patch",not speech and not occupied and not muted and items.receiver=="" and shift.ringing=="" and not pair.playing)
	else:
		last.frame(dt,shift,eye,not speech and not occupied and not muted and shift.ringing=="" and not pair.playing)
	if other:
		at_clock=0.
		quiet=0.
		still=0.
		echo=-1.
		return
	# While Vega's car goes by outside, nothing in here makes a sound.
	var alone:bool=not speech and not occupied and items.receiver=="" and shift.ringing=="" and not pair.playing and Patrol.patrol_elapsed(shift.state,shift.time)<0.
	var free:bool=alone and modal==""
	# Nine seconds away marks the card even while other cues have the room.
	# The host rechecks the mix when the arm strikes the paper.
	_payroll(dt,shift,free and not viewing,free and space,player)
	entry.listening(shift,free,modal=="strike")
	var calm:bool=alone and not muted and shift.horror<4
	quiet = quiet+dt if calm else 0.0
	if not calm:
		echo=-1.
		still=0.
		return
	if echo>=0.:
		echo-=dt
		if echo<=0.:
			echo=-1.
			if free and not viewing and memory.hold<=0.:
				sound.emit("wet_step")
				caption.emit("[ A wet footstep in the hall. ]")
				postpone(29.)
	if viewing or modal!="" or shift.horror==0 or shift.state.changed==0 or memory.hold>0.:
		still=0.
		return
	# Both pitch and yaw must settle on the actual window. A long stare at
	# paperwork cannot qualify a passing glance as the player turns around.
	var aim:Vector3=-player.camera.global_basis.z
	if player.target!="window" or player.velocity.length()>.15 or watching.dot(aim)<.995:
		watching=aim
		still=0.
	if player.target=="window" and player.velocity.length()<=.15: still+=dt
	var usual_watch:=clampf(5.+.77*mini(routine.data.checks,6),5.,9.)
	if not memory.has("answered") and quiet>13 and still>usual_watch:
		memory.answered=true
		sound.emit("creak")
		caption.emit("[ Wood creaks behind you. ]")
		postpone(19.)
		return
	# Interference on battery, without silently retuning a working radio.
	if not shift.power and shift.horror>=2 and not memory.has("tuning") and quiet>12 and player.position.z>1.8 and items.frequency!="150.9":
		memory.tuning=true
		sound.emit("static")
		caption.emit("[ Brief static at the desk. ]")
		postpone(31.)
		return
	var archived:bool=items.get("tray","records")=="archive"
	if items.cabinet and shift.horror>=3 and not memory.has("filed") and quiet>16 and _drawer_hidden(player.camera,archived) and undisturbed(shift):
		items.cabinet=false
		memory.filed=true
		# The station sounds an archive tray itself once it moves.
		if not archived: sound.emit("drawer")
		caption.emit("[ Metal slides along a track. ]")
		postpone(37.)

## Nothing about the card or the clock above it may change in front of her.
func at_card(player) -> bool:
	return player.target=="timecard" or player.camera.is_position_in_frustum(Vector3(.811,1.48,7.172))

func _payroll(dt:float,shift,free:bool,audible:bool,player) -> void:
	var state:Dictionary=shift.state
	if state.get("campaign",false):
		var stage:String=state.get("coat",{}).get("stage","blank")
		var slipped:bool=stage not in ["blank","cut"]
		if slipped and not memory.has("returned"):
			memory.returned=true
			if stage=="floor" and audible:
				sound.emit("slip")
				caption.emit("[ Paper slides against the floor. ]")
				postpone(26.)
		if not slipped and state.get("door_reply","")=="" and not state.get("results",{}).has("self"): return
	else:
		if shift.horror>=4 or not state.read.has("relay") or not shift._relay_safe(): return
	if memory.has("punched") or vigil.keeps_stamp(shift,player): return
	if free and at_card(player):
		free=false
	at_clock=at_clock+dt if free else 0.
	if at_clock>=9.0:
		memory.punched=true
