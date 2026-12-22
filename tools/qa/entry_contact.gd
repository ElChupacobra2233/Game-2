extends SceneTree
## Check the 3-second cue against the simulation edge, then compare individual
## impacts against a real press pattern. Resets and saves span both sides.
const Contact=preload("res://incidents/entry_contact.gd")
const Shift=preload("res://sim/shift.gd")
var game
var entry
var hits:=[]
var replies:=[]
var alerts:=0
var checks:=0
var failed:=0
var target:=ProjectSettings.globalize_path("res://../build/contact")
var render:=DisplayServer.get_name()!="headless"

func _init()->void: call_deferred("run")
func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		failed+=1

func grab(id:String)->void:
	if not render: return
	game.curtain=0
	game.hud.alert_timer=0
	game._process(.000001)
	game.hud.alert.visible=false
	await process_frame
	RenderingServer.force_draw(true)
	expect(root.get_texture().get_image().save_png(target.path_join(id+".png"))==OK,id)
	print("Saved ",id)

func key(code:int)->void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=code
		e.keycode=code
		e.pressed=down
		root.push_input(e,true)

func command(id:String)->void:
	expect(game.console.current_options.has(id),"Offered "+id)
	game._panel_command("act|"+id)

func page_check()->void:
	var text:String=game.console.screen_text.text
	expect(game.modal=="entry" and text.contains("WEST BENCH"),"Entry text")
	expect(text.split("\n").size()<=10,"Entry height")
	for row in text.split("\n"): expect(row.length()<=32,"Width of "+row)

func opening(cut:bool=false)->void:
	game.begin()
	game.curtain=0.
	game.hud.intro_timer=0.
	var s=game.shift
	for id in ["tape","checkin","map","directory","dial:6211","hangup","file_count","file","advance","red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup","replay:bus","advance","red","hangup","fire_run",1890.,"red","hangup","photo","approach:orchard"]:
		if id is String:
			s.act(id)
			continue
		# Reports and people who ring back stop a wait on the way.
		for _i in 9:
			if s.time<id: s.act("advance")
	expect(s.time==1890 and s.state.rings.values().all(func(at): return at<-1320. and at>-1890.) and s.state.rings.keys()==["medic","2174"],"Relay incident %s" % s.state.rings)
	s.act("breaker" if cut else "relay_police")
	s.act("archive")
	s.act("dead_air")
	expect(s._relay_safe(),"Protect Tess")
	s.tick(2040.-s.time)
	game.dialogue.clear()
	for _i in 9: game._process(1.)
	expect(entry.data.stage=="invited","Service message after 7.5s quiet")
	if cut:
		# The simulated dispatcher hung up early. Preserve a way to
		# recover the missing clue without claiming it was heard.
		expect(not s._seen("relay_feed") and game._goal()==s.objective and
			"154.3" in s.objective and "off" in s.objective and "00:27:30" not in s.objective,
			"Give the current state and a source ahead of optional work")
		game._heard("relay_shock_3")
		expect(s._seen("relay_feed") and game._goal()==s.objective and
			"breaker off" in s.objective and "00:27:30" in s.objective,
			"After the clue, keep the safety-critical instruction ahead of optional work")
	else: expect(game._goal().contains("Fitch"),"Service hint when free")
	game.use("crt")
	command("entry")
	page_check()
	command("entry:ask")
	page_check()

func restore()->void:
	expect(game._save("manual"),"Save")
	game._load_slot("manual")
	expect(entry.data==game.director.memory.entry,"Director reconnected")

func at_plate()->void:
	command("entry:arm")
	expect(entry.data.stage=="armed","Arm only by replying")
	page_check()
	command("entry:go")
	expect(game.modal=="" and game.player.walking,"Return to room")
	game.player.position=Vector3(.1,.005,7.11)
	game.player.rotation.y=PI
	game.use("strike")
	game._process(.05)
	expect(game.modal=="strike" and game.player.cinematic,"Close view")
	expect(game.hud.plate.visible,"Accessible tap prompts")

