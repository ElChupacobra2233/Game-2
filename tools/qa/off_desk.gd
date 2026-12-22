extends "outros.gd"
## The last page of the log, turned by hand at sixty frames a second, so that one
## run can leave the desk many times over. Only the last exit closes the window.
const STEP := 1./60.
const STRANGER := "Bellwether. No, she's still at the desk."
const LET_IN := "Don’t worry. I’ve got the rest of your shift."
const TAKES := {STRANGER:"res://sound/vo/operator_air_0.ogg", LET_IN:"res://sound/campaign/vo/c5_self_opened_1.ogg"}
# Printed on the two rows for this clock.
const FIRST := "16:00:10   OFF THE DESK"
const SECOND := "16:00:10   RED   /   DISPATCH   /   stamped 16:09:10"
var wall := 0.
var date := 1890000010

func shots_of(id:String) -> int:
	return game.sound.get_children().filter(func(p): return p.get_meta("transient","")==id and not p.is_queued_for_deletion()).size()

func transients() -> int:
	return game.sound.get_children().filter(func(p): return p.has_meta("transient") and not p.is_queued_for_deletion()).size()

## By its recording. Whoever lost hold of the bell has not stopped it.
func ringing() -> bool:
	return game.sound.get_children().any(func(p): return p.get_meta("transient","")=="red" and not p.is_queued_for_deletion() and p.playing)

func speaking() -> String:
	var voice = game.sound._speech
	return voice.stream.resource_path if voice.playing else ""

func labels() -> Array:
	return game.menu.find_children("*","Label",true,false).filter(func(l): return l.is_visible_in_tree() and not l.is_queued_for_deletion())

## What can be read on the page, from the top.
func text() -> Array:
	var second = game.menu.second_line
	return labels().filter(func(l): return l.get_parent()!=second or second.modulate.a==1.).map(func(l): return l.text)

func play_out() -> void:
	for i in 250:
		game._process(.1)
		if game.mode=="ending": return

func leave(extended:=false,night:=Callable(),from:="pause") -> void:
	paused = false
	game.begin({},extended)
	if night.is_valid(): night.call()
	if from=="title":
		game._pause()
		game._command("title")
	elif game.mode=="play": game._pause()
	game._command("quit")
	check(game.mode=="leaving" and not game.quitting,"the page before the window goes")

## Every change with the frame that brought it.
func turn(limit:=1000) -> Dictionary:
	var at := {}
	for i in range(1,limit+1):
		wall += STEP
		var over:bool = game.off_desk.frame(STEP,game)
		var now := {"bell":ringing(),"row":game.menu.second_line.modulate.a==1.,"lift":shots_of("pickup")==1,"line":game.sound._open=="phone",
			"rung":game.after.book.rung,"relieved":game.after.book.relieved,"voice":speaking()!="","words":text().size()>0 and text().back() in TAKES}
		if at.has("bell") and not now.bell: now.cut = true
		for id in now:
			if now[id] and not at.has(id): at[id] = i
		if over:
			at.gone = i
			at.ringing = ringing()
			return at
	return at

func on(at:Dictionary,id:String,second:float,which:String) -> void:
	# The sum of sixtieths can fall one frame short of the round number.
	var frame := ceili(second*60.-.001)
	check(at.get(id,0) in [frame,frame+1],"%s / %s in frame %s, not %d"%[which,id,at.get(id,"none"),frame])

func never(at:Dictionary,ids:Array,which:String) -> void:
	for id in ids: check(not at.has(id),which+" / no "+id)

