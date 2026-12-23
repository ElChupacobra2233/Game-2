extends SceneTree
## All 15 notch signatures and six combinations of custodians. Timeline
## progression and interactions go through the public campaign interface.
const Campaign = preload("res://campaign/campaign.gd")
const F = preload("res://tests/campaign_fixture.gd")
var checks := 0
var failures := 0
var routes := 0
var s
var original: Dictionary

func check(ok:bool,msg:String) -> void:
    checks += 1
    if not ok:
        failures += 1
        if failures <= 10:
            printerr("FAIL ",s.time," ",msg)

func restored() -> void:
    var data: Dictionary = bytes_to_var(var_to_bytes(s.dump()))
    var before: Array = [s.options("ticket"),s.objective,s.history.duplicate(),s.state.coat.duplicate(true)]
    s.restore(data)
    check(before==[s.options("ticket"),s.objective,s.history,s.state.coat],"exact receipt after restore")

func issue(mask:int) -> void:
    check(not s.options("ticket").has("coat:cut"),"need a signature")
    s.act("coat:cut")
    check(s.state.coat.stage=="blank","must mark ticket")
    for i in 4:
        if mask & (1<<i):
            var cmd := "coat:notch:%s" % i
            check(cmd in s.options("ticket"),"available notch "+cmd)
            s.act(cmd)
            check(not cmd in s.options("ticket"),"no double punch")
    check(s.state.coat.cuts==mask,"mask saved")
    restored()
    s.act("coat:cut")
    check(s.state.coat.stage=="cut" and s.state.coat.issued==s.time,"tagged once")
    F.acts(s,["coat:cut","coat:take","coat:pair","coat:align:0:0","coat:kit","coat:sent"])
    check(s.state.coat.stage=="cut" and s.state.coat.returned<0,"reject premature actions")

func retrieve() -> void:
    var c:Dictionary = s.state.coat
    check(c.stage=="floor" and c.out==c.returned+540,"future stamp")
    check("slipped" not in s.objective and "under the sill" not in str(s.history),
        "an unseen delivery leaves no journal entry or extra objective")
    restored()
    s.act("coat:take")
    check("wet ticket No. 582" in s.history.back(),"receipt logged at collection")
    F.acts(s,["coat:pair","coat:align:x:5","coat:align:30:12"])
    check(s.state.coat.stage=="paired" and s.state.coat.offset==[30,12],"compare through light")
    restored()
    F.acts(s,["coat:align:2:-7","coat:kept","coat:kit"])
    check(s.state.coat.stage=="matched" and s.state.coat.offset==[0,0],"register the edges")
    restored()

func invitation() -> void:
    var service = preload("res://incidents/entry_contact.gd").new()
    service.setup({})
    F.until(s,1890)
    F.receive(s)
    F.acts(s,["radio:154.3","relay_guide","photo","approach:orchard","radio:155.7","relay_police",
        "replay:relay","archive","dead_air"])
    F.until(s,1980)
    check("Kit" in service.task(s.objective),"coat before service test")
    F.until(s,2040)
    service.listening(s,true,false)
    F.until(s,2049)
    service.listening(s,true,false)
    check("Fitch" in service.task(s.objective),"blank coat leaves space for service message")
    service.select("entry:arm",s)
    check("plate" in service.task(s.objective),"armed plate takes priority")
    check("coat:notch:2" in s.options("ticket"),"coat remains available")

func handover() -> void:
    check("county" in s.objective.to_lower(),"show the handover terms at the stamp")
    check("CLAIM 582" in s.screen and "DESK/TAPE" in s.screen,"claim stays visible with the circuit")
    F.until(s,13155.0)
    check("Kit" in s.objective,"dry copy reminder in a lull")
    F.acts(s,["patch:5:6","patch:6:5"])
    check("stay on duty" in s.objective,"new patch reveals the cost immediately")
    F.until(s,13186.0)
    check("Kit" in s.objective,"reminder after the second patch")
    restored()
    F.until(s,13400.75)
    F.acts(s,["patch:5:5","patch:6:6","breaker"])
    check("main breaker" in s.objective,"a dark county pair names the breaker in the room")
    s.act("breaker")
    F.until(s,13439.0)
    check("Kit" in s.objective,"late claim invitation")
    F.until(s,13440.0)
    check("county" in s.objective.to_lower() and "CLAIM 582" in s.screen,"final minute belongs to relief")
    check(s.options("ticket").has("coat:kit"),"no deadline on the physical ticket")
    restored()

func old_register(reply:String, seen:bool) -> void:
    s.restore(original)
    F.opening(s)
    issue(9)
    F.route(s,"self",{"badge":[]})
    if seen: s.act("archive")
    F.respond(s,"self",[] if reply=="silent" else [reply])
    F.until(s,s._deadline("self"))
    check(s.state.door_reply==reply and s._seen("archive")==seen,"genuine register and door decisions")
    retrieve()
    F.until(s,s.book.copy.at)
    s.act("coat:sent")
    F.until(s,s._deadline("warning"))
    s.act("coat:kit")
    var side:="" if not seen else ("inside" if reply=="open" else "outside")
    check(s.state.coat.stage=="kit" and s.state.coat.get("ink","")==side,"original orientation "+reply)
    s.act("archive")
    check(s.state.coat.get("ink","")==side,"a late reading cannot add an impression")
    restored()

func _initialize() -> void:
    s = Campaign.new()
    original = s.dump()
    invitation()
    for reply in ["open","hold","silent"]:
        for seen in [false,true]:
            old_register(reply,seen)
    for mask in range(1,16):
        s.restore(original)
        F.opening(s)
        s.tick(0.625)
        issue(mask)
        F.route(s,"self")
        F.respond(s,"self",F.BEST.self)
        check(s.state.coat.cuts==mask,"both cards carry original signature")
        retrieve()
        F.route(s,"copy")
        F.respond(s,"copy",F.BEST.copy)
        var pairs: Dictionary = s.dump()
        for wet in ["kept","sent"]:
            s.restore(pairs)
            s.act("coat:"+wet)
            s.act("coat:filed")
            check(s.state.coat.stage==wet,"wet copy first")
            F.route(s,"last")
            F.respond(s,"last",F.BEST.last)
            F.until(s,s._deadline("warning"))
            var ready:Dictionary = s.dump()
            if mask==1:
                handover()
            for dry in ["filed","kit","other"]:
                s.restore(ready)
                s.act("coat:"+dry)
                s.act("coat:other")
                check(s.state.coat.wet==wet and s.state.coat.dry==dry,"custody "+wet+" "+dry)
                restored()
                F.until(s,13500)
                check(s.ending_id=="long_book" and s.state.casualties==0,"optional evidence keeps ending")
                routes += 1
    s.restore(original)
    var legacy:Dictionary = s.dump()
    legacy.state.erase("coat")
    s.restore(legacy)
    check(s.state.coat.stage=="blank","old save compatible")
    issue(3)
    F.until(s,s._deadline("self"))
    check(s.state.coat.returned==s._deadline("self"),"unanswered door still returns the copy")
    retrieve()
    s.restore(original)
    F.until(s,s._deadline("self"))
    s.act("coat:notch:1")
    check(s.options("ticket").is_empty() and s.state.coat.cuts==0,"no retroactive evidence")
    print("Coat claim • %d branches • %d checks • %d failures" % [routes,checks,failures])
    quit(int(failures>0))
