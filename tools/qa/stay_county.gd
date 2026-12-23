extends "stay.gd"
## The open lines of the long shift, on the real host. Who lays the receiver
## down, what comes back over it and when, the desk's own gutter and the line
## that nobody ever hangs up.
const Fixture := preload("res://tests/campaign_fixture.gd")
const Campaign := preload("res://campaign/campaign.gd")
const Lines := preload("res://campaign/open_lines.gd")
const Breath := preload("res://campaign/other_line.gd")
const Ending := preload("res://epilogue/epilogue.gd")
## Real seconds from the fold until somebody is back, and what they do then.
const LONGEST := 60.
const HOME := 14.
## The nights in which these are still open.
const SETUP := {
	"gravel:spur":{"release":["telemetry:1"]},
	"slope:empty":{"spur":[]},
}
var _nights := {}

func scenes() -> Dictionary:
	return {"yard":func(): stays("grange:yard"),"trail":func(): stays("camp:trail"),"ice":func(): stays("wren:ice"),
		"high":func(): stays("gravel:high"),"spur":func(): stays("gravel:spur"),"booth":func(): stays("booth:sleeve"),
		"rescue":func(): stays("rescue:bus"),"slope":func(): stays("slope:empty"),"walk":func(): stays("roll:walk"),
		"last_run":func(): stays("roll:bus"),"nobody":nobody,"bell":bell,"rung_up":rung_up,"window":window,"other":other,"files":files,
		"chapter_one":chapter_one,"on_file":on_file}

## The night up to a call, played on the simulation alone and once.
func reach(id:String) -> void:
	var job := id.get_slice(":",0)
	id = id.trim_suffix(":")
	if not _nights.has(id):
		var route := Campaign.new()
		Fixture.opening(route)
		Fixture.route(route,job,SETUP.get(id,{}))
		Fixture.receive(route)
		_nights[id] = route.dump()
	game.begin({},true)
	game.player.take_seat(true)
	frame()
	var data:Dictionary = game._snapshot(false)
	data.shift = _nights[id].duplicate(true)
	game.begin(data)
	settle()
	listen()
	frame()

## She calls, says what is to be done and does not hang up.
func order(id:String) -> Dictionary:
	var call:Dictionary = Lines.CALLS[id]
	reach(id)
	dial(call.number)
	quiet()
	var code := "order:"+id
	check(game.console.current_options.has(code),"On the panel of %s: %s" % [call.number,code])
	game._panel_command("act|"+code)
	quiet()
	listen()
	return call