func full(words:String,which:String,captions:=true,voice:=true,gone:=7.3) -> void:
	check(text()==[FIRST],which+" / signed off, nothing else "+str(text()))
	check(paused and transients()==0 and speaking()=="" and game.sound._feeds.is_empty(),which+" / the night has stopped")
	var at := turn()
	on(at,"bell",1.75,which)
	# The row is printed on the stroke.
	on(at,"row",1.91,which)
	on(at,"lift",2.8,which)
	for id in ["cut","line","relieved" if words==LET_IN else "rung"]: check(at.get(id)==at.lift,which+" / lifting it is "+id)
	if captions: on(at,"words",3.7,which)
	else: never(at,["words"],which)
	if voice: on(at,"voice",3.7,which)
	else: never(at,["voice"],which)
	on(at,"gone",gone,which)
	check(text()==[FIRST,SECOND]+([words] if captions else []),which+" / page "+str(text()))
	if voice: check(speaking()==TAKES[words],which+" / the voice "+speaking())
	var book:Dictionary = game.record.read("afterhours")
	check(book.rung==true and book.relieved==(words==LET_IN),which+" / on file")

func short(rows:Array,which:String,rung:=true) -> void:
	check(text()==rows.slice(0,-1),which+" / before the bell "+str(text()))
	var at := turn()
	on(at,"bell",1.75,which)
	on(at,"row",1.91,which)
	on(at,"gone",2.8,which)
	check(at.ringing,which+" / in the middle of the bell")
	never(at,["lift","line","words","voice"],which)
	check(text()==rows,which+" / page "+str(text()))
	check(game.record.read("afterhours").get("rung")==rung,which+" / on file")

func nobody_yet() -> void:
	game.after.book.rung = false
	game.after.book.relieved = false

func seconds(m:RegExMatch,first:int) -> int:
	return int(m.get_string(first))*3600+int(m.get_string(first+1))*60+int(m.get_string(first+2))

func same_log() -> void:
	# The rows of a real night, then the one on the page. Whoever rang back and
	# got no answer was in no danger, so there is no stamp on those.
	game.begin({},false)
	prepare("nine_minutes")
	var red:Array = game.shift.history.filter(func(r): return "   RED   /" in r)
	var gave_up := red.filter(func(r): return r.ends_with("   /   no answer"))
	check(gave_up.map(func(r): return r.substr(8))==["   RED   /   MEDIC 3   /   no answer","   RED   /   EXCHANGE   /   no answer"],"who rang back "+str(gave_up))
	var rows := red.filter(func(r): return r not in gave_up)
	check(rows.size()>=3,"red calls in the log "+str(rows))
	var form := RegEx.create_from_string("^(\\d\\d):(\\d\\d):(\\d\\d)   RED   /   ([^/]+)   /   stamped (\\d\\d):(\\d\\d):(\\d\\d)$")
	for row in rows+[SECOND]:
		var m := form.search(row)
		check(m!=null and m.get_string(4)==m.get_string(4).to_upper(),"the form of the log / "+row)
		if m: check(posmod(seconds(m,5)-seconds(m,1),86400)==540,"nine minutes ahead / "+row)

func layout(words:String,which:String) -> void:
	await process_frame
	var all := labels()
	var column := []
	for l in all:
		check(root.get_visible_rect().encloses(l.get_global_rect()),"%s / on the page %s"%[which,l.get_global_rect()])
		if l.text==words:
			check(l.get_line_count()*l.get_line_height()<=l.size.y,which+" / whole sentence")
			for other in all: check(other==l or not other.get_global_rect().intersects(l.get_global_rect()),which+" / clear of the log")
			continue
		check(l.get_theme_font("font")==game.menu.MONO and l.get_line_count()==1,which+" / in the type of the log")
		column.append(l.global_position.x)
	check(column.size()>0 and column.min()==column.max(),which+" / one column")
	var red:Color = game.menu.second_line.get_child(0).get_theme_color("font_color")
	check(red.s>.6 and (red.h<.04 or red.h>.96),which+" / red line in red")

