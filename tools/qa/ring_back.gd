extends SceneTree
## Calls that came right ring the desk back, in the real host and one frame
## after the other by hand. What she hears, what is left without the sound,
## and everything a bell has to wait for. The rules themselves are in
## game/tests/shift_rings.gd.
## Names of scenes as arguments run only those.
const Shift := preload("res://sim/shift.gd")
const RingBack := preload("res://sim/ring_back.gd")
const Patrol := preload("res://storm/patrol.gd")
const CAMPAIGN := "res://campaign/campaign.gd"
const DT := 1./60.
const RED_BURST := 2.44
const OPENING := ["tape","radio:155.7","checkin","map","directory","dial:6211","heard:motel_1","hangup","file_count","file",
	960.,"red","hangup"]
const WARNED := ["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]
var game
var checks := 0
var failures := 0
var clock := 0.
var nights := {}
var beeps := 0
var notes := []
var bursts := []

func _init() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label+"   "+game.shift._clock(game.shift.time,true))

func frame() -> void:
	var before:int = game.sound._ring_count
	game.player._physics_process(DT)
	game._process(DT)
	for part in [game.storm,game.station,game.desk,game.sound]: part._process(DT)
	clock += DT
	if game.sound._ring_count!=before and game.sound._ring_count>0: bursts.append(clock)

func step(seconds:float) -> void:
	for i in roundi(seconds/DT): frame()

func until(done:Callable,limit:float) -> bool:
	for i in roundi(limit/DT):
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

func seat() -> void:
	game.player.get_up()
	game.player.position = Vector3(0,.005,1.5)
	game.player.velocity = Vector3.ZERO
	game.player.take_seat(true)

func remember(id:String) -> void:
	check(game._save("manual"),"Keep "+id)
	nights[id] = game.record.read(game._slot("manual"))

func _listen() -> void:
	game.shift.effect.connect(func(id): beeps += int(id=="beep"))
	game.shift.alert.connect(func(text): notes.append(text))

## Fitch has given up on his plate and nothing else is going on in the room.
func open(id:String,at:=0.) -> void:
	game.begin(nights[id].duplicate(true))
	_listen()
	game.director.entry.data.stage = "expired"
	if at>game.shift.time: game.shift.tick(at-game.shift.time)
	game.items.receiver = ""
	game.silence = 0.
	game.curtain = 0.
	seat()
	frame()
	settle()
	step(4.)
	beeps = 0
	notes.clear()
	bursts.clear()

func evening() -> void:
	game.begin()
	seat()
	settle()
	act(OPENING+WARNED+[1320.,"red","hangup",1352.])
	remember("motel")
	act(["fire_run","heard:bus_river_3","heard:bus_saved_1",1371.,"red","hangup",1503.])
	remember("rescued")
	act([1580.,"beige","heard:cal_aftermath_1","hangup",1735.])
	remember("cal")
	act([1890.,"red","hangup",1932.])
	remember("exchange")
	game.begin()
	seat()
	act(OPENING.slice(0,10))
	game.shift.tick(1.)
	remember("filed")
	game.begin()
	seat()
	act(OPENING+[1320.,"red","hangup","fire_run",1531.,"red","hangup",1585.])
	remember("lost")

func lamp(id:String) -> float:
	return game.desk._phones[id].led.emission_energy_multiplier

## Runs until a set starts to ring. How long that took, or INF.
func bell(id:String,limit:float) -> float:
	var from := clock
	return clock-from if until(func(): return game.shift.ringing==id,limit) else INF

