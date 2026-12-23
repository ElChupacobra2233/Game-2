extends SceneTree
## Inspect the desk with thirty seconds remaining. Timed calls must either
## admit a real intervention or stop steering the dispatcher down a lost route.
## All histories are created with real play actions, without editing a save.
const Campaign := preload("res://campaign/campaign.gd")
const F := preload("res://tests/campaign_fixture.gd")
const Hints := preload("res://campaign/guidance.gd")
const ROUTES := {
    "grange":[], "spur":["patch:2:1"], "release":["telemetry:2"], "camp":[], "wren":[],
    "tower":["carrier"], "ward":["telemetry:0"], "party":["patch:6:4"],
    "sign":["patch:4:2"], "carbon":["patch:6:5"], "masons":["hall"],
    "badge":["tape","patch:5:5"],
    "gravel":["mailbox","mail:c2_baby","mail_back","dial:6550","deliver:sol","hangup"],
    "booth":["cut","patch:6:6"], "ident":["voices","patch:3:5"],
    "register":["inquest","patch:6:5"], "return":["deny","telemetry:0"],
    "self":["hold"], "lights":["off"], "rescue":["patch:2:1"], "hush":["patch:6:6"],
    "copy":["patch:5:5"], "slope":["telemetry:3"], "roll":["patch:3:2"],
    "warning":["carrier"], "last":["on","patch:5:5","patch:6:6"]
}
const ADVERSE := {"spur":[], "release":["telemetry:0"], "camp":[], "sign":[]}
var s := Campaign.new()
var initial := s.dump()
var snapshots := {}
var checks := 0
var failures := 0
var outcomes := 0

