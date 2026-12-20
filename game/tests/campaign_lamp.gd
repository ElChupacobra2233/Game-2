extends SceneTree
## The lamp test is available on either live carrier. A switch is meaningful
## only for the wire it actually serves. The booth reply survives isolation.
const Campaign := preload("res://campaign/campaign.gd")
const F := preload("res://tests/campaign_fixture.gd")
var s
var checks:=0
var errors:=0
var sounds: Array[String] = []
var alerts: Array[String] = []
var fresh: Dictionary

func check(valid:bool,detail:String) -> void:
    checks+=1
    if not valid:
        errors+=1
        push_error("%s at %s" % [detail,s.time])

func stage(expect:String,step:String) -> void:
    check(s.state.lamp.stage==expect,step)
    check(s.state.flags.ridge_reply==(expect in ["ridge","seen"]),"ridge at "+step)
    check(s.state.flags.lot_reply==(expect in ["lot","booth"]),"lot at "+step)
    var lamps:Dictionary = s.state.lamp.duplicate()
    var controls:Array = [s.screen,s.objective,s.ringing,s.history.duplicate()]
    var count:=sounds.size()
    s.restore(bytes_to_var(var_to_bytes(s.dump())))
    check(s.state.lamp==lamps and count==sounds.size(),"no repeat on restore "+step)
    check([s.screen,s.objective,s.ringing,s.history]==controls,"controls on restore "+step)

func route(src:int,cal:bool) -> void:
    var wire := "patch:%s:3" % src
    var test := "test:%s" % src
    var wrong := "test:%s" % (6-src)
    s.restore(fresh)
    F.opening(s,"call" if cal else "none","crew","patrol" if src==5 else "blackout")
    F.acts(s,[wire,test,"window:north","window:west"])
    stage("idle","test has no effect before the fault")
    s.act("unplug:"+str(src))
    F.route(s,"tower")
    F.receive(s)
    F.acts(s,["patch:%s:3"%(6-src),wrong])
    stage("idle","no advance on wrong carrier")
    s.act(wire)
    stage("ready","right lead energises test")
    check(s.state.lamp.source==src,"right source number on panel")
    F.until(s,4741.075)
    check("TEST %02d"%src in s.objective,"prompt after successful dispatch")
    s.act(wrong)
    stage("ready","pressing another source never starts the sequence")
    s.act(test)
    stage("ridge","first contact")
    check(sounds.back()=="lamp_relay","contact sound")
    var moment:float=s.state.lamp.sent
    s.tick(1.45)
    F.acts(s,[test,"window:west"])
    check(s.state.lamp.sent==moment,"no false observation on wrong axis")
    stage("ridge","repeat contact before observing")
    s.act("unplug:"+str(src))
    stage("idle","disconnected supply")
    check(not s._solved("tower") and "TEST" not in s.objective,"unpatched rescue takes precedence")
    F.acts(s,[wire,test,"window:north"])
    stage("seen","sighted first reply")
    check("two white" in alerts.back().to_lower(),"accessible ridge")
    var log_count:int=s.history.size()
    s.act("window:north")
    check(s.history.size()==log_count,"one logged observation")
    s.act(test)
    stage("lot","release contact")
    check("light" not in alerts.back().to_lower() and "0188" not in s.objective,
        "test switch cannot tell you what is outside")
    check("unchecked" in s.history.back() and not s._flag("lamp_trace"),"no false sighting in the log")
    s.act("window:north")
    check("Only the red" in alerts.back(),"the tower went out")
    s.act("unplug:"+str(src))
    stage("lot","unpowered booth")
    s.act(wire)
    var before:Dictionary=s.dump()
    var glasses:int=sounds.count("lamp_glass")
    s.act("window:west")
    stage("booth","matching lamps")
    check("0188" in alerts.back() and "white lamps" in alerts.back(),"accessible booth plate")
    F.acts(s,["window:west","window:west"])
    check(sounds.count("lamp_glass")==glasses+1,"one glass tick")
    F.acts(s,["dial:6211","hangup"])
    stage("booth","wrong number keeps lamps lit")
    s.act("dial:0188")
    stage("done","call extinguishes lamps")
    check(s.state.voice==("booth" if cal else "c2_idle_0188"),"earlier loss changes the voice")
    F.acts(s,["hangup",test])
    stage("done","no repetition")
    F.route(s,"booth")
    F.receive(s)
    check("0188" in s.objective,"earlier observation retained as a rescue clue")
    check(s.state.results.tower=="saved","no change to Mena")
    F.command(s,"booth","sleeve")
    F.until(s,s._deadline("booth"))
    check(s.state.results.booth=="saved","Mari can leave")
    s.restore(before)
    F.route(s,"booth")
    F.receive(s)
    stage("idle","booth clears before Mari arrives")
    check("0188" not in s.objective,"no clue awarded without looking")
    s.act("dial:0188")
    check(s.state.voice=="c4_booth_now_0188","present-day victim has priority")

func _initialize() -> void:
    s=Campaign.new()
    fresh=s.dump()
    s.alert.connect(func(text): alerts.append(text))
    s.effect.connect(func(sound): sounds.append(sound))
    for source in [1,5]:
        for cal in [true,false]:
            route(source,cal)
    print("Tower return • %d checks • %d failures" % [checks,errors])
    quit(int(errors>0))