func hands() -> void:
	var page = game.off_desk
	var events := []
	for i in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var b := InputEventMouseButton.new()
		b.button_index = i
		events.append([b,i<=MOUSE_BUTTON_MIDDLE])
	for i in [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_START,JOY_BUTTON_DPAD_UP]:
		var b := InputEventJoypadButton.new()
		b.button_index = i
		events.append([b,true])
	# Turning it up to hear better, or taking a picture, is not a goodbye.
	var machine := [KEY_VOLUMEUP,KEY_VOLUMEMUTE,KEY_MEDIAPLAY,KEY_PRINT,KEY_SHIFT,KEY_META]
	for i in [KEY_SPACE,KEY_ESCAPE,KEY_E,KEY_F24]+machine:
		var k := InputEventKey.new()
		k.keycode = i
		k.physical_keycode = i
		events.append([k,i not in machine])
	for row in events:
		row[0].pressed = true
		page.age = .4
		check(not page.ends(row[0]),"still the click that chose Quit "+row[0].as_text())
		page.age = .45
		check(page.ends(row[0])==row[1],"end it with "+row[0].as_text())
		row[0].pressed = false
		check(not page.ends(row[0]),"letting go of "+row[0].as_text())
	var held := InputEventKey.new()
	held.keycode = KEY_ENTER
	held.pressed = true
	held.echo = true
	check(not page.ends(held),"a key held since the menu")
	var stick := InputEventJoypadMotion.new()
	stick.axis_value = 1.
	check(not page.ends(stick) and not page.ends(InputEventMouseMotion.new()),"a drifting stick or a pushed mouse")