func stays(id:String) -> void:
	var call := order(id)
	var key:Dictionary = game.shift.state
	var trust:int = key.trust.get(call.get("bond",""),0)
	var asks:bool = game.shift.options("call").keys().any(func(option): return option!="order:"+id)
	var late := folds(20.)
	check(absf(late-(Stay.ASKS if asks else Stay.FOLDS))<=2.*DT,"%s: folds after %.2f s" % [id,late])
	check(game.modal=="" and game.items.receiver=="beige" and game.stay.id==id,"%s: the receiver stays up" % id)
	var from := clock
	var began:float = game.shift.time
	var back:float = game.shift.back_at(id)
	var most := [0,0.]
	until(func():
		most[0] = maxi(most[0],int(game.hud.alert.visible)+int(game.hud.caption_bg.visible))
		most[1] = maxf(most[1],game.haste)
		return game.items.receiver=="",400.)
	var spent := clock-from
	print("   %-12s %4.1f s for %3.0f s of the night, haste %.1f, home %.1f s after the arrival" % [id,spent,back-began,most[1],clock-when(far,call.ends[0].sound)[0]])
	print("      sounds   ",", ".join(far.map(func(row): return "%.1f %s" % [row[0]-from,row[1]])))
	print("      captions ",", ".join(words.map(func(row): return "%.1f %s" % [row[0]-from,row[1]])))
	var home:float = clock-when(far,call.ends[0].sound)[0]
	check(game.items.receiver=="" and spent-home<LONGEST and home<HOME,"%s: %.1f s from the fold to the hook, %.1f s of it at the end" % [id,spent,home])
	check(voices.is_empty(),"%s: no words %s" % [id,names(voices)])
	check(game.hud.alert.text==words.back()[1] and game.hud.alert_timer>.5,"%s: what they did last can be read to the end" % id)
	check(most[0]==1,"%s: one caption at a time" % id)
	# Two that belong together are one, as in the second bucket and the wire.
	var grown:int = names(words).filter(func(text): return text.ends_with("Then into another. ]") or text==Stay.OWN.says[1][1]).size()
	check(words.size()-grown<=4,"%s: four things to read at most, %s" % [id,names(words)])
	check(absf(when(far,call.ends[0].sound)[2]-back)<=DT+.001,"%s: somebody is back on the second, %.2f" % [id,when(far,call.ends[0].sound)[2]-back])
	if call.back.has("sound"):
		var near:Array = far.filter(func(row): return row[1]==call.back.sound).back()
		check(when(far,call.ends[0].sound)[0]-near[0]>=call.back.before-.2 and when(far,call.ends[0].sound)[0]-near[0]<8.,"%s: and is heard before, %.1f s" % [id,when(far,call.ends[0].sound)[0]-near[0]])
	check(when(far,call.laid.sound)[0]-from<=2.*DT,"%s: the receiver is laid down" % id)
	var kept:Dictionary = key.held.get(id,{})
	check(kept.get("by","")=="them" and kept.get("from",0.)<0.,"%s: they hung up first %s" % [id,kept])
	if call.has("bond"): check(key.trust.get(call.bond,0)==trust+1,"%s: %s remembers" % [id,call.bond])
	var row:PackedStringArray = Stayed.lines(game.shift)
	check(row.size()==1 and row[0].begins_with(call.who+" / ") and Report.rows(row[0],Report.Names.COLUMNS).size()<=3,"%s: %s" % [id,row])
	print("      report    ",row)

func hold(id:String) -> void:
	order(id)
	check(folds(20.)<INF,"On the line, "+id)
	listen()

## Nobody comes back. No order on the list can end like this tonight, so the
## crew is taken off the road by hand.
func nobody() -> void:
	hold("camp:trail")
	step(20.)
	listen()
	game.shift.state.orders.erase("camp")
	frame()
	check(game.stay.stage=="gone" and beds().size()==2,"Nothing announces it")
	step(120.)
	check(far.is_empty() and words.is_empty() and voices.is_empty(),"The rain goes on and nothing else: "+str(names(far)+names(words)))
	check(beds().store_rain.playing and beds().store_rain.volume_linear>.3 and game.haste==0.,"On an empty shop")
	check(game.items.receiver=="beige" and game.modal=="","Nobody hangs up")
	var at:String = game.shift._clock(game.shift.time,true)
	game._close()
	check(Stayed.lines(game.shift)==PackedStringArray(["Bea / the line stayed open. You hung up at %s." % at]),str(Stayed.lines(game.shift)))

## The red phone in the middle of it.
func bell() -> void:
	reach("camp:trail")
	game.shift.tick(3800.-game.shift.time)
	dial("4419")
	quiet()
	game._panel_command("act|order:camp:trail")
	quiet()
	folds(20.)
	listen()
	check(until(func(): return game.shift.ringing=="red",90.),"It rings as always")
	check(game.shift.time-game.shift.book.wren.at<=DT+.001 and game.haste==0.,"On its second, with the night at its own speed")
	step(3.)
	check(game.stay.on() and game.stay.stage=="open" and beds().size()==2 and names(words).is_empty()==false,"Her hands are full and nothing tells her so")
	game.player.target = "red"
	press()
	check(game.items.receiver=="" and game.sound.far.place=="" and game.shift.state.away=="","One movement for the one receiver")
	press()
	check(game.items.receiver=="red","And one for the other")
	quiet()
	game._close()
	check(Stayed.lines(game.shift)==PackedStringArray(["Bea / you put her down at 00:54:48 for the red phone."]),str(Stayed.lines(game.shift)))
	check(game.shift.state.orders.camp.eta<Campaign.FINISH and game.shift.state.held["camp:trail"].by=="red","She is on her way all the same")
	# Nobody has hung up at the shop.
	listen()
	game.use("beige")
	step(1.5)
	check(game.stay.id=="camp:trail" and game.modal=="" and game.sound.far.place=="store" and game.shift.state.away=="camp:trail","It is still raining on the shop")
	check(names(words)==[Stay.FOUND[1]] and "store_laid" not in names(far),"Instead of a tone: "+str(names(words)+names(far)))
	remember("found")
	press()
	var at:String = game.shift._clock(game.shift.time,true)
	check(Stayed.lines(game.shift)==PackedStringArray(["Bea / you hung up on her at %s." % at]),str(Stayed.lines(game.shift)))
	open("found")
	var trust:int = game.shift.state.trust.get("Bea",0)
	check(until(func(): return game.items.receiver=="",120.),"Or she waits for her")
	check(game.shift.state.held["camp:trail"].by=="them" and game.shift.state.trust.Bea==trust+1,"And is thanked for it")
	check(names(far).has("store_back") and Stayed.lines(game.shift)==PackedStringArray(["Bea / you were on the line when she got back."]),str(Stayed.lines(game.shift)))
	open("found")
	game._close()
	# She does not lay it down a second time for the same drive.
	listen()
	dial("4419")
	quiet()
	frame()
	check(voices.is_empty() and names(words)==["4419 • line busy."] and game.console.current_options.is_empty(),"Nobody picks up in an empty shop: "+str(names(voices)+names(words)))
	check(folds(12.)==INF and game.modal=="call","A new connection is a call like any other")
	game._close()