func red_line() -> void:
	open("motel")
	game.shift.act("fire_run")
	check(game.dialogue.busy(),"Fire 2 answers on the radio")
	var from := clock
	var quiet := 0.
	var goal := ""
	while game.shift.ringing=="" and clock-from<30.:
		quiet = 0. if game.dialogue.busy() else quiet+DT
		goal = game._goal()
		frame()
	print("   rescued at 00:09:36, last word %.2f s and bell %.2f s later" % [clock-from-quiet,clock-from])
	check(game.shift.ringing=="red" and absf(clock-from-RingBack.SOON)<=2.*DT,"Eleven seconds after the order, not %.2f" % (clock-from))
	check(quiet>=game.LAST_WORD,"Not before the last word has settled")
	check(beeps==0 and notes.is_empty(),"Nothing had told her that it worked: "+str(notes))
	from = clock
	var blank := []
	var tasks := []
	until(func():
		if game.shift.ringing=="": return true
		if clock>from and not (game.hud.bell.visible and game.hud.bell.text=="[ RED PHONE RINGING ]"): blank.append(clock-from)
		if game._goal()!=goal: tasks.append(game._goal())
		return false,60.)
	check(blank.is_empty(),"Without sound the screen says which phone it is "+str(blank.slice(0,3)))
	check(tasks.is_empty() and "telephone" not in goal,"Nothing tells her to answer it "+str([goal]+tasks.slice(0,1)))
	check(absf(clock-from-RingBack.RING)<=2.*DT,"It rings for %.2f s" % (clock-from))
	check(bursts.size()==7,"Seven bursts, not %d" % bursts.size())
	for i in range(1,bursts.size()):
		check(absf(bursts[i]-bursts[i-1]-5.65)<=2.*DT,"It never backs off, burst %d after %.2f s" % [i+1,bursts[i]-bursts[i-1]])
	if not bursts.is_empty(): check(clock-bursts.back()>RED_BURST,"The last one rings out")
	check("RED   /   MEDIC 3   /   no answer" in game.shift.history.back(),"One dry row on the log")
	frame()
	check(game.hud.bell.text=="" and lamp("red")==0.,"And the set is dark again")
	step(20.)
	check(game.shift.ringing=="" and beeps==0,"He does not try again")

func lamps() -> void:
	# In step with the bell, or steady when flashes are reduced.
	for reduced in [false,true]:
		open("motel")
		game.prefs.flash_reduce = reduced
		game._apply()
		game.shift.act("fire_run")
		bell("red",20.)
		frame()
		var seen := {}
		for i in roundi(12./DT):
			frame()
			seen[snappedf(lamp("red"),.01)] = true
		check(seen.size()==(1 if reduced else 2) and (not reduced or not seen.has(0.)),"The lamp of the red set, reduced %s: %s" % [reduced,seen.keys()])
	game.prefs.flash_reduce = false
	game._apply()

func lifted() -> void:
	open("motel")
	game.shift.act("fire_run")
	bell("red",20.)
	step(6.)
	game.use("red")
	check(game.items.receiver=="red" and game.shift.ringing=="" and game.dialogue.busy(),"She lifts it")
	step(.4)
	check(game.dialogue.current.get("id","")=="medic_saved_0" and game.hud.caption_bg.visible,"Lenora is on it")
	check(not is_instance_valid(game.sound._ringer) and game.hud.bell.text=="","No bell in her ear")
	until(func(): return not game.dialogue.busy(),30.)
	check(game.items.log.filter(func(row): return row.get("cue","").begins_with("medic_saved")).size()==2,"Both sentences are in the call log")
	game._close()
	check(game.items.receiver=="","Down again")
	step(30.)
	check(game.shift.ringing=="" and "no answer" not in str(game.shift.history),"That was all")

