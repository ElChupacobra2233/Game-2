extends SceneTree
## The window is a private, optional cue. Exercise the public clock and
## call controls in the standalone edition, including the transfer save.
const Shift = preload("res://sim/shift.gd")
const Echo = preload("res://afterimage/echo.gd")
const CAL := ["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]
const WARNING := "Don't look out the window. He'll know you can see him."
var checked := 0
var errors := 0
var voices := []
var s := Shift.new()

func verify(ok:bool, detail:String) -> void:
    checked += 1
    if not ok:
        errors += 1
        printerr("Window: ",detail)

func run(actions:Array) -> void:
    for id in actions:
        if id is String:
            s.act(id)
        else:
            verify(id>=s.time,"time moves forward")
            s.tick(id-s.time)

func fresh(route:String) -> void:
    s.restore(Shift.new().dump())
    run([960,"red","hangup"])
    match route:
        "call": run(CAL)
        "deputy": run(["map","pin:Cider","radio:155.7","intercept"])
        "wrong": run(["dial:2174","bus_hazard","crossing:Cider","bus_wrong","hangup"])

func opportunity(allowed:bool, detail:String) -> void:
    verify(s.window_open()==allowed,detail+" at "+str(s.time))
    if not allowed:
        var before := s.dump()
        s.act("window_warning")
        verify(before==s.dump(),"ignored "+detail)

func _display() -> void:
    var traces := []
    s.trace.connect(func(id): traces.append(id))
    verify(s.latest_forecast().is_empty(),"no advance knowledge")
    run(["photo","peephole",960])
    verify(s.latest_forecast()=={"id":"bus","label":"BUS 7","at":960.0,"stamp":1500.0,
        "time":"00:12:00","answered":false,"changed":false},"original field stamp")
    run(["red","hangup"])
    run(CAL)
    var record := s.latest_forecast()
    verify(record.answered and record.changed and record.id=="bus","answered recording revised")
    run(["photo","peephole",1320])
    verify(traces==[],"no early cue")
    run(["replay:bus"])
    verify(s.latest_forecast().id=="medic" and not s.latest_forecast().answered,"latest transmission stays first")
    run(["red","hangup","photo","peephole","photo","peephole"])
    verify(traces==["breath","wet_step"],"one opportunity per observation")
    s.restore(bytes_to_var(var_to_bytes(s.dump())))
    run([1890,"photo","peephole"])
    verify(traces.size()==2,"no repeated cue after restore or escalation")
    verify(s.speaker_label("Operator")=="Return line","uncertain identity")
    for who in ["","Cal","Lenora","You","Tess"]:
        verify(s.speaker_label(who)==who,"known speaker "+who)
    run([2460,"red","heard:self_0","hangup",2463,"peephole"])
    verify(s.speaker_label("Operator")=="Operator","physical reveal")
    verify(s.latest_forecast().time=="00:37:00","standalone stamp")
    fresh("call")
    run([2460,"red","heard:self_0","hangup",2463,"open"])
    verify(s.speaker_label("Operator")=="Operator","admission without peephole")

func _first() -> void:
    fresh("call")
    run([1154.99])
    opportunity(false,"opening investigation window")
    run([1155])
    opportunity(true,"first opportunity")
    var save := s.dump()
    run(["dial:2174"])
    opportunity(false,"live call")
    run(["hangup","breaker"])
    opportunity(false,"emergency power")
    run(["breaker","red"])
    opportunity(true,"open red line")
    s.restore(save)
    run(["replay:bus"])
    opportunity(true,"safe tape")
    var before := s.dump()
    voices.clear()
    run(["window_warning","window_warning"])
    verify(voices==[["window_warning_0","You",WARNING]],"one whispered line")
    verify(s.window_present(),"headlights can follow")
    var after := s.dump()
    after.state.seen.erase("window_warning")
    after.state.voice = before.state.voice
    verify(after==before,"no change to callers, reports, forecast, survival or equipment")
    var resumed:Dictionary = bytes_to_var(var_to_bytes(s.dump()))
    s.restore(resumed)
    opportunity(false,"no repeats on load")
    run(["breaker"])
    verify(not s.window_present(),"cut power cancels the picture")
    s.restore(resumed)
    run([1200.01])
    verify(not s.window_present(),"picture cannot repeat later")
    s.restore(save)
    run([1290])
    opportunity(true,"window leaves thirty seconds")
    run([1290.01])
    opportunity(false,"medic lead protected")
    run([1320,"red","hangup"])
    opportunity(false,"unresolved medic")
    for route in ["deputy","wrong","missed"]:
        fresh(route)
        run([1170])
        opportunity(false,"Vega occupied or bus lost "+route)

func _second() -> void:
    fresh("call")
    run([1320,"red","hangup",1545])
    opportunity(false,"urgent clinic response")
    run(["beige","motel_clinic","hangup"])
    opportunity(true,"clinic en route")
    run([s.state.medic_eta-35])
    opportunity(false,"protect van report")
    run([s.state.medic_eta+25])
    opportunity(true,"clinic cleared")
    fresh("call")
    run([1320,"red","hangup","radio:154.3","fire_run",1544.99])
    opportunity(false,"protect Cal's confirmation")
    run([1545])
    opportunity(true,"after confirmation")
    run([1644])
    opportunity(true,"before Fire 2 arrives")
    run([1644.01])
    opportunity(false,"arrival buffer begins")
    run([1680])
    opportunity(false,"crew report")
    run([1705])
    opportunity(true,"after crew report")
    run([1830])
    opportunity(true,"last opportunity")
    run([1830.01])
    opportunity(false,"protect medical stamp")
    run([1890,"red","hangup","photo","approach:orchard","relay_police",2120])
    opportunity(false,"live patrol drive")
    run([2460,"red","heard:self_0","hangup",2463,"peephole"])
    opportunity(false,"canonical door")
    var echo := Echo.new()
    echo.setup()
    echo.record(s,"lamp")
    verify(echo.data.recent.is_empty() and echo.frame(s,true).is_empty(),"no campaign sounds in standalone")

func _open_receiver() -> void:
    fresh("call")
    run([1320,"red","hangup","radio:154.3","fire_run",1890,"red","hangup",1920])
    voices.clear()
    run(["red","hangup"])
    verify(voices.is_empty(),"the unanswered rescue needs the line")
    run(["photo","approach:orchard","radio:155.7","relay_police",1990])
    voices.clear()
    run(["red","hangup"])
    verify(voices.size()==3 and voices[0][0]=="exchange_0","the other desk answers once")
    s.restore(bytes_to_var(var_to_bytes(s.dump())))
    voices.clear()
    run(["red","hangup",2000,"red","hangup"])
    verify(voices.is_empty(),"quiet returns across a save")
    run(["dial:0009","operator"])
    verify(voices.size()>0 and voices.back()[1]=="Operator","0009 still reaches the other desk")
    voices.clear()
    run(["hangup","radio:150.9","operator"])
    verify(not voices.is_empty() and voices.back()[1]=="Operator","VHF still reaches the other desk")

func _endings() -> void:
    var reports := {}
    for route in ["call","wrong"]:
        fresh(route)
        run([1170,"replay:bus","window_warning",1320,"red","hangup"])
        var bus := s.dump()
        for rescue in ["crew","clinic","miss"]:
            s.restore(bus)
            if rescue=="crew":
                run(["radio:154.3","fire_run"])
            elif rescue=="clinic":
                run([1500,"beige","motel_clinic","hangup"])
            run([1720,"window_warning",1890,"red","hangup","photo","approach:orchard"])
            var medic := s.dump()
            for exchange in ["relay_police","breaker"]:
                s.restore(medic)
                run([exchange,"archive","radio:150.9","dead_air",2460,"red","heard:self_0","hangup",2463])
                var final := s.dump()
                for reply in ["open","hold","readback"]:
                    s.restore(final)
                    run([reply])
                    verify((s.ending_id=="")==(reply=="hold"),"only a held door waits for the stamp")
                    if reply=="hold": run([Shift.SELF+Shift.LEAD])
                    verify(s.ending_id!="","ending retained")
                    reports[s.ending_id]=true
    verify(reports.size()==8,"all standalone reports with window attempted "+str(reports))

func _initialize() -> void:
    s.line.connect(func(id,who,caption): voices.append([id,who,caption]))
    _display()
    _first()
    _second()
    _open_receiver()
    _endings()
    print("Window eligibility • %d checks • %d failures" % [checked, errors])
    quit(int(errors>0))
