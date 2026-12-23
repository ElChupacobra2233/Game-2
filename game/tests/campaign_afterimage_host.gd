extends SceneTree
## Integration harness. Exercise the station equipment and actual audio
## players with a generated campaign save six seconds before the return.
## Both clocks step together. This checks dispatch, not perceived loudness.
const F = preload("res://tests/campaign_fixture.gd")
const Campaign = preload("res://campaign/campaign.gd")
const STAMP := 10215.0
const DT := .125
var game
var checked := 0
var errors := 0
var sounds := []
var words := []
var source: Dictionary
var self_call: Dictionary

func _init() -> void:
    call_deferred("run")

func check(ok:bool,what:String) -> void:
    checked+=1
    if not ok:
        errors+=1
        printerr("FAIL ",game.clock_text()," ",what)

func step(seconds:float) -> void:
    for i in roundi(seconds/DT):
        game.sound._process(DT)
        game._process(DT)

func hear(text:String) -> void:
    var sound = game.sound
    if not text.begins_with("[ Beyond the door,") and not text.begins_with("[ At the desk,"):
        return
    var last: AudioStreamPlayer3D = sound._recall_players.back()
    sounds.append({"caption":text,"clock":game.shift.time,"dt":sound._recall_at,
        "location":last.global_position,"file":last.stream.resource_path.get_file()})

func setup() -> void:
    game=preload("res://main.tscn").instantiate()
    game.record.directory="user://qa-acoustic-return-"+str(OS.get_process_id())
    DirAccess.make_dir_recursive_absolute(game.record.directory)
    root.add_child(game)
    game.begin({},true)
    game.set_process(false)
    game.sound.set_process(false)
    game.sound.sound_caption.connect(hear)
    game.dialogue.started.connect(func(id,_who,_text):words.append(id))
    step(3.)
    game.use("lamp")
    step(.625)
    game.use("directory")
    game._close()
    step(.875)
    game.use("lamp")
    check(game.items.lamp and game.director.memory.echo.source.size()==3,"physical switch and paper captured")
    check(game._save("manual"),"write ordinary actions")
    source=game.record.read(game._slot("manual"))
    var route := Campaign.new()
    F.opening(route)
    F.route(route,"self")
    self_call = route.dump()

func near_stamp(reply:String) -> Dictionary:
    var route := Campaign.new()
    route.restore(self_call)
    F.respond(route,"self",[] if reply=="silent" else [reply])
    F.respond(route,"lights",["off","patch:5:6"] if reply=="open" else ["off"])
    F.until(route,STAMP-6.)
    var data := source.duplicate(true)
    data.shift=route.dump()
    return data

func play(reply:String) -> void:
    game.begin(near_stamp(reply))
    step(5.875)
    check(not game.shift.power,"lights isolated")
    check(game._save("manual"),"save just before the stamp")
    game._load_slot("manual",true)
    var original: Array = [game.items.lamp,game.items.receiver,game.shift.state.patch.duplicate()]
    sounds.clear()
    words.clear()
    step(DT)
    check(game.director.memory.echo.done and game.shift.time==STAMP,"consumed on the stamped second")
    check(sounds.size()==1 and sounds[0].clock==STAMP,"gesture starts at transmission +540")
    step(1.5)
    var files := ["lamp.ogg","page_down.ogg","lamp.ogg"]
    var beats := [0.,.625,1.5]
    var where:Vector3 = game.sound._chair if reply=="open" else game.sound.BEYOND
    check(sounds.size()==3,"three sounds on "+reply)
    for i in mini(files.size(),sounds.size()):
        var row:Dictionary=sounds[i]
        check(row.file==files[i] and row.dt==beats[i],"equipment and offset "+str(row))
        check(row.location.is_equal_approx(where),"actual source position "+reply)
        check(("At the desk" in row.caption)==(reply=="open"),"directional caption "+reply)
    check([game.items.lamp,game.items.receiver,game.shift.state.patch]==original,"no equipment operated")
    check(words==[] and game.shift.state.self_report_pending,"speech cleared around return")
    check(game._save("manual"),"save after return")
    game._load_slot("manual",true)
    step(6.5)
    check(sounds.size()==3 and words==[game.shift.state.voice_log.self+"_0"],"one report, no repeated sound on load")
    if sounds.size()==3:
        print(reply," • stamp ",sounds[0].clock," • origin ",sounds[0].location,
            " • offsets ",[sounds[0].dt,sounds[1].dt,sounds[2].dt])

func suppress() -> void:
    var data := near_stamp("hold")
    for why in ["live call","handset","legacy","missing"]:
        var test:Dictionary = data.duplicate(true)
        if why=="legacy":
            test.director.erase("echo")
        if why=="missing":
            test.director.echo.source=[]
        sounds.clear()
        game.begin(test)
        step(5.5)
        if why=="live call":
            game.use("tape")
        if why=="handset":
            game.use("beige")
        step(.5)
        check(game.director.memory.echo.done,why+" consumes opportunity")
        if why=="live call":
            check(game.dialogue.busy(),"voice remains in progress")
            game.dialogue.clear()
        if why=="handset":
            game._close()
        step(2.)
        check(sounds.is_empty(),why+" stops optional playback")

func redial() -> void:
    var route := Campaign.new()
    F.opening(route)
    var point := source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    for attempt in 2:
        game.use("beige")
        for digit in "5036":
            game._digit(digit)
        game._digit("CALL")
        step(.5)
        check(game.sound._receiver=="beige" and not game.sound._dialtone.playing,"connected line")
        check(game.dialogue.busy()==(attempt==0),"first answer only")
        check(game.console.current_options.has("repeat_answer"),"repeat remains available")
        if attempt:
            game._panel_command("act|repeat_answer")
            step(.5)
            check(game.dialogue.current.get("id")=="c2_idle_5036_0","repeat actual voice")
        game._close()
    game.use("beige")
    for digit in "0009":
        game._digit(digit)
    game._digit("CALL")
    game._panel_command("act|operator")
    step(.375)
    check(game.hud.speaker.text=="RETURN LINE" and game.items.log.back().who=="Return line","uncertain speaker in captions and log")
    var count:int=game.items.log.size()
    check(game._save("manual"),"save during line")
    game._load_slot("manual",true)
    step(.5)
    check(game.hud.speaker.text=="RETURN LINE" and game.items.log.size()==count,"no relabel or duplicate on resume")
    game._close()

