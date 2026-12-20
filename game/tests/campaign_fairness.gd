extends SceneTree
## Isolate each late emergency with synthetic histories and unavailable units.
## Predicates are checked abstractly. Interventions use the real equipment API.
## campaign_test.gd separately follows whole routes from 23:47.
const Campaign = preload("res://campaign/campaign.gd")
const F = preload("res://tests/campaign_fixture.gd")
const DELIBERATION := 210.0
var checks := 0
var failures := 0
var boards := 0
var histories := 0
var boundaries := 0
var s
var blank: Dictionary

func verify(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        if failures < 20:
            printerr("FAIL ", s.time, " ", label)

func _initialize() -> void:
    s = Campaign.new()
    blank = s.dump()
    _board_topologies()
    _moving_crest()
    for id in s.book:
        _adverse_histories(id)
        for choice in s.book[id].choices:
            if choice.get("eta",0.0) > 0:
                _departure_cutoffs(id,choice,false)
                if choice.has("wet_penalty"):
                    _departure_cutoffs(id,choice,true)
            if choice.has("unit"):
                _responder_release(id,choice)
    print("Campaign fairness • %d boards • %d local histories • %d ETA boundaries • %d checks • %d failures" % [boards,histories,boundaries,checks,failures])
    quit(int(failures > 0))

func _board_topologies() -> void:
    s.tick(2430)
    F.acts(s,["archive","dial:0037","hangup"])
    verify(s._evidence()==2,"exactly two proofs available for the reverse pair")
    s.state.door_reply="open"
    _wire(0,0)
    verify(boards==13327,"all injective partial matchings of six sources and outputs")
    s.restore(blank)

func _wire(i: int, occupied: int) -> void:
    var b: Array = s.state.patch
    if i<6:
        for destination in range(7):
            var bit: int = 0 if destination==0 else 1<<destination
            if (occupied & bit)==0:
                b[i]=destination
                _wire(i+1,occupied | bit)
        return
    boards+=1
    s.state.flags.dark_pair=false
    s.state.flags.final_dark=false
    s.state.power=true
    verify(s._solved("tower")==(b[4]==3),"live tower input")
    verify(s._solved("warning")==(b[4]==3 or b[5]==3),"live warning input")
    s.state.flags.dark_pair=true
    s.state.flags.final_dark=true
    verify(s._solved("tower")==(b[0]==3),"auxiliary tower input")
    verify(s._solved("warning")==(b[0]==3 or b[5]==3),"auxiliary warning input")
    verify(s._solved("party")==(b[5]==4),"party line")
    verify(s._solved("sign")==(b[3]==2),"store line")
    verify(s._solved("carbon")==(b[5]==5),"old board testimony")
    verify(s._solved("rescue")==(b[1]==1),"sheriff hardwire")
    verify(s._solved("hush")==(b[5]==6),"shunted old pair")
    verify(s._solved("copy")==(b[4]==5),"authenticated desk")
    var sacrifice: bool = b[4]==6 and b[5]==5
    verify(s._solved("last")==((b[4]==5 and b[5]==6) or sacrifice),"both final circuits")
    s.state.power=false
    verify(s._solved("lights")==(b[4]==6),"intruder's second feed")
    verify(s._solved("last")==sacrifice,"reverse pair on battery")

func _adverse_histories(id: String) -> void:
    # Enumerate the local truth assignments that the authoring rules inspect.
    # Includes combinations a previous incident might actually preclude.
    var independent := []
    var conditions: Array = s.book[id].rules.duplicate()
    for choice in s.book[id].choices:
        conditions.append(choice.get("needs",[]))
    for path in conditions:
        for test in path:
            var term: String = test.trim_prefix("!")
            if term=="flag:code" or term in independent:
                continue
            var kind: String = term.get_slice(":",0)
            if kind in ["flag","case"] or (kind=="door" and id!="self"):
                independent.append(term)
    s.restore(blank)
    s.tick(s.book[id].at+DELIBERATION)
    while s.ringing=="red":
        F.receive(s)
    for unit in Campaign.UNITS:
        s.state.units[unit].until=Campaign.FINISH
    var scenario: Dictionary = s.dump()
    for mask in range(1<<independent.size()):
        s.restore(scenario)
        for i in independent.size():
            var on := bool(mask & (1<<i))
            var parts: PackedStringArray = independent[i].split(":")
            match parts[0]:
                "case": s.state.results[parts[1]]="saved" if on else "lost"
                "door": s.state.door_reply=parts[1] if on else "silent"
                "flag":
                    s.state.flags[parts[1]]=on
                    if parts[1]=="spur_clear":
                        s.state.results.spur="saved" if on else "lost"
        s._reevaluate()
        s._refresh()
        var start: Dictionary = s.dump()
        var solved := false
        for path in s.book[id].rules:
            s.restore(start)
            _try_route(id,path)
            if not s._solved(id):
                continue
            verify(s.state.records[id]==s._future(id),id+" prediction reflects the intervention")
            F.until(s,s._deadline(id))
            if s.state.results[id]=="saved":
                solved=true
                break
        histories+=1
        verify(solved,"%s after %ds with responders unavailable • %s / %d" % [id,DELIBERATION,independent,mask])

func _try_route(id: String, path: Array) -> void:
    # All local cases must have a solution even after three and a half minutes
    # of investigation. Read evidence and set equipment before issuing orders.
    var order := ""
    for term in path:
        var value: String = term.get_slice(":",1)
        match term.get_slice(":",0):
            "order": order=value
            "seen": s.act(value)
            "gate": s.act("telemetry:"+value)
            "patch": s.act(term)
            "door":
                if id=="self":
                    F.command(s,id,value)
            "power": F.command(s,id,"on")
            "!power": F.command(s,id,"off")
            "flag":
                if value=="code" and not s._flag("code"):
                    if s.ringing=="beige":
                        F.receive(s)
                    F.acts(s,["archive","relief","dial:0037","hangup"])
    if order!="" and not s._solved(id):
        F.command(s,id,order)

func _prepare_departure(id: String, route: Dictionary, wet: bool, at: float) -> void:
    s.restore(blank)
    s.tick(at)
    while s.ringing=="red":
        F.receive(s)
    for term in route.get("needs",[]):
        s.state.flags[term.get_slice(":",1)]=not term.begins_with("!")
    for unit in Campaign.UNITS:
        s.state.units[unit].until=0.0
    if id=="ward":
        s.act("telemetry:1")
    if id=="gravel" and route.id=="spur":
        s.state.results.spur="saved"
        s.state.flags.mill_wet=false
    if route.has("wet_penalty"):
        s.state.flags.camp_wet=wet
        if "release" in s.state.active:
            s.act("telemetry:3")
    s._reevaluate()
    s._refresh()

func _departure_cutoffs(id: String, route: Dictionary, wet: bool) -> void:
    var latest: float = s._deadline(id)-route.eta-(route.get("wet_penalty",0.0) if wet else 0.0)
    var code: String = "order:"+id+":"+route.id
    for offset in [-0.001,0.0,0.001]:
        _prepare_departure(id,route,wet,latest+offset)
        var offers: Dictionary = s._offers(route.via)
        var label: String = offers.get(code,"")
        boundaries+=1
        verify(not label.is_empty() and label.contains("too late")==bool(offset>0),code+" departure label")
        verify(F.command(s,id,route.id),code+" offered")
        verify(s.state.orders.has(id)==bool(offset<=0),code+" timing enforced")
        if s.state.orders.has(id):
            verify(is_equal_approx(s.state.orders[id].eta,s._deadline(id)+offset),code+" arrival")
            if offset==0.0:
                F.until(s,s._deadline(id))
                verify(s._seen("arrived:"+id),code+" arrival logged on deadline")
        elif route.has("unit"):
            verify(s._free(route.unit),code+" late response does not spend the unit")

func _responder_release(id: String, route: Dictionary) -> void:
    _prepare_departure(id,route,false,s.book[id].at+0.375)
    var tag: String = id+" / "+route.id+" fractional release"
    verify(F.command(s,id,route.id),tag+" offered")
    var unit: String = route.unit
    var release: float = s.state.units[unit].until
    verify(release>s.time,tag+" assigned")
    F.until(s,release-0.001)
    verify(not s.town.available[unit],tag+" busy")
    F.until(s,release)
    verify(s.town.available[unit] and s._free(unit),tag+" available")
    var before: Dictionary = s.town
    s.restore(s.dump())
    verify(before==s.town,tag+" save parity")

func _moving_crest() -> void:
    s.restore(blank)
    F.opening(s)
    F.route(s,"camp")
    F.respond(s,"camp",["engine"])
    verify(s.state.orders.camp.eta==4095.0,"engine starts on dry approach")
    s.act("telemetry:3")
    verify(s.state.orders.camp.eta==4155.0,"south side flooded after departure")
    verify(s.state.units.fire.until==4515.0,"changed ETA delays availability")
    s.act("telemetry:1")
    verify(not s._solved("camp") and "Bea" in s.objective,"north closes engine route")
    s.act("telemetry:2")
    verify(s._solved("camp") and s.state.orders.camp.eta==4095.0,"can reopen Ridge before crest")
    s.act("telemetry:0")
    verify(not s._solved("camp"),"dam overflow cuts off engine")
    s.act("telemetry:3")
    F.until(s,3840.0)
    s.act("telemetry:1")
    verify(s.state.orders.camp.eta==4155.0,"post-crest change cannot drain the road")
    verify(s.town.roads.Ridge=="open" and s.town.roads["Fir Bend"]=="flooded","Ridge open for detour")
    F.until(s,4095.0)
    verify(not s._seen("arrived:camp"),"retired ETA did not trigger")
    F.until(s,4155.0)
    verify(s._seen("arrived:camp"),"fire crew arrived after detour")

    for gate in ["telemetry:0","telemetry:1"]:
        for early in [false,true]:
            s.restore(blank)
            F.opening(s)
            F.route(s,"camp")
            F.respond(s,"camp",["engine"])
            F.until(s,3795.125)
            s.act(gate)
            verify("order:camp:trail" in s._offers("4419"),"civilian route during forecast change")
            verify(s.state.records.camp=="c2_camp_danger","uncontrolled spill never claims SOUTH was selected")
            if early:
                verify(F.command(s,"camp","trail"),"can withdraw engine for local van")
            else:
                F.until(s,3840.0)
                verify("camp" not in s.state.orders,"blocked response withdrawn at crest")
                verify("Bea" in s.objective,"aid on east bank after closure")
            verify(s.town.vehicles["Fire 2"]=="To Fire 2","engine backtracks to station")
            var home: float = s.time + (s.time-3735.0)
            verify(s.state.units.fire.until==home,"actual return travel")
            s.restore(s.dump())
            F.until(s,home-.001)
            verify(not s.town.available.fire,"engine stays busy on return")
            F.until(s,home)
            verify(s.town.available.fire and s.town.vehicles["Fire 2"]=="Fire 2","returned to base")
            verify(s._flag("ridge_wet") and s.town.roads.Ridge=="flooded","closure committed")
            s.act("telemetry:2")
            verify("order:camp:engine" not in s._offers("154.3"),"too late to reopen road")
            if early:
                verify(s.state.orders.camp.id=="trail","crest keeps replacement driver")
            else:
                verify(F.command(s,"camp","trail"),"local van even after engine returned")
            F.until(s,s._deadline("camp"))
            verify(s._flag("camp_clear") and s.state.orders.camp.id=="trail","van reached the campers")
            verify(s.state.seen["arrived:camp"]==s.state.orders.camp.eta,"no ghost arrival from recalled engine")
