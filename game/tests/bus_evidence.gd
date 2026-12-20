extends SceneTree
## Exercise the same public dispatch commands in both editions. Playback
## receipts deliberately stop at different sentences in each branch.
const Shift := preload("res://sim/shift.gd")
const CAMPAIGN := "res://campaign/campaign.gd"
const RIVER := ["red","heard:bus_river_0","heard:bus_river_1","heard:bus_river_3",
    "heard:bus_river_4","heard:bus_river_5","hangup"]
const DIVERT := ["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]
const TIMELY := ["replay:bus","heard:bus_saved_1","heard:bus_saved_3"]
var checks:=0
var failures:=0
var edition:String
var data:Script
var s
var alerts:Array[String]=[]

func check(ok:bool, reason:String) -> void:
    checks+=1
    if not ok:
        failures+=1
        printerr(edition," ",s._clock(s.time,true)," ",reason)

func fresh() -> void:
    s=data.new()
    alerts.clear()
    s.alert.connect(func(message:String): alerts.append(message))

func at(t:float) -> void:
    check(t>=s.time,"monotonic test clock")
    s.tick(t-s.time)

func send(commands:Array) -> void:
    for id in commands:
        s.act(id)

func round_trip() -> void:
    var before:Array=[s.screen,s.history.duplicate(),s.options("call"),s.options("crt"),s.town]
    var saved=bytes_to_var(var_to_bytes(s.dump()))
    fresh()
    s.restore(saved)
    check(saved==s.dump(),"exact save")
    check([s.screen,s.history,s.options("call"),s.options("crt"),s.town]==before,"same choices, strip and traffic")

func readable() -> void:
    var lines:PackedStringArray=s.screen.split("\n")
    check(lines.size()<=9,"tube height")
    for row in lines:
        check(row.length()<=29,"tube overflow: "+row)

func survey() -> void:
    var transcript:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://art/transcripts.json"))
    fresh()
    at(960.)
    send(["red","heard:bus_river_0","hangup","map","pin:Ridge"])
    check("TAPE  BELL" in s.screen and "PIN E1" in s.screen,"two sources on the tube")
    check("BLASTS" not in s.screen and "BINS" not in s.screen,"unfinished sounds remain unknown")
    send(["replay:bus","heard:bus_river_4","heard:bus_river_5"])
    check("TAPE  BELL  2 BLASTS  BINS" in s.screen,"assemble only heard clues")
    var root_point:Dictionary=s.dump()
    for witness in ["bus_clue","bridge_radio","vega_bus"]:
        for point in Shift.APPROACH_GRID:
            s.restore(root_point)
            send(["pin:"+point,"dial:2174","bus_mark"])
            check("bus_mark" not in s.options("call") and s.state.bus_readback=="","no corroboration yet")
            var rows:Array=s.options("call").keys()
            match witness:
                "bus_clue": s.act(witness)
                "bridge_radio": send(["hangup","radio:154.3",witness])
                "vega_bus": send(["hangup","radio:155.7",witness])
            var first:int=s.history.size()
            var clip:String=witness+("_1" if witness=="vega_bus" else "_0")
            check(s.listens_for(clip),"witness can contribute "+clip)
            send(["heard:"+clip,"heard:"+clip])
            check(s.history.size()==first+1 and Shift.ROAD_NOTES[clip] in s.history.back(),"one field note "+clip)
            if witness!="bus_clue":
                s.act("dial:2174")
            var grid:String=Shift.APPROACH_GRID[point]
            var name_:String=Shift.MAP_POINTS[point]
            check(grid+"   "+name_ in transcript.map and grid in transcript.crossings,"accessible match "+point)
            check("PIN "+grid in s.screen and Shift.FIELD_NOTES[grid] in s.screen,"honest survey mark "+grid)
            readable()
            check(s.options("call").keys()==rows+["bus_mark"],"do not move a question under the pointer")
            check(name_ in s.options("call").get("bus_mark",""),"direct readback "+point)
            round_trip()
            s.act("bus_mark")
            check(not s._bus_safe() and s.state.voice=="cross_"+point.to_lower(),"driver replies before commitment")
            if point!="Cider":
                check("bus_warn" not in s.options("call"),"correction still needed")
                s.act("crossing:Cider")
            var menu:Dictionary=s.options("call")
            for id in ["bus_warn","bus_wrong"]:
                check("00:12" in menu[id] and "closed" not in menu[id].to_lower(),"neutral offer "+id)
            s.act("bus_wrong")
            check(not s._bus_safe() and s.state.voice=="bus_wrong","Quarry refused by driver")
            send(["bus_hazard","crossing:Cider","bus_warn","hangup"])
            check(s._bus_safe() and s.state.changed==1 and "PIN " not in s.screen,"one turn retires comparison")
    s.restore(root_point)
    var control:Dictionary=s.town
    send(["radio:155.7","intercept"])
    var guidance:String=s.objective
    for point in Shift.APPROACH_GRID:
        s.act("pin:"+point)
        check(s.objective==guidance and s.town==control,"no solution from pin or HUD "+point)
    send(["pin:other","dial:2174","bus_clue","heard:bus_clue_0","bus_mark"])
    check("bus_mark" not in s.options("call") and s.state.bus_readback=="","no jump on an unnamed point")
    at(1320.)
    check("PIN " not in s.screen and "ON FOOT" in s.screen,"make room for the live clock")
    readable()

func first_pin() -> void:
    for point in ["Cider","Quarry","Pine"]:
        fresh()
        send(["map","pin:"+point])
        at(960.)
        send(RIVER)
        var crossing:bool=point!="Pine"
        check(("road card" in s.objective)!=crossing,"keep tutorial guidance for the motel "+point)
        send(["dial:2174","bus_clue","heard:bus_clue_0"])
        check(not s._seen("map_after") and ("bus_mark" in s.options("call"))==crossing,
            "an earlier route mark still counts "+point)
        round_trip()
        if crossing:
            s.act("bus_mark")
            check(s.state.voice=="cross_"+point.to_lower() and not s._bus_safe(),"early mark waits for an order")

func personal() -> void:
    for asked in [true,false]:
        fresh()
        send(["dial:6211","heard:motel_1","motel_patient"])
        if asked: s.act("heard:motel_patient_1")
        s.act("hangup")
        check(("Amos" in str(s.history))==asked and "oxygen" not in str(s.history),"room knowledge requires listening")
        at(960.)
        send(RIVER)
        send(DIVERT)
        send(["replay:bus","heard:bus_saved_1"])
        check("All nine aboard" in s.history.back() and "MEDIC 3" not in s.screen,"his thanks precede the horn")
        round_trip()
        s.act("heard:bus_saved_3")
        check("Air horn behind" in s.history.back() and "MEDIC 3" in s.screen,"passing room investigation")
        send(["dial:3103","ridge_access","heard:ridge_access_1","hangup"])
        at(1320.)
        send(["red","heard:medic_blocked_0"])
        check("Air horn" in s.history.back() and not s._seen("oxygen_call"),"second perspective before diagnosis")
        send(["heard:medic_blocked_2","hangup"])
        check("Room 6" in s.history.back() and ("Amos" in s.history.back())==asked,"connect Ora and Lenora")
        check("pipe walk" in s.objective and "00:12" in s.objective,"prior conversation is useful now")
        var order:String=s.options("radio:154.3").fire_run
        check(("Amos" in order)==asked and "pipe" in order and "both" in order,"specific dispatch")
        s.act("dial:2174")
        check("lights" in s.options("call").get("cal_pass",""),"ask Cal about the lights he reported")
        send(["hangup","radio:154.3","fire_run"])
        check(s.state.medic_route=="catwalk" and s.state.medic_eta==1680.,"advice never speeds the crew")
        round_trip()

func return_line() -> void:
    for omitted in ["river","saved","passenger","none"]:
        fresh()
        at(960.)
        if omitted!="river": send(RIVER)
        send(DIVERT)
        if omitted!="saved": send(TIMELY)
        at(1320.)
        if s.ringing=="red": send(["red","hangup"])
        if s.ringing=="red": send(["red","hangup"])
        s.act("fire_run")
        at(1520.)
        send(["dial:2174","cal_aftermath"])
        if omitted!="passenger": s.act("heard:cal_aftermath_1")
        check("WEST BOOTH" not in s.screen,"keep Cal's live line clear")
        s.act("hangup")
        round_trip()
        s.act("window:north")
        check(alerts.is_empty() and "0188" not in str(s.history),"wrong pane never reveals the number")
        if omitted!="none":
            s.act("window:west")
            check("WEST BOOTH" not in s.screen and alerts.is_empty(),"no return after missing "+omitted)
            continue
        check("WEST BOOTH" in s.screen and "0188" not in s.screen and s.ringing=="","quiet unexplained hold")
        readable()
        send(["breaker","window:west"])
        check("WEST BOOTH" not in s.screen and "0188" not in str(s.history),"no powered line")
        send(["breaker","window:west","window:west"])
        check("0188" in alerts.back() and str(s.history).count("0188")==1,"one plate in journal")
        var point:Dictionary=s.dump()
        var before:Dictionary=s.town
        send(["dial:0188","hangup"])
        check(s.state.voice=="booth" and s.town==before and "WEST BOOTH" not in s.screen,"answer retires the hold")
        round_trip()
        send(["dial:0188","booth_replay","hangup"])
        check(s.state.voice=="booth","manual replay keeps the two drivers")
        s.restore(point)
        at(1830.)
        check("WEST BOOTH" not in s.screen and s.state.medic_result=="","release the line before the report")

func _initialize() -> void:
    for path in ["res://sim/shift.gd",CAMPAIGN]:
        if path==CAMPAIGN and not FileAccess.file_exists(path): continue
        edition=path
        data=load(path)
        survey()
        first_pin()
        personal()
        return_line()
        print("Bus 7 evidence • ",edition," • cumulative checks ",checks," • failures ",failures)
    quit(int(failures>0))