## The same number again, while the receiver over there lies beside an empty
## chair, and once they are back.
func rung_up() -> void:
	for id in Lines.EMPTY:
		var number:String = Lines.CALLS[id].number
		hold(id)
		step(4.)
		game._close()
		listen()
		dial(number)
		quiet()
		frame()
		check(voices.is_empty() and names(words)==["%s • line busy." % number] and game.console.current_options.is_empty(),"%s: nobody is there to answer %s" % [id,names(voices)+names(words)])
		check(folds(12.)==INF and game.modal=="call","%s: and nothing to listen to" % id)
		remember("tone")
		open("tone")
		check(game.shift.options("call").is_empty(),"%s: nor in a file" % id)
		game.shift.tick(game.shift.back_at(id)-game.shift.time)
		check(game.shift.options("call").is_empty(),"%s: the tone does not turn into somebody" % id)
		listen()
		dial(number)
		quiet()
		check(not voices.is_empty() or not game.console.current_options.is_empty(),"%s: they are back at the telephone" % id)
		game._close()

## The gutter at the desk, once in the night.
func window() -> void:
	hold("camp:trail")
	var knocks := [INF,INF,Vector3.INF]
	until(func():
		for feed in game.sound.get_children():
			if feed is AudioStreamPlayer3D and feed.playing and feed.stream.resource_path.ends_with("downspout.ogg") and knocks[0]==INF:
				knocks[0] = clock
				knocks[2] = feed.position
		if when(far,"downspout")[0]<INF: knocks[1] = when(far,"downspout")[0]
		return knocks[1]<INF,60.)
	check(knocks[2].is_equal_approx(game.sound.GUTTER),"It knocks outside her own window, at "+str(knocks[2]))
	check(absf(knocks[1]-knocks[0]-Stay.OWN_LATER)<=2.*DT,"And %.2f s later on the line" % (knocks[1]-knocks[0]))
	check(game.sound.far.get_children().any(func(feed): return feed.stream.resource_path.ends_with("downspout.ogg") and feed.bus==game.sound._buses.wire),"Through the wire")
	step(4.)
	check(names(words).slice(-2)==["[ The downspout knocks outside. ]","[ It knocks on the line. ]"],str(names(words)))
	remember("knocked")
	game._close()
	# The next one who lays a receiver down has the hall to himself.
	var after:Dictionary = nights.knocked.shift.state.seen
	hold("wren:ice")
	game.shift.state.seen.own_gutter = after.gutter
	game.shift.state.seen.gutter = after.gutter
	game._close()
	reach("wren:ice")
	game.shift.state.seen.gutter = after.gutter
	dial("6211")
	quiet()
	game._panel_command("act|order:wren:ice")
	quiet()
	folds(20.)
	listen()
	until(func(): return game.items.receiver=="",80.)
	check(when(far,"downspout")[0]==INF and names(words).size()==4,"Not twice in a night: "+str(names(words)))

