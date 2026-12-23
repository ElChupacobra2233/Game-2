extends SceneTree
## Cal leaves the telephone open, in the real host and one frame after the
## other by hand. When the panel folds, what she hears and reads, who hangs up,
## and what a file from the middle of it brings back.
## Names of scenes as arguments run only those.
const Shift := preload("res://sim/shift.gd")
const Stayed := preload("res://sim/stayed.gd")
const Stay := preload("res://incidents/stay.gd")
const Report := preload("res://ui/report.gd")
const DT := 1./30.
const OPENING := ["tape","radio:155.7","checkin","map","directory","dial:6211","heard:motel_1","hangup","file_count","file",
	960.,"red","hangup"]
const STAMP := Shift.BUS+Shift.LEAD
## From the fold to the bell for Medic 3 with the clock running.
const WAIT := 55.1
const LAID := "[ He lays the telephone on the dash. Wipers. Nobody talks. ]"
const AGAIN := "[ The telephone goes back on the dash. ]"
const COUNTED := ["[ A ring taps the wheel. Nine. ]","[ A ring taps the wheel. Nine again. ]"]
const STOPS := ["[ The bus stops. The door opens. ]","[ The bus stops. The door opens. Nobody gets on. ]"]
const THERMOS := "[ A thermos rolls the length of the bus. ]"
const BELL := "[ The crossing bell from the tape. No water under it. ]"
const CLIPPED := "[ He clips the telephone back. ]"
var game
var checks := 0
var failures := 0
var clock := 0.
var nights := {}
var opened := 0.
var dt := DT
## Everything since the last call of listen(), with the second it came in.
var far := []
var words := []
var voices := []
var bells := []
var _feeds := {}
var _alert := ""
var _cue := ""
var _ring := ""

func _init() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label+"   "+game.shift._clock(game.shift.time,true))

func frame() -> void:
	game.player._physics_process(dt)
	game._process(dt)
	for part in [game.storm,game.station,game.desk,game.sound]: part._process(dt)
	clock += dt
	for feed in game.sound.far.get_children():
		if _feeds.has(feed.get_instance_id()): continue
		_feeds[feed.get_instance_id()] = true
		far.append([clock,feed.stream.resource_path.get_file().get_basename(),game.shift.time])
	var alert:String = game.hud.alert.text if game.hud.alert_timer>0. else ""
	if alert!=_alert:
		_alert = alert
		if alert!="": words.append([clock,alert,game.shift.time])
	var cue:String = game.dialogue.current.get("id","")
	if cue!=_cue:
		_cue = cue
		if cue!="": voices.append([clock,cue,game.shift.time])
	if game.shift.ringing!=_ring:
		_ring = game.shift.ringing
		if _ring!="": bells.append([clock,_ring,game.shift.time])

func listen() -> void:
	for log in [far,words,voices,bells]: log.clear()

func step(seconds:float) -> void:
	for i in roundi(seconds/dt): frame()

func until(done:Callable,limit:float) -> bool:
	for i in roundi(limit/dt):
		if done.call(): return true
		frame()
	return done.call()

func act(list:Array) -> void:
	for item in list:
		if item is String: game.shift.act(item)
		else: game.shift.tick(item-game.shift.time)
	game.dialogue.clear()

func settle() -> void:
	game.dialogue.clear()
	for timer in ["intro_timer","help_timer","alert_timer","task_timer"]: game.hud.set(timer,0.)
	game.director.memory.hold = 0.
	game.silence = 0.
	game.curtain = 0.

func remember(id:String) -> void:
	check(game._save("manual"),"Keep "+id)
	nights[id] = game.record.read(game._slot("manual"))

func open(id:String,speaking:=false) -> void:
	game.begin(nights[id].duplicate(true))
	game.director.entry.data.stage = "expired"
	listen()
	opened = clock
	_cue = ""
	if not speaking: settle()
	frame()
	if not speaking: listen()

func dial(number:String) -> void:
	if game.items.receiver!="": game._close()
	game.use("beige")
	step(.5)
	for digit in number: game._digit(digit)
	game._digit("CALL")

## Picks a line off the panel and waits for the end of the answer.
func ask(id:String) -> void:
	check(game.modal=="call" and game.console.current_options.has(id),"On the panel: "+id)
	game._panel_command("act|"+id)
	quiet()

func quiet() -> void:
	check(until(func(): return not game.dialogue.busy(),60.),"The answer ends")

func folds(limit:float) -> float:
	var from := clock
	return clock-from if until(func(): return game.stay.on(),limit) else INF