func waiting() -> void:
	# An old tape is playing at the terminal when he is due.
	open("motel")
	game.shift.act("fire_run")
	step(8.)
	game.use("crt")
	game.shift.act("replay:bus")
	var from := clock
	var quiet := 0.
	while game.shift.ringing=="" and clock-from<60.:
		quiet = 0. if game.dialogue.busy() else quiet+DT
		frame()
	print("   a tape of %.1f s keeps the bell back until %.1f s after it" % [clock-from-quiet,quiet])
	check(game.shift.ringing=="red" and quiet>=game.LAST_WORD and quiet<=game.LAST_WORD+RingBack.STEP+DT,"Three to nine seconds after the last word, not %.2f" % quiet)
	game._close()
	# The other receiver is off its hook.
	open("motel")
	game.shift.act("fire_run")
	step(8.)
	game.use("beige")
	for i in roundi(9./DT):
		frame()
		check(game.shift.ringing=="","Not while she holds a line")
	game._close()
	var late := bell("red",30.)
	check(late>=RingBack.CLICK-DT and late<=RingBack.CLICK+RingBack.STEP,"Not on the click of a receiver, %.2f s after it" % late)
	# The car of the reserve in front of the glass, and her own number coming back.
	for cue in ["window","pair"]:
		open("motel")
		game.shift.act("fire_run")
		step(8.)
		if cue=="window": game.director.window.data.stage = "look"
		else: game.director.pair.playing = true
		check(game.director.occupied(),"Something to look at or listen to, "+cue)
		game._overheard(0.)
		check(game.hushed==0.,"It counts like a voice, "+cue)
		game.director.window.data.stage = "idle"
		game.director.pair.playing = false

func in_the_dark() -> void:
	open("exchange")
	check(game.shift.at_rest()==false,"Tess is still in there")
	game.player.get_up()
	game.player.position = Vector3(0.,.005,5.2)
	var before:int = beeps
	game.shift.act("breaker")
	check(game.silence==7. and not game.shift.power,"The mains are off and the storm holds its breath")
	var late := bell("red",20.)
	print("   breaker cut, bell %.2f s later, %.2f s of silence left" % [late,game.silence])
	check(absf(late-RingBack.DARK)<=2.*DT and game.silence>1.5,"The bell falls into the silence")
	check(beeps==before and game.shift.called_back=="relay","No other sign")
	frame()
	check(game.hud.bell.visible and "RED PHONE" in game.hud.bell.text and lamp("red")>0.,"Lamp and words in the dark")
	check(not "telephone" in game._goal(),"And no order")
	game.use("red")
	step(.4)
	check(game.dialogue.current.get("id","")=="relay_dark_0","Tess in the dark")
	game._close()

func beige_line() -> void:
	open("rescued",1560.)
	var late := bell("beige",30.)
	check(absf(game.shift.time-1575.)<=2.*DT and late<INF,"Cal rings at 00:13:15")
	frame()
	check("BEIGE PHONE" in game.hud.bell.text and lamp("beige")>0.,"The other set, the other lamp")
	step(5.)
	game.use("beige")
	check(game.items.number=="2174" and game.modal=="call","The set shows his number, not the motel's: "+game.items.number)
	step(.4)
	check(game.dialogue.current.get("id","")=="cal_aftermath_0","He says what he rang for")
	check(game.console.current_options.has("cal_aftermath") or game.shift.options("call").has("cal_aftermath"),"She can ask him to say it again")
	game._close()
	check(game.modal=="" and game.items.receiver=="","Down")

## Ora rings while the beige receiver is already in the dispatcher's hand.
func dial_tone() -> void:
	open("motel",1455.)
	game.use("beige")
	check(until(func(): return game.shift.ringing=="beige",10.),"Ora's call comes due")
	bursts.clear()
	step(3.)
	check(game.modal=="dial" and bursts.is_empty() and lamp("beige")<=0.,"The set in her hand keeps its dial tone")
	check(game.hud.bell.text=="","Nothing says that it is ringing: "+game.hud.bell.text)
	check(game._save("manual"),"Keep the dial tone")
	game._load_slot("manual",true)
	step(.5)
	check(game.items.receiver=="beige" and game.hud.bell.text=="","Nor after a load")
	game._close()
	step(1.)
	check("BEIGE PHONE RINGING" in game.hud.bell.text and not bursts.is_empty(),"The bell starts with the receiver down")
	game.use("beige")
	step(.4)
	check(game.shift.state.contact=="6211" and game.modal=="call" and game.hud.bell.text=="","Ora is on the line")
	open("motel",1455.)
	game.use("beige")
	until(func(): return game.shift.ringing=="beige",10.)
	for digit in "6211": game._digit(digit)
	game._digit("CALL")
	step(.4)
	check(game.shift.state.contact=="6211" and game.shift.ringing=="" and game.hud.bell.text=="","Dialling her number reaches her as well")