func sweep()->void:
	var c=Contact.new()
	var s=Shift.new()
	for one in [.25,.26,.53,1.03,2.]:
		for two in [.25,.44,.71,1.18,2.]:
			c.setup({"stage":"armed"})
			s.time=2204.
			c.tap(s)
			s.time+=.1
			c.tap(s)
			expect(c.data.taps.size()==1,"Too-fast input rejected")
			s.time+=one-.1
			c.tap(s)
			s.time+=two
			c.tap(s)
			expect(c.data.taps.size()==3,"Valid pair "+str([one,two]))
			s.time=2478.
			expect(c.return_signal(s) and c.data.heard==1,"Immediate first hit")
			s.time+=one-.002
			c.listening(s,true,false)
			expect(c.data.heard==1,"No early second hit")
			s.time+=.004
			c.listening(s,true,false)
			expect(c.data.heard==2,"Second impact")
			c.setup(c.data.duplicate(true))
			s.time+=two
			c.listening(s,true,false)
			expect(c.data.heard==3 and c.data.stage=="matched","Last impact after reload")
			expect(c.return_signal(s) and c.data.heard==3,"Single occurrence")
	c.setup({"stage":"armed"})
	s.time=2290.
	c.tap(s)
	s.time+=2.2
	c.listening(s,false,true)
	expect(c.data.taps.is_empty(),"Drop interrupted sequence")
	c.tap(s,true)
	c.leave_plate()
	expect(c.data.taps.is_empty() and not c.data.auto,"Cancel assisted")
	s.time=2418.
	c.listening(s,true,false)
	expect(c.data.stage=="expired" and not c.return_signal(s),"Original sequence on missed test")

func run()->void:
	sweep()
	DirAccess.make_dir_recursive_absolute(target)
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://entry-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.set_process(false)
	game.player.set_physics_process(false)
	entry=game.director.entry
	entry.strike.connect(func(_n):hits.append(game.shift.time))
	entry.reply.connect(func(_n):replies.append(game.shift.time))
	entry.text_arrived.connect(func(): alerts+=1)
	opening()
	await grab("fourteen")
	restore()
	expect(entry.data.asked,"Keep reply on screen")
	at_plate()
	await grab("plate")
	key(KEY_E)
	game._process(.34)
	restore()
	expect(game.modal=="strike" and entry.data.taps.size()==1,"Partial rhythm survives")
	key(KEY_E)
	game._process(.98)
	key(KEY_E)
	game._process(.001)
	expect(entry.data.stage=="local" and hits.size()==3,"Three inside strikes")
	await grab("struck")
	key(KEY_ESCAPE)
	expect(game.modal=="" and not game.player.cinematic,"Camera restored")
	game.player.position=Vector3(0.,.005,1.24)
	game.player.rotation.y=0.
	game.use("crt")
	command("entry")
	page_check()
	await grab("private")
	command("entry:cut")
	page_check()
	expect(entry.data.route=="cut","Line isolated")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	game.shift.tick(2460.-game.shift.time)
	game.dialogue.clear()
	game.use("red")
	game.dialogue.tick(.17)
	expect(game.dialogue.current.get("id","")=="self_0","Warning")
	game.dialogue.skip()
	var warned:float=game.shift.time
	game._process(2.999)
	expect(replies.is_empty(),"Silence for three seconds")
	game._process(.0011)
	expect(replies.size()==1 and is_equal_approx(replies[0],warned+3.),"First outside contact at exact cue")
	game._process(.34)
	expect(replies.size()==2,"Second outside contact")
	restore()
	game._process(.981)
	expect(replies.size()==3 and entry.data.stage=="matched","Third outside contact")
	if replies.size()==3 and hits.size()==3:
		for i in [1,2]: expect(abs((replies[i]-replies[i-1])-(hits[i]-hits[i-1]))<.003,"Preserve gap "+str(i))
	expect(game.profile.earned.has("CONTACT"),"Discovery recorded")
	expect(game.hud.alert.text=="[ A third knock outside. ]","Last audible knock, without interpreting the rhythm")
	key(KEY_ESCAPE)
	game.use("crt")
	command("entry")
	page_check()
	await grab("both_sides")
	expect(game.console.screen_text.text.contains("NO TRANSMISSION"),"Comparison after line cut")
	restore()
	game._process(4.)
	expect(replies.size()==3 and alerts==1,"No duplicate after reload")
	# Optional single input pattern for players who cannot time taps.
	hits.clear()
	opening(true)
	at_plate()
	key(KEY_F)
	game._process(.4)
	game._process(1.3)
	expect(entry.data.stage=="local" and entry.data.taps.size()==3 and hits.size()==3,"Assisted test without mains")
	key(KEY_ESCAPE)
	game.use("crt")
	command("entry")
	command("entry:monitor")
	expect(entry.data.route=="monitor","Keep line connected")
	game.begin()
	expect(entry.data.stage=="idle" and entry.data.taps.is_empty(),"Fresh night")
	for slot in ["auto","manual","checkpoint","settings","casebook"]: game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Contact ",checks," checks, ",failed," failures")
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failed>0))
