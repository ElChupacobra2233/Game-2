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
    verify(s.options("crt")["mail:"+id].ends_with("PART"),id+" interrupted after pickup")
    reload_point(id+" unfinished")
    hear_last(s.state.messages[id])
    verify(s.options("crt")["mail:"+id].ends_with("PLAY"),id+" heard after return")
    s.act("mail_back")
    reload_point(id+" answer retained")

func hear_last(row:Dictionary) -> void:
    var take:String=row.scene
    var last:="%s_%d" % [take,s._clips[take].size()-1]
    verify(s.listens_for(last),take+" terminal caption registered")
    s.act("heard:"+last)

func after_standby() -> void:
    # Pick up and hang up before the request. Bea's message
    # can still reach the shed after repeated waits in a different chapter.
    s.restore(calls.c2_baby)
    F.until(s,4460.)
    F.acts(s,["beige","hangup"])
    verify(not s._seen("word_requested") and "packing shed" not in s.objective,"no unspoken request")
    s.act("dial:6550")
    verify(s.options("call").get("deliver:sol")=="Pass on Bea’s message","experienced caller can still act")
    s.act("hangup")
    var departure:=s.dump()
    var jumps:=0
    while s.time<s.book.gravel.at and jumps<30:
        if s.ringing=="red":
            var emergency:String=s.state.active.back()
            F.respond(s,emergency,F.BEST[emergency])
        if s.ringing=="beige":
            F.receive(s)
        var prior:=s.time
        s.act("advance")
        jumps+=1
        if prior==s.time: break
    verify(s.time==s.book.gravel.at and jumps>5,"cross two handovers on standby")
    F.receive(s)
    F.until(s,s._deadline("gravel")-30.)
    F.receive(s)
    verify("mailbox" in s.objective and "Bea" in s.objective,"name the unfinished callback after travel closes")
    verify("1 partial" in s.options("crt").get("mailbox",""),"one unfinished conversation survives")
    s.act("mailbox")
    var caption:String=s.options("crt").get("mail:c2_baby","")
    verify("BEA" in caption and "PART" in caption,"find the person in messages")
    s.act("mail:c2_baby")
    s.act("heard:c2_baby_0_0")
    reload_point("Bea interrupted again")
    verify(not s._seen("word_requested") and "PART" in s.options("crt")["mail:c2_baby"],"first line leaves invitation intact")
    var before:=s.dump()
    hear_last(s.state.messages.c2_baby)
    verify(s._seen("word_requested") and "PLAY" in s.options("crt")["mail:c2_baby"],"finish reply after standby")
    F.acts(s,["mail_back","dial:6550"])
    verify("Sol" in s.options("call")["deliver:sol"],"message available by name")
    F.acts(s,["deliver:sol","hangup"])
    F.until(s,s._deadline("gravel"))
    verify(s.state.results.gravel=="saved" and s._flag("word_delivered"),"late follow-through saves Sol")
    s.restore(before)
    F.until(s,s._deadline("gravel"))
    hear_last(s.state.messages.c2_baby)
    verify(not s._delivery_available() and not s._seen("word_requested"),"no expired assignment on late playback")
    s.restore(departure)
    F.acts(s,["dial:6550","deliver:sol","hangup","mailbox","mail:c2_baby"])
    hear_last(s.state.messages.c2_baby)
    verify(s._flag("word_delivered") and not s._seen("word_requested"),"actions prior to hearing do not generate a duplicate request")

func simultaneous_questions() -> void:
    # An operator who waited through every suggested interval can recover
    # several stories from one caller. The archive needs more than a time.
    s.restore(forecasts.roll)
    F.respond(s,"roll",F.BEST.roll)
    s.act("dub:matched")
    for prompt in s._checkins.values():
        var via:String=prompt.via
        var contact:String=("radio:" if "." in via else "dial:")+via
        F.acts(s,[contact,"personal:"+prompt.id,"hangup"])
    verify(s.state.checkins.size()==s._checkins.size(),"every eligible topic recovered")
    verify("14 partial" in s.options("crt").get("mailbox",""),"interrupted personal count")
    s.act("mailbox")
    reload_point("fourteen interrupted conversations")
    var complete:=s.options("crt")
    s.act("mail_tapes")
    var tapes:=s.options("crt")
    verify(tapes.keys()==["mail_back","mail_all","transfer:6","transfer:5","transfer:4","transfer:3","transfer:2"],
        "at most six steps to the oldest briefing")
    reload_point("filtered on field tapes")
    s.act("mail_all")
    verify(s.options("crt")==complete,"restore all recorded conversations")
    F.acts(s,["mail_tapes","skip_cancel","mailbox"])
    verify(s.options("crt")==complete,"re-open the full archive after leaving the CRT")
    var labels:=[]
    for prompt in s._checkins.values():
        var code:String="mail:"+prompt.id
        var label:String=s.options("crt").get(code,"")
        verify(label not in labels and label.length()==36 and prompt.topic in label and prompt.via in label,
            "distinguish same-time conversations "+prompt.id)
        labels.append(label)
        s.act(code)
        var stored:Dictionary=s.state.checkins[prompt.id]
        verify(s.state.voice==stored.scene and label.ends_with("PART"),"correct take "+prompt.id)
        hear_last(stored)
        verify(s.options("crt")[code].ends_with("PLAY"),"finish "+prompt.id)
        s.act(code)
        verify(s.options("crt")[code].ends_with("PLAY"),"interrupted repeat does not undo listening")
    s.act("mail_back")
    verify("partial" not in s.options("crt").mailbox,"all interrupted topics heard")
    reload_point("completed conversations")

