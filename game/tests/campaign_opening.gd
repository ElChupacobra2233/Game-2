extends SceneTree
## Poor starts must still make sense. The dispatcher omits training, drops
## speech, loses the lights or hears nothing before a stamp. Rejoin the
## ordinary rescue path after the clinic, then follow the entire night.
const Demo := preload("res://sim/shift.gd")
const Campaign := preload("res://campaign/campaign.gd")
const F := preload("res://tests/campaign_fixture.gd")
const SCENARIOS := ["interrupted", "escort", "late", "missed", "clinic", "too_late", "silence"]
var s
var checks := 0
var failures := 0
var name := ""
var outcomes := {}

func test(ok: bool, detail: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        if failures <= 20:
            printerr(name, "  ", s._clock(s.time,true), "  ", detail)

func reload_line() -> void:
    var before:= [s.ringing,s.objective,s.options("call"),s.options("crt"),s.screen,s.town]
    var data: Dictionary = s.dump()
    s.restore(bytes_to_var(var_to_bytes(data)))
    test(data == s.dump(), "stable save")
    test(before == [s.ringing,s.objective,s.options("call"),s.options("crt"),s.screen,s.town],
        "same line, options and transport on reload")

func inspect(t: float) -> void:
    test(t>=s.time, "monotone test")
    F.until(s,t)
    var lines: PackedStringArray=s.screen.split("\n")
    test(lines.size()<=9, "CRT height")
    for row in lines: test(row.length()<=29,"CRT width "+row)

func unseen() -> void:
    inspect(955.)
    s.act("dial:2174")
    inspect(960.)
    test(s.ringing=="red" and "crossing" not in str(s.options("call")), "no bridge on an unanswered line")
    F.acts(s,["hangup","red","heard:bus_river_0","hangup","map","directory"])
    test("railroad" in str(s.history) and "apple bins" not in str(s.history),"bell alone")
    test("Replay Bus 7" in s.objective and "bridge" not in s.objective,"no unearned hazard")
    test("twice" not in s.options("radio:154.3").bridge_radio, "no double horn")
    F.acts(s,["dial:2174"])
    test("bridge" not in s.objective and "crossing" not in str(s.options("call")), "hazard is a player's inference")
    F.acts(s,["hangup","dial:3103"])
    inspect(1320.)
    var offered: String=str(s.options("call"))+str(s.options("radio:154.3"))
    test("oxygen" not in offered.to_lower() and "Pine Rest" not in offered,"no diagnosis while red rings")
    reload_line()
    F.acts(s,["hangup","red","heard:medic_bridge_1","hangup"])
    test("oxygen" in s.options("radio:154.3").fire_run and "both" in s.options("radio:154.3").fire_run,
        "diagnosis learned and crew cost stated")
    F.acts(s,["replay:bus","heard:bus_river_0","heard:bus_river_1","heard:bus_river_4","heard:bus_river_5"])
    test("00:10" in s.objective and "00:12" in s.objective,"patrol and cab have distinct cutoffs")
    test("packing" in s.options("radio:155.7").vega_bus and "twice" in s.options("radio:154.3").bridge_radio,
        "caller corroboration unlocked")
    inspect(1380.01)
    test("00:10" not in s.objective and "00:12" in s.objective,"expired patrol removed")
    F.acts(s,["dial:2174","bus_hazard","crossing:Quarry","crossing:Cider"])
    test("00:12" in s.options("call").bus_warn,"real deadline in the cab")
    reload_line()
    F.acts(s,["bus_warn","hangup","dial:3103"])
    test("Ask" in s.options("call").medic_go,"a blocked route is an enquiry")
    F.acts(s,["medic_go","heard:medic_taken_1","hangup"])
    test(s.state.medic_route=="" and "Fire 2" in s.objective, "declined route leaves a useful alternative")
    F.acts(s,["radio:154.3","fire_run"])
    test(s.state.medic_route=="catwalk","firefighters reached without briefing")


func escort() -> void:
    # The tape must anticipate the patrol's success. The living crew
    # cannot describe the bus as already on the Ridge before the ETA.
    inspect(1300.)
    F.acts(s,["red","heard:bus_river_0","heard:bus_river_1","hangup","map","pin:Cider"])
    inspect(1320.)
    F.acts(s,["red","heard:medic_bridge_1","hangup"])
    var before: Dictionary = s.dump()
    for ambulance in [true,false]:
        s.restore(before)
        if ambulance:
            F.acts(s,["dial:3103","medic_go","hangup"])
        inspect(1379.)
        F.acts(s,["radio:155.7","intercept"])
        test(s.state.records.medic=="medic_blocked" and not s._medic_safe(),"predicted cost of interception")
        inspect(1440.)
        test(s.town.vehicles["Bus 7"]=="low road" and s.state.intercept_eta==1499.,"patrol still in transit")
        s.act("dial:3103")
        test(s.state.voice!="medic_taken","no sighting before the escort arrives")
        if not ambulance:
            s.act("medic_go")
            test(s.state.voice=="medic_explain","Lenora explains the pipe without an early sighting")
        reload_line()
        F.acts(s,["hangup","radio:154.3","fire_run"])
        inspect(1499.)
        test(s.town.vehicles["Bus 7"]=="Ridge Cut","bus moves at the physical intercept")
    test(not s.town.available.fire and not s.town.available.police,"both teams committed")

func late_driver() -> void:
    inspect(1410.)
    F.acts(s,["red","heard:bus_river_0","heard:bus_river_1","hangup"])
    test(s.ringing=="red","another emergency waiting")
    F.acts(s,["red","heard:medic_bridge_1","hangup"])
    test("map" in s.objective and "00:12" in s.objective,"late first answer includes deadline")
    F.acts(s,["map","directory","dial:2174"])
    test(s.state.voice=="bus_repeat","Cal has already left the school")
    F.acts(s,["bus_clue","bus_hazard","crossing:Ridge","crossing:Cider","bus_warn","hangup"])
    test(s.state.records.medic=="medic_blocked","the ambulance's first prediction changes too")
    inspect(1512.01)
    test("RIDGE" not in s.screen and "6211" in s.screen,"only the clinic remains")
    F.acts(s,["beige","motel_clinic","hangup"])
    test(s.town.motel_rooms_requisitioned,"late clinic uses all beds")

func after_stamp(scenario: String) -> void:
    var start: float = {"missed":1512.1,"clinic":1561.,"too_late":1770.1,"silence":1860.1}[scenario]
    inspect(start)
    test(s.state.bus_result=="lost" and not s.state.read.has("bus"),"unanswered forecast committed")
    test("replay:bus" in s.options("crt") and "debrief:bus" in s.options("crt"),"both accounts accessible")
    if scenario!="silence":
        test(s.ringing=="red","answer latest active forecast")
        F.acts(s,["red","heard:medic_bridge_1","hangup"])
        test(s.state.read.has("medic") and not s.state.read.has("bus"),"expired call doesn't displace Lenora")
    F.acts(s,["replay:bus","heard:bus_river_0","heard:bus_river_1","debrief:bus"])
    test(s.state.voice=="bus_lost" and s.state.bus_result=="lost","Vega confirms the loss on tape")
    reload_line()
    if scenario in ["missed","clinic"]:
        test(s.ringing=="beige" and "6211" in s.screen,"van on both AC and battery")
        s.act("beige")
        var offer: String=s.options("call").motel_clinic
        test("all dry beds" in offer and "00:16:30" in offer,"visible price and clock on Ora's own line")
        if scenario=="missed":
            test("3103 BY 00:13" in s.screen,"both sources have their own numbers and cutoffs")
            F.acts(s,["hangup","dial:3103"])
            test("00:13" in s.options("call").medic_go,"Ridge can still be used by ambulance")
            inspect(1559.5)
            F.acts(s,["medic_go","hangup"])
            test(s.state.medic_route=="Ridge","last timely Ridge order")
        else:
            test("3103" not in s.screen, "only clinic available")
            F.acts(s,["motel_clinic","hangup"])
    else:
        if scenario=="too_late": test("No unit" in s.objective,"no false rescue")
        F.acts(s,["dial:3103","medic_go","hangup","dial:6211","motel_clinic","hangup"])
        test(s.state.medic_route=="" and "3103" not in s.screen,"late orders do nothing")
    F.acts(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    test(s.state.bus_result=="lost" and not s._bus_safe(),"no dispatch through a dead number")

func finish(scenario: String, extended: bool) -> void:
    var bus: bool = scenario in ["interrupted","escort","late"]
    var medic: bool = scenario not in ["too_late","silence"]
    inspect(1880.)
    test((s.state.bus_result=="saved")==bus and (s.state.medic_result=="saved")==medic,"opening toll")
    test("debrief:medic" in s.options("crt"),"oxygen report retained")
    if not s.power: s.act("breaker")
    inspect(1890.)
    F.acts(s,["red","heard:relay_shock_1","heard:relay_shock_3","hangup","radio:154.3","relay_guide",
        "heard:relay_guide_0","heard:relay_guide_1","photo","approach:orchard","radio:155.7","relay_police"])
    if scenario=="escort":
        test(s.state.relay_eta<0 and "cut power" in s.objective.to_lower(),"the breaker can help when crews are busy")
        s.act("breaker")
    inspect(2430.)
    test(s.state.relay_result=="saved","can help Tess after any opening")
    reload_line()
    if extended:
        if not s.power: s.act("breaker")
        var toll := (0 if bus else 10)+int(not medic)
        test(s.state.casualties==toll,"transfer counts driver, children and patient")
        F.route(s)
        test(s.state.casualties==toll and s.state.results.size()==26,"later calls all reachable")
        test(s.ending_id==("long_book" if bus else "county_line"),"full ending "+s.ending_id)
    else:
        inspect(2460.)
        F.acts(s,["red","heard:self_0","hangup"])
        s.tick(3.)
        F.acts(s,["door","hold"])
        test(s.ending_id=="" and s._seen("door_hold"),"a held door leaves the night running")
        s.tick(Demo.SELF+Demo.LEAD-s.time)
        var expected: String = {"interrupted":"nine_minutes","escort":"no_carrier","late":"folding_chairs"}.get(scenario,"low_water")
        test(s.ending_id==expected,"standalone ending "+s.ending_id)
    outcomes[s.ending_id]=outcomes.get(s.ending_id,0)+1

func _initialize() -> void:
    for extended in [false,true]:
        for dark in [false,true]:
            for scenario in SCENARIOS:
                name="%s %s %s"%["Extended" if extended else "Demo","battery" if dark else "grid",scenario]
                s=Campaign.new() if extended else Demo.new()
                if dark: s.act("breaker")
                match scenario:
                    "interrupted": unseen()
                    "escort": escort()
                    "late": late_driver()
                    _: after_stamp(scenario)
                finish(scenario,extended)
    print("First calls • %d checks • %d failures • "%[checks,failures],outcomes)
    quit(int(failures!=0))
