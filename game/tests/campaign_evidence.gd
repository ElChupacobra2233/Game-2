extends SceneTree
## Public commands for the two doors, the order at Hydro and the last name.
const Campaign = preload("res://campaign/campaign.gd")
const F = preload("res://tests/campaign_fixture.gd")
const Dialogue = preload("res://dialogue.gd")
var s := Campaign.new()
var calls := []
var checks := 0
var failed := 0
var opening := {}

func check(ok:bool, note:String) -> void:
    checks+=1
    if not ok:
        failed+=1
        push_error(note)

func reload_run() -> void:
    var data := s.dump()
    var previous := [s.screen,s.objective,s.options("call"),s.options("crt")]
    s.restore(bytes_to_var(var_to_bytes(data)))
    check(data==s.dump() and previous==[s.screen,s.objective,s.options("call"),s.options("crt")],
        "Preserve comparisons, choices and active deadline at "+s._clock(s.time,true))

func _initialize() -> void:
    s.line.connect(func(id,_who,_body): calls.append(id))
    F.opening(s)
    opening=s.dump()
    test_grange()
    test_hydro()
    test_book()
    test_old_speech()
    test_pikes()
    test_decision_windows()
    print("Two callers, two orders and the last name • %d checks • %d failures"%[checks,failed])
    quit(int(failed>0))

func test_old_speech() -> void:
    var cue := "c4_return_danger_2"
    var old := [{"id":cue,"speaker":"June","text":"Former question","logged":true},
                {"id":"c4_return_danger_3","speaker":"June","text":"Former answer"}]
    var records := [{"cue":cue,"words":"Former question","at":"02:11"},
                    {"cue":cue,"words":"Former question","at":"02:19"}]
    var rows := s.restored_speech(old,records)
    check(rows[0].text==s._clips.c4_return_danger[2].text and rows[0].logged,"Interrupted June uses the installed take")
    check(rows[1].text==s._clips.c4_return_danger[3].text and not rows[1].has("logged"),"No credit for unplayed speech")
    check(records.size()==2 and records[1].words==rows[0].text and records[1].at=="02:19","Correct the interrupted transcript in place")
    check(records[0].words=="Former question" and old[0].text=="Former question","Earlier testimony and source save are unchanged")
    var family := s.restored_speech([{"id":"c4_check_lenora_0_0","speaker":"Lenora","text":"Breakfast"}],[])
    check(family.size()==2 and family.back().id=="c4_check_lenora_0_1","Lenora still has time to offer the lift van")
    check(s.restored_speech(family,[])==family,"Lenora makes the offer only once")