## The night after the two callers, with the tape heard or Maris asked.
func beside(heard:=true) -> void:
	if not _nights.has("other"):
		var route := Campaign.new()
		Fixture.opening(route)
		Fixture.route(route,"register")
		Fixture.respond(route,"register",Fixture.BEST.register)
		Fixture.until(route,8952.)
		_nights.other = route.dump()
	reach("other:")
	if heard: game.shift.finish_take("c4_ident_safe_1")

func other() -> void:
	beside(false)
	dial("4170")
	quiet()
	check(not game.console.current_options.has("other_line"),"Nobody has asked her yet")
	check(game.console.current_options.has("personal:c4_check_maris"),"She can ask about it: "+str(game.console.current_options.keys()))
	game._panel_command("act|personal:c4_check_maris")
	quiet()
	check(game.console.current_options.get("other_line","")=="Stay on the other line","Then there is one more row")
	game._close()
	beside()
	dial("4170")
	quiet()
	check(game.console.current_options.get("other_line","")=="Stay on the other line","Or she has heard it on the tape")
	var rows:int = game.shift.history.size()
	listen()
	game._panel_command("act|other_line")
	step(.2)
	check(game.stay.stage=="own" and game.modal=="" and names(far)==["other_wire","other_relay"],"The plug goes across: "+str(names(far)))
	var from := clock
	for i in 40:
		nudge()
		step(.5)
	var breaths := far.filter(func(row): return row[1].begins_with("other_breath"))
	check(breaths.size()>=5 and names(words)==[Breath.FIRST_TEXT],"A child breathes, %d times in %.0f s" % [breaths.size(),clock-from])
	print("   first breath after %.1f s, then every %s s" % [breaths[0][0]-from,", ".join(range(1,breaths.size()).map(func(i): return "%.1f" % (breaths[i][0]-breaths[i-1][0])))])
	# She holds her own.
	nudge()
	from = clock
	check(until(func(): return game.stay._own._held,12.) and absf(clock-from-Breath.STILL-Breath.LATE)<=3.*DT,"It stops %.2f s after her last movement" % (clock-from))
	step(.1)
	check(not game.stay._own._breath.playing or game.stay._own._breath.volume_linear<.01,"In the middle of a breath, if there is one")
	far.clear()
	step(20.)
	check(far.is_empty(),"And stays away as long as she does: "+str(names(far)))
	check(names(words)==[Breath.FIRST_TEXT,Breath.STOPS_TEXT],"She can read it: "+str(names(words)))
	check(beds().other_wire.playing,"The line is still up")
	from = clock
	nudge()
	check(until(func(): return names(far).any(func(name): return name.begins_with("other_breath")),5.) and clock-from>=Breath.LATE and clock-from<Breath.LATE+.6,"A second behind her it goes on, %.2f s" % (clock-from))
	step(1.)
	check(names(words).back()==Breath.GOES_TEXT,str(names(words)))
	# She may look at the door with it.
	game.player.get_up()
	step(1.)
	game.player.rotation.y = PI
	nudge()
	step(2.)
	check(game.stay.stage=="own" and game.items.receiver=="beige","With her back to the desk")
	remember("beside")
	listen()
	from = clock
	for i in 260:
		nudge()
		step(.5)
	breaths = far.filter(func(row): return row[1].begins_with("other_breath"))
	check(breaths.size()>=33 and words.is_empty() and voices.is_empty(),"After two minutes it is the same breath, %d times" % breaths.size())
	check(game.items.receiver=="beige" and game.haste==0.,"It never hangs up, and the night takes its time")
	check(names(breaths).slice(0,4)==names(breaths).slice(4,8),"In the same order")
	check(game.shift.history.slice(rows).filter(func(row): return "line" in row.to_lower() and "tape" not in row.to_lower()).is_empty(),"The log knows nothing about it: "+str(game.shift.history.slice(rows)))
	var at:String = game.shift._clock(game.shift.time,true)
	game._close()
	check(game.items.receiver=="" and Stayed.lines(game.shift)==PackedStringArray(["The other line / still breathing at %s." % at]),str(Stayed.lines(game.shift)))
	# The red phone has been ringing since 02:18:30, so it is still there when
	# she lifts the receiver again. After that there is a tone.
	check(game.shift.ringing=="red","The red phone rings beside it")
	game.use("beige")
	step(.5)
	check(game.stay.id=="other" and game.stay.stage=="own","The child has not gone")
	dial("4170")
	quiet()
	check(not game.console.current_options.has("other_line"),"Once in a night")
	game._close()
	# The red phone calls her away from it. It is still there afterwards.
	beside()
	dial("4170")
	quiet()
	game._panel_command("act|other_line")
	check(until(func():
		nudge()
		return game.shift.ringing=="red",400.),"The red phone does not wait for a child")
	game._close()
	game.use("red")
	game.dialogue.clear()
	step(1.)
	game._close()
	settle()
	listen()
	game.use("beige")
	for i in 5:
		nudge()
		step(1.)
	check(game.stay.stage=="own" and game.modal=="" and names(words)==["[ No dial tone. A child breathes. ]"],"No tone: "+str(names(words)))
	var breath := when(far,"other_breath_1")
	check(breath[0]<when(words,"[ No dial tone. A child breathes. ]")[0] and "other_relay" not in names(far),"She hears it before she can read it: "+str(names(far)))
	game._close()
	game.use("beige")
	check(game.modal=="dial" and Stayed.lines(game.shift)[0].begins_with("The other line / still breathing at "),"Until she puts it down herself")
	game._close()
	open("beside")
	nudge()
	step(4.)
	check(game.stay.stage=="own" and names(words).is_empty() and "other_relay" not in names(far),"A file from the middle of it goes on: "+str(names(far)+names(words)))
	game._close()
	# Somebody who has not moved since the panel folded hears it first.
	beside()
	dial("4170")
	quiet()
	step(6.)
	listen()
	from = clock
	game._panel_command("act|other_line")
	check(until(func(): return game.stay._own!=null and game.stay._own._held,30.) and clock-from>8. and clock-from<14.,"It stops for her after %.1f s, too" % (clock-from))
	step(1.)
	check(names(far).filter(func(name): return name.begins_with("other_breath")).size()==Breath.ENOUGH and names(words)==[Breath.FIRST_TEXT,Breath.STOPS_TEXT],"With %s behind it" % [names(far)])
	game._close()