func verify(ok: bool, why: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        if failures <= 24:
            printerr("FAIL ",s._clock(s.time,true)," ",why," • ",s.objective)

func _initialize() -> void:
    F.opening(s)
    for id in s.book:
        F.until(s,s.book[id].at)
        snapshots[id]=s.dump()
        F.respond(s,id,F.BEST[id])
    verify(s.book.keys()==ROUTES.keys(),"one review per incident")
    for id in s.book:
        _late(id)
    for job in [["grange",60.],["camp",300.],["wren",45.],["gravel",180.],["slope",180.]]:
        _boundary(job[0],job[1])
    _dropped_calls()
    _physical_steps()
    _two_feeds()
    _packing_road()
    print("Deadline review • %d calls • %d late saves • %d checks • %d failures" % [snapshots.size(),outcomes,checks,failures])
    quit(int(failures>0))

func _answer() -> void:
    for i in 3:
        if s.ringing=="":
            break
        F.receive(s)

func _parity(id: String) -> void:
    var echo := [s.objective,s.screen,s.options("crt"),s.options("call")]
    s.restore(bytes_to_var(var_to_bytes(s.dump())))
    verify(echo==[s.objective,s.screen,s.options("crt"),s.options("call")],id+" save parity")
    verify(s.objective!="" and s.objective.length()<=85,id+" useful objective")
    var rows:=s.screen.split("\n")
    verify(rows.size()<=9,id+" CRT height")
    for text in rows:
        verify(text.length()<=29,id+" CRT width "+text)

func _late(id: String) -> void:
    s.restore(snapshots[id])
    _answer()
    if id=="slope":
        s.act("telemetry:0")
    F.until(s,s._deadline(id)-30.)
    _answer()
    verify(not s._solved(id),id+" review starts on an unsolved board")
    _parity(id)
    var missed: bool = ROUTES[id].is_empty()
    verify((Hints.closed(s,id)!="")==missed,id+" closure matches intervention")
    verify((" LATE" in s.screen)==missed,id+" clear CRT marker")
    if id=="grange":
        verify("spur" in s.objective,"can still save Hugo")
    if id=="camp":
        verify("Wren" in s.objective,"can still reach Ora")
    if id=="wren":
        verify("report" in s.options("crt").get("skip_request",""),"keep a deliberate wait on the closed case")
    if id=="gravel":
        verify("mailbox" in s.objective,"still allow an unheard request")
    if id=="roll":
        verify("pens" in s.objective,"no expired driver recommendation")
    for route in s.book[id].choices:
        if route.get("eta",0.) <= 30.:
            continue
        var action: String = "order:"+id+":"+route.id
        var offered: Dictionary = s._offers(route.via)
        if action not in offered:
            continue
        verify("too late" in offered[action] or "closed" in offered[action],action+" identifies late arrival")
        var before := s.dump()
        F.command(s,id,route.id)
        verify(not s.state.orders.has(id),action+" no false departure")
        s.restore(before)
    for step in ROUTES[id]:
        verify(F.command(s,id,step),id+" still offers "+step)
    verify(s._solved(id)!=missed,id+" prediction")
    F.until(s,s._deadline(id))
    verify((s.state.results[id]=="saved")!=missed,id+" actual stamp")
    outcomes+=int(not missed)

func _boundary(id:String,travel:float) -> void:
    if id in ["gravel","slope"]:
        s.restore(initial)
        F.opening(s)
        F.route(s,id,ADVERSE)
    else:
        s.restore(snapshots[id])
    _answer()
    F.until(s,s._deadline(id)-travel)
    _answer()
    verify(Hints.closed(s,id)=="" and not s._solved(id),id+" available on last departure")
    verify(" LATE" not in s.screen,id+" no early closure")
    var exact:=s.dump()
    s.tick(.001)
    verify(Hints.closed(s,id)!="" and " LATE" in s.screen,id+" closed first frame after deadline")
    _parity(id)
    s.restore(exact)
    var rescue: Array = {"grange":["yard"],"camp":["trail"],"wren":["ice"],"gravel":["high"],"slope":["empty","telemetry:2"]}[id]
    for command in rescue:
        verify(F.command(s,id,command),id+" boundary order")
    F.until(s,s._deadline(id))
    verify(s.state.results[id]=="saved",id+" last-second departure accepted")

func _dropped_calls() -> void:
    var covered:=0
    for id in snapshots:
        var row:Dictionary=s.book[id]
        if not row.has("lead"):
            continue
        s.restore(snapshots[id])
        if id=="slope" and s._solved(id):
            s.act("telemetry:0")
        verify(not s._solved(id) and s.ringing=="red",id+" unopened warning")
        var clue:String=row.lead.after[0]
        var stamp:String=s._clock(s._deadline(id),true)
        s.act("red")
        verify(s.state.voice==row.danger,id+" first take")
        verify(stamp in s.objective and row.goal!=s.objective,id+" source and timestamp only")
        if id=="ident":
            verify("GIRLS" not in s.screen and "M. SNOW" in s.screen,"let Maris speak for herself")
        s.act("hangup")
        verify("Replay" in s.objective and row.lead.via in s.objective and not s._seen("lead:"+id),id+" fallback extension")
        verify("replay:"+id in s.options("crt"),id+" readily available on CRT")
        _parity(id+" pre-clue")
        var before:=s.dump()
        var offered:Dictionary=s._offers(row.lead.via)
        s.act("replay:"+id)
        verify(s.state.voice==row.danger,id+" recover same scene")
        s.act("heard:"+clue)
        verify(s._seen("lead:"+id) and "Replay" not in s.objective,id+" recovered from caption")
        verify(s._offers(row.lead.via)==offered,id+" no actions hidden or revealed by listening")
        var when:float=s.state.seen["lead:"+id]
        s.tick(1.)
        s.act("heard:"+clue)
        verify(when==s.state.seen["lead:"+id],id+" repeated tape does not reissue the lead")
        _parity(id+" heard")
        s.restore(before)
        for action in F.BEST[id]:
            verify(F.command(s,id,action),id+" equipment works after drop "+action)
        verify(s._solved(id),id+" intervention without hearing the tape")
        covered+=1
    verify(covered==23,"all routine and emergency forecasts outside the door, junction and handover")
    s.restore(initial)
    F.opening(s)
    F.route(s,"camp",{"release":["telemetry:3"]})
    F.acts(s,["red","hangup"])
    verify(s.state.voice=="c2_camp_south" and "Replay" in s.objective,"spillway version")
    F.acts(s,["replay:camp","heard:c2_camp_south_2"])
    verify(s._seen("lead:camp") and "Replay" not in s.objective,"alternate route unlocks real clue")

func _physical_steps() -> void:
    for item in [
        ["badge","read","first time"], ["badge","tape","recording tone"],
        ["masons","hold","spillway to HOLD"], ["booth","cut","splice"],
        ["ident","voices","recorder"], ["return","deny","HOLD"]
    ]:
        var id:String=item[0]
        s.restore(snapshots[id])
        F.respond(s,id,[item[1]])
        verify(item[2] in s.objective,id+" unfinished physical step")
    # The only breaker is on the wall of the dispatch room. Both hints name it
    # as the prompt on it does.
    s.restore(snapshots["return"])
    F.receive(s)
    if s.power: s.act("breaker")
    F.command(s,"return","brake")
    verify("main breaker" in s.objective,"June's brake names the breaker in the room")
    s.restore(snapshots.ward)
    F.receive(s)
    F.respond(s,"party",F.BEST.party)
    if s.power: s.act("breaker")
    F.until(s,s._deadline("ward")-20.)
    s.act("telemetry:0")
    verify("main breaker" in s.objective,"so does the hospital drain")
    s.restore(snapshots.self)
    F.respond(s,"self",["open"])
    verify("door is open" in s.objective and "  OPEN" in s.screen,"door decision is final")
    F.respond(s,"lights",["off"])
    verify("second feed" in s.objective,"open door means the desk also needs isolation")
    s.restore(initial)
    F.opening(s)
    F.route(s,"roll",{"sign":[]})
    _answer()
    s.act("dial:4419")
    verify(s.state.voice!="c6_roll_now_4419" and "order:roll:convoy" not in s.options("call"),"burned store cannot promise a convoy")

func _two_feeds() -> void:
    # Keep the visitor outside past Pat’s first call. Only a completed
    # warning or Lyle's explanation can give the dispatcher the next step.
    for look in [false,true]:
        s.restore(snapshots.self)
        F.receive(s)
        s.tick(3.)
        if look: s.act("peephole")
        F.until(s,s.book.lights.at-.25)
        _parity("bolt")
        var door:=s.objective
        s.tick(.25)
        verify(s.ringing=="red" and "red telephone" in s.objective,"dispatch before door")
        _parity("both lines")
        s.act("red")
        verify(s.objective==s.book.lights.goal and "main" not in s.objective,"Kit hasn't told us yet")
        _parity("before warning")
        var live:=s.dump()
        s.act("heard:c5_lights_danger_2")
        verify("Pat" in s.objective and "bolted" in s.objective,"both live decisions")
        _parity("inside warning")
        F.acts(s,["hangup","breaker"])
        verify(s.objective==door,"return to the same optional question")
        F.acts(s,["door","open"])
        verify(s.objective==s.book.lights.goal,"the unheard second feed is still private")
        _parity("late admission")
        F.acts(s,["replay:lights","heard:c5_lights_danger_3"])
        verify("second feed" in s.objective,"the second instruction can be recovered")
        s.act("patch:5:6")
        verify(s._solved("lights"),"the board still works after a replay")
        s.restore(live)
        F.acts(s,["hangup","dial:5036"])
        verify("feed" not in s.options("call")["order:lights:isolate"],"no giveaway on Lyle’s line")
        F.acts(s,["order:lights:isolate","heard:c5_lights_isolate_0","hangup"])
        verify("mains" in s.objective and s._seen("lights_feeds"),"Lyle confirms both hazards")
        _parity("Lyle confirmation")
        F.acts(s,["breaker","door","hold"])
        F.until(s,s._deadline("lights"))
        verify(s.state.results.self=="saved" and s.state.results.lights=="saved","untouched rescue windows")
    s.restore(snapshots.self)
    s.act("red")
    F.until(s,s.book.lights.at)
    verify("Hang up" in s.objective and s.ringing=="","waiting call on a held receiver")
    s.act("hangup")
    verify("red telephone" in s.objective and s.ringing=="red","new call after replacing the handset")

func _packing_road() -> void:
    for condition in ["dry","flooded","collision"]:
        s.restore(initial)
        F.opening(s)
        var changes := {"release":["telemetry:3"]}
        if condition=="flooded":
            changes.release=["telemetry:2"]
        if condition=="collision":
            changes.spur=[]
        F.route(s,"gravel",changes)
        _answer()
        F.until(s,s._deadline("gravel")-90.)
        _answer()
        var menu:=s._offers("6550")
        verify(("closed" in menu["order:gravel:spur"])==(condition!="dry"),"freight crossing "+condition)
        F.command(s,"gravel","spur")
        verify(s.state.orders.has("gravel")==(condition=="dry"),"yard travel committed only when passable")
        F.until(s,s._deadline("gravel"))
        verify(s._seen("arrived:gravel")==(condition=="dry"),"no phantom yard arrival")
