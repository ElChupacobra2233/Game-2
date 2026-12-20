extends SceneTree
## Faults at the edge of an incident. The script uses the same controls as
## dispatch. Each scenario starts from a complete, ordinary typed snapshot.
const Campaign := preload("res://campaign/campaign.gd")
const F := preload("res://tests/campaign_fixture.gd")
var s := Campaign.new()
var blank := s.dump()
var forecasts := {}
var calls := {}
var lines := []
var impacts := []
var checks := 0
var errors := 0
var held := 0
var waits := 0

func verify(ok:bool, note:String) -> void:
    checks+=1
    if not ok:
        errors+=1
        if errors<=40:
            printerr("FAIL ",s._clock(s.time,true)," ",note," / ",s.objective)

func reload_point(label:String) -> void:
    var desk: Array = [s.ringing,s.incoming_number,s.objective,s.screen,s.options("crt"),s.options("call"),s.town]
    var snapshot: Dictionary = bytes_to_var(var_to_bytes(s.dump()))
    var counts := [lines.size(),impacts.size()]
    s.restore(snapshot)
    verify(snapshot==s.dump(),label+" no state lost")
    verify(desk==[s.ringing,s.incoming_number,s.objective,s.screen,s.options("crt"),s.options("call"),s.town],label+" reconnect desk")
    verify(counts==[lines.size(),impacts.size()],label+" no extra audio")

func itinerary() -> void:
    F.opening(s)
    var schedule := s.book.values()+s._callbacks.values()
    schedule.sort_custom(func(a,b): return a.at<b.at)
    for row in schedule:
        F.until(s,row.at-.125)
        if row.id in s.book:
            forecasts[row.id]=s.dump()
            F.respond(s,row.id,F.BEST[row.id])
        else:
            calls[row.id]=s.dump()
            F.until(s,row.at)
            F.receive(s)
    verify(forecasts.size()==26 and calls.size()==14,"every forecast and every routine callback")

func occupied(id:String, line:String, down:bool) -> void:
    s.restore(forecasts[id])
    var before:=s.power
    if down and before:
        s.act("breaker")
    var prior_power:=s.power
    s.act(line)
    var receiver:String=s.state.contact
    var label:=id+" with "+line
    var prior:int=s.state.records.size()
    verify(receiver!="",label+" in use")
    reload_point(label+" before transmission")
    F.until(s,s.book[id].at)
    verify(s.power==prior_power and s.town.local_line,label+" local circuits")
    verify(s.state.records.size()==prior+1 and id not in s.state.read,label+" unread record exactly once")
    verify(s.state.contact==receiver and s.ringing==("" if receiver=="red" else "red"),label+" wait on held red")
    if receiver=="red":
        verify("Hang up" in s.objective,label+" release guidance")
    reload_point(label+" after transmission")
    F.until(s,s.time+11.375)
    s.act("hangup")
    verify(s.ringing=="red",label+" ring restored")
    F.receive(s)
    verify(id in s.state.read and s.state.contact=="",label+" collect forecast")
    if s.power!=before: s.act("breaker")
    for action in F.BEST[id]:
        if not s._solved(id):
            verify(F.command(s,id,action),label+" rescue action "+action)
    verify(s._solved(id),label+" can rescue")
    reload_point(label+" after order")
    held+=1

func missed_message(id:String) -> void:
    s.restore(calls[id])
    var event:Dictionary=s._callbacks[s.time+.125]
    if s.power: s.act("breaker")
    s.act("dial:0009")
    F.until(s,event.at)
    verify(s.ringing=="" and s.state.contact=="0009",id+" second call held")
    verify(not s.state.messages[id].heard and s.state.incoming.id==id,id+" went to messages")
    var copy:Dictionary=s.state.messages[id].duplicate(true)
    reload_point(id+" busy on battery")
    var point:=s.dump()
    F.until(s,event.until-.125)
    s.act("hangup")
    if s._ready_to_wait():
        verify(s.ringing=="beige" and s.incoming_number==copy.number,id+" last fraction of ring")
        s.act("beige")
        verify(s.state.voice==copy.scene,id+" correct pickup")
    s.restore(point)
    F.until(s,event.until)
    s.act("hangup")
    verify(s.ringing!="beige" and s.state.messages[id]==copy,id+" missed while busy")
    s.act("breaker")
    s.act("mailbox")
    verify("mail:"+id in s.options("crt"),id+" available in inbox")
    reload_point(id+" message inbox")
    s.act("mail:"+id)
    verify(s.state.messages[id].heard and s.state.voice==copy.scene,id+" original answer")
    s.act("mail_back")
    reload_point(id+" answer retained")