## A file at every point where something is under way.
func files() -> void:
	hold("roll:walk")
	var marks := {"laid":func(): return clock>0.,"dark":func(): return when(far,"hall_dark")[0]<INF,"steps":func(): return when(far,"hall_small")[0]<INF,
		"breath":func(): return when(far,"hall_small_up")[0]<INF,"dead":func(): return game.stay.stage=="dead"}
	for mark in marks:
		until(marks[mark],120.)
		step(4. if mark=="dark" else .5)
		remember(mark)
	until(func(): return game.items.receiver=="",30.)
	for mark in marks:
		open(mark)
		check(game.items.receiver=="beige" and game.modal=="" and game.stay.id=="roll:walk","Saved at %s: the line is still held" % mark)
		var trust:int = game.shift.state.trust.get("Maris",0)
		if mark=="dark":
			step(.3)
			check(beds().hall_tubes.volume_linear<.01 and beds().hall_roof.volume_linear>.05,"The lights are still off")
		check(until(func(): return game.items.receiver=="",120.),"Saved at %s: it ends" % mark)
		check(names(far).count("hall_laid_2")==0 and names(far).count("hall_small")==int(mark in ["laid","dark"]) and names(far).count("hall_small_up")==int(mark not in ["breath","dead"]),"Saved at %s: nothing twice, %s" % [mark,names(far)])
		check(game.shift.state.held["roll:walk"].by=="them" and game.shift.state.trust.get("Maris",0)==trust+1,"Saved at %s: once" % mark)
	# The gutter is for somebody who has listened for a while, and a file from
	# the middle does not know for how long.
	hold("gravel:high")
	step(22.)
	remember("early")
	# A call that has run its course in the meantime leaves nothing behind.
	open("laid")
	until(func(): return game.items.receiver=="",120.)
	open("early")
	check(until(func(): return when(far,"downspout")[0]<INF,60.) and clock-opened>=Stay.OWN.from,"Not sooner than %.1f s after it" % (clock-opened))
	game._close()
	# Files from before, and one that somebody has been at.
	var old:Dictionary = nights.laid.duplicate(true)
	old.shift.state.erase("held")
	old.shift.state.erase("away")
	check(game._valid_save(old,true),"A night without the fields is a night")
	game.begin(old)
	step(1.)
	check(game.shift.state.away=="" and not game.stay.on() and game.modal=="call","And it opens on the panel")
	game._close()
	for wrong in [7,"grange:tea",["grange:yard"]]:
		var broken:Dictionary = nights.laid.duplicate(true)
		broken.shift.state.held = {}
		broken.shift.state.away = wrong
		game.begin(broken)
		step(1.)
		check(game.shift.state.away=="" and game.items.receiver=="beige","Not a line: "+str(wrong))
		game._close()