func west_booth() -> void:
	open("cal")
	check(not game.storm._yard._ringing,"The booth is dark")
	# Fire 2 was at the motel at 1712. The line is clear of that.
	check(bell("beige",40.)<INF and game.shift.incoming_number=="0188","Another Cal")
	frame()
	check(game.storm._yard._ringing and game.shift.called_back=="0188","The lamp over the booth is lit")
	var most := 0.
	var least := INF
	for i in roundi(5./DT):
		frame()
		most = maxf(most,game.storm._yard._intensity)
		least = minf(least,game.storm._yard._intensity)
	check(most>.95 and least<.2,"It turns, from %.2f to %.2f" % [least,most])
	check(not game.storm._reply.lot.visible and not game.storm._figure.visible,"Nobody is at the booth")
	check(not game.storm.approach_clear({"context":game.shift.state,"time":game.shift.time,"power":true,"payphone":game._west_booth()}),"No headlights over it")
	game.prefs.flash_reduce = true
	game._apply()
	step(.2)
	var held:float = game.storm._yard._intensity
	step(3.)
	check(game.storm._yard._steady and held==1. and game.storm._yard._intensity==1.,"Steady with reduced flashes")
	game.prefs.flash_reduce = false
	game._apply()
	notes.clear()
	game.shift.act("window:west")
	check(notes==["[ The west booth is empty. Above the door, 0188. ]"],"She can look at it and read the number")
	game.use("beige")
	step(.4)
	check(game.items.number=="0188" and game.dialogue.current.get("id","")=="booth_0" and game.storm._yard._ringing,"The lamp burns while they talk")
	game._close()
	step(.1)
	check(not game.storm._yard._ringing,"And goes out with the line")

func lost_bus() -> void:
	open("lost")
	check(bell("beige",40.)<INF and game.shift.incoming_number=="0009" and absf(game.shift.time-1600.)<=2.*DT,"The old exchange rings")
	game.use("beige")
	step(.4)
	check(game.items.number=="0009" and game.dialogue.current.get("id","")=="exchange_grief_0","Somebody who has already grieved")
	game._close()

## Every take that starts in this frame, apart from the weather.
func takes(known:Dictionary) -> Array:
	var fresh := []
	for node in game.sound.get_children():
		if known.has(node.get_instance_id()) or not node.has_meta("transient"): continue
		known[node.get_instance_id()] = true
		var take:String = node.get_meta("transient")
		if take not in ["tick","drip"] and not take.begins_with("thunder"): fresh.append(take)
	return fresh