func field_tapes() -> void:
    # An older save knows the handover clock and who came out of the
    # exchange. Neither the current breaker nor later calls can change it.
    for relay in ["patrol","blackout","none"]:
        s.restore(blank)
        F.opening(s,"call","crew",relay)
        var issued:Dictionary={}
        for chapter in range(2,7):
            var time:float=Campaign.TRANSITIONS[chapter-1]
            F.until(s,time)
            var name:String=Campaign.HANDOVER[chapter-1]
            var cues: Array=[]
            for i in s._clips[name].size():
                cues.append("%s_%d"%[name,i])
            if chapter==2 and relay=="none":
                cues.append_array(["c2_transfer_loss_0","c2_transfer_loss_1"])
            issued[chapter]=cues
            lines.clear()
            s.act("brief")
            verify(lines==cues,"complete current handover "+name+" / "+relay)
            s.act("breaker")
            s.act("mailbox")
            var menu:Dictionary=s.options("crt")
            verify(("mail_tapes" in menu)==(s.state.messages.size()+chapter-1>8),
                "offer shorter view only in a long inbox")
            if chapter==2:
                s.act("mail_tapes")
                verify(not s.state.tapes_only and s.options("crt")==menu,"ignore a stale filter key")
            var last:="99:99:99"
            for code in menu:
                if code in ["mail_back","mail_tapes"]: continue
                var label:String=menu[code]
                verify(label.left(8)<last,"chronological dispatch times "+label)
                last=label.left(8)
            reload_point("transfer archive "+name)
            for index in range(1,8):
                var code:="transfer:%d"%index
                var issued_here:=issued.has(index)
                verify(menu.has(code)==issued_here,"no future instruction "+code)
                if issued_here:
                    var stamp:=s._clock(Campaign.TRANSITIONS[index-1],true)
                    var line:String=menu[code]
                    verify(line.length()==36 and line.begins_with(stamp) and line.ends_with("TAPE"),"immutable stamp "+line)
                var before:=s.dump()
                lines.clear()
                impacts.clear()
                s.act(code)
                verify(lines==issued.get(index,[]) and impacts.is_empty(),"only the selected take "+code)
                before.state.voice=s.state.voice
                verify(before==s.dump(),"recordings cannot operate the board "+code)
                # Finishing June's line can record her wedding detail. Replays
                # must keep the first receipt and cannot issue an order or log
                # a second report. Starting the tape alone earns nothing.
                for cue in lines:
                    var wedding:bool=cue=="c2_transfer_3"
                    verify(s.listens_for(cue)==wedding,"only June's handover detail has a receipt "+cue)
                    if wedding:
                        var receipt:String="heard:"+cue
                        if not before.state.seen.has(receipt):
                            before.state.seen[receipt]=before.time
                        s.act(receipt)
                        verify(s.dump()==before and impacts.is_empty() and lines==issued.get(index,[]),
                            "hearing June can only record the first evidence time "+name)
            s.act("mail_back")
            lines.clear()
            s.act("transfer:2")
            verify(lines.is_empty(),"stale command outside Messages")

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
        verify(s.state.results.size()==26 and s.state.records.size()==29,line+" all stamps")
        # Three open names get as far as the messages, beside every caller of the night.
        var silent:Array=s.state.messages.keys().filter(func(key): return key.begins_with("open:"))
        verify(s.state.messages.size()-silent.size()==14 and silent.size()==3,line+" all messages")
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

func legacy_contact() -> void:
    # Old builds had no pending marker and could already have spent the
    # fallback after the stamp. Restore each shape through the normal API.
    var expiry:=s._deadline("self")
    s.restore(forecasts.self)
    F.until(s,expiry-1.)
    s.act("red")
    F.until(s,expiry+.125)
    var old:=s.dump()
    old.state.seen.erase("whisper_pending")
    old.state.seen.erase("whisper_start")
    old.state.knock_eta=expiry+7.
    for live in [false,true]:
        var data:=old.duplicate(true)
        if not live: data.state.contact=""
        s.restore(data)
        impacts.clear()
        s.resume_whisper([{"id":"self_0"}])
        F.acts(s,["heard:self_0","hangup"])
        F.until(s,expiry+8.)
        verify(impacts.count("knock")==int(live) and s._seen("late_knock")==live,
            "recover an old live handset without promoting an archive")
        verify(not s._seen("knocked") and s.horror==4,"no visitor from legacy handset")
    old.time=expiry+8.
    old.state.contact=""
    old.state.seen.knocked=old.state.knock_eta
    for seen in [false,true]:
        var data:=old.duplicate(true)
        if seen: data.state.seen.double=expiry+7.5
        s.restore(data)
        impacts.clear()
        s.act("peephole")
        s.tick(4.)
        verify(s._seen("double")==seen and s.horror==4,"preserve only an existing sighting")
        verify(not s._seen("knocked") and impacts.count("knock")==0 and s.state.knock_eta<0.,
            "old spent fallback stays retired")
        reload_point("normalized legacy contact")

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
        if margin<=3.: verify(demo.state.knock_eta<0.,"retire overdue standalone knock")
    var dropped:=preload("res://sim/shift.gd").new()
    dropped.tick(dropped.SELF+dropped.LEAD-1.)
    F.acts(dropped,["red","hangup"])
    dropped.tick(1.)
    verify(dropped.state.knock_eta<0. and not dropped._seen("whisper_pending"),"retire standalone fallback")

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
    after_standby()
    simultaneous_questions()
    unattended()
    last_second()
    standalone()
    legacy_contact()
    field_tapes()
    print("Busy lines • %d held forecasts • %d missed calls • %d restored waits • %d checks • %d failures"%[held,calls.size(),waits,checks,errors])
    quit(int(errors>0))