func test_grange() -> void:
    s.restore(opening)
    F.route(s,"ident",{"wren":[],"carbon":[]})
    var ring:=s.dump()
    # Lyle can hear the open line. He cannot tell which child is real.
    for choice in ["test","yard"]:
        s.restore(ring)
        F.receive(s)
        F.acts(s,["patch:3:5","dial:4170","order:ident:"+choice,"hangup"])
        F.until(s,s.book.register.at)
        F.receive(s)
        s.act("dial:5036")
        check(s.state.voice=="c4_live_grange" and not s._grange_recording() and not s._solved("ident"),
            "Lyle hears the unfinished comparison without making standby safe "+choice)
        check("02:16" in s.options("call").get("order:register:file",""),
            "the recorder warning does not depend on a correct guess "+choice)
        s.act("order:register:file")
        check(s.state.voice=="c4_wait_register","no instruction to pull a live patch "+choice)
        F.acts(s,["hangup","patch:6:5","dial:5036"])
        check(s.state.voice=="c4_register_now_5036","moving the cable frees the line "+choice)
    s.restore(ring)
    # A prewired Grange skips Maris's explanation of the delayed voice.
    # Drop the red warning before her song and leave the first test unfinished.
    F.acts(s,["red","hangup","patch:3:5","dial:4170","order:ident:test","sample:stockyard","hangup"])
    check("Replay" in s.objective and "4170" in s.objective,"No inference from an interrupted sample")
    F.acts(s,["dial:4170","sample:stockyard","heard:c4_ident_stockyard_0","hangup"])
    check("Compare" in s.objective and "4170" in s.objective and "Replay" not in s.objective,
        "One delivered return points to the comparison after a dropped forecast")
    F.acts(s,["dial:4170","sample:kitchen","heard:c4_ident_kitchen_0","hangup"])
    check("waits" in s.objective and "4170" in s.objective and "kitchen" not in s.objective,
        "The prewired route gives the timing premise without choosing a door")
    check(not s._seen("lead:ident") and not s._solved("ident"),"Neither the dropped song nor a decision is credited")
    reload_run()
    s.act("patch:6:5")
    check("recorder" in s.objective and not s.options("crt").has("sample:kitchen"),
        "Moving the recorder before choosing a door gives a live recovery step")
    s.restore(ring)
    F.receive(s)
    s.act("dial:4170")
    var start:=s.dump()
    var first:=s.options("call")
    check(not first.has("order:ident:ear"),"No secondhand witness when Ora was absent")
    check("kitchen" in first["order:ident:voices"] and "stockyard" in first["order:ident:yard"],"Both doors available before listening")
    s.act("order:ident:song")
    check(not s.state.orders.has("ident") and s.state.voice=="c4_ident_song","Asking about the song makes no selection")
    s.act("order:ident:test")
    check(s.state.voice=="c4_ident_voices" and not s.options("call").has("sample:kitchen"),"Explain the recorder before it is wired")
    F.acts(s,["hangup","patch:3:5","dial:4170","order:ident:test"])
    check(s.state.voice=="c4_ident_test" and not s._solved("ident"),"Same pencil, no automatic choice")
    var test:=s.dump()
    for src in ["kitchen","stockyard"]:
        s.restore(test)
        var other: String="stockyard" if src=="kitchen" else "kitchen"
        var cue:String="c4_ident_"+src+"_0"
        var second:String="c4_ident_"+other+"_0"
        var delay: String="%.2f"%Dialogue.PENCIL[cue]
        var later: String="%.2f"%Dialogue.PENCIL[second]
        check(delay!=later and delay+" s" in s._clips["c4_ident_"+src][0].text,"Delay agrees with sound caption")
        check("sample:"+src in s.options("call"),"Live return from "+src)
        s.act("sample:"+src)
        check(calls.back()==cue and s.listens_for(cue),"Play "+cue)
        check(delay not in s.screen and later not in s.screen,"No result on selection")
        reload_run()
        s.act("heard:"+cue)
        check(delay in s.screen and later not in s.screen,"Only delivered time on the log")
        s.act("hangup")
        reload_run()
        check("sample:"+other in s.options("crt"),"Replay other return at the terminal")
        s.act("sample:"+other)
        check(calls.back()==second,"Other recorded line")
        s.act("heard:"+second)
        var copy:=s.history.duplicate()
        F.acts(s,["sample:"+src,"heard:"+cue])
        check(copy==s.history and delay in s.screen and later in s.screen,"Compare both without duplicates")
        check(not s._solved("ident") and s.screen.split("\n").size()<=9,"Recorder alone cannot identify her")
        F.acts(s,["dial:4170","order:ident:yard"])
        check(not s._solved("ident") and s.state.voice=="c4_ident_wait","Opening the later door leaves the handoff unresolved")
        s.act("order:ident:voices")
        check(s._solved("ident") and s.state.voice=="c4_ident_wait","Kitchen response arrives first")
        s.act("hangup")
        F.until(s,s.book.register.at)
        F.receive(s)
        check(s._grange_recording() and "GRANGE" in s.objective,"Protect Grange on the Exhibit C overlap")
        reload_run()
        var cross:=s.dump()
        s.act("patch:6:5")
        check(not s._solved("ident") and not s.options("crt").has("sample:kitchen"),"TAPE cannot record two sources")
        var blocked:=calls.size()
        s.act("sample:kitchen")
        check(calls.size()==blocked,"No phantom return on an unplugged line")
        s.restore(cross)
        F.until(s,s._deadline("ident"))
        check(s._flag("child_home") and not "sample:"+src in s.options("crt"),"Close live test at 02:16")
        F.acts(s,["inquest","patch:6:5"])
        check(s._solved("register"),"Time left to recover Exhibit C")
    s.restore(start)
    F.acts(s,["order:ident:voices","hangup","patch:3:5"])
    check(s._solved("ident") and not s._seen("order:ident:test"),"Prior knowledge still works")
    s.restore(opening)
    F.route(s,"ident")
    F.respond(s,"ident",["ear"])
    check(s._solved("ident") and s.state.patch[2]!=5,"Ora identifies the repaired ear without occupying the recorder")