## What her hand does at the desk. Use, or the left button.
func press(button:=MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	game._input(event)

func tab() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_TAB
	event.physical_keycode = KEY_TAB
	event.pressed = true
	game._input(event)

func names(log:Array) -> Array:
	return log.map(func(row): return row[1])

func when(log:Array,what:String) -> Array:
	for row in log:
		if row[1]==what: return row
	return [INF,"",INF]

func held() -> Dictionary:
	return game.shift.state.held.get("cal",{})

func beds() -> Dictionary:
	return game.sound.far._beds

func evening() -> void:
	game.begin()
	game.player.take_seat(true)
	act(OPENING)
	settle()
	remember("called")
	dial("2174")
	quiet()
	ask("bus_hazard")
	ask("crossing:Cider")
	remember("choice")
	ask("bus_warn")
	remember("warned")
	game._close()
	act([1320.,"red","hangup","fire_run",1360.])
	settle()
	remember("later")

## The ordinary way. She sends him up to the Ridge and does not hang up.
func ridge() -> void:
	open("choice")
	game._panel_command("act|bus_warn")
	check(until(func(): return not game.dialogue.busy(),20.),"He says that he will take the Ridge")
	check(["bus_cab","bus_road","bus_laid","bus_halt","bus_puddle"].all(func(name): return game.sound.far._kept.has(name)) and game.sound.far._fetch.is_empty(),"All his sounds are at hand by then")
	listen()
	check(names(words).is_empty() and "tape changed" in game.shift.history.back(),"The terminal does not talk over him: "+str(names(words)))
	var late := folds(20.)
	check(absf(late-Stay.FOLDS)<=2.*DT,"He lays it down behind his last word, %.2f s" % late)
	check(game.modal=="" and game.items.receiver=="beige" and game.items.number=="2174" and not game.console.visible,"The panel folds and the receiver stays up")
	check(game.player.walking and game.player.tether and game.player.lead==game.player.SHORT,"She can look and walk on the cord")
	check(names(far)==["bus_cab","bus_road","bus_laid"],"The bus is there with it: "+str(names(far)))
	check(words.is_empty() and game.hud.hint.visible==false and not game.hud.objective.visible and not game.hud.prompt_bg.visible,"Nothing on the screen says that she may stay")
	check("Hang up" in game.hud.hook.text and "Skip" not in game.hud.hook.text,"Only how to hang up: "+game.hud.hook.text)
	var from := clock
	var began:float = game.shift.time
	var rows:int = game.shift.history.size()
	var most := [0]
	until(func():
		most[0] = maxi(most[0],int(game.hud.alert.visible)+int(game.hud.caption_bg.visible))
		return game.shift.ringing=="red",300.)
	print("   first hold: %.1f s for %.0f s of the night" % [clock-from,game.shift.time-began])
	check(names(words)==[LAID,COUNTED[0]]+STOPS+[COUNTED[1]] and most==[1],"Four things to read, one at a time: "+str(names(words)))
	check(voices.is_empty(),"Not a word is spoken: "+str(names(voices)))
	check(game.shift.history.size()-rows==1 and "RED" in game.shift.history.back(),"The log knows nothing about it: "+str(game.shift.history.slice(rows)))
	check(game.shift.time-Shift.MEDIC<=DT and clock-from<60. and clock-from>40.,"The red phone rings after %.1f s" % (clock-from))
	var gap := 0.
	for i in range(3,far.size()): gap = maxf(gap,far[i][0]-far[i-1][0])
	check(gap<24.,"Something happens every now and then, %.1f s apart at most" % gap)
	# Her hands are full. He goes down for it, and that is written down.
	check(game.stay.on() and beds().bus_cab.playing,"The bell does not hang him up")
	var level:float = AudioServer.get_bus_volume_linear(game.sound._index("wire"))
	step(1.5)
	check(AudioServer.get_bus_volume_linear(game.sound._index("wire"))<level*.6,"It has the ear all the same")
	step(3.)
	check(AudioServer.get_bus_volume_linear(game.sound._index("wire"))>level*.85,"Between two bursts he is there again")
	game.player.target = "red"
	press()
	check(game.items.receiver=="" and game.shift.ringing=="red","To answer it she has to put him down first")
	check(game.items.receiver=="" and not game.stay.on() and game.sound.far.get_child_count()==game.sound.far.get_children().filter(func(feed): return feed.is_queued_for_deletion()).size(),"One movement and the bus is gone")
	check(held().by=="red" and held()["for"]>200. and held().from<0.,"The night knows who and why: "+str(held()))
	check(Stayed.lines(game.shift)==PackedStringArray(["Cal / you put him down at 00:09:04 for the red phone."]),str(Stayed.lines(game.shift)))

## The panel is not in a hurry while there is a hand on it. He is, once he has
## been told where to go.
func hands_on() -> void:
	open("warned")
	game.stay.asked("bus_warn")
	for i in 8:
		step(2.)
		nudge()
		check(not game.stay.on(),"A moving pointer keeps it open")
	var late := folds(20.)
	check(absf(late-Stay.ASKS)<=2.*DT,"Then it folds after %.2f s" % late)
	# A click that was meant for the panel does not cut him off.
	step(.2)
	press()
	check(game.items.receiver=="beige","The late click is not a hang-up")
	step(.6)
	press()
	check(game.items.receiver=="","The next one is")
	check(held().get("by","")=="you" and Stayed.lines(game.shift).is_empty(),"Four seconds are not worth a line")
	# Everything asked, so nothing is left to wait for.
	open("warned")
	ask("cal_list")
	game.stay.asked("bus_warn")
	check(absf(folds(20.)-Stay.FOLDS)<=2.*DT,"With no question left it folds with the last word")
	game._close()
	# A skip only ends the sentence.
	open("choice")
	game._panel_command("act|bus_warn")
	step(1.)
	game.dialogue.skip()
	check(not game.stay.on(),"Not in the middle of a sentence")
	check(absf(folds(20.)-Stay.FOLDS)<=2.*DT,"A skipped answer folds as soon as a spoken one")
	game._close()
	# On her way to another row, or to the hook.
	open("choice")
	game._panel_command("act|bus_warn")
	quiet()
	var from := clock
	until(func():
		nudge()
		return game.stay.on(),20.)
	check(absf(clock-from-Stay.FOLDS)<=2.*DT,"No hand holds him, he goes after %.2f s" % (clock-from))
	check(game.console.current_options.has("cal_list") or game.modal=="","With his list unread")
	game._close()
	# An ambulance behind him is worth another question.
	open("choice")
	game._close()
	act([1320.,"red","hangup",1330.])
	settle()
	dial("2174")
	quiet()
	ask("bus_hazard")
	ask("crossing:Cider")
	ask("bus_warn")
	check(game.console.current_options.has("cal_pass"),"Somebody else needs him: "+str(game.console.current_options.keys()))
	for i in 4:
		step(2.)
		nudge()
		check(not game.stay.on(),"He is asked to wait")
	check(absf(folds(20.)-Stay.ASKS)<=2.*DT,"And lays it down when she has nothing to say")
	game._close()
	# What was said on another call has nothing to do with this one.
	open("later")
	dial("2174")
	quiet()
	ask("cal_list")
	dial("2174")
	quiet()
	check(absf(folds(20.)-Stay.GREETS)<=2.*DT,"Every call begins with a greeting")
	game._close()
	# He would not do it for the wrong road.
	open("choice")
	game._panel_command("act|bus_wrong")
	quiet()
	check(folds(25.)==INF and game.modal=="call","He stays on the line and she has to say it again")
	game._close()

## The red phone took her off the line. He has not put his down.
func called_away() -> void:
	var taken := func(read:bool) -> void:
		open("warned")
		folds(20.)
		until(func(): return when(words,COUNTED[1])[0]<INF and game.shift.ringing=="red",200.)
		game._close()
		game.use("red")
		game.dialogue.clear()
		step(1.)
		game._close()
		if read: act(["fire_run"])
		settle()
		listen()
	taken.call(true)
	game.use("beige")
	check(game.stay.on() and game.modal=="" and game.items.receiver=="beige" and game.items.number=="2174" and game.shift.state.contact=="2174","She lifts it and he is there")
	check(not game.sound._dialtone.playing and game.sound.far.place=="bus" and beds().size()==2,"Wipers where the tone should be")
	press()
	check(game.stay.on(),"The press that lifted it does not put it down")
	step(1.)
	check(names(words)==["[ No dial tone. Wipers. ]"] and "Hang up" in game.hud.hook.text,"%s   %s" % [names(words),game.hud.hook.text])
	remember("found")
	check(until(func(): return game.items.receiver=="",200.),"He hangs up")
	check(names(words)==["[ No dial tone. Wipers. ]",THERMOS,BELL,CLIPPED],"Nothing a second time: "+str(names(words)))
	check(absf(when(far,"bus_bell")[2]-STAMP)<=DT+.001 and held().by=="them","And she is there at 00:12:00")
	check(Stayed.lines(game.shift)==PackedStringArray(["Cal / you were on the line at 00:12:00."]),str(Stayed.lines(game.shift)))
	game.use("beige")
	check(game.modal=="dial" and not game.stay.on(),"After that it is a telephone again")
	game._close()
	# From a file, without the caption.
	open("found")
	step(3.)
	check(game.stay.on() and game.items.receiver=="beige" and names(words).is_empty() and beds().size()==2,"He is there in a saved night, too: "+str(names(words)))
	# One press for somebody who wants to call another number.
	press()
	check(game.items.receiver=="" and held().by=="you","One press")
	var at:String = game.shift._clock(game.shift.time,true)
	check(Stayed.lines(game.shift)==PackedStringArray(["Cal / you hung up on him at %s." % at]),str(Stayed.lines(game.shift)))
	game.use("beige")
	check(game.modal=="dial" and game.items.number=="" and not game.stay.on(),"And there is a tone")
	game._close()
	# She lets the red phone ring and wants somebody else on this one.
	open("warned")
	folds(20.)
	until(func(): return game.shift.ringing=="red",200.)
	game._close()
	check(held().by=="red","Put down for the bell")
	game.use("beige")
	step(1.)
	check(game.stay.on(),"He is there once")
	press()
	check(game.items.receiver=="" and game.shift.ringing=="red" and held().by=="you","And put down for good, with the bell still going")
	game.use("beige")
	check(game.modal=="dial" and not game.stay.on(),"So she can call anybody while it rings")
	game._close()
	# Ora has been on the telephone in the meantime.
	taken.call(false)
	check(until(func(): return game.shift.ringing=="beige",200.),"The other end of the county rings")
	game.use("beige")
	check(game.modal=="call" and game.shift.state.contact=="6211" and not game.stay.on(),"That is Ora")
	game._close()
	game.use("beige")
	check(game.modal=="dial","Whoever rings has the line to herself")
	game._close()
	check(Stayed.lines(game.shift)[0].ends_with("for the red phone.") and held().by=="red",str(Stayed.lines(game.shift)))
	# Or it is past midnight and twelve minutes.
	taken.call(true)
	act([STAMP+1.])
	settle()
	game.use("beige")
	check(game.modal=="dial","He has hung up by himself")
	game._close()

func nudge() -> void:
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(9.,0.)
	game._input(move)

## The terminal has a changed tape for her. It waits for her hand.
func the_tape() -> void:
	open("choice")
	game._panel_command("act|bus_warn")
	folds(40.)
	step(3.)
	check("tape changed" not in " ".join(names(words)),"Not while he is on the line: "+str(names(words)))
	press()
	step(.1)
	check(game.items.receiver=="" and game.hud.alert.text=="BUS 7 tape changed. Compare on CRT." and game.hud.alert_timer>0.,"Then she can read it: "+game.hud.alert.text)
	# Not after the red phone, and not after he has hung up.
	open("choice")
	game._panel_command("act|bus_warn")
	folds(40.)
	until(func(): return game.shift.ringing=="red",200.)
	press()
	step(.1)
	check(game.items.receiver=="" and "tape changed" not in " ".join(names(words)),"The bell is news enough: "+str(names(words)))
	# Put down in the middle of his answer.
	open("choice")
	game._panel_command("act|bus_warn")
	step(1.)
	game._close()
	step(.1)
	check(game.hud.alert.text=="BUS 7 tape changed. Compare on CRT." and game.hud.alert_timer>0.,"Or she has not waited for that at all")

## He stops on the way up and opens the door. The other engine and the road wait
## for as long as that takes, and nothing may run over it.
func the_stop() -> void:
	open("warned")
	folds(20.)
	check(until(func(): return when(far,"bus_halt")[0]<INF,40.),"He stops")
	var wet:float = beds().bus_road.volume_linear
	remember("stop")
	step(4.5)
	check(beds().bus_cab.volume_linear<.001 and beds().bus_road.volume_linear<.001,"One engine and one pair of wipers at a time")
	var before := far.size()
	step(5.5)
	check(far.size()==before and words.back()[1]==STOPS[0] and game.hud.alert_timer>0.,"The door stands open for six seconds, and that is all")
	step(1.)
	check(words.back()[1]==STOPS[1],"It is read when the door has shut")
	step(5.)
	check(beds().bus_cab.volume_linear>.25 and absf(beds().bus_road.volume_linear-wet)<.01,"Then he drives on")
	until(func(): return game.shift.ringing=="red",60.)
	var again := when(far,"bus_nine_again")
	check(again[0]-when(far,"bus_halt")[0]>Stayed.CAL.events[2].lasts,"And counts them again: "+str(names(far)))
	# Out of a file from the middle of it the bus is on the road.
	open("stop")
	step(1.)
	check(beds().bus_cab.volume_linear>.25 and beds().bus_road.volume_linear>wet*.9,"Loaded, it is on its way")
	until(func(): return game.shift.ringing=="red",60.)
	check(when(far,"bus_halt")[0]==INF and names(words)==[COUNTED[1]],"He has stopped once: "+str(names(words)))
	# Whoever hung up before it may have it on the next call, and all of it.
	open("warned")
	folds(20.)
	until(func(): return when(words,COUNTED[0])[0]<INF,30.)
	step(.5)
	check(game.hud.alert.visible and game.hud.alert.text==COUNTED[0],"She is reading that he counts")
	game._close()
	frame()
	check(not game.hud.alert.visible,"And no longer when she has put him down")
	act([1320.,"red","hangup","fire_run"])
	settle()
	remember("counted")
	for at in [1460.,1470.]:
		open("counted")
		game.shift.tick(at-game.shift.time)
		dial("2174")
		quiet()
		folds(20.)
		listen()
		until(func(): return game.stay.stage=="bell",200.)
		var on_time:bool = at<1470.
		check((when(far,"bus_halt")[0]<INF)==on_time,"Called at %s, stops %s" % [game.shift._clock(at,true),on_time])
		check(names(words).slice(0,3)==[AGAIN]+(STOPS if on_time else []) and COUNTED[1] not in names(words),"One thing on the way: "+str(names(words)))
		if on_time: check(clock-when(far,"bus_halt")[0]>Stayed.CAL.events[2].lasts,"%.1f s until the bell" % (clock-when(far,"bus_halt")[0]))
	game._close()

## Midnight and twelve minutes, on the right road and on the line.
func midnight() -> void:
	open("later")
	dial("2174")
	quiet()
	listen()
	check(absf(folds(20.)-Stay.GREETS)<=2.*DT,"A greeting leaves the panel up longer")
	var trust:float = game.shift.state.trust.Cal
	var from := clock
	check(until(func(): return game.items.receiver=="",200.),"The receiver goes down by itself")
	print("   second hold: %.1f s, %.1f s of it from the stamp on" % [clock-from,clock-when(far,"bus_bell")[0]])
	check(names(words)==[LAID,COUNTED[0],BELL,CLIPPED] and when(far,"bus_halt")[0]==INF,"What she reads: "+str(names(words)))
	var bell := when(far,"bus_bell")
	check(absf(bell[2]-STAMP)<=DT+.001,"The bell is there at 00:12:00, not %.3f s off" % (bell[2]-STAMP))
	check(names(voices)==["bus_confirm_0"],"He says it to her: "+str(names(voices)))
	check(game.shift.state.voice_log.get("bus","")=="bus_confirm","And it is on the tape as it always was")
	var order := [bell,when(far,"bus_lifted"),when(voices,"bus_confirm_0"),when(far,"bus_clip")]
	for i in range(1,4): check(order[i][0]>order[i-1][0]+1.,"In that order")
	check(absf(clock-when(far,"bus_clip")[0]-Stay.KEY_UP-Stay.DEAD)<=4.*DT,"Two seconds of a dead line, not %.2f" % (clock-when(far,"bus_clip")[0]-Stay.KEY_UP))
	check(game.hud.alert.text==CLIPPED and game.hud.alert_timer>.2,"What he did last can be read to the end")
	check(held().by=="them" and game.shift.state.trust.Cal==trust+2.,"One for the road and one for staying")
	check(Stayed.lines(game.shift)==PackedStringArray(["Cal / you were on the line at 00:12:00."]),str(Stayed.lines(game.shift)))
	check(game.modal=="" and game.stay.stage=="" and game.sound.far.place=="","Nothing is left of it")
	# A second connection does not repeat what he has done already.
	open("warned")
	folds(20.)
	until(func(): return when(words,COUNTED[1])[0]<INF,60.)
	game._close()
	act([1320.,"red","hangup","fire_run",1340.])
	settle()
	dial("2174")
	quiet()
	folds(20.)
	listen()
	until(func(): return game.items.receiver=="",200.)
	check(names(words)==[AGAIN,THERMOS,BELL,CLIPPED],"The second time: "+str(names(words)))

## The road is dry before the bell and as long as it lasts.
func dry() -> void:
	open("later")
	game.shift.tick(1480.-game.shift.time)
	dial("2174")
	quiet()
	game.stay._quiet = INF
	frame()
	check(game.stay.on(),"On the line")
	until(func(): return game.shift.time>=STAMP-Stay.DRY-.1,30.)
	var road:AudioStreamPlayer = beds().bus_road
	var wet:float = road.volume_linear
	var cab:float = beds().bus_cab.volume_linear
	until(func(): return game.shift.time>=STAMP-.4,30.)
	check(road.volume_linear<wet*.02,"The road is dry before the bell comes, %.4f of %.4f" % [road.volume_linear,wet])
	until(func(): return game.stay.stage=="bell",30.)
	check(road.volume_linear<wet*.02,"No rain, no tyres and no wipers under the bell, %.4f of %.4f" % [road.volume_linear,wet])
	check(beds().bus_cab.volume_linear<cab*.65 and beds().bus_cab.volume_linear>cab*.1,"The engine stays")
	step(Stay.BELL-.1)
	check(road.volume_linear<wet*.02,"Until it has gone by")
	step(2.3)
	check(road.volume_linear>wet*.8,"Then the water is back")
	game._close()

## She has let Medic 3 ring for three minutes. That bell does not strike into
## the other one, on either road, and goes on behind it.
func red_rings_on() -> void:
	for road in ["bus_warn","bus_wrong"]:
		open("choice")
		ask(road)
		# On the low road there is something left to say, so the panel stays.
		check((folds(20.)<INF)==(road=="bus_warn"),"On the line, "+road)
		game.shift.tick(1480.-game.shift.time)
		var bursts := []
		var heard := {}
		until(func():
			var bell = game.sound._ringer
			if is_instance_valid(bell) and not heard.has(bell.get_instance_id()):
				heard[bell.get_instance_id()] = true
				bursts.append(game.shift.time-STAMP)
			return game.shift.time>=STAMP+12.,60.)
		check(game.shift.ringing=="red" and bursts.any(func(at): return at<-Stay.DRY),"It rings all the way there "+str(bursts))
		check(bursts.all(func(at): return at<=-Stay.DRY+dt or at>=Stay.BELL-dt),"Not into the crossing bell "+str(bursts))
		check(bursts.any(func(at): return at>0. and at<Stay.BELL+2.*dt),"And it has not given up "+str(bursts))
		game._close()
	# Rung up for the first time with that bell in the room, he does not count,
	# and what passes on the road instead has no beat.
	open("choice")
	game.shift.tick(1400.-game.shift.time)
	ask("bus_warn")
	check(folds(20.)<INF and game.shift.ringing=="red","On the line while the other one rings")
	game.stay._rng.seed = 12
	listen()
	until(func(): return game.stay.stage=="bell",120.)
	var road := far.filter(func(row): return row[1] in Stayed.CAL.air)
	var pauses := range(1,road.size()).map(func(i): return road[i][0]-road[i-1][0])
	print("   under the bell: ",pauses.map(func(gap): return snappedf(gap,.1)))
	check(names(far).size()==road.size()+1 and names(words)==[LAID],"Nobody counts under a bell: %s %s" % [names(far),names(words)])
	check(pauses.size()>2 and pauses.all(func(gap): return gap>=Stay.AIR.x) and pauses.max()-pauses.min()>1.,"No beat: "+str(pauses))
	game._close()

## The panel is still up when the stamp comes, on either road.
func at_the_panel() -> void:
	open("later")
	game.shift.tick(1486.-game.shift.time)
	dial("2174")
	quiet()
	ask("cal_list")
	check(until(func(): return game.stay.stage=="bell",20.),"The bell does not wait for her")
	check(beds().size()==2 and game.modal=="","The panel is gone and the bus is there")
	game._close()
	check(Stayed.lines(game.shift)==PackedStringArray(["Cal / you were on the line at 00:12:00."]) or held()["for"]<Stayed.WORTH,"She was there for it")

## He is on the low road, and she is on the line with him.
func low_road() -> void:
	open("called")
	game.shift.tick(1490.-game.shift.time)
	dial("2174")
	listen()
	check(until(func(): return game.stay.on(),30.) and game.shift.state.bus_result=="lost","At the stamp the panel folds")
	check(game.stay.stage=="tape" and beds().is_empty(),"Only what was on the tape")
	var from := clock
	frame()
	frame()
	check(absf(when(voices,"bus_river_0")[2]-STAMP)<=2.*DT+.001,"It begins at 00:12:00")
	until(func(): return game.stay.stage=="gone",60.)
	print("   the low road: %.1f s at her ear" % (clock-from))
	var tape := []
	for i in 8: tape.append("bus_river_%d" % i)
	check(names(voices).slice(-8)==tape,"Sound for sound: "+str(names(voices)))
	check(when(far,"bus_bell")[0]==INF,"No second bell")
	var rows:int = game.shift.history.filter(func(row): return "Bus 7 lost" in row).size()
	check(rows==1,"The terminal files it at its stamp")
	listen()
	step(90.)
	check(game.items.receiver=="beige" and game.stay.stage=="gone" and game.modal=="","Nobody hangs up")
	check(far.is_empty() and voices.is_empty() and "Vega" not in str(names(voices)),"Nothing is added: "+str(names(far)+names(voices)))
	check(game.haste==0.,"And the night does not hurry it")
	# His name is in the log while his line is open, and the pencil works with
	# one hand.
	tab()
	game.documents.to_names()
	var line = game.documents.name_at_hand()
	check(line!=null and line.row.id=="bus" and line.open(),"He is in the log already")
	line._button(true)
	until(func():
		line._process(dt)
		return not line.held,3.)
	check(game.shift.state.struck.get("bus",0.)==1.,"She crosses him out")
	check(game.items.receiver=="beige" and game.stay.stage=="gone","And still nobody hangs up")
	game._close()
	check(game.modal=="" and game.stay.stage=="gone","The page goes and the line stays")
	step(1.)
	var at:String = game.shift._clock(game.shift.time,true)
	game._close()
	check(game.items.receiver=="" and held().by=="nobody","She has to")
	check(Stayed.lines(game.shift)==PackedStringArray(["Cal / the line stayed open. You hung up at %s." % at]),str(Stayed.lines(game.shift)))
	check(game.shift.state.voice_log.get("bus","")=="bus_lost","What Vega says is still on file")
	# A bus that is gone does not take the telephone off its clip again.
	dial("2174")
	quiet()
	check(folds(15.)==INF,"The number does not answer")
	game._close()
	# No ring for a name with a line through it, on a line on which it would
	# ring for an open one. The red phone has had its answer by then.
	act(["red","hangup"])
	remember("crossed")
	for crossed in [true,false]:
		open("crossed")
		if not crossed: game.shift.state.struck.erase("bus")
		var due:float = Shift.BUS+2.*Shift.LEAD
		while game.shift.time<due-5.:
			game.shift.tick(minf(20.,due-5.-game.shift.time))
			if game.shift.ringing=="red": act(["red","hangup"])
		settle()
		check(game.shift.ringing=="" and game.items.receiver=="","The line is free at 00:20:55")
		var rang:bool = until(func(): return game.shift.knell!="",30.)
		check(rang!=crossed,"And at 00:21:00 %s" % ("no phone rings" if crossed else "it rings for an open name"))

## Ora has a van at the door at the same second. That can wait for a sentence.
func notices() -> void:
	open("warned")
	game._close()
	act([1320.,"red","hangup",1440.])
	settle()
	dial("2174")
	quiet()
	listen()
	until(func(): return game.items.receiver=="",100.)
	check(game.haste==0.,"With Amos on the board the night keeps its own time")
	step(1.)
	var van:Array = words.filter(func(row): return "clinic van" in row[1])
	check(van.size()==1 and van[0][0]>when(words,CLIPPED)[0]+2.,"The van is announced after he has hung up: "+str(names(words)))
	check(when(words,BELL)[0]<INF,"And nothing talks over the bell")

## The clock hurries for her and lets go in time, whatever the frame rate.
func rates(fps:int) -> void:
	dt = 1./fps
	for pace in [true,false]:
		open("warned")
		game.prefs.pace = pace
		game._apply()
		# Without the option the whole wait is five minutes long.
		if not pace: game.shift.tick(1305.-game.shift.time)
		folds(20.)
		var from := clock
		var began:float = game.shift.time
		var most := {"haste":0.,"left":INF,"pitch":0.}
		until(func():
			most.haste = maxf(most.haste,game.haste)
			if game.haste>0.: most.left = Shift.MEDIC-game.shift.time
			for feed in game.sound.far.get_children(): most.pitch = maxf(most.pitch,feed.pitch_scale)
			return game.shift.time>=Shift.MEDIC,400.)
		var spent := clock-from
		check(game.shift.time-Shift.MEDIC<=dt+.001,"It arrives at the bell, %d fps" % fps)
		check(most.pitch>1. and most.pitch<1.12,"What she hears never runs faster, %.2f" % most.pitch)
		if pace:
			check(most.haste>2. and most.left>=Stay.CLEAR-1.,"The last eight seconds are real, %.2f at %d fps" % [most.left,fps])
			check(absf(spent-WAIT)<1.5,"As long as at every other rate: %.1f s" % spent)
		else: check(most.haste==0. and absf(spent-Shift.MEDIC+began)<.2,"Without the option every second is one: %.1f s" % spent)
		print("   %d fps, pace %s: %.1f s" % [fps,pace,spent])
		game._close()
	dt = DT
	game.prefs.pace = true
	game._apply()

## A file from the middle of it, at every point where something is under way.
func files() -> void:
	open("later")
	dial("2174")
	quiet()
	folds(20.)
	step(12.)
	remember("open")
	for mark in [["bell","bell",.5],["back","after",.5],["word","word",1.],["clip","clip",.3],["dead","dead",.5]]:
		until(func(): return game.stay.stage==mark[1],200.)
		step(mark[2])
		remember(mark[0])
	until(func(): return game.items.receiver=="",30.)
	for id in ["open","bell","back","word","clip","dead"]:
		open(id)
		check(game.items.receiver=="beige" and game.modal=="" and game.stay.on(),"Saved at "+id+": the line is still held")
		var trust:float = game.shift.state.trust.Cal
		check(until(func(): return game.items.receiver=="",120.),"Saved at "+id+": it ends")
		check(held().by=="them" and game.shift.state.trust.Cal==trust+(2. if id=="open" else 1.),"Saved at "+id+": once")
		check(names(far).count("bus_bell")==int(id=="open"),"Saved at "+id+": the bell goes by once")
		check(names(far).count("bus_laid")==0,"Saved at "+id+": he does not lay it down again")
	# The checkpoint of the next call has both receivers on their hooks.
	open("warned")
	folds(20.)
	until(func(): return game.shift.ringing=="red",200.)
	var retry:Dictionary = game.checkpoint_data
	check(retry.items.receiver=="" and retry.shift.state.contact=="" and Stayed.live(retry.shift.state)=="","The retry point has nobody on the line")
	check(held().from>=0.,"She still has")
	open("warned")
	game.begin(retry.duplicate(true))
	step(1.)
	check(game.items.receiver=="" and game.modal=="" and not game.stay.on() and game.shift.ringing=="red","And it opens on the ringing phone")
	# The low road, in the middle of the tape and after it.
	open("called")
	game.shift.tick(1492.-game.shift.time)
	dial("2174")
	until(func(): return game.stay.stage=="tape",30.)
	step(12.)
	remember("tape")
	until(func(): return game.stay.stage=="gone",60.)
	step(3.)
	remember("gone")
	open("tape",true)
	until(func(): return game.stay.stage=="gone",60.)
	var rest := names(voices)
	check(rest.size()>3 and rest.size()<7 and rest==range(8-rest.size(),8).map(func(i): return "bus_river_%d" % i),"The tape goes on where it was: "+str(rest))
	open("gone")
	step(20.)
	check(game.items.receiver=="beige" and game.modal=="" and names(voices).is_empty(),"The empty line is still empty")
	game._close()
	check(held().by=="nobody","And hers to put down")
	# Files from before, and files that somebody has been at.
	var old:Dictionary = nights.warned.duplicate(true)
	old.shift.state.erase("held")
	check(game._valid_save(old,false),"A night without the field is a night")
	game.begin(old)
	check(game.shift.state.held=={} and folds(20.)<INF,"And he stays on the line in it")
	for wrong in [7,{"cal":3},{"cal":{"from":NAN,"for":0.,"by":"","at":-1.,"told":[]}},{"cal":{"from":0.,"for":0.,"by":"me","at":-1.,"told":[]}},{"cal":{"from":0.,"for":0.,"by":"","at":-1.,"told":[4]}},{"cal":{"from":0.,"for":0.,"by":"","told":[]}}]:
		var broken:Dictionary = nights.warned.duplicate(true)
		broken.shift.state.held = wrong
		check(not game._valid_save(broken,false),"Refused: "+str(wrong))
	var stray:Dictionary = nights.later.duplicate(true)
	stray.shift.state.held = {"cal":{"from":1000.,"for":0.,"by":"","at":-1.,"told":["laid"]}}
	game.begin(stray)
	step(1.)
	check(not game.stay.on() and game.items.receiver=="","A line without a receiver holds nothing up")
	dial("2174")
	step(1.)
	check(game.modal=="call","And the phone still works")
	game._close()

## Reading the log with the receiver at her ear.
func the_log() -> void:
	open("warned")
	folds(20.)
	tab()
	check(game.modal=="notes" and game.stay.on(),"The log opens over it")
	until(func(): return names(words).has(LAID),5.)
	check(names(words)==[LAID] and game.hud.alert.is_visible_in_tree(),"Captions keep coming over the page")
	step(12.)
	game._close()
	check(game.modal=="" and game.items.receiver=="beige" and game.stay.on(),"And closes on the held line, not on the panel")
	game.shift.tick(1494.-game.shift.time)
	game.shift.act("fire_run")
	tab()
	check(until(func(): return game.items.receiver=="",60.) and game.modal=="notes","He hangs up while she reads")
	game._close()
	check(game.modal=="" and game.items.receiver=="","Nothing comes back when the page is turned")
	step(1.)

## The rest of the station while she listens.
func the_room() -> void:
	open("warned")
	folds(20.)
	game.player.get_up()
	step(1.)
	check(not game.player.seated and game.stay.on(),"She stands up with it")
	game.player.rotation.y = PI
	step(Stay.AFTER)
	check(game.stay.on() and game.haste>0.,"She may turn her back on the desk. The night goes on")
	var spared := {}
	for i in roundi(25./DT):
		frame()
		if game.director.window.active() or game.director.window.armed() or game.director.routine.showing(): spared.window = true
		if game.director.echo>=0.: spared.steps = true
	check(spared.is_empty(),"Nobody else comes in the meantime: "+str(spared.keys()))
	game._close()

## What is typed on the sheet beside tonight's names.
func the_report() -> void:
	for id in ["later","called"]:
		open(id)
		game.shift.tick(1492.-game.shift.time)
		dial("2174")
		until(func(): return game.stay.stage=="gone" or game.items.receiver=="",80.)
		var at:String = game.shift._clock(game.shift.time,true)
		game._close()
		act([1860.,1890.,"red","hangup",2460.,"red",3000.])
		filed(["Cal / you were on the line at 00:12:00." if id=="later" else "Cal / the line stayed open. You hung up at %s." % at])
	# Never put down at all.
	open("called")
	game.shift.tick(1492.-game.shift.time)
	dial("2174")
	until(func(): return game.stay.stage=="gone",80.)
	act([1860.,2460.,3000.])
	step(.2)
	check(game.sound.far.place=="" and not game.stay.on(),"The epilogue has the sound to itself")
	filed(["Cal / the line is still open."])

## The night has ended. The closing scene, the report, and what lies under it.
func filed(rows:Array) -> void:
	check(game.shift.ending!="" and " / " not in game.shift.ending,"The report itself keeps out of it")
	until(func(): return game.mode=="ending",60.)
	check(game.mode=="ending" and game.menu.two_sheets(),"The report has a second sheet")
	var sheet = game.menu.report.under
	check("".join(sheet.typed.hits.map(func(hit): return hit.mark))=="".join(rows).replace(" ",""),"Typed on it: "+str(rows))
	check(sheet.names.any(func(row): return row.id=="bus"),"Beside the name")
	var alone:float = game.sign_off.SETTLE+game.sign_off.ROW*sheet.names.size()
	game.sign_off._next(game)
	check(game.sign_off.stage=="names" and game.sign_off._read>=alone+1.,"And there is time to read it, %.1f s" % game.sign_off._read)

func scenes() -> Dictionary:
	evening()
	return {"ridge":ridge,"the_stop":the_stop,"hands_on":hands_on,"called_away":called_away,"the_tape":the_tape,"midnight":midnight,"dry":dry,"red_rings_on":red_rings_on,"at_the_panel":at_the_panel,"low_road":low_road,
		"notices":notices,"rates_30":func(): rates(30),"rates_60":func(): rates(60),"rates_144":func(): rates(144),"files":files,"the_log":the_log,"the_room":the_room,"the_report":the_report}

func run() -> void:
	root.size = Vector2i(1280,720)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-stay-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	for part in [game,game.storm,game.station,game.desk,game.sound]: part.set_process(false)
	game.player.set_physics_process(false)
	await physics_frame
	var all := scenes()
	var only := OS.get_cmdline_user_args()
	for id in all:
		if not only.is_empty() and id not in only: continue
		var before := failures
		var begun := Time.get_ticks_msec()
		all[id].call()
		print("%-14s %5d ms   %s" % [id,Time.get_ticks_msec()-begun,"" if failures==before else "%d failures" % (failures-before)])
		# Everything that has stopped sounding meanwhile is only freed here.
		for i in 3: await process_frame
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("On the line: ",checks," checks, ",failures," failures")
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
