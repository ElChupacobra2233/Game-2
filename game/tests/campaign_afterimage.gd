extends SceneTree
## Private cue QA. Exercise the same public actions, transfer, save format
## and precise shift clock as play. No audio file or device access.
const F = preload("res://tests/campaign_fixture.gd")
const Campaign = preload("res://campaign/campaign.gd")
const Echo = preload("res://afterimage/echo.gd")
const STAMP := 10215.0
const LATE := STAMP + Campaign.SELF_REPORT_GAP
var s := Campaign.new()
var e := Echo.new()
var voices := []
var cues := []
var alerts := []
var checked := 0
var errors := 0
var original := {}
var source := {}
var self_call := {}
var before := {}

func verify(ok:bool,detail:String) -> void:
    checked += 1
    if not ok:
        errors += 1
        if errors<30:
            printerr("Acoustic stamp: ",s.time," ",detail)

func _source() -> void:
    e.setup()
    e.record(s,"lamp")
    F.until(s,1.6)
    e.record(s,"page_down")
    F.until(s,4.8)
    e.record(s,"cassette")
    F.until(s,5.0)
    e.record(s,"lamp")
    source = e.data.duplicate(true)
    verify(source.source.size()==3,"intro time converted to real spacing before bounce rejection")
    e.record(s,"PIN 6297")
    e.record(s,"notes")
    e.record(s,"dial:2174")
    verify(source==e.data,"unlisted IDs ignored")
    F.until(s,962.)
    for code in ["pickup","sit","rise","pickup","sit","rise"]:
        e.record(s,code)
        s.tick(.2)
    verify(e.data.recent.size()==4,"bounded memory")
    verify(e.data.source==source.source,"paper, lamp and tape preferred")
    var saved := e.data.duplicate(true)
    var restored: Dictionary = bytes_to_var(var_to_bytes(saved))
    verify(is_same(e.setup(restored),restored) and e.data==saved,"saved gestures restore in place")
    e.setup()
    e.record(s,"pickup")
    s.tick(1.)
    e.record(s,"pickup")
    verify(e.data.source.is_empty(),"a repeated pickup alone is not the existing dial cue")
    s.tick(5.)
    e.record(s,"lamp")
    verify(e.data.source.is_empty(),"no stitching across long gaps")
    s.tick(.22)
    e.record(s,"lamp")
    verify(e.data.source.size()==2,"deliberate double switch")
    s.restore(original)
    F.until(s,958.)
    e.setup()
    e.record(s,"lamp")
    F.until(s,960.8)
    e.record(s,"pickup")
    verify(is_equal_approx(e._seconds(960.8)-e._seconds(958),1.3),"cadence across the first transmission")
    var typed:Dictionary[String,int]={"one":1}
    var frozen := {"source":"invalid"}
    frozen.make_read_only()
    for bad in [[],42,null,typed,frozen,{"recent":INF,"done":"no","observed":NAN}]:
        var clean := e.setup(bad)
        verify(clean.source==[] and clean.recent==[] and clean.observed==-1. and not clean.done,"safe old or invalid save")
    var ok := {"id":"lamp","at":0.0}
    for bad in [{"id":"pin","at":1.},{"id":"page_down","at":-1.},{"id":"rise","at":INF},{"id":"sit","at":99.},{"id":"pickup","at":.01},null]:
        var clean := e.setup({"source":[ok,bad],"notes":"PRIVATE","recent":[ok,ok,ok,ok,ok]})
        verify(clean.source==[] and clean.recent==[] and not clean.has("notes"),"bad stream discarded")