func interruption(hang_up:bool) -> void:
    # Start Bea's two-line answer just before the private transport rings.
    # Test each version of her account, both finishing and switching lines.
    var route := Campaign.new()
    F.opening(route)
    F.route(route,"carbon",{"sign":[]} if hang_up else {})
    F.respond(route,"carbon",F.BEST.carbon)
    F.until(route,route.book.masons.at-.625)
    var point := source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    var scene := "c3_check_counter_"+("1" if hang_up else "0")
    var first := scene+"_0"
    var second := scene+"_1"
    words.clear()
    game.use("beige")
    for digit in "4419":
        game._digit(digit)
    game._digit("CALL")
    game._panel_command("act|personal:c3_check_counter")
    step(.5)
    check(words==[first] and game.shift.ringing=="","Bea starts before forecast")
    step(.25)
    check(game.shift.ringing=="red" and game.sound._ring=="red","red line live during Bea's answer")
    check(game.dialogue.current.get("id")==first and game.dialogue.queue.size()==1,"incoming ring preserves conversation")
    check("order:masons:market" in game.console.current_options,"live directions on same handset")
    check(game._save("manual"),"save ringing and speaking together")
    game._load_slot("manual",true)
    step(.25)
    check(game.shift.ringing=="red" and game.dialogue.current.get("id")==first,"both lines resume")
    check(words==[first],"no duplicate transcript")
    if not hang_up:
        step(14.)
        check(words==[first,second] and not game.dialogue.busy(),"uninterrupted second sentence")
    game._close()
    check(game.shift.state.checkins.c3_check_counter.get("partial",false)==hang_up,
        "only the cut conversation is partial")
    game.use("red")
    step(.25)
    check(game.shift.ringing=="" and game.dialogue.current.get("id")=="c3_masons_danger_0","urgent dispatch starts immediately")
    check(words.count(second)==int(not hang_up),"no leftover sentence on the emergency line")
    game._close()
    game._load_slot("checkpoint",true)
    step(.25)
    check(game.shift.ringing=="red" and not game.dialogue.busy() and game.items.receiver=="","retry at clean incoming call")
    game.use("crt")
    game._panel_command("act|mailbox")
    var line:String=game.console.current_options.get("mail:c3_check_counter","")
    check("Store counter" in line and line.ends_with("PART"),"checkpoint keeps the unfinished topic")
    game._panel_command("act|mail:c3_check_counter")
    step(.25)
    check(game.dialogue.current.get("id")==first and game.dialogue.queue.size()==1,"entire answer still in mailbox")
    game._close()

func wait_for_sentence(id:String) -> void:
    for _i in 160:
        if game.dialogue.current.get("id")==id:
            return
        step(DT)
    check(false,"missing sentence "+id)

func passenger_log(extended:bool) -> void:
    game.begin({},extended)
    game.shift.tick(960.)
    var pickup:int=game.shift.history.size()
    game.use("red")
    wait_for_sentence("bus_river_0")
    check(game.shift.history.size()==pickup,"no future sound in the journal on pickup")
    game._close()
    step(3.)
    check(game.shift.history.size()==pickup and "bridge" not in game.shift.objective,"no unheard clue after hanging up")
    game.use("crt")
    game._panel_command("act|replay:bus")
    game._close()
    wait_for_sentence("bus_river_0")
    game.dialogue.skip()
    wait_for_sentence("bus_river_3")
    check("bridge" in game.shift.objective,"Cal reported the bridge before naming the bins")
    check(game.shift.history.size()==pickup+1 and "railroad" in game.shift.history.back(),
        "the first caption can be read and skipped without losing the bell")
    wait_for_sentence("bus_river_4")
    check("twice" not in game.shift.options("radio:154.3").bridge_radio,"no siren count before it finishes")
    check(game._save("manual"),"save during the siren")
    game._load_slot("manual",extended)
    wait_for_sentence("bus_river_5")
    check(game.shift.history.size()==pickup+2 and "double fire siren" in game.shift.history.back(),
        "finish restored siren without giving away the shed")
    wait_for_sentence("bus_river_6")
    check(game.shift.history.size()==pickup+3 and "apple bins" in game.shift.history.back(),
        "heard the landmark on the player's own replay")
    check(game.shift.time<1380. and "packing" in game.shift.options("radio:155.7").vega_bus,
        "time to cross-reference both dispatch routes")