func test_hydro() -> void:
    s.restore(opening)
    F.route(s,"return")
    var ring:=s.dump()
    F.acts(s,["red","hangup","dial:4820","order:return:slicker","hangup"])
    check("Replay" in s.objective and "4820" in s.objective,"An unfinished interview keeps the forecast reminder")
    F.acts(s,["dial:4820","order:return:dress","heard:c4_return_dress_0","hangup"])
    check("handover" in s.objective and "Replay" not in s.objective and "blue" not in s.objective,
        "One delivered reply leads to June's original account without revealing the answer")
    F.acts(s,["dial:4820","order:return:slicker","heard:c4_return_slicker_0","hangup"])
    check("handover" in s.objective and s.options("crt").has("june_handover") and not s._seen("lead:return"),
        "Phone evidence works without having heard the red gate order")
    reload_run()
    s.restore(ring)
    F.receive(s)
    var start:=s.dump()
    var at:=s.time
    for first in ["slicker","dress"]:
        s.restore(start)
        var other: String="dress" if first=="slicker" else "slicker"
        s.act("dial:4820")
        var menu:String=str(s.options("call").values())
        check("blue" not in menu and "yellow" not in menu and "Reject" not in menu,"Menu gives away neither answer")
        for code in [first,other]:
            s.act("order:return:"+code)
            var cue:String="c4_return_"+code+"_0"
            check(calls.back()==cue and not s._seen("heard:"+cue),"No evidence from choosing the question")
            s.act("heard:"+cue)
            reload_run()
        check("SLICKER" in s.screen and "BLUE DRESS" in s.screen,"Both later claims on the board")
        F.acts(s,["hangup","june_handover"])
        check("c2_transfer_3" in calls and "june_handover" in s.options("crt"),"June can repeat the original credential")
        s.act("heard:c2_transfer_3")
        var count:=s.history.size()
        F.acts(s,["june_handover","heard:c2_transfer_3"])
        check(s.history.size()==count and "blue dress" in str(s.history),"Wedding detail recorded only once")
        check(not s.state.orders.has("return") and s.time==at and s.state.panel.gate==2,"Interviews neither touch the selector nor jump the clock")
        F.acts(s,["telemetry:0","dial:4820","order:return:yellow","hangup"])
        check(not s._solved("return"),"Caller A cannot verify the order")
        check(F.command(s,"return","deny") and s._solved("return"),"B plus the physical hold")
        F.until(s,s._deadline("return"))
        check(s._flag("latch_held"),"Dean clear")
    s.restore(start)
    check(F.command(s,"return","brake") and s._solved("return"),"Local brake remains a separate timed intervention")

func test_book() -> void:
    s.restore(opening)
    # DAM carries the warning so neither of the last two cords is occupied.
    F.route(s,"warning")
    F.respond(s,"warning",["patch:1:3","on","patch:5:5","patch:6:6"])
    F.until(s,s.book.last.at)
    var prepared:=s.dump()
    check(s.state.records.last=="c6_last_safe","Pre-positioned county route")
    calls.clear()
    F.until(s,s.FINISH)
    check(s.ending_id=="long_book" and s.state.casualties==0 and not s.state.read.has("last"),"Prepared absence protects the valley")
    check("c6_end_unattended_1" in calls and "second witness" in s.ending,"Ruth hears no reply")
    s.finish_take("c6_last_safe_2")
    check(s.Relief.attendance(s)=="unattended","Finishing a caption after the stamp cannot change the empty cradle")
    var unattended:String=s.ending
    s.restore(prepared)
    s.act("red")
    s.act("hangup")
    s.act("ruth_readback")
    check(s.ending=="" and not s._seen("ruth:readback"),"No premature readback")
    F.until(s,s._deadline("warning"))
    check(not s.options("crt").has("ruth_readback"),"A pickup is not a completed comparison")
    s.act("replay:last")
    s.finish_take("c6_last_safe_2")
    check("ruth_readback" in s.options("crt") and "advance" in s.options("crt"),"Listen, then choose to answer or file")
    reload_run()
    var heard:=s.dump()
    calls.clear()
    s.act("advance")
    check(s.ending_id=="long_book" and s.ending!=unattended and calls==["c6_end_long_book_0"],"A listener may leave the question open")
    s.restore(heard)
    calls.clear()
    s.act("ruth_readback")
    check(s.ending_id=="long_book" and s.time==s.FINISH and "Tomás Ríos" in s.ending,"The name reaches the carbon")
    check(calls==["c6_end_long_book_0","c6_readback_0"],"Ruth asks before the operator speaks")
    check(s.state.casualties==0,"No survival tax for personal participation")
    s.restore(heard)
    s.act("unplug:5")
    s.act("ruth_readback")
    check(s.ending_id=="" and not "ruth_readback" in s.options("crt"),"Stale choice cannot sign a disconnected record")