func _transfer() -> void:
    s.restore(original)
    F.acts(s,["map","directory"])
    F.until(s,960)
    F.receive(s)
    F.acts(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    F.until(s,1170)
    verify(s.window_open(),"common opening")
    F.acts(s,["replay:bus","window_warning"])
    F.until(s,1320)
    F.receive(s)
    F.acts(s,["radio:154.3","fire_run"])
    F.until(s,1890)
    F.receive(s)
    F.acts(s,["photo","approach:orchard","radio:155.7","relay_police"])
    F.until(s,2430)
    verify(s.chapter==2 and s._seen("window_warning"),"once-only marker crosses chapters")
    s.restore(bytes_to_var(var_to_bytes(s.dump())))
    F.respond(s,"grange",["yard"])
    F.until(s,2810)
    verify(not s.window_open() and not s.window_present(),"transfer cannot repeat picture")
    F.route(s,"self")
    self_call = s.dump()
    verify(s.time+Campaign.LEAD==STAMP,"stamp derived from original transmission")
    for route in ["normal","blackout","wrong","deputy","crew","train","patrol"]:
        s.restore(original)
        F.opening(s,"none" if route=="wrong" else ("patrol" if route=="deputy" else "call"),
            "clinic" if route=="crew" else "crew","blackout" if route=="blackout" else "patrol")
        if not s.power:
            s.act("breaker")
        F.respond(s,"grange",["crew" if route=="crew" else "yard"])
        F.until(s,2750)
        if s.ringing=="beige":
            verify(not s.window_open(),"beige takes priority")
            F.receive(s)
        var can_warn: bool = route not in ["blackout","wrong","crew"]
        verify(s.window_open()==can_warn,"Grange "+route)
        if can_warn:
            s.act("patch:1:3")
            verify(not s.window_open(),"lamp lead protected")
            s.act("unplug:1")
            s.act("breaker")
            verify(not s.window_open(),"dark board")
            s.act("breaker")
        F.respond(s,"spur",[] if route=="train" else ["patrol" if route=="patrol" else "drag"])
        F.until(s,3140)
        F.receive(s)
        verify(s.window_open()==(route not in ["blackout","wrong","train","patrol"]),"spur "+route)
        F.until(s,3270.01)
        verify(not s.window_open(),"dam lead protected")
    s.restore(original)
    F.opening(s)
    F.route(s,"tower")
    F.respond(s,"tower",["carrier"])
    s.act("test:"+str(s.state.lamp.source))
    verify(s.state.lamp.stage=="ridge" and not s.window_open(),"tower evidence preserved")

func _field_clock() -> void:
    s.restore(original)
    F.opening(s)
    verify(s.latest_forecast().id=="relay","last opening stamp retained at transfer")
    for id in s.book:
        var call:Dictionary = s.book[id]
        F.until(s,call.at)
        var newest := s.latest_forecast()
        verify(newest.id==id and newest.label==call.label,"known line on desk "+id)
        verify(newest.at==call.at and newest.stamp==call.at+540 and not newest.answered,"immutable forecast "+id)
        F.respond(s,id,F.BEST[id])
        verify(s.latest_forecast().answered,"answered "+id)
        if id=="self":
            verify(newest.time=="02:37:15","extended self time")
        if id=="last":
            s.act("replay:warning")
            verify(s.latest_forecast().id=="last","older warning replay leaves current stamp intact")

func _approach(reply:String) -> void:
    s.restore(self_call)
    e.setup(source.duplicate(true))
    e.record(s,"lamp")
    verify(e.data==source,"cannot record at or after transmission")
    if reply=="late":
        F.until(s,9975)
    cues.clear()
    F.receive(s)
    var answer := s.time
    if reply not in ["silent","late"]:
        verify(F.command(s,"self",reply),"door route "+reply)
    else:
        s.tick(3.)
    verify(cues.count("knock")==1 and s.time==answer+3.,"three seconds after whisper")
    F.respond(s,"lights",["off","patch:5:6"] if reply=="open" else ["off"])
    F.until(s,STAMP-.125)
    verify(not s.power,"breaker is open")
    verify(e.frame(s,true)==[],"nothing before stamp")
    voices.clear()

func _sequence(sequence:Array) -> void:
    verify(sequence.size()==3,"three remembered gestures "+str(sequence))
    if sequence.size()==3:
        verify(sequence[0].id=="lamp" and sequence[1].id=="page_down" and sequence[2].id=="cassette","same equipment in order")
        verify(sequence[0].at==0. and is_equal_approx(sequence[1].at,.4) and is_equal_approx(sequence[2].at,1.2),"actual spacing")
    verify(e.data.done and e.data.recent.is_empty() and e.data.source.is_empty(),"source spent")

func _cup() -> void:
    s.restore(self_call)
    F.receive(s)
    s.tick(3.)
    var options_before: Dictionary = s.options("door")
    s.act("peephole")
    verify(s._seen("double") and s.objective==Campaign.DOOR_DECISION,"the glass changes the task without naming the visitor")
    verify(options_before==s.options("door") and "dispatcher" not in options_before.open,"keep the bolt choices and available readback")
    s.restore(bytes_to_var(var_to_bytes(s.dump())))
    verify(s.options("door")==options_before and s.objective==Campaign.DOOR_DECISION,"restored choice remains physical")
    for choice in ["hold","readback"]:
        s.restore(self_call)
        F.receive(s)
        s.tick(3.)
        var proof:=s._evidence()
        verify("Front door" in s.objective and "looking is optional" in s.objective,"the choice is visible before the decision")
        verify("dispatcher" not in s.options("door").open,"no identity before choosing to look")
        F.acts(s,["door",choice])
        verify(not s._seen("double") and s.state.records.self=="c5_self_cold","no claim of eye contact "+choice)
        verify(s._solved("self") and s._deadline("self")==STAMP and s._evidence()==proof,"no change to the decision")
        verify("stamped 02:37:15" in s.objective and "before" not in s.objective,"true forecast stamp without a replay deadline")
        var hidden:Dictionary=bytes_to_var(var_to_bytes(s.dump()))
        s.restore(hidden)
        voices.clear()
        s.act("replay:self")
        verify(voices==["c5_self_cold_0","c5_self_cold_1"],"heard the other cup")
        voices.clear()
        cues.clear()
        s.act("peephole")
        verify(voices==["behind_0"] and not "beep" in cues,"the tape changes quietly under the original line")
        verify(s.state.records.self=="c5_self_safe" and s._evidence()==proof,"glass version after the first look")
        verify(s.state.originals.self==["self","c5_self_cold","c5_self_safe"],"both altered voices retained")
        s.restore(bytes_to_var(var_to_bytes(s.dump())))
        voices.clear()
        F.acts(s,["peephole","earlier:self:1"])
        verify(voices==["c5_self_cold_0","c5_self_cold_1"],"replay the unseen version after looking")
        s.restore(hidden)
        F.respond(s,"lights",["off"])
        F.until(s,STAMP)
        s.act("peephole")
        verify(s.state.results.self=="saved" and s.state.records.self=="c5_self_cold","late viewing cannot rewrite a stamp")
        var legacy:=hidden.duplicate(true)
        legacy.state.records.self="c5_self_safe"
        legacy.state.originals.self=["self","c5_self_safe"]
        cues.clear()
        s.restore(legacy)
        verify(s.state.records.self=="c5_self_cold" and s.state.originals.self.size()==3,"migrate an old active forecast")
        verify(not "beep" in cues and s._deadline("self")==STAMP,"silent, original deadline")
    s.restore(self_call)
    F.receive(s)
    s.tick(3.)
    F.acts(s,["door","open"])
    verify(s.state.records.self=="c5_self_opened" and not s._seen("double"),"admitting without looking remains distinct")

func _ledger() -> void:
    # The release and duty-sheet entries must never guess about someone
    # behind the glass. Each trial uses the same shift before pickup.
    for reply in ["hold","readback","open","silent"]:
        for mains in [false,true]:
            for shunt in [false,true]:
                s.restore(self_call)
                F.receive(s)
                s.tick(3.)
                cues.clear()
                alerts.clear()
                if reply!="silent":
                    F.acts(s,["door",reply])
                verify("beep" not in cues and alerts.is_empty(),"no door verdict over "+reply)
                if reply!="silent":
                    verify("REVISED" in s.options("crt")["replay:self"],"changed recording findable "+reply)
                F.respond(s,"lights",[])
                if not mains: s.act("breaker")
                if shunt: s.act("patch:5:6")
                F.until(s,STAMP-85.)
                if reply=="silent" and not mains:
                    verify("Reply by 02:37:15." in s.objective,"last chance to acknowledge relief")
                F.until(s,STAMP)
                var note := {"hold":"bolt held.", "readback":"first entry read back. Bolt held.",
                        "open":"door unbolted.", "silent":"no reply logged."}
                verify(s.history.back().ends_with(note[reply]),"front door entry "+reply)
                s.restore(bytes_to_var(var_to_bytes(s.dump())))
                F.until(s,s._deadline("lights"))
                var desk:bool=reply=="open" and not shunt
                var wire: String = "Mains and desk feed" if mains and desk else ("Mains" if mains else "Desk feed")
                var result: String = wire+" live. Pat Loomis burned at the junction." if desk or mains else "Station feed isolated. Pat clear."
                verify(s.history.back().ends_with(result),"actual feed recorded "+result)
                verify(s._flag("desk_dry")==(not (mains or desk)),"no change to Pat's rescue")
    # Breaker first, then the door. Pat's revised forecast still needs an
    # audible warning even though the dispatcher's own change stays quiet.
    s.restore(self_call)
    F.receive(s)
    F.respond(s,"lights",["off"])
    var takes:=["c5_lights_danger","c5_lights_safe"]
    verify(s.state.originals.lights==takes and s.state.records.lights==takes[1] and s.is_revised("lights"),
        "opening the breaker revises Pat's forecast")
    verify(s.options("crt").get("replay:lights","").ends_with(" • REVISED"),"safe tape labelled revised")
    alerts.clear()
    cues.clear()
    F.acts(s,["door","open"])
    # Admitting the visitor brings Pat's original hazard back on line.
    # The dispatcher's own tape changes too, but must not interrupt the reply.
    verify(cues.count("beep")==1 and alerts==["Original tape   /   WEST BENCH 14"],"only the returning hazard announced")
    verify(s.state.originals.lights==takes and s.state.records.lights==takes[0] and not s.is_revised("lights"),
        "original hazard active without duplicating either take")
    var menu:=s.options("crt")
    verify(menu.get("replay:lights","").ends_with(" • PLAY") and menu.has("earlier:lights:1") and not menu.has("earlier:lights:0"),
        "original tape labelled play with the safe version available for comparison")
    verify(not s._solved("lights") and s.state.records.self=="c5_self_opened","both revisions recorded")

func _stamp() -> void:
    # On a clear circuit, a deliberately skipped whisper can become due
    # right on the nine-minute return. Preserve the knock over the optional
    # echo even if no handset is in use by then.
    for margin in [3.,2.,.5]:
        s.restore(self_call)
        e.setup(source.duplicate(true))
        F.until(s,STAMP-margin)
        F.receive(s)
        F.receive(s)
        if s.power: s.act("breaker")
        F.until(s,STAMP-.125)
        e.frame(s,true)
        cues.clear()
        F.until(s,STAMP)
        verify(s._ready_to_wait() and s.ringing=="" and s.state.contact=="","clear line at cutoff")
        verify(e.frame(s,true).is_empty() and e.data.done,"knock takes the quiet interval")
        F.until(s,STAMP+3.)
        verify(cues.count("knock")==1 and s._seen("late_knock"),"only the door")
    for reply in ["hold","open","silent","late","readback"]:
        _approach(reply)
        var issued: Dictionary = bytes_to_var(var_to_bytes({"shift":s.dump(),"echo":e.data}))
        if reply=="hold":
            before = issued
        s.restore(issued.shift)
        e.setup(issued.echo.duplicate(true))
        F.until(s,STAMP)
        var same := s.dump()
        _sequence(e.frame(s,true))
        verify(same==s.dump(),"echo has no effect on people, equipment or controls")
        verify(s.state.door_reply==("silent" if reply=="late" else reply),"actual physical door route "+reply)
        verify(voices.is_empty() and "debrief:self" in s.options("crt"),"report already readable, silence at stamp")
        var clocked := e.data.duplicate(true)
        verify(e.frame(s,true)==[],"no repeated event")
        e.setup(clocked)
        verify(e.frame(s,true)==[],"no repeats on load")
        s.restore(bytes_to_var(var_to_bytes(same)))
        F.until(s,LATE-.01)
        verify(voices.is_empty(),"clean acoustic gap")
        F.until(s,LATE)
        verify(voices.count(s.state.voice_log.self+"_0")==1,"welfare report once after gap")
        verify(not s.state.self_report_pending,"report finished")
        verify(e.frame(s,true)==[],"late suppressed")
    for route in ["skip","nostamp","missing","blocked","occupied","unresolved","stale","future","manual","phone","standby","legacy"]:
        s.restore(before.shift)
        e.setup(before.echo.duplicate(true))
        match route:
            "missing": e.setup({"observed":s.time})
            "nostamp": e.setup(source.duplicate(true))
            "occupied": s.act("dial:5036")
            "unresolved": s.act("breaker")
            "future":
                e.setup({"observed":s.time,"source":[{"id":"lamp","at":9674.8},{"id":"page_down","at":9675.2}]})
            "legacy":
                var old: Dictionary = before.shift.duplicate(true)
                old.state.erase("self_report_pending")
                s.restore(old)
                e.setup({})
        voices.clear()
        if route=="skip":
            s.act("advance")
            verify(s.time==STAMP and s.state.flags.get("self_standby",false),"standby marks skipped stamp")
        else:
            F.until(s,STAMP+1. if route=="stale" else STAMP)
        var result := e.frame(s,route!="blocked")
        if route in ["manual","phone","standby"]:
            _sequence(result)
        else:
            verify(result.is_empty() and e.data.done,"clean miss "+route)
        if route=="manual":
            s.act("debrief:self")
        if route=="phone":
            s.act("dial:5036")
        if route=="standby":
            s.act("advance")
        else:
            F.until(s,LATE)
        var reports := voices.count(s.state.voice_log.self+"_0")
        if route in ["occupied","phone","standby"]:
            verify(reports==0,"no report over a call or standby")
            s.act("hangup")
            s.act("debrief:self")
            verify(voices.count(s.state.voice_log.self+"_0")==1,"replay preserved")
        else:
            verify(reports==1,"single report "+route)
        verify(e.frame(s,true)==[],"never defer a lost cue "+route)

func _endings() -> void:
    var endings := {}
    var plans := {
        "long_book":{},
        "staffed":{"last":["on","patch:5:6","patch:6:5"]},
        "chorus":{"warning":["patch:6:3"],"last":[]},
        "low_count":{"roll":[],"slope":["telemetry:0"]},
        "county_line":{"copy":["unplug:5"]},
        "lost_station":{"roll":[],"warning":[],"last":[]},
        "relief":{"copy":["unplug:5"]}
    }
    for expected in plans:
        _approach("open" if expected=="relief" else "readback")
        F.until(s,STAMP)
        _sequence(e.frame(s,true))
        F.route(s,"",plans[expected])
        verify(s.ending_id==expected,"expected "+expected+" got "+s.ending_id)
        endings[s.ending_id]=true
    verify(endings.size()==7,"all extended outcomes still reachable")
    s.restore(self_call)
    F.receive(s)
    s.tick(3.)
    F.acts(s,["door","hold"])
    F.route(s,"",{"copy":["unplug:5"],"last":[]})
    verify(s.ending_id=="relief" and not s._seen("double") and s.state.door_reply=="hold",
        "handover can fail without seeing or admitting the visitor")
    verify(s.speaker_label("Operator")=="Return line","unseen relief is still an unidentified caller")

func _initialize() -> void:
    s.line.connect(func(id,_speaker,_caption): voices.append(id))
    s.effect.connect(func(id): cues.append(id))
    s.alert.connect(func(text): alerts.append(text))
    original = s.dump()
    _source()
    _transfer()
    _field_clock()
    _cup()
    _ledger()
    _stamp()
    _endings()
    print("Acoustic stamp • %d checks • %d failures" % [checked,errors])
    quit(int(errors>0))