func run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-off-desk-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	game.after.now = func(): return date
	game.after.bias = func(): return -8*3600
	game.off_desk.clock = func(): return wall
	root.add_child(game)
	game.set_process(false)
	game.sound.set_process(false)
	await physics_frame

	# The first exit, in the middle of everything and from the far end of the hall.
	leave(false,func():
		game.player.position = Vector3(0,game.player.position.y,6.1)
		game.shift.ringing = "red"
		game._sync()
		for i in 20: game.sound._process(.05)
		game.sound.fx("knock")
		var line:Dictionary = game.shift._clips.handover[0]
		game.dialogue.enqueue("handover_0",line.speaker,line.text)
		check(transients()>1 and ringing() and game.sound._hall>.9,"a loud night at the far end"))
	check(absf(game.record.read("auto").player.at.z-6.1)<.01,"the shift is saved where the operator stood")
	for i in 20: game.sound._process(.05)
	for ear in [game.player.head.global_position,game.sound._listener()]:
		check(ear.distance_to(game.sound.RED)<1.7,"it rings within reach %.2f"%ear.distance_to(game.sound.RED))
	check(game.sound._hall<.05,"and in this room")
	check(game.sound.can_process() and not game.world.can_process(),"only the telephone still works")
	full(STRANGER,"first exit")
	await layout(STRANGER,"first exit")
	leave()
	short([FIRST,SECOND],"second exit")
	game.after.setup(game.record)
	leave(false,Callable(),"title")
	short([FIRST,SECOND],"after a restart, from the title")

	# Somebody in a hurry has not heard the call yet.
	nobody_yet()
	leave()
	turn(160)
	check(game.off_desk.stage=="bell" and not game.record.read("afterhours").rung,"nobody has picked up before the pickup")
	game.after.setup(game.record)
	leave()
	full(STRANGER,"after an exit that was cut short")

	# What carries it when something is switched off.
	game.prefs.subtitles = false
	nobody_yet()
	leave()
	full(STRANGER,"no captions",false)
	game.prefs.master = 0.
	nobody_yet()
	leave()
	short([FIRST,SECOND],"neither heard nor read",false)
	game.prefs.subtitles = true
	leave()
	full(STRANGER,"no sound",true,true,6.8)
	game.prefs.master = .85
	game.prefs.speech = 0.
	game.prefs.subtitles = false
	nobody_yet()
	leave()
	short([FIRST,SECOND],"no speech, no captions",false)
	game.prefs.speech = 1.
	game.prefs.subtitles = true
	# A recording that is not on disk. The sentence stays for as long as it takes to read.
	nobody_yet()
	leave()
	game.off_desk.take = "operator_air_7"
	full(STRANGER,"no recording",true,false,3.7+STRANGER.length()/15.)
	for size in [18,34]:
		game.prefs.caption_size = size
		for words in TAKES:
			nobody_yet()
			leave()
			game.off_desk.words = words
			turn()
			await layout(words,"caption %d"%size)
	game.prefs.caption_size = 23

	# Out of the middle of the pictures after the last decision, when the desktop
	# has taken the window away and the pause menu is up.
	for at in [.3,5.,11.]:
		nobody_yet()
		leave(false,func():
			prepare("nine_minutes")
			for i in roundi(at*20.): game._process(.05)
			check(game.closing.running and game.sound._open=="radio","%.1f s into the film"%at))
		full(STRANGER,"from %.1f s into the film"%at)
	game.begin({},false)
	check(not game.closing.visible and not root.disable_3d,"no film left behind the next shift")

	# Whoever stays on duty is not signed off, and still gets the call.
	nobody_yet()
	leave(false,func():
		game.shift.ending = "You are not off the desk."
		game.shift.ending_id = "staffed")
	check(game.after.book.facts.ending=="staffed" and text()==[],"still on duty / an empty page")
	turn()
	check(text()==[SECOND,STRANGER],"still on duty / "+str(text()))
	# The one who was let in. In the demo that is somebody else, and an edition
	# without the recording falls back on the stranger.
	nobody_yet()
	leave(false,func():
		prepare("relief")
		play_out())
	check(game.after.book.facts.ending=="relief" and not game.after.book.facts.let_in,"Kit is not the one who was let in")
	full(STRANGER,"relieved")
	var ships:bool = ResourceLoader.exists(TAKES[LET_IN])
	check(ships==game._campaign_ready(),"recording and edition belong together")
	# Who picks up, by the two marks in the book and the open door.
	for row in [[false,false,STRANGER],[true,false,""],[true,true,""]]:
		for let_in in [false,true]:
			game.after.book.rung = row[0]
			game.after.book.relieved = row[1]
			game.after.book.facts = {"let_in":let_in}
			var words:String = LET_IN if ships and let_in and not row[1] else row[2]
			check(game.off_desk.line(game.off_desk._answer(game))==words,"who picks up / %s, let in %s"%[row,let_in])
	if game._campaign_ready():
		nobody_yet()
		leave()
		full(STRANGER,"a first exit before the door")
		# Everybody knows by now that nobody picks up any more.
		var heard := false
		for kind in ["long_book","late_relief","late_relief","staffed"]:
			var opened:bool = kind=="late_relief"
			leave(true,func():
				prepare(kind)
				play_out())
			check(game.after.book.facts.let_in==opened,kind+" / the door")
			if opened and not heard: full(LET_IN,kind,true,true,7.86)
			else: short([FIRST,SECOND] if kind!="staffed" else [SECOND],kind)
			heard = heard or opened

	# Nothing in here can keep the window open.
	nobody_yet()
	leave()
	game.off_desk.frame(1.7,game)
	for i in 17: game.off_desk.frame(.1,game)
	check(game.off_desk.stage=="bell" and ringing(),"a stall does not swallow the bell")
	game.off_desk.frame(30.,game)
	check(game.off_desk.stage=="bell" and ringing(),"nor does a long one")
	for stage in ["entry","bell","open","voice",""]:
		game.off_desk.stage = stage
		wall += 11.9
		if stage in ["","entry"]: check(not game.off_desk.frame(0.,game),"wait a little / "+stage)
		wall += .2
		check(game.off_desk.frame(0.,game),"and no longer / "+stage)
		game.off_desk._since = wall
	hands()
	same_log()

	# With the option off there is no page, no call and no book. For good.
	game.prefs.after_hours = false
	game.record.erase("afterhours")
	paused = false
	game.begin({},false)
	game._pause()
	game._command("quit")
	check(game.quitting and game.mode!="leaving" and game.menu.active=="pause","option off / straight out")
	check(game.record.read("afterhours").is_empty() and transients()==0,"option off / no trace")
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint","afterhours"]:
		game.record.erase(slot)
	print("Last page checks: ",checks," errors: ",errors)
	if errors>0: quit(1)
