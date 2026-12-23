extends SceneTree
## Nine minutes behind a held bolt. The answer at the door starts the wait,
## the stamp on the call ends it, and the desk stays in service between.
const Shift = preload("res://sim/shift.gd")
const STAMP := Shift.SELF+Shift.LEAD
const CAL := ["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]
var checked := 0
var errors := 0
var voices := []
var effects := []
var s := Shift.new()

func verify(ok:bool, detail:String) -> void:
    checked += 1
    if not ok:
        errors += 1
        printerr("Held door: ",detail)

func run(actions:Array) -> void:
    for id in actions:
        if id is String:
            s.act(id)
        else:
            verify(id>=s.time,"time moves forward")
            s.tick(id-s.time)

func reload() -> void:
    s.restore(bytes_to_var(var_to_bytes(s.dump())))

## Everybody safe, the last whisper heard and somebody at the door.
func knocked() -> void:
    s.restore(Shift.new().dump())
    run([960,"red","hangup"]+CAL+[1320,"red","hangup","radio:154.3","fire_run",
        1890,"red","hangup","photo","approach:orchard","relay_police","archive","radio:150.9","dead_air",
        Shift.SELF,"red","heard:self_0","hangup",Shift.SELF+3.])
    voices.clear()
    effects.clear()

func _answer() -> void:
    knocked()
    var waiting := s.dump()
    verify("looking is optional" in s.objective and not s.options("crt").has("sit"),"no wait before the answer")
    run(["hold"])
    verify(s.ending=="" and s.ending_id=="" and s.time==Shift.SELF+3.,"the night goes on")
    verify(s.objective=="Bolt on. The call was stamped 00:37:00. Wait at the desk.","the reason to wait")
    verify("Wait at the desk" in s.objective and "peephole" not in s.objective,"no further question")
    verify(s.history.back().ends_with("Front door   /   bolt held"),"one line in the log")
    verify(voices.is_empty() and effects.is_empty(),"nobody has tried the door yet")
    verify(s.options("door").keys()==["open","readback"],"the other answers stay open")
    verify(s.state.seen.door_hold==s.time and s.state.choices.back().id!="hold","the stamp files the answer, not the hand on the bolt")
    var rows := s.history.size()
    run(["hold","hold"])
    verify(s.history.size()==rows and s.ending=="","one bolt, one answer")
    var before := s.dump()
    verify(s.options("crt").get("sit","")=="Sit and wait for 00:37:00" and not s.options("crt").has("advance"),"nothing left to jump to")
    run(["sit","advance"])
    verify(s.dump()==before and s.time==Shift.SELF+3.,"the chair passes no time")
    reload()
    verify(s.dump()==before and "00:37:00" in s.objective and not s.options("door").has("hold"),"a save keeps the answer")
    # A night saved before anybody could wait has no such mark.
    s.restore(waiting)
    verify(s.options("door").has("hold") and "looking is optional" in s.objective,"an older save asks again")

func _stamp() -> void:
    for step in [.016,.1,.35,1.,7.3,95.,540.,4000.]:
        knocked()
        run(["hold"])
        var late := false
        while s.ending=="" and s.time<STAMP:
            s.tick(step)
            late = late or (s.ending!="" and s.time!=STAMP)
        verify(not late and s.time==STAMP and s.ending_id=="nine_minutes","steps of %s end on the stamp" % step)
        verify(s.history.back().begins_with("00:37:00") and s.state.choices.back().id=="hold","filed at 00:37 in steps of %s" % step)
        verify(effects.count("knock")==0 and s.options("door").is_empty(),"no second visitor, no second answer")
    # An unanswered door is the same door. Nobody has to say so.
    knocked()
    run([STAMP])
    verify(s.time==STAMP and s.ending_id=="nine_minutes","left alone, the bolt holds too")

func _afterwards() -> void:
    for reply in ["open","readback"]:
        for at in [Shift.SELF+3.,2700.,2979.9,STAMP-.01]:
            knocked()
            run(["hold",at,reply])
            verify(s.time==at and s.ending_id==("relief" if reply=="open" else "first_entry"),"%s after all, at once" % reply)
            var told: String = s.ending.to_lower()
            for word in ["he","she","him","her","his","hers"]:
                verify(reply!="open" or RegEx.create_from_string("\\b"+word+"\\b").search(told)==null,"the report leaves open who came in: "+word)
    # The first look has always been worth a sentence. After the answer the
    # glass is only glass.
    knocked()
    run(["peephole","hold","peephole"])
    verify(voices==["behind_0"] and s._seen("double"),"a look before the answer")
    knocked()
    run(["hold","peephole",2600,"peephole"])
    verify(voices.is_empty() and not s._seen("double"),"a look after it stays silent")
    verify(s.options("door").open=="Unbolt the door and let them in","still nobody she knows")
    s.restore(Shift.new().dump())
    run(["hold",2000,"hold"])
    verify(not s._seen("door_hold") and "Bolt on" not in s.objective,"no answer without a knock")

func _desk() -> void:
    knocked()
    run(["hold"])
    for call in ["dial:6211","dial:3103","dial:0009","dial:2174","radio:155.7","radio:154.3","radio:150.9","replay:self","replay:bus","archive","photo","notes","map"]:
        var time := s.time
        run([call])
        verify(s.ending=="" and s.time==time and "Wait at the desk" in s.objective,"%s leaves the wait alone" % call)
        run(["hangup",s.time+25.])
        verify(s.ending=="" and "Wait at the desk" in s.objective,"after %s back to the wait" % call)
        reload()
    verify(voices.size()>6,"the county still answers")
    run(["red"])
    verify(s.state.contact=="red" and s.ending=="","the open line can be lifted")
    run(["hangup","breaker",STAMP-1.])
    verify(s.ending=="" and not s.state.power,"in the dark as well")
    run([STAMP])
    verify(s.ending_id=="nine_minutes","busy hands change nothing")

func _initialize() -> void:
    s.line.connect(func(id,_who,_caption): voices.append(id))
    s.effect.connect(func(id): effects.append(id))
    _answer()
    _stamp()
    _afterwards()
    _desk()
    print("Held door • %d checks • %d failures" % [checked,errors])
    quit(int(errors>0))
