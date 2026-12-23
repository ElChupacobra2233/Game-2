extends SceneTree
const Campaign = preload("res://campaign/campaign.gd")
const F = preload("res://tests/campaign_fixture.gd")
var checks := 0
var failures := 0
var endings := {}
var paths := 0
var snapshots := {}
var s
var init_save: Dictionary
var emitted := []

func verify(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        if failures < 25:
            printerr("FAIL ",s.time," ",label)

func _initialize() -> void:
    s = Campaign.new()
    init_save = s.dump()
    s.line.connect(func(id,_speaker,_caption): emitted.append(id))
    _baseline()
    _snapshots()
    _overlap()
    _overlap_forecasts()
    _gate_confirmation()
    _alternate_goals()
    _grange_tape()
    _verified_replies()
    _late_transfer()
    _shelter_camera()
    _spur_camera()
    _vehicle_camera()
    _hardware()
    _river()
    _mail()
    _packing_news()
    _quiet_hours()
    _quiet_dials()
    _old_access()
    _road_advice()
    _personal()
    _lyle_aftermath()
    _working_lines()
    _passenger()
    _after_hush()
    _suggestions()
    _followups()
    _keepsakes()
    _cassette()
    _doors()
    _opening_matrix()
    _final_matrix()
    _last_warning()
    _live_cords()
    _standby()
    _report_route()
    print("Campaign tests • %d paths • %d checks • %d failures" % [paths,checks,failures])
    print("Observed ",endings)
    quit(int(failures > 0))

func _record() -> void:
    paths += 1
    endings[s.ending_id] = endings.get(s.ending_id,0)+1
    verify(s.state.records.size() == 29,"one transmission per incident")
    verify(s.state.results.size() == 26,"all campaign decisions committed")
    verify(s.state.active.is_empty(),"no late unresolved calls")
    verify(s.time == Campaign.FINISH and s.ending != "","no progression lock")
    verify(s.options("crt").is_empty() and s.options("call").is_empty(),"completed shift locked")
    s.tick(10000)
    verify(s.time == Campaign.FINISH,"clock stops")

func _baseline() -> void:
    F.opening(s)
    for id in s.book:
        F.until(s,s.book[id].at)
        snapshots[id] = s.dump()
        verify(s.ringing == "red",id+" ring")
        F.respond(s,id,F.BEST[id])
        verify(s._solved(id),id+" solvable")
    F.until(s,Campaign.FINISH)
    _record()
    verify(s.ending_id == "long_book","canonical ending")
    verify(s.state.casualties == 0,"no compulsory deaths")
    verify(s._evidence()==5,"all evidence available")
    var completed: Dictionary = s.dump()
    F.acts(s,["red","breaker","unplug:6","telemetry:0","open"])
    verify(s.dump()==completed,"no post-credit changes")
    s.restore(init_save)
    s.tick(15000.0)
    _record()
    var idle: Dictionary = s.dump()
    verify(s.ending_id=="low_count","missed calls can end the night")
    s.restore(init_save)
    while s.time < Campaign.FINISH:
        s.tick(1.375)
    _record()
    verify(s.dump()==idle,"granular clock and huge step agree")

func _same(label: String) -> void:
    var saved: Dictionary = bytes_to_var(var_to_bytes(s.dump()))
    var metadata := [s.chapter,s.screen,s.objective,s.town,s.ringing,s.incoming_number,s.horror,s.ending]
    var menu := {}
    for context in ["call","radio:155.7","radio:154.3","radio:150.9","door","crt","patch","telemetry","camera"]:
        menu[context] = s.options(context)
    s.restore(saved)
    verify(saved==s.dump(),label+" round trip")
    verify([s.chapter,s.screen,s.objective,s.town,s.ringing,s.incoming_number,s.horror,s.ending]==metadata,label+" instruments match")
    for context in menu:
        verify(s.options(context)==menu[context],label+" choices "+context)
    saved.state.patch[0]=999
    verify(s.state.patch[0]!=999,label+" detached save")

func _snapshots() -> void:
    for id in snapshots:
        s.restore(snapshots[id])
        _same(id+" incoming")
        s.act("red")
        s.tick(0.6875)
        _same(id+" off hook")
        s.act("hangup")
        var n: int = s.state.records.size()
        s.tick(0.008)
        verify(s.state.records.size()==n,id+" no duplicate after restore")
        for number in ["6550","3103","0009"]:
            s.act("dial:"+number)
            _same(id+" active "+number)
            s.act("hangup")

func _overlap() -> void:
    s.restore(snapshots.spur)
    F.receive(s)
    F.until(s,3300)
    F.receive(s)
    s.act("telemetry:2")
    verify(not s._solved("release"),"mill unsafe until spur clear")
    var before: int = s.state.changed
    F.command(s,"spur","drag")
    verify(s._solved("release") and s.state.changed==before+2,"one command revises both times")
    F.until(s,3410)
    verify(s.state.results.spur=="saved","earlier timestamp committed")
    F.acts(s,["telemetry:0","telemetry:2","telemetry:0"])
    verify(s.state.records.spur=="c2_spur_safe","history irrevocable")
    verify(s.state.originals.release.size()==2,"repeated selector has two distinct versions")
    s.act("earlier:release:1")
    verify(s.state.voice=="c2_release_safe","old take replay")
    F.until(s,3840)
    verify(s.state.results.release=="lost","incorrect final selector has consequences")
    s.restore(snapshots.grange)
    F.receive(s)
    F.command(s,"grange","crew")
    verify(not s.state.orders.has("grange"),"crew remains at Pine Rest until released")
    F.until(s,2580)
    F.command(s,"grange","crew")
    verify(not s.town.available.fire,"crew busy after departure")
    F.until(s,2870)
    F.receive(s)
    F.command(s,"spur","patrol")
    verify(not s.town.available.police and not s.town.available.fire,"simultaneous assignments")
    _same("two moving vehicles")
    F.until(s,3180.0)
    verify(s.town.available.fire and not s.town.available.police,"units released independently")

func _overlap_forecasts() -> void:
    s.restore(snapshots.camp)
    var dry:String=s.state.records.camp
    verify(dry=="c2_camp_danger","dry Fir Bend before stamp")
    s.act("telemetry:3")
    verify(s.state.records.camp=="c2_camp_south" and not s._flag("camp_wet"),"SOUTH reaches tape before road closes")
    s.act("telemetry:1")
    verify(s.state.records.camp==dry,"Fir Bend forecast can return to original")
    verify(not s.latest_forecast().changed and "PLAY" in s.options("crt")["replay:camp"],
        "the restored original agrees on both displays")
    verify("earlier:camp:1" in s.options("crt") and "REVISED" not in s.options("crt")["replay:camp"],
        "the other version remains available as a copy")
    s.act("telemetry:3")
    _same("reversible south flood")
    var count:int=s.state.changed
    F.until(s,s._deadline("release"))
    verify(s.state.records.camp=="c2_camp_south" and s.state.changed==count and s._flag("camp_wet"),"crest confirms forecast exactly once")
    verify(s.state.originals.camp.size()==2,"no duplicate south variant")
    s.restore(snapshots.last)
    var ordinary:String=s.state.records.last
    s.act("patch:6:3")
    verify(s.state.records.last=="c6_last_shared" and not s._flag("old_carrier"),"outgoing warning reaches the last call immediately")
    s.act("patch:1:3")
    verify(s.state.records.last==ordinary,"withdrawal changes the last call too")
    s.act("patch:6:3")
    count=s.state.changed
    _same("pending old board warning")
    F.until(s,s._deadline("warning"))
    verify(s._flag("old_carrier") and s.state.changed==count,"stamp keeps the same prediction")
    s.act("unplug:6")
    verify(s.state.records.last=="c6_last_shared" and s.state.originals.last.size()==2,"later rewiring cannot undo the warning")

func _gate_confirmation() -> void:
    s.restore(snapshots["return"])
    F.receive(s)
    verify(s.state.panel.gate==2,"MILL left active after first crest")
    emitted.clear()
    verify(F.command(s,"return","deny"),"can reject false order")
    verify(s.state.panel.gate==2 and not s._solved("return"),"denial cannot move selector")
    verify("HOLD" in s.objective and "02:27:30" in s.objective,"instruct manual hold with stamp")
    verify("c4_return_deny_0" not in emitted,"June does not claim gates shut")
    _same("awaiting manual transfer")
    var pending: Dictionary = s.dump()
    F.until(s,s._deadline("return"))
    verify(not s._flag("latch_held") and s.state.people["Dean Pike"]=="lost","denial alone does not save Dean")
    s.restore(pending)
    F.acts(s,["telemetry:0","telemetry:0"])
    verify(emitted.count("c4_return_deny_0")==1 and s._solved("return"),"June confirms physical HOLD once")
    s.act("telemetry:1")
    verify(not s._solved("return") and "HOLD" in s.objective,"danger if slide moved again")
    s.act("telemetry:0")
    verify(emitted.count("c4_return_deny_0")==1,"no duplicate acknowledgement")
    F.until(s,s._deadline("return"))
    verify(s._flag("latch_held"),"denied and transferred")
    s.restore(snapshots["return"])
    emitted.clear()
    F.respond(s,"return",["telemetry:0","deny"])
    verify(s._solved("return") and emitted.count("c4_return_deny_0")==1,"existing HOLD confirmed immediately")
    s.restore(pending)
    emitted.clear()
    F.command(s,"return","brake")
    F.command(s,"return","off")
    verify("breaker" in s.objective and not s._solved("return"),"local brake needs power")
    F.acts(s,["telemetry:0","breaker"])
    verify(s._solved("return") and "c4_return_deny_0" not in emitted,"superseded denial stays silent")

func _verified_replies() -> void:
    for proof in ["read","tape"]:
        for ready in [false,true]:
            s.restore(snapshots.badge)
            F.receive(s)
            var prepare := ["dial:0037","hangup"] if proof=="read" else ["patch:5:5"]
            if ready:
                F.acts(s,prepare)
            _same("setup "+proof+" "+str(ready))
            emitted.clear()
            verify(F.command(s,"badge",proof),"patrol authentication "+proof)
            var expected:String="c4_badge_confirm" if ready else "c4_badge_"+proof
            verify(s._solved("badge")==ready and emitted==[expected+"_0"],"no repeated hardware instruction "+proof)
            if not ready:
                F.acts(s,prepare)
            verify(s._solved("badge"),"Quinn protected independently of action order")
            if proof=="tape":
                s.act("unplug:5")
                verify(not s._solved("badge") and "tone" in s.objective,"lost wire still requires a recording")
    s.restore(snapshots.register)
    F.receive(s)
    verify(s._flag("carbon_tape") and s._flag("code"),"test and tape preserved")
    verify(F.command(s,"register","witness") and s._solved("register") and s.state.voice=="c4_register_signed",
        "Lyle signs the verified copy without requesting the test again")

func _grange_tape() -> void:
    for witness in [false,true]:
        s.restore(snapshots.wren)
        F.route(s,"ident",{"wren":[],"carbon":F.BEST.carbon if witness else [],"badge":["patch:5:5","tape"]})
        F.respond(s,"ident",["voices","patch:3:5"])
        F.until(s,s.book.register.at)
        var incoming:Dictionary=s.dump()
        s.act("red")
        verify("02:16" in s.objective and "02:22:40" in s.objective and "Lyle" not in s.objective,"both stamps before Ruth speaks")
        s.act("hangup")
        verify("Replay" in s.objective and "5036" in s.objective and "GRANGE" in s.objective,"missed register while recording")
        F.acts(s,["replay:register","heard:c4_register_danger_1"])
        verify("Replay" not in s.objective and "02:16" in s.objective,"recovered clue preserves first assignment")
        s.restore(incoming)
        F.receive(s)
        verify(s._flag("carbon_tape")==witness and not s._flag("code"),"prior evidence on file")
        verify("02:16:00" in s.objective and "GRANGE > TAPE" in s.screen,"first recording still running")
        s.act("dial:5036")
        verify(s.state.voice=="c4_live_grange" and "02:16:00" in s.options("call")["order:register:file"],"Lyle waits for Maris")
        verify(s.options("call").has("order:register:witness")==witness,"only a real sworn tape can be witnessed")
        s.act("order:register:file")
        verify(s.state.voice=="c4_wait_register","no instruction to cut the Grange early")
        s.act("order:register:witness")
        verify(s.state.orders.has("register")==witness,"no false oath")
        if witness:
            verify("first time" in s.objective,"witness still needs a test")
        F.acts(s,["hangup","dial:0037","hangup","inquest"])
        verify(s._solved("ident") and s._solved("register")==witness,"witness can stand in for the occupied tape")
        verify("02:16:00" in s.options("crt").get("advance",""),"standby can hold the recording")
        _same("Wren and the register")
        var safe:Dictionary=s.dump()
        s.act("patch:6:5")
        verify(s._solved("register") and not s._solved("ident"),"the player may knowingly take the recorder")
        verify("recorder" in s.objective and "advance" not in s.options("crt"),"missing Grange recording receives priority")
        var risk:Dictionary=s.dump()
        F.until(s,s._deadline("ident"))
        verify(not s._flag("wren_found") and s.state.people["Wren Snow"]=="unconfirmed","lost handoff has a cost")
        s.restore(risk)
        F.until(s,s._deadline("ident")-.125)
        s.act("patch:3:5")
        verify(s._solved("ident") and s._solved("register")==witness,"last-second recovery")
        s.restore(safe)
        s.act("advance")
        verify(s.time==s._deadline("ident") and s._flag("wren_found"),"standby stops with mother and child")
        verify("GRANGE > TAPE" not in s.screen and not s._grange_recording(),"recorder now free")
        if not witness:
            verify("advance" not in s.options("crt") and "old pair" in s.objective,"the second assignment remains")
            s.act("dial:5036")
            verify(s.state.voice=="c4_register_now_5036","ordinary greeting returns")
            s.act("order:register:file")
            verify(s.state.voice=="c4_register_file","ordinary instructions return")
            F.acts(s,["hangup","patch:6:5"])
        F.until(s,s._deadline("register"))
        verify(s._flag("names_saved") and s._flag("wren_found"),"both records survive")
    s.restore(snapshots.ident)
    F.respond(s,"ident",["ear"])
    F.acts(s,["patch:3:5"])
    F.until(s,s.book.register.at)
    F.receive(s)
    s.act("dial:5036")
    verify(not s._grange_recording() and s.state.voice=="c4_register_now_5036","the repaired ear leaves the tape free")
    F.acts(s,["hangup","inquest","patch:6:5"])
    verify(s._solved("ident") and s._solved("register"),"independent witness frees both cords")

func _alternate_goals() -> void:
    s.restore(init_save)
    F.opening(s)
    F.route(s,"ident",{"wren":[]})
    F.receive(s)
    verify(s.state.people["Wren Snow"]=="unconfirmed","missing does not stand for dead")
    verify("voices" in s.objective and "bag" not in s.objective,"no unavailable bag goal")
    verify(not F.command(s,"ident","ear"),"no identification on Ora’s word without a witness")
    F.command(s,"ident","voices")
    s.act("patch:3:5")
    verify(s._solved("ident"),"voice recovery still works")
    F.until(s,s._deadline("ident"))
    verify(s._flag("child_home") and s.state.people["Wren Snow"]=="saved","later reunion")
    for obstruction in ["river","north","overflow"]:
        s.restore(init_save)
        F.opening(s,"none" if obstruction=="river" else "call")
        var gate: String = {"river":"telemetry:2","north":"telemetry:1","overflow":"telemetry:0"}[obstruction]
        F.route(s,"sign",{"release":[gate]})
        F.receive(s)
        verify(F.command(s,"sign","engine")==(obstruction=="river"),"engine respects Ridge closure")
        s.act("patch:4:2")
        verify(s._solved("sign"),"direct phone line still works")
        F.route(s,"rescue")
        F.receive(s)
        verify("Ira" in s.objective and "bus" not in s.objective,"viable road crew hint • "+obstruction)
        emitted.clear()
        verify(not F.command(s,"rescue","bus"),"blocked bus cannot be dispatched")
        verify("c5_rescue_now_2174_0" not in emitted,"no impossible offer from Cal")
        verify(F.command(s,"rescue","spur"),"Ira answers about wall phone")
        _same("west bank fallback")
        var west: Dictionary = s.dump()
        verify(F.command(s,"rescue","deputy") and s._solved("rescue"),"Quinn stays on west bank")
        s.restore(west)
        s.act("patch:2:1")
        F.until(s,s._deadline("rescue"))
        verify(s._flag("county_saved"),"direct sheriff connection")

func _late_transfer() -> void:
    for power_cut in [false,true]:
        s.restore(init_save)
        F.until(s,2300.125)
        F.receive(s)
        F.acts(s,["radio:154.3","relay_guide","photo","approach:meter","radio:154.3","relay_fire"])
        verify(s.state.relay_eta==2780.125,"late exchange unit dispatched")
        if power_cut:
            s.act("breaker")
        F.until(s,2430.0)
        verify(s.state.flags.tess_alive==power_cut,"Tess depends on isolation at transfer")
        verify(s.state.units.fire.until==3000.125,"late assignment retained")
        verify(s.town.responders["Fire 2"]=="To EXCHANGE","engine moving after midnight handover")
        _same("late exchange crew")
        F.until(s,2550.0)
        F.receive(s)
        F.command(s,"grange","crew")
        verify(not s.state.orders.has("grange"),"no duplicate assignment after transfer")
        F.command(s,"grange","yard")
        verify(s._solved("grange"),"emergency remains solvable without the engine")
        F.until(s,2780.125)
        verify(s.town.responders["Fire 2"]=="EXCHANGE" and s._seen("late_unit"),"late unit arrived")
        verify(s.state.flags.tess_alive==power_cut,"late arrival cannot rewrite the handover")
        _same("late arrival")
        F.until(s,3000.125)
        verify(s.town.available.fire,"unit free after on-scene time")

func _shelter_camera() -> void:
    s.restore(snapshots.grange)
    F.receive(s)
    verify(s.state.flags.grange_waiting and "Two figures" in s.camera_caption(3),"Cecil and companion at the window")
    s.tick(0.625)
    F.command(s,"grange","yard")
    F.until(s,s.state.orders.grange.eta-0.001)
    verify("Two figures" in s.camera_caption(3) and "Bus 7" in s.camera_caption(3),"bus arrives before the wheelchair leaves")
    F.until(s,s.state.orders.grange.eta)
    verify(not s.state.flags.grange_waiting and "Two figures" not in s.camera_caption(3),"window clears at fractional launch time")
    verify(s.town.civilians.Cecil=="Fairground","wheelchair reached the stock pens")
    _same("empty downstairs window")
    s.restore(snapshots.grange)
    F.until(s,s._deadline("grange"))
    verify(not s.state.flags.grange_waiting and "Smoke" in s.camera_caption(3) and "Empty chair" in s.camera_caption(3),"empty chair replaces the waiting figures after fire")

func _spur_camera() -> void:
    for route in ["drag","patrol"]:
        s.restore(snapshots.spur)
        F.receive(s)
        s.tick(0.375)
        F.command(s,"spur",route)
        verify(s._solved("spur") and s.state.flags.train,"red forecast precedes physical change")
        F.until(s,s.state.orders.spur.eta-0.001)
        verify(not s.state.flags.spur_clear and "truck" in s.camera_caption(1),"truck waits for ETA")
        F.until(s,s.state.orders.spur.eta)
        verify(s.state.flags.spur_clear and "Green" in s.camera_caption(1),"crew clears at physical ETA")
        _same("points at "+route+" ETA")
    s.restore(snapshots.spur)
    F.receive(s)
    s.act("patch:2:1")
    verify(s.state.flags.spur_clear,"direct patch clears the signal")
    s.act("unplug:2")
    verify(s.state.flags.train,"signal returns after disconnect")
    F.until(s,3300)
    for n in [2,1,2,0,3,2]:
        s.act("telemetry:"+str(n))
        verify(s.state.flags.spur_wet==(n==2),"Mill transfer affects SPUR waterline")
        verify(("Road flooded" in s.camera_caption(1))==(s.town.roads.Spur=="flooded"),"camera agrees with unit status")
    F.until(s,3840)
    verify(s.state.flags.spur_wet and "Cars across" in s.camera_caption(1),"failed first release swamps freight wreck")

func _vehicle_camera() -> void:
    s.restore(snapshots.grange)
    F.until(s,2507.999)
    verify(s.state.traffic.is_empty(),"outside the frame")
    F.until(s,2508)
    verify(s.state.traffic.grange==-1.0 and "Bus 7 arriving." in s.camera_caption(3),"first sight of Bus 7")
    s.tick(.25)
    verify(is_equal_approx(s.state.traffic.grange,-11.75/12.),"subsecond transport phase")
    F.until(s,2520)
    verify(s.state.traffic.grange==0. and "Bus 7 outside." in s.camera_caption(3),"initial check-in")
    s.restore(snapshots.rescue)
    F.receive(s)
    verify(s.state.flags.bus_at_grange and "Bus 7" in s.camera_caption(3),"bus outside shelter before pickup")
    s.tick(.375)
    F.command(s,"rescue","bus")
    var arrival:float=s.state.orders.rescue.eta
    var home:float=arrival+Campaign.BOARDING+300.
    var enroute:Dictionary=s.dump()
    verify(s.town.vehicles["Bus 7"]=="To packing" and not s.state.flags.bus_at_grange,"bus leaves Grange for county crew")
    verify(s.town.civilians.children=="Pine Rest" and s.town.civilians.Cal=="To packing","children stay checked in")
    s.tick(3.25)
    verify(is_equal_approx(s.state.traffic.grange,3.25/12.) and "Bus 7 leaving." in s.camera_caption(3),"rescue departure")
    s.tick(9.0)
    verify(s.state.traffic.is_empty(),"outside camera coverage")
    F.until(s,arrival-6.)
    verify(s.state.traffic.spur==-.5 and "Bus 7 arriving." in s.camera_caption(1),"pickup approach")
    _same("midway through service lane")
    F.until(s,arrival)
    verify(s.state.traffic.spur==0. and "Bus 7 outside." in s.camera_caption(1),"crew loading")
    verify(s.town.civilians.Cal=="Packing road","rescue arrival")
    F.until(s,arrival+Campaign.BOARDING)
    verify(s.town.civilians.Cal=="To Grange" and "Bus 7 leaving." in s.camera_caption(1),"rescue loading time")
    _same("county crew aboard")
    F.until(s,home-.001)
    verify("Bus 7 arriving." in s.camera_caption(3) and not s.state.flags.bus_at_grange,"no early return")
    F.until(s,home)
    verify("Bus 7 outside." in s.camera_caption(3) and s.state.flags.bus_at_grange,"camera follows fractional return")
    var again:Dictionary=s.dump()
    s.restore(enroute)
    F.until(s,home)
    verify(s.dump()==again,"uninterrupted ride through next emergency")
    # At the earliest departure Cal is still driving when he calls.
    # At the latest he is still loading the crew. The boy stayed behind.
    for delay in [0.,240.]:
        s.restore(snapshots.rescue)
        F.receive(s)
        s.tick(delay)
        F.command(s,"rescue","bus")
        F.respond(s,"hush",["patch:6:6"])
        F.until(s,s._deadline("rescue")+40.)
        var back:float=s._bus_return(s.state.orders.rescue)
        var where: String = "To Grange" if delay==0. else "Packing road"
        verify(s.town.civilians.Cal==where and s.town.civilians.children=="Pine Rest","the boy is not on this run")
        verify(s.time<back and not s.state.flags.bus_at_grange,"the rabbit call precedes even the earliest return")
        verify(s.ringing=="beige" and s.incoming_number=="2174","Cal calls from Bus 7")
        emitted.clear()
        F.receive(s)
        verify(emitted==["c5_sign_0_0","c5_sign_0_1"],"Cal keeps the rabbit promise")
        var account:String=s._clips[s.state.messages.c5_sign.scene][0].text
        verify("asked what your name was" in account and "kid here" not in account,"Cal recalls an earlier conversation")
        F.until(s,back)
        verify(s.state.flags.bus_at_grange and s.town.civilians.Cal=="Grange","Cal arrives with the road crew")
    s.restore(snapshots.roll)
    F.receive(s)
    s.tick(.625)
    F.command(s,"roll","bus")
    verify(s.town.civilians.Cal=="To highway" and not s.state.flags.bus_at_grange and "leaving" in s.camera_caption(3),"last run")
    F.until(s,s.state.orders.roll.eta)
    verify(s.town.civilians.Cal=="Mountain Hwy" and s.town.civilians.children=="Pine Rest" and s.state.traffic.is_empty(),"last group reached highway")
    s.restore(snapshots.roll)
    F.respond(s,"roll",["walk"])
    F.until(s,s._deadline("roll")+9.)
    verify(s.state.traffic.grange==.75,"Cal follows the last walkers")
    s.restore(snapshots.booth)
    F.receive(s)
    F.command(s,"booth","sleeve")
    F.until(s,s.state.orders.booth.eta-.01)
    verify(s.town.civilians.Mari=="West lot","Mari still at the phone")
    F.until(s,s.state.orders.booth.eta)
    verify(s.town.civilians.Mari=="West shoulder","Mari off the wet ground")
    F.until(s,s._deadline("booth"))
    verify(s.town.civilians.Mari=="West Bench","Mari gets home")
    s.restore(init_save)
    F.opening(s,"call","clinic","crew")
    F.respond(s,"grange",["yard"])
    F.until(s,s.state.orders.grange.eta)
    verify(s.town.civilians.children=="Fairground","clinic patients took the rooms")
    s.restore(init_save)
    F.opening(s,"none")
    F.until(s,Campaign.BUS_UNLOAD)
    verify(not s.state.flags.bus_at_grange and s.town.civilians.children=="river","lost bus never appears at Grange")

func _hardware() -> void:
    s.restore(init_save)
    F.acts(s,["patch:2:3","telemetry:2"])
    verify(s.state.patch==[0,0,0,0,0,0] and s.state.panel.gate==0,"transfer lock")
    s.restore(snapshots.tower)
    verify(s.camera_caption(4).contains("Lower AUX lamp lit"),"ordinary tower clue")
    F.acts(s,["patch:5:3","patch:6:3"])
    verify(s.state.patch[4]==0 and s.state.patch[5]==3,"one output per lead")
    verify(not s._solved("tower"),"repatch changes forecast")
    var board: Array = s.state.patch.duplicate()
    F.acts(s,["patch:6:0","patch:9:4","patch:2:7","patch:4:abc","patch:5","unplug:9","telemetry:9"])
    verify(s.state.patch==board and s.state.panel.gate==2,"invalid instrument input rejected")
    s.restore(init_save)
    F.opening(s,"call","crew","blackout")
    F.until(s,4635.0)
    verify(s.camera_caption(4).contains("Lower AUX lamp dark"),"rolled-over tower clue")
    F.acts(s,["patch:1:3","breaker"])
    verify(s._solved("tower"),"dark pair uses dam")
    s.restore(snapshots.warning)
    F.receive(s)
    s.act("patch:1:3")
    F.until(s,12960)
    F.receive(s)
    verify("advance" in s.options("crt"),"wait through warning")
    s.act("advance")
    verify(s.time==13125 and s.state.flags.warning_sent,"standby stops before last decision")
    _same("warning committed")

func _river() -> void:
    s.restore(init_save)
    var previous := 0.0
    for at in [0,960,2430,4635,9675,11775,Campaign.LAST_CREST]:
        F.until(s,at)
        verify(s.state.water>previous,"river rises until the final crest")
        previous=s.state.water
    verify(is_equal_approx(s.state.water,7.86),"peak gauge")
    for at in [12585,12960,13125,Campaign.FINISH]:
        F.until(s,at)
        verify(s.state.water<previous,"falling water after the final crest")
        previous=s.state.water
    verify(is_equal_approx(s.state.water,7.06),"final gauge")

func _mail() -> void:
    s.restore(snapshots.release)
    F.respond(s,"release",F.BEST.release)
    F.until(s,3510.)
    verify(not s.state.messages.has("c2_record"),"Let the spur report settle")
    var before:Dictionary=s.dump()
    F.until(s,3570.)
    verify(s.ringing=="beige" and s.incoming_number=="6550","Ira in the interval before Fir Bend")
    verify(s.state.incoming.until-s.time==70.,"Preserve the full answer window")
    # A save between the two mail times can already contain this call.
    var legacy:Dictionary=s._callbacks[3570.].duplicate(true)
    legacy.at=3510.
    legacy.until=3580.
    for progress in ["missed","interrupted","heard"]:
        s.restore(before)
        s._return_call(legacy)
        s.tick(1.)
        if progress=="heard": F.receive(s)
        if progress=="interrupted": F.acts(s,["beige","hangup"])
        var saved:Dictionary=s.dump()
        var count:int=s.history.size()
        s.restore(saved)
        F.until(s,3570.)
        verify(s.state.messages==saved.state.messages and s.state.incoming==saved.state.incoming,
            "Keep original voicemail and clock "+progress)
        verify(s.history.size()==count,"Never log the same return twice "+progress)
        F.until(s,3580.)
        verify(s.ringing!="beige","Honor the original end of the call "+progress)
    s.restore(snapshots.wren)
    F.respond(s,"wren",F.BEST.wren)
    F.until(s,4460)
    verify(s.ringing=="beige" and s.incoming_number=="4419","Bea calls after camp rescue")
    _same("callback queue")
    F.acts(s,["beige","hangup"])
    verify(s.state.flags.get("word_requested",false),"word requested")
    s.act("dial:6550")
    verify("deliver:sol" in s.options("call"),"delivery offered")
    F.acts(s,["deliver:sol","hangup","dial:4419","hangup"])
    verify(s.state.voice=="c2_followup","sibling callback")
    F.until(s,7560)
    verify(s.state.records.gravel=="c4_gravel_brother","word changes later forecast")
    F.until(s,8100)
    verify(s.state.results.gravel=="saved","small favor can save someone")
    s.restore(snapshots.wren)
    F.until(s,4460)
    verify(s.ringing=="red","urgent call takes priority")
    F.until(s,4620)
    F.acts(s,["mailbox","mail:c2_baby","mail_back"])
    verify(s.state.flags.get("word_requested",false),"missed call replay can start favor")
    _same("reviewed voicemail")

func _packing_news() -> void:
    # Use the dry mill route so Ira can take the spur as well as the steps.
    s.restore(snapshots.release)
    F.route(s,"gravel",{"release":["telemetry:3"]})
    var incoming: Dictionary=s.dump()
    for job in ["high","escort","spur"]:
        s.restore(incoming)
        F.receive(s)
        verify(F.command(s,"gravel",job) and s._solved("gravel"),"valid packing route "+job)
        var order: Dictionary=s.dump()
        var eta:float=s.state.orders.gravel.eta
        var stamp:float=s._deadline("gravel")
        var location: String="Beyond the spur" if job=="spur" else "Orchard steps"
        for when in [eta-.001,eta,eta+.001,stamp-.001,stamp,stamp+.001]:
            s.restore(order)
            # Cross arrival and stamp on the open line as well as calling
            # for the first time after a rescue has physically concluded.
            var dial_at:float=when-.25 if when==eta or when==stamp else when
            F.until(s,dial_at)
            F.receive(s)
            F.acts(s,["mailbox","mail:c2_baby","heard:c2_baby_0_1","mail_back","dial:6550"])
            F.until(s,when)
            var before: int=s.state.trust.Bea
            var label: String=job+" at "+str(when)
            verify(("deliver:sol" in s.options("call"))==(when<stamp),"delivery cutoff "+label)
            verify(s.town.civilians.Sol==(location if when>=eta else "Packing shed"),"location before giving news "+label)
            _same("on Ira's line "+label)
            emitted.clear()
            s.act("deliver:sol")
            var voice := "c2_deliver" if when<eta else "c4_gravel_word"
            verify(emitted==([voice+"_0",voice+"_1"] if when<stamp else []),"reply "+label)
            verify(s._flag("word_delivered")==(when<eta) and s._flag("word_relayed")==(when>=eta and when<stamp),"correct duty slip "+label)
            var take := "c4_gravel_brother" if when<eta else "c4_gravel_safe"
            verify(s.state.records.gravel==take,"route preserved on tape "+label)
            verify(s.town.civilians.Sol==("Packing office" if when<eta else location),"no journey back to the shed "+label)
            _same("delivery restored "+label)
            emitted.clear()
            F.acts(s,["deliver:sol","hangup"])
            verify(emitted.is_empty() and s.state.trust.Bea==before+int(when<stamp),"trust earned once "+label)
            F.until(s,maxf(when,stamp))
            verify(s.state.results.gravel=="saved" and s.state.records.gravel==take,"safe through deadline "+label)
            F.acts(s,["dial:4419","hangup"])
            verify((s.state.voice=="c2_followup")==(when<stamp),"Bea heard about Sol "+label)

func _quiet_hours() -> void:
    # The favor is still available after the reminder yields to the tower.
    s.restore(snapshots.wren)
    F.respond(s,"wren",F.BEST.wren)
    F.until(s,4460)
    F.receive(s)
    verify("packing shed" in s.objective,"Bea’s request appears immediately")
    F.until(s,4580)
    verify("packing shed" not in s.objective,"favor leaves room for other objectives")
    F.respond(s,"tower",F.BEST.tower)
    F.until(s,4740)
    verify("TEST" in s.objective and s._delivery_available(),"lamp prompt survives a pending message")
    F.until(s,s._deadline("tower"))
    F.receive(s)
    F.command(s,"ward","stairs")
    F.until(s,s._deadline("ward"))
    F.receive(s)
    F.command(s,"party","patch:6:4")
    F.route(s,"badge")
    F.respond(s,"badge",F.BEST.badge)
    F.until(s,7350)
    verify("Sol" in s.objective,"shed reminder after badge")
    _same("deferred favor")
    F.until(s,s.book.gravel.at)
    F.receive(s)
    verify("Bea" in s.objective and "loading bay" in s.objective,"remember prior request at packing")
    F.acts(s,["dial:6550","deliver:sol","hangup"])
    verify(s._solved("gravel") and not s._delivery_available(),"favor still changes packing after its first reminder")
    s.restore(snapshots.party)
    F.receive(s)
    F.until(s,s._deadline("party"))
    verify(not s.town.available.medic and s.town.responders.Lenora=="West Bench","Lenora takes herself out of service")
    emitted.clear()
    F.acts(s,["dial:3103","hangup"])
    verify(emitted.is_empty() and s._seen("medic_hold"),"hold Lenora’s calls")
    _same("holding calls at West Bench")
    F.until(s,6019.875)
    F.acts(s,["dial:3103","hangup"])
    verify(emitted.is_empty(),"no cheerful greeting before she returns")
    F.until(s,6020)
    verify(s.town.available.medic and s.state.messages.c3_shoes.scene=="c3_shoes_1","voicemail ends hold")
    s.act("dial:3103")
    verify(s.state.voice=="c2_idle_3103","Lenora has returned to work")
    s.restore(snapshots.party)
    F.respond(s,"party",F.BEST.party)
    F.until(s,s._deadline("party"))
    s.act("dial:3103")
    verify(s.town.available.medic and s.state.voice=="c2_idle_3103","uninterrupted service when Ansel lives")

func _old_access() -> void:
    s.restore(init_save)
    F.until(s,960.)
    F.receive(s)
    F.acts(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup","replay:bus"])
    F.until(s,1080.)
    F.acts(s,["dial:3103","ridge_access","hangup","advance"])
    verify(s.time==1320. and s.ringing=="red" and not s._seen("pipe_walk"),"interrupted access check, no automatic reply")
    F.receive(s)
    F.acts(s,["radio:154.3","fire_run"])
    F.until(s,2430.)
    F.route(s,"ident")
    F.receive(s)
    verify("ridge_recording" not in s.options("crt"),"ordinary call does not crowd the live desk")
    for i in 5:
        if "ridge_recording" in s.options("crt"):
            break
        s.act("page:"+str(i+1))
    verify("00:05:00" in s.options("crt").get("ridge_recording",""),"original time still beside the bus")
    var board:Dictionary=s.town.duplicate(true)
    _same("older access tape")
    F.acts(s,["ridge_recording","heard:ridge_access_1"])
    verify(s.state.voice=="ridge_access" and s._seen("pipe_walk") and s.town==board,"recover Lenora without another dispatch")

func _quiet_dials() -> void:
    s.restore(snapshots.grange)
    F.receive(s)
    F.command(s,"grange","yard")
    for number in Campaign.GREETINGS:
        if number=="0188":
            F.acts(s,["dial:0188","hangup"])
            verify(s.state.voice=="booth","Cal reaches the booth first")
        if number=="0009":
            F.acts(s,["dial:0009","hangup"])
            verify(s.state.voice=="archive","initial exchange testimony")
        var dial: String = "dial:"+number
        var clip: String = "c2_idle_"+number+"_0"
        emitted.clear()
        s.act(dial)
        verify(emitted.has(clip),"first greeting "+number)
        var options: Dictionary = s.options("call")
        s.act("hangup")
        emitted.clear()
        s.act(dial)
        verify(emitted.is_empty() and s.state.contact==number,"redial stays open "+number)
        verify("repeat_answer" in options and s.options("call")==options,"all choices intact "+number)
        _same("quiet redial "+number)
        s.act("repeat_answer")
        verify(emitted.count(clip)==1,"greeting on request "+number)
        F.acts(s,["hangup","repeat_answer"])
        verify(emitted.count(clip)==1,"no playback after hangup "+number)
    F.respond(s,"spur",[])
    F.acts(s,["dial:6550"])
    verify(s.state.voice=="c2_spur_now_6550" and "repeat_answer" not in s.options("call"),"Ira answers an active emergency immediately")
    s.restore(init_save)
    F.acts(s,["dial:5036","hangup","dial:5036"])
    verify(s.state.voice=="" and "repeat_answer" in s.options("call"),"binder contact before field control")
    s.act("repeat_answer")
    verify(s.state.voice=="c2_idle_5036","Lyle audible from opening")

    # A player who heard Bea before the fire still gets her new answer.
    s.restore(snapshots.sign)
    F.respond(s,"sign",F.BEST.sign)
    F.acts(s,["dial:4419","hangup","dial:4419"])
    verify(s.state.voice=="" and "repeat_answer" in s.options("call"),"pre-fire redial")
    F.until(s,s._deadline("sign"))
    verify("repeat_answer" not in s.options("call"),"the till story expires while the player is on the line")
    F.acts(s,["hangup","dial:4419"])
    verify(s.state.voice=="c3_masons_now_4419","Bea moves the phone")
    F.acts(s,["hangup","dial:4419"])
    verify(s.state.voice=="" and "repeat_answer" in s.options("call"),"quiet crate redial")
    _same("post-fire greeting")
    s.act("repeat_answer")
    verify(s.state.voice=="c3_masons_now_4419","post-fire replay stays by the crate")

func _road_advice() -> void:
    var alerts := []
    var observe := func(note): alerts.append(note)
    s.alert.connect(observe)
    s.restore(init_save)
    F.opening(s)
    F.route(s,"rescue",{"release":["telemetry:1"],"sign":[]})
    verify(s._flag("ridge_wet") and not s._flag("store_safe"),"both vehicle routes unavailable")
    for row in [["rescue","2174","Ridge closed"],["roll","4419","no convoy"]]:
        var id: String=row[0]
        if id=="roll":
            F.route(s,"roll")
        F.receive(s)
        var dial: String="dial:"+row[1]
        alerts.clear()
        s.act(dial)
        verify(alerts.size()==1 and row[2] in alerts[0],"live vehicle restriction "+id)
        s.act("hangup")
        F.command(s,id,F.BEST[id][0])
        var before: Dictionary = s.town.timeline.duplicate(true)
        alerts.clear()
        F.acts(s,[dial,"hangup",dial])
        verify(alerts.is_empty() and s.state.voice=="","no obsolete road prompt "+id)
        verify(s._solved(id) and s.town.timeline==before,"personal redial cannot divert "+id)
        s.act("hangup")
        if id=="rescue":
            s.act("unplug:2")
            alerts.clear()
            s.act(dial)
            verify(alerts.size()==1 and row[2] in alerts[0],"broken rescue restores vehicle restriction")
            F.acts(s,["hangup","patch:2:1"])
            F.until(s,s._deadline(id))
    s.alert.disconnect(observe)

func _personal() -> void:
    s.restore(snapshots.grange)
    F.receive(s)
    var ora := "personal:c2_check_ora"
    s.act(ora)
    verify(s.state.checkins.is_empty(),"personal questions require a connected line")
    s.act("dial:6211")
    verify(ora in s.options("call"),"Ora has a follow-up")
    s.act(ora)
    verify(s.state.voice=="c2_check_ora_0","Ora remembers the early call and rescue")
    verify(ora not in s.options("call"),"move answered questions to the recording archive")
    s.act("hangup")
    _same("personal call")
    F.acts(s,["mailbox","mail:c2_check_ora","mail_back"])
    verify(s.state.voice=="c2_check_ora_0","early personal recording available before first callback")
    s.restore(init_save)
    F.until(s,2430)
    F.acts(s,["dial:2174"])
    verify("personal:c2_check_cal" not in s.options("call"),"no living contact after the bus is lost")
    s.act("hangup")
    var quinn := "personal:c4_check_quinn"
    verify(quinn not in s.options("radio:155.7"),"no question before Quinn has driven the route")
    F.route(s,"booth")
    s.act("radio:155.7")
    verify(quinn in s.options("radio:155.7"),"radio question after the recall")
    s.act(quinn)
    verify(s.state.voice=="c4_check_quinn_1","a cautious sheriff without a first check-in")
    F.route(s,"copy")
    verify(s.state.trust.Vega==2,"second rescue changes trust")
    F.acts(s,["mailbox","mail:c4_check_quinn","mail_back"])
    verify(s.state.voice=="c4_check_quinn_1","the sheriff's earlier answer stays on tape")
    _same("radio interview")

func _lyle_aftermath() -> void:
    # The 03:25:45 siren changes Lyle's opinion of the dispatcher. It
    # cannot change whether he lost Mena on the tower or Mari in the lot.
    var topic := "c4_check_lyle"
    for tower in [true,false]:
        s.restore(snapshots.tower)
        F.route(s,"booth",{"tower": F.BEST.tower if tower else []})
        var lot: Dictionary = s.dump()
        for booth in [true,false]:
            s.restore(lot)
            F.route(s,"warning",{"booth": F.BEST.booth if booth else []})
            verify((s.state.results.tower=="saved")==tower and (s.state.results.booth=="saved")==booth,"Lyle's two rescues committed")
            var take := topic + ("_2" if not booth else "_0" if tower else "_1")
            var pending: Dictionary = s.dump()
            for warn in [true,false]:
                s.restore(pending)
                F.respond(s,"warning",["carrier"] if warn else ["unplug:1","unplug:5","unplug:6"])
                F.respond(s,"last",["on"])
                F.until(s,s._deadline("warning")+1.)
                verify((s.state.results.warning=="saved")==warn,"siren route at final stamp")
                F.acts(s,["patch:6:6","patch:5:5"])
                F.receive(s)
                s.act("dial:5036")
                verify("personal:"+topic in s.options("call"),"late question available on Lyle's handset")
                s.act("personal:"+topic)
                verify(s.state.voice==take,"first answer after the siren remembers both women "+take)
                F.acts(s,["heard:"+take+"_0","hangup"])
                _same("Lyle's answer "+take)
                F.acts(s,["mailbox","mail:"+topic,"mail_back"])
                verify(s.state.voice==take and not s.state.checkins[topic].get("partial",false),"archive preserves Lyle's direct answer")

func _passenger() -> void:
    for prior in [false,true]:
        s.restore(init_save)
        F.until(s,960.)
        F.receive(s)
        F.acts(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
        F.until(s,1320.)
        F.receive(s)
        s.act("fire_run")
        F.until(s,1540.)
        verify("CALL BACK 2174" in s.screen,"extended handover reminder")
        if prior:
            F.acts(s,["dial:2174","cal_aftermath","hangup"])
        F.until(s,2430.)
        F.acts(s,["dial:2174"])
        var choices:Dictionary=s.options("call")
        verify(choices.has("cal_aftermath") and choices.has("personal:c2_check_cal"),"both passenger topics survive handover")
        verify(("Replay" in choices.get("cal_aftermath",""))==prior,"Cal remembers earlier answer")
        _same("Cal's passenger check")
        emitted.clear()
        s.act("cal_aftermath")
        verify(emitted==["cal_aftermath_0","cal_aftermath_1"],"rear latch account after chapter one")
        verify("Replay" in s.options("call").get("cal_aftermath",""),"late replay marked")
    s.restore(snapshots.rescue)
    F.receive(s)
    s.act("dial:2174")
    verify("cal_aftermath" not in s.options("call") and "order:rescue:bus" in s.options("call"),"workers before stories")
    s.act("order:rescue:bus")
    verify("cal_aftermath" in s.options("call"),"passengers after bus assigned")
    s.restore(init_save)
    F.opening(s,"none")
    F.acts(s,["dial:2174","cal_aftermath"])
    verify(s.state.voice=="wrong" and "cal_aftermath" not in s.options("call"),"no passenger account after loss")

func _working_lines() -> void:
    # A conversation can stay connected across a new transmission.
    s.restore(snapshots.gravel)
    F.respond(s,"gravel",["high"])
    F.until(s,s.book.booth.at-.5)
    F.acts(s,["dub:matched","dial:5036"])
    var pending := ["repeat_answer","personal:c3_check_dub","question:lyle"]
    for topic in pending:
        verify(topic in s.options("call"),"ordinary topic "+topic)
    s.tick(.5)
    verify(s.ringing=="red" and s.state.contact=="5036","line held across emergency")
    emitted.clear()
    for topic in pending:
        verify(topic not in s.options("call"),"defer unrelated speech "+topic)
        s.act(topic)
    verify(emitted.is_empty() and s.state.checkins.is_empty(),"stale topic cannot displace an emergency")
    verify("order:booth:wall" in s.options("call"),"working contact keeps case clue")
    _same("incoming emergency while connected")
    s.act("hangup")
    F.respond(s,"booth",["sleeve"])
    s.act("dial:5036")
    verify("personal:c3_check_dub" in s.options("call"),"Mari clear, Fir Bend invitation returns")

    for row in [
        ["wren","6211","c2_check_ora","ice"], ["masons","4419","c3_check_counter","hall"],
        ["rescue","2174","c2_check_cal","patch:2:1"], ["hush","5036","c4_check_lyle","patch:6:6"],
        ["roll","4170","c4_check_maris","walk"], ["roll","4419","c4_check_bea","walk"]
    ]:
        var id:String=row[0]
        var dial:String="dial:"+row[1]
        var ask:String="personal:"+row[2]
        s.restore(snapshots[id])
        F.receive(s)
        s.act(dial)
        verify(ask not in s.options("call"),"work before "+ask+" at "+id)
        s.act(ask)
        verify(row[2] not in s.state.checkins,"not charged "+ask)
        var active:Dictionary=s.dump()
        s.act("hangup")
        F.command(s,id,row[3])
        s.act(dial)
        verify(ask in s.options("call"),"restored on dispatch "+ask)
        s.restore(active)
        F.until(s,s._deadline(id))
        if id=="hush":
            verify(ask not in s.options("call"),"Lyle still needed on simultaneous desk recording")
            F.until(s,s._deadline("copy"))
        verify(ask in s.options("call"),"restored after stamp "+ask)

    s.restore(snapshots.wren)
    F.receive(s)
    s.act("dial:2174")
    verify("personal:c2_check_cal" in s.options("call"),"other lines independent")
    s.restore(snapshots.gravel)
    F.receive(s)
    F.until(s,7696)
    s.act("radio:155.7")
    verify("personal:c4_check_quinn" not in s.options("radio:155.7"),"sheriff handling packing crew")
    s.act("order:gravel:escort")
    verify("personal:c4_check_quinn" in s.options("radio:155.7"),"patrol topic restored on dispatch")
    s.restore(snapshots.slope)
    F.receive(s)
    F.acts(s,["telemetry:0","dial:6550"])
    verify(not s._solved("slope") and "personal:c5_check_ira" not in s.options("call"),"Ira clearing the yard")
    F.acts(s,["hangup","dial:4820"])
    verify("personal:c2_check_june" in s.options("call") and "order:slope:review" in s.options("call"),"June keeps both crest clues")
    s.act("personal:c2_check_june")
    verify(s.state.voice=="c2_check_june_2","first crest account matches MILL")
    s.restore(snapshots.register)
    F.receive(s)
    F.acts(s,["dub:matched","dial:5036"])
    verify("personal:c3_check_dub" in s.options("call") and "personal:c4_check_lyle" not in s.options("call"),"Lyle retains testimony, leaves family for later")
    s.restore(snapshots.last)
    F.receive(s)
    s.act("dial:0009")
    verify("personal:c4_check_ruth" in s.options("call") and "order:last:six" in s.options("call"),"Ruth keeps the six-name record accessible")

## Ira walked to work with Vic Ford. However well he thinks of the desk, he
## cannot speak of him as if he were coming in tomorrow.
func _after_hush() -> void:
    for saved in [true,false]:
        s.restore(snapshots.hush)
        if saved:
            F.respond(s,"hush",F.BEST.hush)
        F.until(s,s.book.slope.at)
        F.respond(s,"slope",F.BEST.slope)
        verify(s.state.results.hush==("saved" if saved else "lost"),"Vic Ford at the exchange")
        for trust in [0,3]:
            var call: Dictionary = s.dump()
            s.state.trust.Ira = trust
            F.acts(s,["dial:6550","personal:c5_check_ira"])
            verify(s.state.voice=="c5_check_ira_"+(("0" if trust==3 else "1") if saved else "2"),"Ira about Vic, trust %d, %s" % [trust,s.state.voice])
            s.restore(call)

func _suggestions() -> void:
    # Public commands only. Answer every incoming call through each prompt.
    for q in s._checkins.values():
        var last := ""
        for id in s.book:
            if s.book[id].at <= q.suggest[0]:
                last = id
        s.restore(snapshots[last])
        F.respond(s,last,F.BEST[last])
        if q.id == "c3_check_dub":
            F.until(s,s._deadline("carbon"))
            s.act("dub:matched")
        if q.has("file_at"):
            F.until(s,q.file_at)
            if s.ringing=="beige":
                verify("followups" not in s.options("crt"),"incoming message takes precedence")
                F.receive(s)
            verify(q.via not in s.screen,"let the field report settle "+q.id)
            s.act("followups")
            verify("follow:"+q.id in s.options("crt"),"available before reminder "+q.id)
            s.act("mail_back")
        F.until(s,q.suggest[0])
        if s.ringing == "beige":
            F.receive(s)
        verify(q.via in s.screen,"number on the CRT "+q.id)
        verify((q.label in s.objective)==(not q.get("crt_only",false)),"correct prompt placement "+q.id)
        verify(s.screen.split("\n").size()<=9,"no overflow "+q.id)
        F.acts(s,[("radio:" if "." in q.via else "dial:")+q.via,"personal:"+q.id,"hangup"])
        verify(q.label not in s.objective and s.state.checkins.has(q.id),"suggestion retires "+q.id)
    s.restore(snapshots.grange)
    F.until(s,2590)
    verify("Optional" not in s.objective and "CHECK ON" not in s.screen,"never interrupt a ringing emergency")
    F.receive(s)
    verify("Optional" not in s.objective and "CHECK ON" not in s.screen,"never interrupt an unresolved dispatch")

func _followups() -> void:
    s.restore(snapshots.grange)
    F.respond(s,"grange",["yard"])
    verify(not "followups" in s.options("crt"),"no prompt before first window")
    verify("response due" in s.objective and "00:37:15" in s.objective,"response ETA and report time")
    F.until(s,2579.0)
    verify("response logged" in s.objective,"timely arrival visible on desk")
    F.until(s,2580.0)
    verify("followups" in s.options("crt"),"file first invitation")
    var early: Dictionary = s.dump()
    F.acts(s,["follow:c2_check_ora","followups","follow:c2_check_cal"])
    verify(s.state.follow_open and s.state.follow_key=="","out-of-order reminder ignored")
    _same("follow-up index")
    s.act("follow:c2_check_ora")
    verify(s.state.follow_key=="c2_check_ora" and s.state.checkins.is_empty(),"reminder never calls on its own")
    verify(not s.state.follow_open and s.options("crt").has("advance"),"reminder returns to log")
    _same("marked call")
    var logged: int=s.history.size()
    F.acts(s,["followups","follow:c2_check_ora","followups","follow:c2_check_ora"])
    verify(s.state.follow_key=="c2_check_ora" and s.history.size()==logged,"no duplicate history on toggle")
    F.until(s,2870)
    verify(s.state.follow_key=="" and "followups" not in s.options("crt"),"red line takes priority")
    F.respond(s,"spur",["drag"])
    F.acts(s,["followups","follow:c2_check_ora"])
    verify("6211" in s.objective and "6211" in s.screen,"optional number after original window")
    F.acts(s,["dial:6211","personal:c2_check_ora","hangup"])
    verify(s.state.follow_key=="" and "followups" not in s.options("crt"),"answered invitation retires")
    F.acts(s,["mailbox","mail:c2_check_ora"])
    verify(s.state.voice==s.state.checkins.c2_check_ora.scene,"mail keeps the answer")
    s.restore(early)
    s.act("followups")
    F.until(s,2870)
    verify(not s.state.follow_open and "replay:spur" in s.options("crt"),"new forecast closes index")
    s.restore(snapshots.release)
    F.respond(s,"release",F.BEST.release)
    F.until(s,3434.)
    verify("Kit" not in s.objective,"Let the spur report settle before the ticket")
    for second in [3435.,3559.99]:
        F.until(s,second)
        verify("Kit" in s.objective and s.ringing=="","Full second chance to notice claim")
    F.until(s,3560.)
    verify("Kit" not in s.objective,"Clear the reminder before Ira calls")
    F.until(s,3570.)
    verify(s.ringing=="beige" and "Kit" not in s.objective,"Ira has the line to himself")
    s.restore(snapshots.masons)
    F.respond(s,"masons",F.BEST.masons)
    s.act("archive")
    F.until(s,6911)
    verify("C–2" in s.objective,"county cassette during lull")
    s.act("dub:matched")
    verify("C–2" not in s.objective,"completed cassette cue retires")
    s.restore(snapshots.slope)
    F.receive(s)
    verify("already covered" in s.objective and s.state.originals.slope.size()==1,"never claim a pre-solved tape changed")
    s.restore(snapshots.roll)
    F.respond(s,"roll",F.BEST.roll)
    s.act("dub:matched")
    var before: Dictionary=s.dump()
    for prompt in s._checkins.values():
        s.restore(before)
        s.act("followups")
        var extended: Dictionary=s.options("crt")
        var key: String="follow:"+prompt.id
        verify(key in extended and prompt.topic in extended[key] and prompt.via in extended[key],"topic on file "+key)
        verify(extended[key].length()<=38,"contact label fits "+key)
        s.act(key)
        verify(s.state.follow_key==prompt.id and prompt.via in s.screen,"requested reminder "+key)
        var tx: bool="." in prompt.via
        var ctx: String="radio:"+prompt.via if tx else "call"
        var command: String="personal:"+prompt.id
        s.act(("radio:" if tx else "dial:")+prompt.via)
        verify(command in s.options(ctx),"real device has question "+key)
        F.acts(s,[command,"hangup","followups"])
        verify(key not in s.options("crt") and prompt.id in s.state.checkins,"asked once "+key)
    s.restore(init_save)
    F.opening(s,"none","crew","none")
    F.route(s,"roll")
    F.respond(s,"roll",F.BEST.roll)
    s.act("followups")
    var available: Dictionary=s.options("crt")
    verify("follow:c2_check_cal" not in available and "follow:c5_check_tess" not in available,"no call to lost crew")
    verify("follow:c3_check_dub" not in available,"no unearned cassette question")
    verify("follow:c2_check_ora" in available,"unrelated contact still works")

func _keepsakes() -> void:
    for good in [true,false]:
        for key in ["c3_check_counter","c4_check_keys"]:
            var q: Dictionary = s._checkins[key]
            var take: String = key+("_0" if good else "_1")
            s.restore(snapshots[q.after])
            F.receive(s)
            s.act("dial:"+q.via)
            verify("personal:"+key not in s.options("call"),"no retrospective during "+q.after)
            s.act("hangup")
            if good:
                for step in F.BEST[q.after]:
                    F.command(s,q.after,step)
            F.respond(s,"carbon" if q.after=="sign" else "badge",F.BEST["carbon" if q.after=="sign" else "badge"])
            F.until(s,q.suggest[0])
            verify(q.via in s.screen and q.label not in s.objective,"quiet CRT invitation")
            s.act("dial:"+q.via)
            if q.via=="4419":
                verify(s.state.voice!="c2_idle_4419","store stays closed to customers")
            s.act("personal:"+key)
            verify(s.state.voice==take,"reaction to "+q.after+" loss "+str(not good))
            s.act("hangup")
            _same("private aftermath "+key)
            F.until(s,q.suggest[1]+60.)
            F.acts(s,["mailbox","mail:"+key,"mail_back"])
            verify(s.state.voice==take,"message saved verbatim")
            verify("personal:"+key not in s._checkin_menu(q.via),"once only "+key)

func _cassette() -> void:
    for keep in [true,false]:
        s.restore(snapshots.carbon)
        F.receive(s)
        if keep:
            s.act("patch:6:5")
        s.act("dub:matched")
        verify(not s._flag("dub_matched"),"no early cassette")
        F.until(s,s._deadline("carbon"))
        var proof: int=s._evidence()
        F.acts(s,["dial:5036"])
        verify("personal:c3_check_dub" not in s.options("call"),"testimony alone cannot unlock Lyle's answer")
        F.acts(s,["hangup","dub:line3","dub:desk3","dub:matched"])
        verify(s._flag("dub_matched"),"time aligned on the deck")
        var count: int=s.history.size()
        s.act("dub:matched")
        verify(s.history.size()==count,"no duplicate annotation")
        _same("matching reel")
        verify("dub:desk3" in s.options("crt"),"time-matched recording appears in the CRT archive")
        s.act("dub:desk3")
        verify(s.state.voice=="c3_dub_desk3","signed instruction available on replay")
        F.acts(s,["dial:5036","personal:c3_check_dub","hangup"])
        verify(s.state.voice=="c3_check_dub_0","Lyle responds")
        verify(s._evidence()==proof and s.state.flags.carbon_tape==keep,"optional discovery preserves prior outcome")
        F.acts(s,["mailbox","mail:c3_check_dub","mail_back"])
        verify(s.state.voice=="c3_check_dub_0","related memory can be replayed")

func _doors() -> void:
    s.restore(snapshots.self)
    F.receive(s)
    s.tick(2.999)
    verify(s.options("door").is_empty() and s.horror==4,"knock not premature")
    _same("whisper")
    F.until(s,9678)
    verify(s.options("door").size()==3 and s.horror==5,"three-second warning")
    F.acts(s,["open","hold"])
    verify(s.state.door_reply=="open" and s.ending=="","door choice permanent, night continues")
    F.until(s,10040)
    s.act("breaker")
    verify(not s._solved("lights"),"second feed after breach")
    s.act("patch:5:6")
    verify(s._solved("lights"),"shunt second feed")
    _same("inside visitor")

func _opening_matrix() -> void:
    for bus in ["none","call","patrol"]:
        for medic in ["none","crew","clinic","medic"]:
            for relay in ["none","patrol","crew","blackout"]:
                s.restore(init_save)
                F.opening(s,bus,medic,relay)
                var label := str([bus,medic,relay])
                verify(s.chapter==2,label+" transitions")
                verify(s.state.flags.bus_saved==(bus!="none"),label+" bus")
                var saved_medic: bool = medic in ["crew","clinic"] or (medic=="medic" and bus=="none")
                verify(s.state.flags.medic_saved==saved_medic,label+" motel")
                var saved_tess: bool = relay=="blackout" or (relay=="patrol" and bus!="patrol") or (relay=="crew" and medic!="crew")
                verify(s.state.flags.tess_alive==saved_tess,label+" exchange")
                if not s.power:
                    s.act("breaker")
                F.route(s)
                _record()
                var pillows: Dictionary = s.state.messages.c2_pillow
                var version := 0 if medic=="clinic" else 1
                if bus=="none":
                    version = 3 if medic=="clinic" else 2
                verify(pillows.scene=="c2_pillow_"+str(version),label+" clinic, passenger and room continuity")
                verify(pillows.number==("6211" if bus=="none" else "2174"),label+" living pillow caller")
                for id in s.book:
                    verify(s.state.results[id]=="saved",label+" reachable later objective "+id)

func _final_matrix() -> void:
    for door in ["hold","open","readback","silent"]:
        s.restore(snapshots.self)
        F.respond(s,"self",[] if door=="silent" else [door])
        F.respond(s,"lights",["off","patch:5:6"] if door=="open" else ["off"])
        F.respond(s,"rescue",F.BEST.rescue)
        F.respond(s,"hush",F.BEST.hush)
        var before_proof: Dictionary = s.dump()
        for proof in [false,true]:
            s.restore(before_proof)
            F.respond(s,"copy",["patch:5:5"] if proof else ["unplug:5"])
            var chapter_six: Dictionary = s.dump()
            for dam in [false,true]:
                for people in [false,true]:
                    s.restore(chapter_six)
                    F.respond(s,"slope",["telemetry:3"] if dam else ["telemetry:0"])
                    F.respond(s,"roll",["walk"] if people else [])
                    var last_pair: Dictionary = s.dump()
                    for warning in ["none","live","old"]:
                        s.restore(last_pair)
                        var feed := "patch:1:3" if warning=="live" else ("patch:6:3" if warning=="old" else "unplug:1")
                        F.respond(s,"warning",[feed])
                        F.until(s,12960)
                        F.receive(s)
                        var projected: String = Campaign.Relief.verdict(s)
                        var heard: String = s.state.records.last
                        F.until(s,13125)
                        verify(projected==Campaign.Relief.verdict(s),"siren commitment keeps the projection")
                        verify(s.state.records.last==heard,"no spurious change at warning stamp")
                        var final: Dictionary = s.dump()
                        for route in ["desk","pledge","none"]:
                            for mains in [false,true]:
                                s.restore(final)
                                if route=="desk":
                                    F.acts(s,["patch:6:6","patch:5:5"])
                                elif route=="pledge":
                                    F.acts(s,["patch:5:6","patch:6:5"])
                                else:
                                    F.acts(s,["unplug:5","unplug:6"])
                                if s.power != mains:
                                    s.act("breaker")
                                var actual: String = Campaign.Relief.verdict(s)
                                var still_on_tape: String = s.state.records.last
                                verify(Campaign.Relief.wiring(s) in s.screen,"desk shows both cords")
                                verify(s.objective.length()<=85,"relief question fits the desk")
                                if s._ready_to_wait():
                                    verify("03:32" in s.options("crt").get("advance",""),"label gives the stamp")
                                F.until(s,13470)
                                verify("5036" not in s.objective and "0009" not in s.objective,"stop recommending calls in last 30s")
                                verify(s.objective.length()<=85,"late relief question fits")
                                F.until(s,13500)
                                _record()
                                verify(actual==s.ending_id,"last tape projection survives stamp")
                                verify(s.state.records.last==still_on_tape,"no last-frame rewrite")
                                verify((still_on_tape=="c6_last_stay")== (s.ending_id=="staffed"),"no empty promise to stay")
                                verify((still_on_tape=="c6_last_shared")== (s.ending_id=="chorus"),"no empty promise to share")
                                var filed: bool = route=="desk" and mains and s.ending_id in ["long_book","county_line"]
                                verify((still_on_tape=="c6_last_safe")==filed,"live county record audible only if delivered")
                                var detail := str([door,proof,dam,people,warning,route,mains])
                                verify(s.state.flags.warning_sent==(warning!="none"),detail+" siren")
                                verify(s.state.flags.old_carrier==(warning=="old"),detail+" old board")
                                verify(s.state.flags.dispatch_proof==proof,detail+" proof")
                                verify(s.state.flags.shelter_empty==people,detail+" shelter")
                                verify(s.state.flags.lower_safe==dam,detail+" gate")
                                if s.ending_id=="long_book":
                                    verify(door in ["hold","readback"] and proof and dam and people and warning=="live" and route=="desk" and mains,detail+" best ending has prerequisites")
                                if s.ending_id=="staffed":
                                    verify(people and dam and route=="pledge",detail+" sacrifice deliberate")
                                if s.ending_id=="county_line" and not people:
                                    verify("buses leave" not in s.ending,detail+" no invented evacuation")
                                if s.ending_id=="relief" and (not mains or warning=="none"):
                                    verify("all clear" not in s.ending,detail+" no invented transmission")
    verify(endings.size()==7 and not endings.has(""),"all seven campaign endings reached")

func _last_warning() -> void:
    # Twelve earlier losses. Missing the siren crosses the threshold at 15,
    # before the earlier warning commits but after the last tape has arrived.
    s.restore(init_save)
    F.opening(s,"none","none","none")
    F.route(s,"warning")
    F.respond(s,"warning",["carrier"])
    F.until(s,12960)
    F.receive(s)
    F.acts(s,["patch:5:6","patch:6:5"])
    verify(s.state.casualties==12 and s.state.records.last=="c6_last_stay","reverse pair below threshold")
    verify("03:25:45" in s.objective and "0009" in s.objective,"alternative carrier before deadline")
    s.act("unplug:1")
    verify(s.state.casualties==12 and s.state.records.last=="c6_last_danger","pending loss changes last tape")
    verify(Campaign.Relief.verdict(s)=="low_count","pending losses count once")
    _same("uncommitted siren loss")
    s.act("patch:6:3")
    verify("OLD" in s.objective and "OLD" in s.options("crt").get("advance",""),"OLD cost before standby")
    F.acts(s,["patch:1:3","patch:6:5"])
    verify(s.state.records.last=="c6_last_stay","restored carrier saves the final promise")
    F.until(s,13125)
    verify(s.state.casualties==12 and "stay" in s.objective,"warning preserved the earlier cost")
    F.until(s,13500)
    verify(s.ending_id=="staffed","pledge honored after pending emergency")

func _live_cords() -> void:
    # When Lyle tells us what to record, are his two cords actually free?
    # Follow his instructions both immediately and after waiting for the stamp.
    for source in [5,6,1,0]:
        s.restore(snapshots.roll)
        F.respond(s,"roll",["walk"])
        F.command(s,"warning","off" if source==1 else "on")
        F.acts(s,["unplug:1","unplug:5","unplug:6"])
        F.until(s,s.book.warning.at)
        F.receive(s)
        if source:
            s.act("patch:%d:3" % source)
        F.until(s,s.book.last.at)
        F.receive(s)
        var busy: bool = source in [5,6]
        verify(s._solved("warning")==bool(source),"expected carrier "+str(source))
        var before: Array=s.state.patch.duplicate()
        s.act("dial:5036")
        var reply := "c6_live_hold" if busy else ("c6_last_now_5036" if source else "c6_warning_now_5036")
        verify(s.state.voice==reply,"wire priority "+str(source))
        for choice in ["order:last:live","order:last:sacrifice"]:
            var menu: Dictionary=s.options("call")
            verify(menu.has(choice) and ("03:25:45" in menu[choice])==busy,"timed option "+str(source)+choice)
        _same("siren and Lyle "+str(source))
        F.acts(s,["order:last:live","hangup"])
        verify(s.state.voice=="c6_last_live" and s.state.patch==before,"instructions leave the siren alone")
        var call: Dictionary=s.dump()
        F.acts(s,["patch:5:5","patch:6:6"])
        F.until(s,s._deadline("warning"))
        verify(s._flag("warning_sent")==(source==1),"only DAM permits immediate transfer "+str(source))
        s.restore(call)
        if source:
            verify("advance" in s.options("crt"),"can wait out stamp "+str(source))
            s.act("advance")
            verify(s.time==s._deadline("warning") and s._flag("warning_sent"),"stamp honored "+str(source))
        else:
            F.until(s,s._deadline("warning"))
        s.act("dial:5036")
        verify(s.state.voice!="c6_live_hold" and "03:25:45" not in s.options("call")["order:last:live"],"hold retired "+str(source))
        F.acts(s,["hangup","patch:5:5","patch:6:6"])
        F.command(s,"last","on")
        F.until(s,s.FINISH)
        verify(s.state.casualties==(0 if source else 3),"no delayed siren loss "+str(source))
        if source==5 or source==1:
            verify(s.ending_id=="long_book","county handover remains reachable")
        if source==6:
            verify(s.ending_id=="chorus","OLD keeps the line after the stamp")

func _standby() -> void:
    s.restore(init_save)
    var waits := 0
    while s.ending=="" and waits<90:
        var prior: float = s.time
        if s.options("crt").has("advance"):
            s.act("advance")
        else:
            F.acts(s,["skip_request","skip_accept"])
        verify(s.time > prior, "standby cannot loop")
        waits += 1
    _record()
    verify(s.ending_id=="low_count","passive run concludes")

func _report_route() -> void:
    s.restore(init_save)
    F.opening(s)
    verify(s.state.voice_log.size()==3,"opening reports cross the handover")
    var stops := 0
    var heard_bea := false
    var personal := {}
    while s.ending=="" and stops<90:
        if s.ringing=="red":
            var active: String = s.state.active.back()
            F.receive(s)
            for action in F.BEST[active]:
                F.command(s,active,action)
        elif s.ringing=="beige":
            if s.time==4460.0:
                heard_bea=true
            F.receive(s)
        if s.options("crt").has("followups"):
            s.act("followups")
            for key in s.options("crt"):
                if key.begins_with("follow:"):
                    personal[key]=true
            s.act("mail_back")
        if not s.options("crt").has("advance"):
            verify(false,"report route missing standby")
            return
        emitted.clear()
        var previous: int = s.state.voice_log.size()
        var time_before: float = s.time
        s.act("advance")
        verify(s.time>time_before,"standby advances past report")
        var delta: int = s.state.voice_log.size()-previous
        verify(delta<=1,"standby never groups two reports")
        if delta==1:
            var id: String = s.state.voice_log.keys().back()
            var take: String = s.state.voice_log[id]
            verify(s.time==s._deadline(id),"stop on report "+id)
            if s.ringing!="":
                verify(not emitted.has(take+"_0"),"a live phone outranks the report")
            else:
                verify(emitted.count(take+"_0")==1,"report voiced once "+id)
        if s.ringing=="red":
            verify(emitted.is_empty(),"no result voiced over a new forecast")
        stops+=1
    verify(heard_bea,"family request breaks standby")
    verify(personal.size()==s._checkins.size()-1,"standby keeps every invitation except an unplayed cassette")
    verify(s.ending_id=="long_book","standby through reports supports the full solution")
    verify(s.state.voice_log.size()==28,"all reports available before the final call")