func the_car() -> void:
	# The street has the room to itself while Vega's car goes by, however long
	# the red phone rang before. A tray somebody left open moves afterwards.
	for wait in [1.5,34.]:
		open("exchange")
		game.items.cabinet = true
		game.items.tray = "archive"
		act(["radio:154.3","relay_guide","photo","approach:orchard","radio:155.7","relay_police"])
		var ordered:float = game.shift.time
		check(bell("red",20.)<INF,"Tess is out")
		step(wait)
		game.use("red")
		until(func(): return not game.dialogue.busy(),30.)
		step(.5)
		game._close()
		check(until(func(): return Patrol.patrol_elapsed(game.shift.state,game.shift.time)>=0.,40.),"The car comes, %.0f s after the bell" % wait)
		var age:float = Patrol.patrol_elapsed(game.shift.state,game.shift.time)
		check(age<.05 and game.hushed>.5,"From the end of the road, and after her last word")
		check(wait>9. or absf(game.shift.time-ordered-Patrol.DRIVE)<.05,"Half a minute after the order, not %.1f s" % (game.shift.time-ordered))
		var known := {}
		takes(known)
		var said := ""
		var inside := []
		while Patrol.patrol_elapsed(game.shift.state,game.shift.time)>=0.:
			frame()
			inside.append_array(takes(known))
			if game.hud.alert_timer>0.: said = game.hud.alert.text
		check(said.contains("Wet tires"),"In words: "+said)
		check(inside.is_empty() and game.items.cabinet,"Nothing else makes a sound: "+str(inside))
		var from := clock
		var after := []
		while game.items.cabinet and clock-from<60.: frame()
		check(clock-from>15.9,"The tray waits for its own quiet, %.1f s" % (clock-from))
		for i in 30:
			frame()
			after.append_array(takes(known))
		check("file_shut" in after and game.hud.alert_timer>0. and game.hud.alert.text=="[ Metal slides along a track. ]","Then it is heard, and read: %s %s" % [after,game.hud.alert.text])

func a_small_noise() -> void:
	# A bell cuts a noise in the room short. Nothing of it stays on the screen.
	open("rescued",Shift.RELAY-5.)
	game._acoustic_caption("[ A low scrape overhead. ]")
	step(.5)
	check(game.hud.alert.visible,"A scrape overhead")
	check(bell("red",3.)<INF,"The red phone")
	step(.1)
	check(not game.hud.alert.visible and game.hud.bell.visible,"Only the bell is left: "+game.hud.alert.text)
	# What was said to her stays readable.
	open("rescued",Shift.RELAY-5.)
	game.hud.message("[ Somebody told her something. ]",4.)
	bell("red",3.)
	step(.1)
	check(game.hud.alert.visible,"A notice stays")

func the_long_wait() -> void:
	# The terminal jumps over the small noises of the night. None of them is
	# left over for the moment the picture comes back.
	open("filed")
	var known := {}
	takes(known)
	game._watch("advance")
	step(.2)
	check(game.shift.time>=Shift.BUS and game.shift.ringing=="red","To the first call")
	var fresh := takes(known)
	check("creak" not in fresh and "buzz" not in fresh,"Only the bell: "+str(fresh))
	check(game.shift.history.any(func(row): return "Quarry Bridge CLOSED" in row),"What it was is on the log")
	# Waiting without the terminal she hears both.
	for at in [360.,720.]:
		open("filed",at-20.)
		takes(known)
		step(2.)
		check(("creak" if at<400. else "buzz") in takes(known),"At its own time, "+game.shift._clock(at,true))

func loading() -> void:
	open("motel")
	game.shift.act("fire_run")
	bell("red",20.)
	var began:float = game.shift.state.rings.medic
	step(17.)
	check(game._save("manual"),"Save during a ring")
	var saved:Dictionary = game.record.read(game._slot("manual"))
	step(10.)
	bursts.clear()
	game._load_slot("manual")
	check(game.mode=="play" and game.shift.ringing=="red" and game.shift.called_back=="medic","It is still ringing")
	var ends := []
	while game.shift.ringing!="" and ends.size()<9000:
		var count := bursts.size()
		frame()
		if bursts.size()>count: ends.append(game.shift.time-began)
	check(absf(game.shift.time-began-RingBack.RING)<=2.*DT,"And gives up at the same second")
	check(ends.size()==3 or ends.size()==4,"The rest of the bursts, %d" % ends.size())
	for at in ends:
		check(minf(fmod(at,5.65),5.65-fmod(at,5.65))<=3.*DT,"On the old beat, %.2f" % at)
	check(not ends.is_empty() and RingBack.RING-ends.back()>RED_BURST,"None is cut short")
	# Files that nobody wrote are refused.
	for wrong in [[],7,"medic",{"medic":"soon"},{"medic":NAN},{"medic":INF},{"2174":null}]:
		var broken:Dictionary = saved.duplicate(true)
		broken.shift.state.rings = wrong
		check(not game._valid_save(broken,game.full_shift),"Refused: "+str(wrong))
	for right in [{},{"medic":-1.},{"medic":1371,"2174":1575.}]:
		var fine:Dictionary = saved.duplicate(true)
		fine.shift.state.rings = right
		check(game._valid_save(fine,game.full_shift),"Accepted: "+str(right))
	var older:Dictionary = nights.rescued.duplicate(true)
	older.shift.state.erase("rings")
	check(game._valid_save(older,game.full_shift),"Saves from before have none")
	game.begin(older)
	check(game.shift.state.rings.keys()==["2174"] and game.shift.ringing=="","Only what is still to come is planned")