func test_pikes() -> void:
    for dad in [false,true]:
        for dean in [false,true]:
            s.restore(opening)
            F.route(s,"hush",{"party":F.BEST.party if dad else [],"return":F.BEST["return"] if dean else []})
            F.receive(s)
            check(s._flag("west_safe")==dad and s._flag("latch_held")==dean,"Pike family outcome")
            F.acts(s,["dial:3103","personal:c4_check_lenora"])
            check(s.state.checkins.has("c4_check_lenora"),"Family check-in on Lenora’s own line")
            if not s.state.checkins.has("c4_check_lenora"):
                continue
            var take:String=s.state.voice
            check(not s._flag("pike_van"),"No credit for asking")
            var end:String="%s_%d"%[take,s._clips[take].size()-1]
            if dad and dean:
                F.acts(s,["heard:c4_check_lenora_0_0","hangup"])
                check(not s._flag("pike_van"),"Interrupt the offer at breakfast")
                reload_run()
                var previous:=s.dump()
                s.act("mail:c4_check_lenora")
                check(s.state.voice==take,"Recover the interrupted family call")
                s.act("heard:"+end)
                check(s._flag("pike_van"),"Finishing the recovered offer counts")
                previous.state.checkins.c4_check_lenora.erase("partial")
                s.restore(previous)
                check(not s._flag("pike_van"),"An old single-sentence take has no automatic credit")
                s.act("mail:c4_check_lenora")
            F.acts(s,["heard:"+end,"hangup"])
            check(s._flag("pike_van")== (dad and dean),"Only the offered vehicle can be sent")
            var count:=s.history.size()
            F.acts(s,["mail:c4_check_lenora","heard:"+end])
            check(s.history.size()==count,"No second log for the same vehicle")
            F.route(s,"roll")
            F.receive(s)
            reload_run()
            check(F.command(s,"roll","pikes")== (dad and dean),"Crew and chair lift required")
            if not (dad and dean):
                check(not s.state.orders.has("roll") and F.command(s,"roll","walk"),"Evacuation still possible on foot")
                continue
            check(s._solved("roll") and s.state.orders.roll.eta==s.time+150.,"Dispatch van and Medic 3")
            check(not s._free("medic") and s.state.units.medic.until==s.time+420.,"Medic 3 committed until clear")
            F.until(s,s._deadline("roll"))
            check(s.state.results.roll=="saved" and "Ansel’s van" in str(s.history),"Pike rescue filed at the stamp")

func test_decision_windows() -> void:
    var pairs:=0
    for id in s.book:
        for route in s.book[id].choices:
            if not route.has("depart_with"):
                continue
            pairs+=1
            s.restore(opening)
            F.route(s,id)
            F.receive(s)
            var latest:float=s._deadline(id)-s._required_lead(id,route)
            F.until(s,latest)
            var before:=s.dump()
            for late in [false,true]:
                s.restore(before)
                if late: s.tick(.01)
                var menu:={}
                for choice in s.book[id].choices:
                    if choice.id in [route.id,route.depart_with]:
                        menu.merge(s._offers(choice.via))
                var note:String=" • too late" if late else " • by "+s._clock(latest,true)
                for action in [route.id,route.depart_with]:
                    var code:String="order:"+id+":"+action
                    check(menu.get(code,"").ends_with(note),"Same cutoff for "+code+" at "+s._clock(s.time,true))
                check(F.command(s,id,route.id),"Reach both responses for "+id)
                check(s.state.orders.has(id)!=late,"Shared cutoff enforced for "+id)
                if s.state.orders.has(id):
                    check(s.state.orders[id].eta==s.time and not s._solved(id),"No invented journey for "+id)
    check(pairs==6,"Audit all six paired directions")