func response_log(extended:bool) -> void:
    game.begin({},extended)
    var route = game.shift.get_script().new()
    F.until(route,960)
    F.acts(route,["red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    F.until(route,1320)
    game.shift.restore(route.dump())
    game.use("red")
    wait_for_sentence("medic_blocked_2")
    check("Room 6" not in str(game.shift.history) and "oxygen" not in game.shift.objective,
        "no diagnosis from the driver's yellow bumper")
    check("ON FOOT" in game.shift.screen and "00:12" in game.shift.objective,
        "six-minute cutoff visible on pickup")
    game._close()
    step(1.)
    check(not game.shift._seen("oxygen_call"),"hanging up on Lenora drops the unheard diagnosis")
    game.use("crt")
    game._panel_command("act|replay:medic")
    game._close()
    wait_for_sentence("medic_blocked_2")
    check(game._save("manual"),"save inside room six sentence")
    game._load_slot("manual",extended)
    wait_for_sentence("medic_blocked_3")
    check("Room 6" in game.shift.history.back() and "map" in game.shift.objective,
        "room number and map on finishing Lenora's replay")
    game.use("map")
    check("Fire 2" in game.shift.objective and "fire_run" in game.shift.options("radio:154.3"),
        "map supports a timely Fire 2 call")
    game._close()
    game.dialogue.clear()
    F.acts(route,["red","hangup","radio:154.3","fire_run"])
    F.until(route,1890)
    game.shift.restore(route.dump())
    game.use("red")
    wait_for_sentence("relay_shock_1")
    check(not game.shift._seen("relay_site") and "power" not in game.shift.objective,
        "Tess has only just connected")
    wait_for_sentence("relay_shock_3")
    check(game.shift._seen("relay_site") and not game.shift._seen("relay_feed") and "power" not in game.shift.objective,
        "the cord does not give away the breaker")
    check(game._save("manual"),"save inside Tess’s request")
    game._load_slot("manual",extended)
    wait_for_sentence("relay_shock_4")
    check("cut power" in game.shift.objective and "switches" in game.shift.history.back(),
        "breaker now known from Tess")
    game._close()
    F.acts(game.shift,["radio:154.3","relay_guide"])
    wait_for_sentence("relay_guide_1")
    check("meter" in game.shift.history.back() and "photo" not in game.shift.objective,
        "the meter note comes first")
    game.dialogue.skip()
    check("photograph" in game.shift.objective and "3 min" in game.shift.history.back(),
        "skipping a visible approach caption adds it to the log")

func double_call() -> void:
    game.begin({},true)
    var route:=Campaign.new()
    F.opening(route)
    F.route(route,"ident")
    game.shift.restore(route.dump())
    game.use("red")
    wait_for_sentence("c4_ident_danger_1")
    check("GIRLS" not in game.shift.screen and "M. SNOW" in game.shift.objective and "bag" not in game.shift.objective,
        "the dispatch board doesn't interpret Maris’s call")
    game._close()
    check("4170" in game.shift.objective and "Replay" in game.shift.objective,"dropped call points to Maris")
    game.use("crt")
    game._panel_command("act|replay:ident")
    game._close()
    wait_for_sentence("c4_ident_danger_2")
    check(not game.shift._seen("lead:ident") and game._save("manual"),"save during the song")
    game._load_slot("manual",true)
    wait_for_sentence("c4_ident_danger_3")
    check("bag" in game.shift.objective and "voices" in game.shift.objective,
        "finish the sentence to recover both choices")
    game.dialogue.clear()
    check(F.command(game.shift,"ident","ear") and game.shift._solved("ident"),"the rabbit on her bag is still accepted")

func whisper(replay:bool) -> void:
    var point:=source.duplicate(true)
    point.shift=self_call.duplicate(true)
    game.begin(point)
    var knocks:=[]
    game.shift.effect.connect(func(id):
        if id=="knock": knocks.append(true))
    game.use("red")
    if replay:
        step(1.)
        game._close()
        step(5.)
        game.use("crt")
        game._panel_command("act|replay:self")
        game._close()
    else:
        # The current sentence restarts on each load. Two real saves just
        # before the last word would outlast the original fallback.
        for retry in 2:
            step(2.875)
            check(game.dialogue.current.get("id")=="self_0","whisper still playing before load "+str(retry))
            check(game._save("manual"),"unfinished whisper saved")
            game._load_slot("manual",true)
        game.shift.effect.connect(func(id):
            if id=="knock": knocks.append(true))
    wait_for_sentence("self_0")
    for _i in 80:
        if not game.dialogue.busy(): break
        step(DT)
    check(knocks.is_empty() and game.shift._seen("heard_self"),"no knock over an interrupted first hearing")
    check(is_equal_approx(game.shift.state.knock_eta-game.shift.time,3.),"three seconds after the first complete warning")
    step(2.875)
    check(knocks.is_empty() and game.shift.options("door").is_empty(),"bolt unavailable just before the knock")
    step(DT)
    check(knocks.size()==1 and game.shift.options("door").has("hold"),"knock opens the original choice")
    step(8.)
    check(knocks.size()==1,"no second knock from an earlier fallback")

func door_audio() -> int:
    var count:=0
    for child in game.sound.get_children():
        if child.is_queued_for_deletion() or child.get_meta("transient","")!="knock": continue
        count+=1
        check(child is AudioStreamPlayer3D and child.global_position.is_equal_approx(game.sound.DOOR),
            "overdue knock source at door")
    return count

func overdue(path:String, mains:bool) -> void:
    # Keep an actual unanswered call on the other side. Even a dispatcher
    # who taught the plate three intervals cannot reopen a stamped choice.
    var route:=Campaign.new()
    route.restore(self_call)
    F.until(route,STAMP-.75)
    if route.power!=mains: route.act("breaker")
    var point:=source.duplicate(true)
    point.shift=route.dump()
    var wiring:="monitor" if mains else "cut"
    point.director.entry={"stage":"filed","route":wiring,"taps":[2180.,2180.5,2181.625]}
    game.begin(point)
    sounds.clear()
    words.clear()
    var label:=path+" / "+wiring
    game.use("red")
    step(.25)
    check(game.dialogue.current.get("id")=="self_0",label+" whispered first")
    match path:
        "skip": game.dialogue.skip()
        "drop": game._close()
    step(.625)
    check(game.shift.time>STAMP and game.shift.state.door_reply=="silent",label+" stamped")
    check(game._save("manual"),label+" save just across stamp")
    if path=="finish" and not mains:
        # The older red handset save stored just the fallback ETA.
        var slot:String=game._slot("manual")
        var old:Dictionary=game.record.read(slot)
        old.shift.state.seen.erase("whisper_start")
        old.shift.state.seen.erase("whisper_pending")
        old.shift.state.knock_eta=STAMP-.75+Campaign.WHISPER_FALLBACK
        check(game.record.write(slot,old),"write older active line with the actual queue")
    game._load_slot("manual",true)
    var chimes:=[]
    var cue:=func(id):
        if id=="knock": chimes.append(game.shift.time)
    game.shift.effect.connect(cue)
    if path=="finish":
        step(.25)
        check(game.dialogue.current.get("id")=="self_0",label+" sentence still live")
        for _i in 48:
            if game.shift._seen("heard_self"): break
            step(DT)
    if path!="drop":
        check(game.shift._seen("heard_self"),label+" hearing survives")
        game._close()
    check(game.shift.ringing=="red" and game.shift.state.power==mains,label+" next call on original circuit")
    var task:String=game._goal()
    var orders:Dictionary=game.shift.state.orders.duplicate(true)
    var patch:Array=game.shift.state.patch.duplicate()
    var decision:Dictionary=game.shift.state.results.duplicate()
    if path=="drop":
        check(game.shift.state.knock_eta<0.,label+" fallback retired")
        step(9.)
        check(chimes.is_empty() and not game.shift._seen("late_knock") and door_audio()==0,label+" no sound")
    else:
        var due:float=game.shift.state.seen.heard_self+3.
        check(game.shift.state.knock_eta==due,label+" due three seconds after last word")
        step(due-game.shift.time-DT)
        check(chimes.is_empty() and door_audio()==0,label+" no early knock")
        step(DT)
        check(chimes==[due] and door_audio()==1,label+" one audible contact")
        check(game.hud.alert.text=="[ Three knocks at the front door. ]" and game.hud.alert_timer>0.,
            label+" caption reports location only")
        check(game.shift._seen("late_knock"),label+" sound only marker")
        step(1.75)
    check(game.station.threshold.contact==Vector4.ZERO and game.shift.horror==4,label+" no pressure")
    check(game.shift.state.power==mains and game.shift.state.patch==patch and game.shift.state.orders==orders,
        label+" no electrical or route change")
    check(game.shift.state.results==decision and game._goal()==task and "red telephone" in task,
        label+" dispatch objective retained")
    check(game.director.entry.data.stage=="filed" and game.director.entry.data.route==wiring and
        game.director.entry.data.echo<0. and game.director.entry.data.heard==0,label+" service contacts quiet")
    check(game.shift.options("door").is_empty() and not game.shift._seen("knocked"),label+" no unlocked door")
    game.use("peephole")
    step(.5)
    check(not game.station.replacement.visible and not game.shift._seen("double") and "behind_0" not in words,
        label+" no visitor in glass")
    game._close()
    check(game._save("manual"),label+" save after contact")
    game._load_slot("manual",true)
    game.shift.effect.connect(cue)
    game.use("red")
    step(.25)
    check(game.shift.state.read.has("lights") and game.dialogue.current.get("id","").begins_with("c5_lights"),
        label+" Pat remains reachable")
    step(11.)
    check(sounds.is_empty() and chimes.size()==int(path!="drop"),label+" no echo or duplicate")
    game._close()

func overlap(reload:bool) -> void:
    # Pat's tape can be reached ahead of an unanswered red handset. With
    # that line clear there is no other ring to mask a late contact.
    var route:=Campaign.new()
    route.restore(self_call)
    F.until(route,route.book.lights.at)
    F.acts(route,["replay:lights","heard:c5_lights_danger_2","heard:c5_lights_danger_3","breaker"])
    F.until(route,STAMP-DT)
    var point:=source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    words.clear()
    sounds.clear()
    game.use("red")
    for _i in 48:
        if game.shift._seen("heard_self"): break
        step(DT)
    game._close()
    var contact:float=game.shift.state.knock_eta
    check(contact>STAMP+Campaign.SELF_REPORT_GAP-Campaign.KNOCK_CLEARANCE and game.shift.ringing=="",
        "overlap route has a late knock on a clear circuit")
    step(contact-game.shift.time)
    check(game.shift._seen("late_knock") and door_audio()==1,"one late contact")
    if reload:
        check(game._save("manual"),"save on last knock")
        game._load_slot("manual",true)
    step(11.)
    check(words==["self_0"] and sounds.is_empty(),"no automatic voice or return over the last knock")
    check(game.shift.state.results.self=="lost" and not game.shift.state.self_report_pending,
        "stamp unchanged and no deferred cue")
    game.use("crt")
    check(game.console.current_options.has("debrief:self"),"late contact still files a report")
    game._panel_command("act|debrief:self")
    step(.5)
    check(words==["self_0","c5_self_loss_0"],"audible on request")
    game._close()

func junction() -> void:
    var route:=Campaign.new()
    route.restore(self_call)
    F.receive(route)
    F.until(route,route.book.lights.at-.375)
    var point:=source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    check(game._save("manual"),"save before the competing transmission")
    game._load_slot("manual",true)
    check("looking is optional" in game.shift.objective,"the bolt is undecided before Pat")
    step(.5)
    check(game.shift.ringing=="red" and "red telephone" in game.shift.objective,"Pat’s call interrupts the question")
    game.use("red")
    wait_for_sentence("c5_lights_danger_2")
    check(game.shift.objective==game.shift.book.lights.goal,"no advice before the mains warning finishes")
    check(game._save("manual"),"save partway through Kit’s warning")
    game._close()
    check(not game.shift._seen("lights_main") and "WEST BENCH 14" in game.shift.objective,
        "hanging up offers replay without giving away the task")
    game._load_slot("manual",true)
    step(.25)
    check(game.dialogue.current.get("id")=="c5_lights_danger_2" and not game.shift._seen("lights_main"),
        "same warning and no early hint on resume")
    wait_for_sentence("c5_lights_danger_3")
    check("mains" in game.shift.objective and "bolted" in game.shift.objective,
        "Pat and the unresolved bolt share the desk")
    check(not game.shift._seen("lights_feeds"),"the rest of the warning is still private")
    step(10.)
    game._close()
    check(game.shift._seen("lights_feeds"),"Kit explained the second circuit")
    game.use("breaker")
    check(game.shift._solved("lights") and "looking is optional" in game.shift.objective,
        "Pat clear, both door choices still available")
    game.use("door")
    game._panel_command("act|open")
    check(not game.shift._solved("lights") and "second feed" in game.shift.objective,
        "an admitted visitor changes the live wiring")

func cup() -> void:
    var point:=source.duplicate(true)
    point.shift=self_call.duplicate(true)
    game.begin(point)
    var coffee=game.desk._coffee
    check(not coffee._second and coffee._heat==0.,"the first cup has been cold for hours")
    game.use("red")
    step(10.)
    game._close()
    check(game.shift._seen("knocked") and not game.shift._seen("double"),"the bolt is still a real choice")
    game.use("door")
    game._panel_command("act|hold")
    words.clear()
    game.use("crt")
    game._panel_command("act|replay:self")
    game._close()
    step(.5)
    check(game.dialogue.current.get("id")=="c5_self_cold_0" and game.sound._speech.playing,
        "the closed-door voice plays on the terminal")
    check(game._save("manual"),"save in the cold cup recording")
    game._load_slot("manual",true)
    wait_for_sentence("c5_self_cold_1")
    check(game.dialogue.current.get("id")=="c5_self_cold_1" and not coffee._second,"Kit’s phrase before viewing")
    step(4.)
    check(words==["c5_self_cold_0","c5_self_cold_1"] and coffee._heat==0.,"the unseen cup stayed cold")
    game.use("peephole")
    step(.375)
    check(coffee._second and coffee._heat>.95 and coffee.visible,"the visitor moved and warmed the actual cup")
    check(game.dialogue.current.get("id")=="behind_0" and game.shift.state.records.self=="c5_self_safe",
        "the glass take replaces it without interrupting the visitor")
    step(7.)
    game._close()
    game.use("crt")
    check(game.console.current_options.has("earlier:self:1"),"retain both copies on the real CRT")
    game._panel_command("act|earlier:self:1")
    step(.5)
    check(game.dialogue.current.get("id")=="c5_self_cold_0" and coffee._second,"replay leaves the physical cup alone")
    game._close()

func held_receiver(extended:bool) -> void:
    game.begin({},extended)
    game.shift.tick(959.5)
    game.use("breaker")
    game.use("red")
    step(DT)
    check(game.items.receiver=="red" and game.shift.ringing=="" and "Hang up" in game._goal(),
        "receiver occupied at 00:03")
    check(game.hud.bell.visible and "CALL WAITING" in game.hud.bell.text and not game.hud.alert.visible,
        "A waiting call supersedes an open line even on battery")
    check(game._save("manual"),"save on red")
    game._load_slot("manual",extended)
    step(DT)
    check(game.shift.time==960.+DT and game.items.receiver=="red" and not game.shift.power and
        game.hud.bell.visible and "CALL WAITING" in game.hud.bell.text and
        game.shift.state.contact=="red" and "Hang up" in game._goal(),"held receiver restored")
    game._close()
    check(game.shift.ringing=="red","alarm resumed on battery")
    step(DT)
    check("RED PHONE RINGING" in game.hud.bell.text,"Handset down resumes the physical alert")
    game.use("red")
    step(.375)
    check(game.dialogue.current.get("id")=="bus_river_0" and game.hud.bell.text=="","first forecast still readable")
    game._load_slot("checkpoint",extended)
    check(game.items.receiver=="" and game.shift.state.contact=="" and game.shift.time==960. and
        game.shift.ringing=="red" and not game.dialogue.busy(),"no stale handset on retry")
    step(.25)
    game.use("red")
    step(.375)
    game._close()
    game.use("breaker")
    game.shift.tick(1320.-DT-game.shift.time)
    game.use("crt")
    game._panel_command("act|skip_request")
    check("skip_accept" in game.console.current_options and game._save("manual"),"save an unresolved decision")
    game._load_slot("manual",extended)
    check(game.modal=="crt" and game.shift.state.skip and "skip_accept" in game.console.current_options,
        "pending wait not confirmed automatically")
    step(DT)
    check(game.shift.time==1320. and game.shift.ringing=="red" and not game.shift.state.skip and
        "skip_accept" not in game.console.current_options,"new ring removed old confirmation")
    game._panel_command("act|skip_accept")
    check(game.shift.time==1320. and not game.standing_by,"no double wait")
    game._load_slot("manual",extended)
    game._panel_command("act|skip_cancel")
    check(not game.shift.state.skip and game.shift.time==1320.-DT,"cancel does not wait")
    game._load_slot("manual",extended)
    game._panel_command("act|skip_accept")
    check(game.shift.time==1320. and game.shift.ringing=="red" and not game.standing_by,"resumed wait stops at next ring")
    game._load_slot("checkpoint",extended)
    check(game.modal=="" and not game.shift.state.skip and game.shift.ringing=="red" and game.shift.time==1320.,
        "next alarm checkpoint is clean")
    game.use("red")
    step(.25)
    check(game.shift.state.read.has("medic") and game.dialogue.current.get("id","").begins_with("medic"),
        "medical call ready following retry")

func waiting_notice(extended:bool,physical:bool) -> void:
    var prior:Dictionary=game.prefs.duplicate(true)
    game.prefs.guide=false
    game.prefs.caption_size=34
    game.prefs.physical=physical
    game.begin({},extended)
    game.shift.tick(1319.5)
    game.use("red")
    step(.5)
    wait_for_sentence("bus_river_1")
    var bell:Label=game.hud.bell
    check(game.shift.ringing=="" and not game.shift.state.read.has("medic") and game.hud.caption_bg.visible,
        "No second ring or forced answer over Cal")
    check(bell.visible and "CALL WAITING" in bell.text and not game.hud.objective.visible,
        "Visible above the long caption with guidance disabled")
    game.use("atlas")
    step(.5)
    check(bell.visible and "CALL WAITING" in bell.text and game.items.receiver=="red",
        "Keep the waiting light over the open map")
    game._close()
    game._close()
    step(.25)
    check(game.shift.ringing=="red" and "RED PHONE RINGING" in bell.text,
        "Closing the chart and hanging up restores Medic 3")
    game.use("red")
    step(.25)
    check(bell.text=="" and game.dialogue.current.get("id","").begins_with("medic"),
        "Medic 3 starts on its first caption")
    game._close()
    game.prefs.merge(prior,true)

func western_call() -> void:
    var route:=Campaign.new()
    F.opening(route)
    F.route(route,"self")
    F.respond(route,"self",["readback"])
    F.until(route,route.book.lights.at-5.)
    var point:=source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    game.use("red")
    step(5.-DT)
    check(game.hud.bell.text=="","No warning before Pat calls")
    step(DT)
    check(game.hud.bell.visible and "CALL WAITING" in game.hud.bell.text and game.shift.ringing=="",
        "A second forecast arrives at West Bench on the same occupied circuit")
    step(20.)
    check("CALL WAITING" in game.hud.bell.text and "mains" not in game._goal(),"No premature power instruction")
    game._close()
    step(DT)
    check(game.shift.ringing=="red","Release red for Pat")
    game.use("red")
    wait_for_sentence("c5_lights_danger_0")
    game._close()

func call_line(number:String) -> void:
    game.use("beige")
    for digit in number: game._digit(digit)
    game._digit("CALL")

func rollover() -> void:
    var route:=Campaign.new()
    F.until(route,2430.-DT)
    route.act("breaker")
    var point:=source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    call_line("0009")
    check(game._save("manual"),"save with 0009 on the line")
    game._load_slot("manual",true)
    step(DT)
    check(game.shift.chapter==2 and game.shift.state.rolled_over and game.shift.state.relay_result=="saved",
        "isolated exchange transferred on its stamp")
    check(game.shift.state.contact=="0009" and game.modal=="call" and game.items.receiver=="beige",
        "connection survives chapter change")
    game._close()
    game.shift.tick(game.shift.book.grange.at-DT-game.shift.time)
    game.use("red")
    step(DT)
    check(game.shift.ringing=="" and "Hang up" in game.shift.objective and game._save("manual"),
        "first alarm after rollover waits for cradle")
    game._load_slot("manual",true)
    game._close()
    game.use("red")
    step(.25)
    check(game.dialogue.current.get("id","").begins_with("c2_grange_danger") and not game.shift.power,
        "local battery receives the first fire forecast")
    game._close()
    call_line("4170")
    check(game.console.current_options.has("order:grange:yard"),"route available on dead mains")
    game._panel_command("act|order:grange:yard")
    game._close()
    check(game.shift._solved("grange"),"shelter evacuated on time")

func board_keys() -> void:
    # The spillway board names the buttons of whatever opened it.
    var route:=Campaign.new()
    F.opening(route)
    var point:=source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    for pad in [true,false]:
        game.gamepad=pad
        game.use("telemetry")
        var text:String=game.desk._telemetry._ticker._last
        check(game.modal=="telemetry" and ("A  SET" in text)==pad and ("ESC  BACK" in text)!=pad,
            "spillway keys on opening, controller "+str(pad)+": "+text.strip_edges())
        game._close()

func delayed_return() -> void:
    var route:=Campaign.new()
    F.opening(route)
    F.respond(route,"grange",["yard"])
    var first:Dictionary=route._callbacks.values().front()
    F.until(route,first.at-DT)
    route.act("breaker")
    var point:=source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    call_line("0009")
    step(DT)
    check(game.shift.ringing=="" and game.shift.state.incoming.id==first.id and
        game.shift.state.contact=="0009","beige handset busy")
    var message:Dictionary=game.shift.state.messages[first.id].duplicate(true)
    check(not message.heard and game._save("manual"),"message waiting on battery")
    game._load_slot("manual",true)
    game._close()
    check(game.shift.ringing=="beige" and game.shift.incoming_number==message.number,
        "hang up to receive the call")
    game.use("beige")
    step(.25)
    check(game.dialogue.current.get("id")==message.scene+"_0","live callback reached")
    game._load_slot("manual",true)
    game.shift.tick(first.until-game.shift.time)
    game._close()
    check(game.shift.ringing=="" and game.shift.state.messages[first.id]==message,
        "missed call preserved after hangup")
    game.use("breaker")
    game.use("crt")
    game._panel_command("act|mailbox")
    check(game.console.current_options.has("mail:"+first.id) and game._save("manual"),
        "old message accessible in mailbox")
    game._load_slot("manual",true)
    game._panel_command("act|mail:"+first.id)
    step(.25)
    check(game.dialogue.current.get("id")==message.scene+"_0" and game.shift.state.messages[first.id].heard,
        "same take after restore in mailbox")

func family_request() -> void:
    var route:=Campaign.new()
    F.opening(route)
    F.route(route,"wren")
    F.respond(route,"wren",F.BEST.wren)
    F.until(route,4460.-DT)
    var point:=source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    step(DT)
    game.use("beige")
    step(.25)
    check(game.dialogue.current.get("id")=="c2_baby_0_0","Bea calling about the baby")
    game._close()
    check(not game.shift._seen("word_requested") and "packing shed" not in game._goal(),
        "no details from the unheard request")
    game.use("crt")
    check("1 partial" in game.console.current_options.mailbox,"partial message distinguished from unread calls")
    game._panel_command("act|mailbox")
    var row:String=game.console.current_options["mail:c2_baby"]
    check("BEA" in row and row.ends_with("PART"),"market callback matches Bea’s name")
    game._panel_command("act|mail:c2_baby")
    step(.25)
    game.dialogue.skip()
    step(.5)
    check(game.dialogue.current.get("id")=="c2_baby_0_1" and game._save("manual"),"save during favor")
    game._load_slot("manual",true)
    step(.25)
    check(not game.shift._seen("word_requested") and game.console.current_options["mail:c2_baby"]==row,
        "last words still to come on restore")
    game.dialogue.skip()
    step(1.)
    check(game.shift._seen("word_requested") and "packing shed" in game._goal() and
        game.console.current_options["mail:c2_baby"].ends_with("PLAY"),"Skip counts as reading the last words")
    game._panel_command("act|mail_back")
    check("partial" not in game.console.current_options.mailbox,"completed requests retired")
    game._close()
    call_line("6550")
    check("Sol" in game.console.current_options.get("deliver:sol",""),"Ira can accept the message")
    game._panel_command("act|deliver:sol")
    check(game.shift._flag("word_delivered"),"family reunited")
    game._close()

func packing_arrival() -> void:
    var route:=Campaign.new()
    F.opening(route)
    F.route(route,"gravel")
    F.respond(route,"gravel",["high"])
    F.acts(route,["mailbox","mail:c2_baby","heard:c2_baby_0_1","mail_back"])
    var eta:float=route.state.orders.gravel.eta
    F.until(route,eta-DT)
    var point:=source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    call_line("6550")
    check(game.console.current_options.has("deliver:sol") and game._save("manual"),"message available en route")
    game._panel_command("act|deliver:sol")
    wait_for_sentence("c2_deliver_0")
    check(game.shift.state.records.gravel=="c4_gravel_brother","early call keeps Sol at the phone")
    game._load_slot("manual",true)
    step(DT)
    check(game.shift.time==eta and game.console.current_options.has("deliver:sol"),"arrival on the held line")
    game._panel_command("act|deliver:sol")
    wait_for_sentence("c4_gravel_word_0")
    check(game.shift.state.records.gravel=="c4_gravel_safe" and game.shift.town.civilians.Sol=="Orchard steps",
        "Ira calls out to the rescued crew")
    wait_for_sentence("c4_gravel_word_1")
    check(game._save("manual"),"save during Ira's question")
    game._load_slot("manual",true)
    wait_for_sentence("c4_gravel_word_1")
    check(game.shift._flag("word_relayed") and not game.console.current_options.has("deliver:sol"),
        "resuming Ira's voice does not issue a second favor")
    game._close()
    F.until(route,route._deadline("gravel")-DT)
    F.receive(route)
    point.shift=route.dump()
    game.begin(point)
    call_line("6550")
    check(game.console.current_options.has("deliver:sol"),"late delivery through last moment")
    step(DT)
    check(not game.console.current_options.has("deliver:sol") and game.shift.state.results.gravel=="saved",
        "02:02 retires the option without undoing the rescue")
    game._close()

func verify_dress(relay:String) -> void:
    # The red telephone disputes June's clothes almost two hours after
    # the first crest. Compare the actual handover rather than a new call.
    var route:=Campaign.new()
    F.opening(route,"call","crew",relay)
    F.route(route,"return")
    F.receive(route)
    var point:=source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    var forecast:Dictionary=game.shift.latest_forecast()
    var changes:int=game.shift.state.changed
    var records:Dictionary=game.shift.state.records.duplicate(true)
    var log:Array=game.shift.history.duplicate()
    var orders:Dictionary=game.shift.state.orders.duplicate(true)
    game.use("crt")
    game._panel_command("act|mailbox")
    var filtered:=relay=="none"
    if filtered: game._panel_command("act|mail_tapes")
    var menu:Dictionary=game.console.current_options
    check(("mail_all" in menu)==filtered,"optional archive filter "+relay)
    check("transfer:5" not in menu and "transfer:4" in menu,"no preview of Kit's call")
    var entry:String=menu.get("transfer:2","")
    check(entry.begins_with("00:27:30  JUNE") and entry.ends_with("TAPE"),"original hydro tape "+relay)
    var selected:Button
    for row in game.console.actions:
        if row.get_meta("command","")=="act|transfer:2": selected=row
    if selected: selected.grab_focus()
    words.clear()
    game._panel_command("act|transfer:2")
    wait_for_sentence("c2_transfer_3")
    check(is_instance_valid(selected) and selected.has_focus(),"keep focus on the same tape "+relay)
    check("blue dress" in game.dialogue.current.get("text",""),"heard what June actually wore")
    check(game._save("manual"),"save during the archived transfer")
    game._load_slot("manual",true)
    step(.25)
    check(game.modal=="crt" and game.console.current_options.get("transfer:2")==entry,"tape still selected by time")
    check(("mail_all" in game.console.current_options)==filtered,"restore the selected view")
    check(game.dialogue.current.get("id")=="c2_transfer_3","resume at the right sentence")
    step(16.)
    var original:=["c2_transfer_0","c2_transfer_1","c2_transfer_2","c2_transfer_3"]
    if relay=="none": original.append_array(["c2_transfer_loss_0","c2_transfer_loss_1"])
    check(words==original,"June's actual exchange addendum "+relay+" • "+str(words))
    check(game.shift.latest_forecast()==forecast and game.shift.state.changed==changes and
        game.shift.state.records==records and game.shift.state.orders==orders and game.shift.history==log,
        "no new incident or intervention on historical playback")
    check(game.shift.state.knock_eta<0. and not game.director.window.armed(),"no borrowed warning")
    game._close()

func desk_departures(extended:bool) -> void:
    # Frame boundaries land on the last legal instant and then 125 ms past.
    # Both frames have the same displayed second.
    game.begin({},extended)
    var route = game.shift.get_script().new()
    F.until(route,1512.25)
    F.acts(route,["red","heard:medic_bridge_1","hangup","beige","hangup"])
    for number in ["3103","6211"]:
        var ridge:bool=number=="3103"
        var action:="medic_go" if ridge else "motel_clinic"
        var last:=1560. if ridge else 1770.
        F.until(route,last-2.*DT)
        game.shift.restore(route.dump())
        call_line(number)
        step(DT)
        check(game.modal=="call" and game.console.current_options.has(action),"order before cutoff "+action)
        var first:Button=game.console.first
        step(DT)
        check(game.shift.time==last and game.console.current_options.has(action),"exact cutoff included "+action)
        check(is_same(first,game.console.first),"keep focus at legal second "+action)
        check(game._save("manual"),"hold on the last departure")
        step(DT)
        check(not game.console.current_options.has(action) and game.console.current_options==game.shift.options("call"),
            "no stale order one frame after cutoff "+action)
        game._panel_command("act|"+action)
        check(game.shift.state.medic_route=="","queued late click rejected "+action)
        game._load_slot("manual",extended)
        check(game.shift.time==last and game.console.current_options.has(action),"restore exact departure")
        game._panel_command("act|"+action)
        check(game.shift.state.medic_eta==1860.,"exact departure can still succeed "+action)
        game._close()
    route=game.shift.get_script().new()
    F.until(route,1500.-DT)
    F.acts(route,["red","hangup","red","heard:medic_bridge_1","hangup"])
    game.shift.restore(route.dump())
    game.use("radio")
    game._panel_command("tune|154.3")
    step(DT)
    check("oxygen" in game.console.current_options.get("fire_run",""),"Fire 2 can leave on the last frame")
    step(DT)
    check("too late" in game.console.current_options.get("fire_run",""),"radio now offers only an ETA check")
    game._close()
    # Keep the recording controls and position while the CRT advice changes.
    route=game.shift.get_script().new()
    F.until(route,1560.-DT)
    F.acts(route,["red","hangup","beige","hangup"])
    game.shift.restore(route.dump())
    game.use("crt")
    step(DT)
    var tape:Button=game.console.first
    check("3103 BY 00:13" in game.console.screen_text.text,"live Ridge on CRT")
    step(DT)
    check("3103 BY 00:13" not in game.console.screen_text.text and "6211" in game.console.screen_text.text,
        "expired Ridge retires from CRT on next frame")
    check(is_same(tape,game.console.first),"unchanged CRT rows stay in place")
    game._close()

func ridge_access(extended:bool) -> void:
    game.begin({},extended)
    var route = game.shift.get_script().new()
    F.until(route,960.)
    F.acts(route,["red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    if extended:
        route.act("breaker")
    F.until(route,1095.)
    game.shift.restore(route.dump())
    game.use("crt")
    words.clear()
    game._panel_command("act|replay:bus")
    step(22.)
    check("RIDGE ACCESS" in game.console.screen_text.text and "3103" in game.console.screen_text.text,
        "passive access number available on the revised call")
    check("ridge_access_0" not in words and game.shift.ringing=="" and "On watch" in game.shift.objective,
        "no new interruption")
    check(game._save("manual"),"save ordinary watch with the invitation visible")
    game._panel_command("act|advance")
    check(game.shift.time==1320. and game.shift.ringing=="red" and "ridge_access_0" not in words,
        "standby passes a discretionary call")
    game._load_slot("manual",extended)
    game._close()
    call_line("3103")
    wait_for_sentence("medic_present_0")
    check(game.console.current_options.has("ridge_access"),"Lenora's ordinary access question")
    game._panel_command("act|ridge_access")
    wait_for_sentence("ridge_access_1")
    check(not game.shift._seen("pipe_walk") and game._save("manual"),"no route before second sentence finishes")
    game._close()
    step(8.)
    check(not game.shift._seen("pipe_walk"),"drop at the route leaves no knowledge")
    game._load_slot("manual",extended)
    wait_for_sentence("ridge_access_1")
    step(8.)
    check(game.shift._seen("pipe_walk") and "pipe walk" in game.shift.history.back() and not game.shift._seen("oxygen_call"),
        "full answer adds only ordinary knowledge")
    check("Replay" in game.console.current_options.get("ridge_access",""),"repeat on same call")
    game._close()
    game.use("crt")
    check("RIDGE ACCESS" not in game.console.screen_text.text and "ridge_recording" in game.console.current_options,
        "archive replaces the invitation")
    game._close()
    game.shift.tick(game.shift.ACCESS_CUTOFF-DT-game.shift.time)
    call_line("3103")
    check(game.console.current_options.has("ridge_access"),"last available frame")
    step(DT)
    check(not game.console.current_options.has("ridge_access"),"no stale access action at cutoff")
    game._panel_command("act|ridge_access")
    step(20.)
    check(game.shift.time==1320. and game.shift.ringing=="red" and not game.dialogue.busy() and game.modal=="call",
        "a quiet held receiver never covers the alert")
    check("medic_go" in game.console.current_options and "ridge_access" not in game.console.current_options,
        "response choices replace optional inquiry on the same line")
    game._close()
    game.use("red")
    wait_for_sentence("medic_blocked_2")
    game._close()
    check(not game.shift._seen("oxygen_call") and "oxygen" not in game.shift.objective,
        "Lenora's earlier answer does not supply any dropped emergency detail")

func traffic_text() -> String:
    return game.console.history_scroller.get_child(0).get_child(0).text

func archive_traffic(extended:bool,glass:bool) -> void:
    var physical:bool=game.prefs.physical
    game.prefs.physical=glass
    game.begin({},extended)
    var route=game.shift.get_script().new()
    F.until(route,960.)
    F.acts(route,["red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    F.until(route,1095.)
    F.acts(route,["replay:bus","dial:3103","ridge_access","hangup"])
    game.shift.restore(route.dump())
    game.use("crt")
    check((game.equipment_view=="crt")==glass,"Requested terminal style")
    var old=game.console.first
    game._panel_command("act|ridge_recording")
    wait_for_sentence("ridge_access_1")
    check("pipe walk" not in traffic_text(),"No route before the recovered sentence")
    if extended:
        game.dialogue.skip()
    else:
        for i in 80:
            step(DT)
            if game.shift._seen("pipe_walk"): break
    check("pipe walk" in traffic_text() and traffic_text()==game.shift.history.back(),
        "The log receives Lenora’s note on the same tick as the phone record")
    check(is_same(old,game.console.first),"Refresh only the traffic column")
    game._close()
    game.prefs.physical=physical

func archive_priority(extended:bool,glass:bool) -> void:
    var physical:bool=game.prefs.physical
    game.prefs.physical=glass
    game.begin({},extended)
    var route=game.shift.get_script().new()
    F.until(route,960.)
    F.acts(route,["red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    F.until(route,1320.-1.)
    game.shift.restore(route.dump())
    game.use("crt")
    var before:Dictionary=game.console.current_options.duplicate()
    check(game.console.first.get_meta("command")=="act|replay:bus","Offer latest version first")
    game._panel_command("act|replay:bus")
    check(game.console.current_options==before and game.console.first.get_meta("command")=="act|earlier:bus:0",
        "Promote the unheard copy even when all labels are unchanged")
    game._panel_command("act|earlier:bus:0")
    var old=game.console.first
    check(old.get_meta("command")=="act|advance","Resume watch available after both copies")
    game._panel_command("act|earlier:bus:0")
    step(1.-DT)
    check(is_same(old,game.console.first) and game.dialogue.busy() and game.shift.ringing=="",
        "An unchanged replay leaves every control in place")
    step(DT)
    check(game.shift.ringing=="red" and game.console.first.get_meta("command")=="act|replay:medic" and
        not game.console.current_options.has("advance"),"A new call displaces the archived copy on the exact second")
    check(traffic_text()==game.shift.history.back() and "MEDIC 3" in traffic_text(),
        "Incoming call reaches the traffic column at the same instant")
    game._panel_command("act|replay:medic")
    wait_for_sentence("medic_blocked_0")
    check(game.shift.ringing=="" and game.shift.state.read.has("medic"),
        "Pick up the live report from the log during comparison")
    check(traffic_text()==game.shift.history.back() and "00:12" in traffic_text(),
        "The foot departure cutoff is visible upon picking up")
    game._close()
    game.prefs.physical=physical

func field_departures() -> void:
    game.begin({},true)
    var route:=Campaign.new()
    F.opening(route,"call","clinic","patrol")
    F.until(route,route.book.grange.at+3.*DT)
    F.receive(route)
    var sample:=route.dump()
    F.until(route,route._deadline("grange")-60.-DT)
    game.shift.restore(route.dump())
    call_line("4170")
    step(DT)
    var key:="order:grange:yard"
    check("by" in game.console.current_options.get(key,""),"yard exit on final second")
    step(DT)
    check("too late" in game.console.current_options.get(key,""),"yard exit expires while the call is open")
    game._close()
    route.restore(sample)
    check(F.command(route,"grange","crew"),"dispatch a crew a fraction past a second")
    var frees:float=route.state.units.fire.until
    F.until(route,frees-2.*DT)
    game.shift.restore(route.dump())
    game.use("crt")
    game._panel_command("act|units")
    step(DT)
    check(not game.shift._free("fire") and game.last_second==int(frees),"both firefighters on duty")
    var display:String=game.console.screen_text.text
    step(DT)
    check(game.shift.time==frees and game.shift._free("fire"),"firefighters return between displayed seconds")
    check(display!=game.console.screen_text.text and game.console.screen_text.text==game.console.dispatch_summary(game.shift),
        "unit panel follows the fractional return")
    game._close()

func grange_call() -> void:
    # Save while Lyle explains who has the recorder. Let the field report
    # finish. Automatic standby must return control with Exhibit C still open.
    var route:=Campaign.new()
    F.opening(route)
    F.route(route,"ident",{"wren":[],"carbon":[]})
    F.respond(route,"ident",["voices","patch:3:5"])
    F.until(route,route.book.register.at)
    F.receive(route)
    route.act("inquest")
    var point:=source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    call_line("5036")
    wait_for_sentence("c4_live_grange_0")
    check("order:register:witness" not in game.console.current_options,"absent sworn tape")
    check("02:16" in game.console.current_options.get("order:register:file",""),"two recordings, one recorder")
    game._panel_command("act|order:register:file")
    wait_for_sentence("c4_wait_register_0")
    check(game._save("manual"),"save during the instructions for Exhibit C")
    game._load_slot("manual",true)
    wait_for_sentence("c4_wait_register_0")
    game._close()
    game.use("crt")
    check("02:16" in game.console.current_options.get("advance",""),"stamp visible on standby")
    game._panel_command("act|advance")
    wait_for_sentence("c4_ident_report_0")
    step(12.)
    check(game.shift.time<game.shift.book["return"].at and not game.standing_by,"no automatic skip across the register")
    check(game.shift._flag("wren_found") and "old pair" in game.shift.objective,"child returned, register remains")
    game.use("patch")
    game._field_input("patch:6:5")
    check(game.shift._solved("register") and game.shift._flag("wren_found"),"recorder transferred without losing Wren")
    game._close()

func relief_call() -> void:
    # Let the siren expire while Lyle is still on the same handset.
    var route:=Campaign.new()
    F.opening(route)
    F.route(route,"roll")
    F.respond(route,"roll",["walk"])
    F.command(route,"warning","on")
    F.respond(route,"warning",["carrier"])
    F.until(route,route.book.last.at)
    F.receive(route)
    var stamp:float=route._deadline("warning")
    F.until(route,stamp-15.)
    var point:=source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    check(game.shift.state.patch[4]==3 and game.shift._solved("warning"),"live DESK siren")
    call_line("5036")
    wait_for_sentence("c6_live_hold_0")
    var key:="order:last:live"
    check("03:25:45" in game.console.current_options.get(key,""),"hold visible if Lyle is interrupted")
    check(game._save("manual"),"save with warning in progress")
    game._load_slot("manual",true)
    wait_for_sentence("c6_live_hold_1")
    check(game.shift.time<stamp and game.shift.state.patch[4]==3,"restored sentence before the final siren")
    step(stamp-game.shift.time-DT)
    check("03:25:45" in game.console.current_options.get(key,""),"keep pair through final fraction")
    step(DT)
    check(game.shift._flag("warning_sent") and game.shift.state.casualties==0,"no loss at handover")
    check(game.modal=="call" and key in game.console.current_options and "03:25:45" not in game.console.current_options[key],
        "wire releases on the exact stamp while connected")
    game._panel_command("act|"+key)
    wait_for_sentence("c6_last_live_0")
    game._close()

func run() -> void:
    setup()
    for reply in ["open","hold","readback","silent"]:
        play(reply)
    suppress()
    redial()
    interruption(false)
    interruption(true)
    whisper(true)
    whisper(false)
    for path in ["skip","finish","drop"]:
        overdue(path,true)
        overdue(path,false)
    overlap(false)
    overlap(true)
    junction()
    cup()
    passenger_log(false)
    passenger_log(true)
    response_log(false)
    response_log(true)
    desk_departures(false)
    desk_departures(true)
    ridge_access(false)
    ridge_access(true)
    for extended in [false,true]:
        for glass in [false,true]:
            archive_traffic(extended,glass)
            archive_priority(extended,glass)
    field_departures()
    grange_call()
    relief_call()
    double_call()
    held_receiver(false)
    held_receiver(true)
    for extended in [false,true]:
        for physical in [false,true]:
            waiting_notice(extended,physical)
    western_call()
    rollover()
    delayed_return()
    board_keys()
    family_request()
    packing_arrival()
    verify_dress("patrol")
    verify_dress("none")
    print("Acoustic return in host • %d checks • %d failures"%[checked,errors])
    game.quitting=true
    for slot in ["casebook","settings","manual","auto","checkpoint","campaign_auto","campaign_manual","campaign_checkpoint"]:
        game.record.erase(slot)
    DirAccess.remove_absolute(game.record.directory)
    await game.sound.drain()
    game.queue_free()
    await process_frame
    quit(int(errors>0))