func sitting_still() -> void:
	# The clock on the wall runs away and is back in its beat before a bell.
	open("rescued")
	var top := 0.
	var beat := 0.
	var from:float = game.shift.time
	while game.shift.ringing=="" and game.shift.time<1700.:
		var before:float = game.shift.time
		settle()
		frame()
		var rate:float = (game.shift.time-before)/DT
		top = maxf(top,rate)
		beat = beat+DT if rate<=1.0001 else 0.
	print("   from %s at up to %.0f to one, then %.1f s of ordinary seconds before the bell" % [game.shift._clock(from,true),top,beat])
	check(top>10. and game.shift.incoming_number=="2174","The night runs until Cal")
	check(beat>=8.,"The bell comes into an ordinary quiet, %.2f s" % beat)
	for i in roundi(30./DT):
		var before:float = game.shift.time
		settle()
		frame()
		check(game.shift.time-before<=DT*1.0001,"It never runs under a bell")

func the_long_way() -> void:
	# The same in the first chapter of the longer shift, and nothing after it.
	game.begin({},true)
	_listen()
	check(game.full_shift and game.shift.chapter==1,"The longer shift")
	seat()
	settle()
	act(OPENING+WARNED+[1320.,"red","hangup",1352.])
	game.curtain = 0.
	step(4.)
	settle()
	beeps = 0
	notes.clear()
	game.shift.act("fire_run")
	check(absf(bell("red",20.)-RingBack.SOON)<=2.*DT and beeps==0 and notes.is_empty(),"The red phone, eleven seconds later")
	game.use("red")
	step(.4)
	check(game.dialogue.current.get("id","")=="medic_saved_0","Lenora")
	game._close()
	act([1566.])
	check(bell("beige",20.)<INF and game.shift.incoming_number=="2174" and absf(game.shift.time-1575.)<=2.*DT,"Cal")
	game.use("beige")
	step(.4)
	check(game.items.number=="2174" and game.dialogue.current.get("id","")=="cal_aftermath_0","On his own number")
	game._close()

func run() -> void:
	root.size = Vector2i(1280,720)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-rings-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	for part in [game,game.storm,game.station,game.desk,game.sound]: part.set_process(false)
	game.player.set_physics_process(false)
	await physics_frame
	evening()
	var scenes := {"red_line":red_line,"lamps":lamps,"lifted":lifted,"waiting":waiting,"in_the_dark":in_the_dark,
		"beige_line":beige_line,"dial_tone":dial_tone,"west_booth":west_booth,"lost_bus":lost_bus,"the_car":the_car,"a_small_noise":a_small_noise,"the_long_wait":the_long_wait,"loading":loading,"sitting_still":sitting_still}
	if ResourceLoader.exists(CAMPAIGN) and game._campaign_ready(): scenes.the_long_way = the_long_way
	var only := OS.get_cmdline_user_args()
	for id in scenes:
		if not only.is_empty() and id not in only: continue
		var before := failures
		var begun := Time.get_ticks_msec()
		scenes[id].call()
		print("%-14s %5d ms   %s" % [id,Time.get_ticks_msec()-begun,"" if failures==before else "%d failures" % (failures-before)])
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Ring-back: ",checks," checks, ",failures," failures")
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
