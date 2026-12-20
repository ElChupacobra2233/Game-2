extends SceneTree
## Carry the same real line across each change of duty. Vary the bus,
## county board, first crest and front door independently. All the later
## responders must remain reachable without undoing the original costs.
const Campaign := preload("res://campaign/campaign.gd")
const F := preload("res://tests/campaign_fixture.gd")
var s := Campaign.new()
var blank := s.dump()
var checks := 0
var runs := 0
var errors := 0
var endings := {}
var lines := []
var path := ""

func verify(ok:bool, message:String) -> void:
    checks+=1
    if not ok:
        errors+=1
        if errors<30:
            printerr(path," ",s._clock(s.time,true)," ",message)

func reload_point(label:String) -> void:
    var point:=s.dump()
    var desk:=[s.town,s.objective,s.ringing,s.options("crt"),s.options("call")]
    s.restore(bytes_to_var(var_to_bytes(point)))
    verify(point==s.dump(),label+" shift restored")
    verify(desk==[s.town,s.objective,s.ringing,s.options("crt"),s.options("call")],label+" desk restored")

func hold_across(chapter:int, line:String, next_alarm:String) -> void:
    var change:float=Campaign.TRANSITIONS[chapter-1]
    F.until(s,change-.125)
    s.act(line)
    var number:String=s.state.contact
    verify(number!="","connected "+line)
    reload_point("before transfer")
    F.until(s,change)
    verify(s.chapter==chapter and s.state.contact==number,"line retained")
    reload_point("after transfer")
    F.until(s,s.book[next_alarm].at)
    verify(s.ringing==("" if number=="red" else "red"),"fresh alarm")
    verify(not s.state.read.has(next_alarm),"no stray answer")
    s.act("hangup")
    verify(s.ringing=="red","alert remains available")

func confirm_alarm(door:String) -> void:
    hold_across(5,"red" if door in ["open","readback"] else "dial:0009","self")
    F.receive(s)
    s.tick(3.)
    verify(s.options("door").has("hold"),"knock")
    if door!="silent":
        F.acts(s,["door",door])
        verify(s.state.door_reply==door,"bolt decision")
    F.respond(s,"lights",["off","patch:5:6"] if door=="open" else ["off"])
    verify(s._solved("lights"),"Pat's wiring")
    F.until(s,s._deadline("self"))
    verify(s._flag("door_held")==(door in ["readback","hold"]),"door result")
    reload_point("post decision")
    # Tune in after the visitor in every state, including no answer.
    # An old exchange photo isn't evidence of what our hands are doing now.
    var before:=s.dump()
    lines.clear()
    F.acts(s,["radio:150.9","operator","operator","operator","operator"])
    verify("operator_steps_0" not in lines and "operator_photo_0" not in lines,"no repeated approach or stale photo")
    s.restore(before)

func final_rescues(cal:bool, dry_ridge:bool) -> void:
    F.until(s,s.book.rescue.at)
    F.receive(s)
    var available:=dry_ridge and cal
    lines.clear()
    verify(F.command(s,"rescue","bus")==available,"reach packing via Ridge")
    verify(("c5_rescue_now_2174_0" in lines)==available,"no false crossing")
    if not available: s.act("patch:2:1")
    verify(s._solved("rescue"),"reach crew")
    F.respond(s,"hush",["patch:6:6"])
    F.until(s,s._deadline("rescue")+40.)
    verify(s.state.messages.c5_sign.scene==("c5_sign_0" if cal else "c5_sign_1"),"right person calls back")
    F.respond(s,"copy",["patch:5:5"])
    hold_across(6,"dial:2174" if cal else "red","slope")
    verify(s._flag("dispatch_proof"),"proof retained")
    F.respond(s,"slope",["telemetry:3"])
    F.until(s,s.book.roll.at)
    F.receive(s)
    lines.clear()
    verify(F.command(s,"roll","bus")==cal,"Cal on the high shoulder")
    verify(("c6_roll_now_2174_0" in lines)==cal,"no live answer from a lost Cal")
    if not cal: s.act("patch:3:2")
    verify(s._solved("roll"),"last shelter")

func handover(method:String, losses:int, door:String) -> void:
    F.respond(s,"warning",["patch:6:3"] if method=="old" else ["carrier"])
    verify(s._solved("warning"),"warning circuit")
    F.respond(s,"last",[])
    F.until(s,s._deadline("warning"))
    var expected:="chorus"
    if method=="tape":
        F.acts(s,["patch:6:5","patch:5:6"])
        expected="staffed"
    if method=="desk":
        F.acts(s,["patch:6:6","patch:5:5","breaker"])
        expected="long_book" if losses<=2 and door in ["hold","readback"] else "county_line"
    reload_point("after warning")
    F.until(s,Campaign.FINISH)
    verify(s.ending_id==expected,"expected "+expected+" actual "+s.ending_id)
    verify(s.state.casualties==losses,"losses changed from "+str(losses)+" to "+str(s.state.casualties))
    for id in s.state.results:
        if id!="self": verify(s.state.results[id]=="saved",id+" missed")
    endings[s.ending_id]=endings.get(s.ending_id,0)+1
    runs+=1

func night(bus:String, board:String) -> void:
    s.restore(blank)
    F.opening(s,bus,"crew",board)
    path=bus+"/"+board
    var start:=s.dump()
    var cal:=bus!="none"
    verify(s._flag("bus_saved")==cal,"Cal at first transfer")
    verify(s.state.rolled_over==(board=="blackout"),"0009 routing")
    verify(s.state.original_board==("0009" if board=="blackout" else "Bellwether"),"valley board")
    var losses:int=s.state.casualties
    for gate in [1,2]:
        path=bus+"/"+board+"/"+str(gate)
        s.restore(start)
        var actions:={"release":["telemetry:"+str(gate)],"return":["deny","telemetry:0"]}
        for id in s.book:
            if id=="self": break
            if id=="tower": hold_across(3,"red","tower")
            if id=="badge": hold_across(4,"dial:0009","badge")
            F.respond(s,id,actions.get(id,F.BEST[id]))
            verify(s._solved(id),"resolve "+id)
        var before:=s.dump()
        F.until(s,s.book.self.at-120.)
        lines.clear()
        F.acts(s,["radio:150.9","operator","operator","operator","operator"])
        verify(lines.count("operator_steps_0")==1,"arrival belongs to the fifth chapter")
        for door in ["readback","hold","open","silent"]:
            path=bus+"/"+board+"/"+str(gate)+"/"+door
            s.restore(before)
            confirm_alarm(door)
            final_rescues(cal,gate!=1)
            var last:=s.dump()
            for method in ["desk","old","tape"]:
                s.restore(last)
                handover(method,losses,door)

func _initialize() -> void:
    s.line.connect(func(id,_who,_txt): lines.append(id))
    for bus in ["call","patrol","none"]:
        for board in ["patrol","blackout","none"]:
            night(bus,board)
    print("Overnight handovers • %d runs • %d checks • %d failures • "%[runs,checks,errors],endings)
    quit(int(errors>0))