## The first chapter is the short shift, telephone and all.
func chapter_one() -> void:
	game.begin({},true)
	game.player.take_seat(true)
	act(OPENING)
	settle()
	dial("2174")
	quiet()
	ask("bus_hazard")
	ask("crossing:Cider")
	ask("bus_warn")
	check(folds(20.)<INF and game.stay.id=="cal","Cal leaves it open here too")
	listen()
	step(45.)
	check(when(far,"downspout")[0]==INF,"The gutter leaves him alone")
	game._close()
	act([1320.,"red","hangup","fire_run",1470.])
	settle()
	dial("2174")
	quiet()
	listen()
	check(until(func(): return game.items.receiver=="",120.),"And he hangs up first")
	check(absf(when(far,"bus_bell")[2]-STAMP)<=DT+.001 and names(voices)==["bus_confirm_0"],"With the bell on its second")

## Everybody she could have stayed with, under every report there is.
func on_file() -> void:
	var s := Campaign.new()
	var longest := {}
	for id in Lines.CALLS.keys()+["cal"]:
		var call:Dictionary = s.far_end(id)
		for by in Stayed.WAYS.slice(1):
			s.time = 12000.
			s.state.held = {id:{"from":-1.,"for":130.,"by":by,"at":11000.,"told":[]}}
			for row in Stayed.lines(s): longest[row.length()] = row
	var worst:String = longest[longest.keys().max()]
	check(Report.rows(worst,Report.Names.COLUMNS).size()*Stayed.LINES<=Report.Names.ROOM,"Four of the longest have room beside the names: %s" % worst)
	s.state.held = {}
	for id in ["cal","grange:yard","camp:trail","gravel:high","rescue:bus"]:
		s.state.held[id] = {"from":-1.,"for":130.,"by":"them","at":float(1000+s.state.held.size()),"told":["bell"]}
	s._finish()
	check(s.remarks==PackedStringArray(["Maris / you were on the line when she came back.","Bea / you were on the line when she got back.",
		"Ira / you were on the line when he came back.","Cal / you were on the line when three men climbed in."]),"The last four, in the order of the night: "+str(s.remarks))
	check(s.ending==s._ending_text(s.ending_id),"Nothing is added to the report itself")
	s.state.held["rescue:bus"].merge({"by":"you","told":[]},true)
	s._finish()
	check(s.remarks.size()==4 and s.remarks[0]=="Cal / you were on the line at 00:12:00." and s.remarks[3].begins_with("Ira / "),"Minutes make room first: "+str(s.remarks))
	for row in [[130.,["Cal / 2 minutes on an open line."]],[60.,["Cal / 1 minute on an open line."]],[59.,[]]]:
		s.state.held = {"rescue:bus":{"from":-1.,"for":row[0],"by":"you","at":1004.,"told":[]}}
		check(Stayed.lines(s)==PackedStringArray(row[1]),"%d seconds: %s" % [row[0],Stayed.lines(s)])
	# What nobody leaves a receiver for.
	for row in [["spur:drag","6550"],["ward:stairs","3103"]]:
		reach(row[0])
		dial(row[1])
		quiet()
		check(game.console.current_options.has("order:"+row[0]),"On the panel: "+row[0])
		game._panel_command("act|order:"+row[0])
		quiet()
		check(folds(15.)==INF and game.modal=="call","They stay on the telephone: "+row[0])
		game._close()