func pending(id:String) -> void:
    s.restore(forecasts[id])
    F.until(s,s.book[id].at)
    F.receive(s)
    if "skip_request" not in s.options("crt"):
        return
    s.act("skip_request")
    reload_point(id+" wait dialog")
    var point:=s.dump()
    var now:=s.time
    var next:=s._next_incident()
    F.acts(s,["skip_cancel","skip_accept"])
    verify(s.time==now and not s.state.skip,id+" reject canceled wait")
    s.restore(point)
    s.act("skip_accept")
    verify(s.time==next and s.time>now and not s.state.skip,id+" one confirmed wait")
    reload_point(id+" jump")
    s.restore(point)
    F.until(s,next)
    verify(not s.state.skip,id+" retire old decision on incoming incident or result")
    s.act("skip_accept")
    verify(s.time==next,id+" stale wait cannot skip second case")
    waits+=1

func unattended() -> void:
    for line in ["red","dial:6211","dial:2174","dial:3103","dial:0009"]:
        s.restore(blank)
        F.acts(s,["breaker",line])
        for t in [960.,1460.,1500.,2430.,9675.,10215.,13125.]:
            F.until(s,t)
            reload_point(line+" running without mains")
        F.until(s,Campaign.FINISH)
        verify(s.state.results.size()==26 and s.state.records.size()==29 and s.state.messages.size()==14,line+" all stamps")
        verify(s.ending_id!="" and s.state.active.is_empty(),line+" no final lock")

func last_second() -> void:
    for path in ["heard","drop","in_flight","missed"]:
        for margin in [.125,1.,3.,3.125,7.5,8.,8.125,10.]:
            s.restore(forecasts.self)
            var expiry:=s._deadline("self")
            F.until(s,expiry-margin)
            impacts.clear()
            var label:String=path+" "+str(margin)
            var due:float=expiry-margin
            match path:
                "heard":
                    F.receive(s)
                    F.receive(s)
                    due+=3.
                "drop":
                    F.acts(s,["red","hangup"])
                    due+=8.
                "in_flight":
                    if margin>3.: continue
                    s.act("red")
                    due=expiry+3.5
            reload_point(label+" last answer")
            if due<expiry and path!="missed":
                F.until(s,due-.125)
                verify(s.options("door").is_empty(),label+" closed before knock")
                F.until(s,due)
                verify(s.options("door").has("hold"),label+" live choice")
            F.until(s,expiry)
            reload_point(label+" at stamp")
            if path=="in_flight":
                verify(s.state.knock_eta<0.,label+" no fallback on in-flight speech")
                s.resume_whisper([{"id":"self_0"}])
                F.until(s,expiry+.5)
                F.acts(s,["heard:self_0","hangup"])
            var ordinary:bool=due<expiry and path!="missed"
            var overdue:bool=due>=expiry and path in ["heard","in_flight"]
            if overdue and due>expiry:
                F.until(s,due-.125)
                verify(impacts.count("knock")==0,label+" no premature contact")
                reload_point(label+" before overdue knock")
                F.until(s,due)
            verify(impacts.count("knock")==int(ordinary or overdue),label+" sound count")
            verify(s._seen("knocked")==ordinary and s._seen("late_knock")==overdue,label+" no visitor on late answer")
            if ordinary or overdue:
                var key:="knocked" if ordinary else "late_knock"
                verify(s.state.seen[key]==due,label+" knock instant")
            else:
                verify(s.state.knock_eta<0.,label+" no stale timer")
                var old:=s.dump()
                old.state.knock_eta=expiry+8.
                s.restore(old)
                verify(s.state.knock_eta<0.,label+" retire legacy timer")
            F.until(s,expiry+9.)
            verify(s.state.door_reply=="silent" and s.options("door").is_empty(),label+" no late choice")
            verify(s.horror==(5 if ordinary else 4),label+" physical scene")
            reload_point(label+" closed incident")
            s.act("peephole")
            verify(s._seen("double")==ordinary,label+" visitor")
            if not s.power: s.act("breaker")
            verify("replay:self" in s.options("crt"),label+" original on tape")
            F.acts(s,["replay:self","heard:self_0","open","hold","readback"])
            s.tick(12.)
            verify(impacts.count("knock")==int(ordinary or overdue),label+" no duplicate or archived trigger")
            verify(s.state.door_reply=="silent",label+" stale door input")

func standalone() -> void:
    for margin in [1.,3.,3.125]:
        var demo:=preload("res://sim/shift.gd").new()
        impacts.clear()
        demo.effect.connect(func(id): impacts.append(id))
        demo.tick(demo.SELF+demo.LEAD-margin)
        F.acts(demo,["red","heard:self_0","hangup"])
        demo.tick(12.)
        verify(demo.ending_id=="low_water" and impacts.count("knock")==int(margin>3.),"standalone finishes once")
        verify(not demo._seen("late_knock"),"standalone has no next case")

func _initialize() -> void:
    s.effect.connect(func(id): impacts.append(id))
    s.line.connect(func(id,_speaker,_text): lines.append(id))
    itinerary()
    for id in s.book:
        for contact in ["red","dial:0009","dial:5036"]:
            for down in [false,true]:
                occupied(id,contact,down)
        pending(id)
    for id in calls: missed_message(id)
    unattended()
    last_second()
    standalone()
    print("Busy lines • %d held forecasts • %d missed calls • %d restored waits • %d checks • %d failures"%[held,calls.size(),waits,checks,errors])
    quit(int(errors>0))
