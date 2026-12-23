extends SceneTree
## Calls that came right ring the desk back. When they may, for how long, and
## what is left of them if nobody answers.
## Run with godot --headless --path game --script res://tests/shift_rings.gd

const Shift = preload("res://sim/shift.gd")
const RingBack = preload("res://sim/ring_back.gd")
const Patrol = preload("res://storm/patrol.gd")
const STEPS := [0.016, 1.0, 60.0]
const EVIDENCE := ["heard:bus_river_3","heard:bus_saved_1"]
const NIGHTS := 240
var checks := 0
var failures := 0
var beeps := 0
var notes := []
var words := []
var answered := {}

func _initialize() -> void:
    _step_sizes()
    _answers()
    _silent_success()
    _off_the_hook()
    _spoken_over()
    _breaker()
    _undone()
    _open_puzzle()
    _west_booth()
    _lost_bus()
    _clinic_van()
    _clearances()
    _the_car()
    _asked_already()
    _waits()
    _saves()
    _older_saves()
    _random_nights()
    print("Ring-back tests • %d checks • %d random nights • %d failures" % [checks,NIGHTS,failures])
    print("Picked up: ",answered)
    quit(1 if failures else 0)

func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        if failures <= 30:
            printerr("FAIL ",label)

func _run(s, actions: Array) -> void:
    for id in actions:
        s.act(id)

func _until(s, t: float, step := INF) -> void:
    while s.time < t:
        s.tick(minf(step,t-s.time))

func _watch():
    var s = Shift.new()
    beeps = 0
    notes.clear()
    words.clear()
    s.effect.connect(func(id): beeps += int(id=="beep"))
    s.alert.connect(func(text): notes.append(text))
    s.line.connect(func(id,_who,_text): words.append(id))
    return s

## Bus 7 turned around, Medic 3 heard and hung up. Nobody is on the way yet.
func _medic_heard(at: float, saved := true):
    var s = _watch()
    _until(s,Shift.BUS)
    _run(s,["red","hangup"])
    if saved:
        _run(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    _until(s,Shift.MEDIC)
    _run(s,["red","hangup"])
    _until(s,at)
    beeps = 0
    notes.clear()
    words.clear()
    return s

func _exchange_heard(at: float):
    var s = _medic_heard(1322.0)
    _run(s,["fire_run","cal_aftermath"])
    _until(s,Shift.RELAY)
    _run(s,["red","hangup"])
    _until(s,at)
    beeps = 0
    notes.clear()
    words.clear()
    return s

func _rows(s, text: String) -> Array:
    return s.history.filter(func(row): return text in row)

func _missed(s) -> int:
    return _rows(s,"/   no answer").size()+_rows(s,"/   No message.").size()

func _copy(s):
    var other = Shift.new()
    other.restore(bytes_to_var(var_to_bytes(s.dump())))
    return other

## Runs on until a bell starts by itself. INF if none does before the limit.
func _next_bell(s, limit: float, step := 0.25) -> float:
    while s.time < limit:
        s.tick(minf(step,limit-s.time))
        if s.called_back != "":
            return s.time
    return INF

func _step_sizes() -> void:
    # Nobody touches a phone. Whatever the steps, the night comes out the same.
    var first := {}
    for step in STEPS:
        var s = _medic_heard(1360.25)
        s.act("fire_run")
        var heard := {}
        while s.time < Shift.RELAY:
            s.tick(minf(step,Shift.RELAY-s.time))
            if s.called_back != "":
                if not heard.has(s.called_back):
                    heard[s.called_back] = [s.time,s.time]
                heard[s.called_back][1] = s.time
        if first.is_empty():
            first = s.dump()
            _check(absf(heard.medic[0]-1371.25)<=step and heard.medic[0]>=1371.25,"first bell eleven seconds after the rescue")
            _check(heard.medic[1]<1410.75 and heard.medic[1]>1410.75-2.*step,"seven bursts and no more")
            _check(absf(heard["2174"][0]-1575.0)<=step and heard["2174"][1]<1614.5,"Cal rings at 1575")
            _check(heard.keys()==["medic","2174"],"nobody else rings in this night")
        _check(s.dump()==first,"same night at a step of %s" % step)
        _check(_rows(s,"RED   /   MEDIC 3   /   no answer")==["00:10:30   RED   /   MEDIC 3   /   no answer"],"missed call on the log at %s" % step)
        _check(_rows(s,"no answer")[1]=="00:13:54   LINE 1   /   2174   /   no answer" and _rows(s,"no answer").size()==2,"missed line on the log at %s" % step)
        _check("cal_aftermath_0" not in words and "medic_saved_0" not in words,"nothing is said to an empty chair")
        _check(s.state.rings.values().all(func(at): return at <= -Shift.MEDIC and at >= -s.time),"every ring is spent")

func _answers() -> void:
    for step in [0.016,1.0]:
        var s = _medic_heard(1360.25)
        s.act("fire_run")
        var bell := _next_bell(s,1420.0,step)
        _check(bell>=1371.25 and bell<=1371.25+step and s.ringing=="red","red bell at %s" % step)
        _until(s,bell+5.,step)
        words.clear()
        s.act("red")
        _check(words==["medic_saved_0","medic_saved_1"] and s.ringing=="" and s.state.contact=="red","the patient is on the line")
        _check(s._seen("compare") and s.state.rings.medic==-s.time,"one lift uses up the ring")
        s.act("hangup")
        words.clear()
        _check(_next_bell(s,1574.9,step)==INF and _rows(s,"no answer").is_empty(),"he does not ring twice")
        bell = _next_bell(s,1640.0,step)
        _check(bell>=1575.0 and bell<=1575.0+step and s.ringing=="beige" and s.incoming_number=="2174","Cal on the beige line at %s" % step)
        words.clear()
        s.act("beige")
        _check(words==["cal_aftermath_0","cal_aftermath_1"] and s.state.contact=="2174" and s._seen("cal_aftermath"),"Cal says what he rang for")
        _check("CALL BACK" not in s.screen and "Replay" in s.options("call").cal_aftermath,"no reminder of a call that has come")
        s.act("hangup")
        _check(_next_bell(s,Shift.RELAY,step)==INF,"nobody rings without a reason")
    # A minute in one step still lands inside a ring, and it can be answered.
    var s = _medic_heard(1322.0)
    _run(s,["fire_run"])
    _until(s,1520.0)
    s.tick(60.0)
    _check(s.time==1580.0 and s.ringing=="beige" and s.incoming_number=="2174","a long step stops at nothing but keeps the bell")
    words.clear()
    s.act("beige")
    _check(words==["cal_aftermath_0","cal_aftermath_1"],"answered after a long step")

func _silent_success() -> void:
    # The bus still announces itself. That is where she learns what tapes do.
    var s = _watch()
    _until(s,Shift.BUS)
    _run(s,["red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    _check(beeps==1 and notes==["BUS 7 tape changed. Compare on CRT."],"Bus 7 keeps its message")
    _check(s.state.rings.is_empty(),"Bus 7 does not ring back")
    for path in ["fire_run","motel_clinic"]:
        s = _medic_heard(1360.0 if path=="fire_run" else 1520.0)
        if path == "motel_clinic":
            s.act("beige")
            beeps = 0
            notes.clear()
        s.act(path)
        _check(beeps==0 and notes.is_empty(),"no sound and no message for a rescue • "+path)
        _check(_rows(s,"MEDIC 3 tape changed. Compare on CRT.").size()==1,"the log has it • "+path)
        _check(s.options("crt")["replay:medic"].contains("REVISED") and "* TAPE HAS CHANGED" in s.screen,"the CRT says so when asked • "+path)
        s.act("hangup")
        _next_bell(s,1620.0)
        _check(s.called_back=="medic" and s.ringing=="red" and s.line_notice=="red" and not "telephone" in s.objective,"the bell is the only cue • "+path)
    # With the bus gone this is the first tape that ever changed. Only once he
    # has given up does the task line point at the CRT.
    s = _medic_heard(Shift.VAN,false)
    _run(s,["beige","motel_clinic","hangup"])
    _check(s.objective==Shift.CABINET,"no task text for a rescue")
    _check(_next_bell(s,1600.0)==1530.0 and s.objective==Shift.CABINET,"nor for the bell")
    _until(s,1530.0+RingBack.RING)
    _check(s.ringing=="" and s.objective=="The tape has changed. Compare it at the CRT.","a missed call leaves the comparison")

func _off_the_hook() -> void:
    for line in ["6211","red"]:
        var s = _medic_heard(1360.0)
        s.act("red" if line=="red" else "dial:6211")
        s.act("fire_run")
        while s.time < 1385.5:
            s.tick(0.125)
            _check(s.ringing=="" and s.line_notice=="","no bell in an operator's ear")
        s.act("hangup")
        var hung: float = s.time
        var bell := _next_bell(s,1420.0,0.125)
        _check(bell>=hung+4. and bell<=hung+10.,"he tries again once the line is free • %.1f" % (bell-hung))
    # Down just before he was due. No bell on the click of the receiver.
    var s = _medic_heard(1360.0)
    _run(s,["dial:6211","fire_run"])
    _until(s,1370.5)
    s.act("hangup")
    _check(_next_bell(s,1420.0,0.125)==1374.5,"four seconds after the receiver")
    # Held until it is too late. Nothing rings and nothing is claimed.
    s = _medic_heard(1360.0)
    _run(s,["fire_run","dial:0009"])
    _until(s,1801.0,0.5)
    s.act("hangup")
    _check(s.state.rings.medic<0.0 and _next_bell(s,1890.0)==INF and _rows(s,"no answer").is_empty(),"a call that never got through is not on the log")
    _check("replay:medic" in s.options("crt"),"it stays on the tape")

func _spoken_over() -> void:
    var s = _medic_heard(1360.0)
    s.act("fire_run")
    s.listening = true
    _check(_next_bell(s,1400.0,0.125)==INF,"never over a voice in the room")
    s.listening = false
    var bell := _next_bell(s,1420.0,0.125)
    _check(bell>1400.0 and bell<=1406.0,"as soon as it is quiet")

func _breaker() -> void:
    var s = _exchange_heard(1950.5)
    s.act("breaker")
    _check(beeps==0 and notes==["Tower offline. Local radio on battery."],"only the switch answers")
    _check(_next_bell(s,2000.0,0.125)==1955.5 and s.ringing=="red" and not s.power,"it rings in the dark five seconds later")
    _check(not "telephone" in s.objective,"no task text in the dark")
    s.act("red")
    _check(words==["relay_dark_0","relay_dark_1"],"Tess on the battery line")
    s.act("hangup")
    _until(s,1970.0)
    words.clear()
    s.act("breaker")
    _check(beeps==1 and "EXCHANGE" in notes.back() and not s.state.rings.has("relay"),"old danger is announced as before")
    s.act("breaker")
    _check(beeps==1,"still nothing for a success")
    _check(_next_bell(s,2100.0,0.125)==1955.5+RingBack.LULL,"a minute at least from ring to ring")
    # Sending a crew afterwards changes the tape but nobody was in danger.
    s = _exchange_heard(1950.0)
    s.act("breaker")
    _until(s,1957.0)
    _run(s,["red","hangup","photo","approach:orchard","relay_police"])
    _check(s.state.records.relay=="relay_crew" and beeps==0 and s.state.rings.relay==-1957.0,"safe twice, one call")
    _check(_next_bell(s,2430.0)==INF,"she has already rung")

func _undone() -> void:
    for ringing in [false,true]:
        var s = _medic_heard(1325.0,false)
        _run(s,["dial:3103","medic_go","hangup"])
        _check(beeps==0 and s.state.rings.has("medic") and s.state.records.medic=="medic_saved","ambulance on the Ridge")
        if ringing:
            # Put the bell where the bus is still in danger. The rules never do.
            s.state.rings.medic = s.time-3.0
            s._refresh()
            _check(s.ringing=="red","the bell is on")
        _run(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn"])
        _check(s.state.records.medic=="medic_blocked" and beeps==2 and not s.state.rings.has("medic"),"both tapes are announced and the ring is off")
        _check(s.ringing=="" and s.called_back=="" and _rows(s,"no answer").is_empty(),"a bell that lost its reason stops")
        s.act("hangup")
        _until(s,1345.0)
        s.act("fire_run")
        _check(beeps==2 and s.state.rings.medic==1356.0,"saved again, quiet again")
        var bell := _next_bell(s,1480.0,0.125)
        _check(bell==1356.0 if not ringing else bell>=1356.0,"and he rings after all")
        words.clear()
        s.act("red")
        _check(words.front()=="medic_saved_0","the last word is the one he plays")

func _open_puzzle() -> void:
    # Amos has his ambulance while Cal still drives for the bridge.
    var s = _medic_heard(1330.0,false)
    _run(s,["dial:3103","medic_go","hangup"])
    while s.time < Shift.BUS+Shift.LEAD:
        s.tick(0.5)
        if s.time < Shift.BUS+Shift.LEAD:
            _check(s.called_back=="","never over a call that needs her")
    var bell := _next_bell(s,1700.0)
    _check(bell==1530.0 and s.called_back=="medic","half a minute after the report")

func _west_booth() -> void:
    var s = _medic_heard(1360.0)
    _run(s,["fire_run"]+EVIDENCE)
    _next_bell(s,1400.0)
    _run(s,["red","hangup"])
    _next_bell(s,1600.0)
    _check(s.incoming_number=="2174" and s.time==1575.0,"Cal first")
    _until(s,1579.0)
    s.act("beige")
    _until(s,1591.0)
    _run(s,["heard:cal_aftermath_1","hangup"])
    _check(s.state.rings["0188"]==1691.0,"the booth a hundred seconds after his last word")
    _check("WEST BOOTH" in s.screen and s._booth_hold(),"on the CRT meanwhile")
    var bell := _next_bell(s,1800.0)
    # Oxygen gets to Room 6 at 1720 and Fire 2 says so.
    _check(bell==1750.0 and s.ringing=="beige" and s.incoming_number=="0188","the other booth, clear of the crew's report")
    notes.clear()
    s.act("window:west")
    _check(notes==["[ The west booth is empty. Above the door, 0188. ]"] and s.ringing=="beige","she can look while it rings")
    words.clear()
    s.act("beige")
    _check(words==["booth_0","booth_1","booth_2"] and s.state.contact=="0188" and s._seen("heard_booth"),"the wrong Cal")
    s.act("hangup")
    _check(_next_bell(s,Shift.RELAY)==INF and "WEST BOOTH" not in s.screen,"once")
    # The lamp and the bell need the mains and all three observations.
    for missing in EVIDENCE+["power"]:
        s = _medic_heard(1360.0)
        s.act("fire_run")
        for id in EVIDENCE:
            if id != missing: s.act(id)
        _run(s,["cal_aftermath","heard:cal_aftermath_1"])
        if missing == "power": s.act("breaker")
        _until(s,1510.0)
        _run(s,["dial:2174","cal_aftermath","heard:cal_aftermath_1","hangup"])
        _check(not s.state.rings.has("0188"),"no booth without "+missing)
    # Without an answer it is still there to be called.
    s = _medic_heard(1360.0)
    _run(s,["fire_run"]+EVIDENCE)
    _until(s,1505.0)
    _run(s,["dial:2174","cal_aftermath","heard:cal_aftermath_1","hangup"])
    _check(s.state.rings["0188"]==1690.0,"no sooner for an early answer")
    _until(s,1795.0)
    _check(not s.state.rings.has("2174") and _rows(s,"2174   /   no answer").is_empty(),"Cal was asked, so he does not ring")
    _check(_rows(s,"LINE 1   /   0188   /   no answer").size()==1 and "WEST BOOTH" in s.screen,"the row stays on the CRT")
    words.clear()
    s.act("dial:0188")
    _check(words.front()=="booth_0","and the number still answers")

func _lost_bus() -> void:
    var s = _medic_heard(1360.0,false)
    s.act("fire_run")
    _until(s,Shift.BUS+Shift.LEAD)
    _check(s.state.bus_result=="lost" and s.state.rings.keys()==["medic","0009"],"only the exchange has something to say")
    var bell := _next_bell(s,1580.0)
    _check(bell==1530.0 and s.called_back=="medic","the patient first")
    _run(s,["red","hangup"])
    bell = _next_bell(s,1700.0)
    _check(bell==1600.0 and s.incoming_number=="0009" and s.ringing=="beige","0009 rings at 1600")
    words.clear()
    s.act("beige")
    _check(words==["exchange_grief_0"] and s.state.contact=="0009","who called about the bus")
    _check("exchange_echo" in s.options("call") and not s._seen("dead_air"),"the line stays open for questions")
    s.act("hangup")
    _check(_next_bell(s,Shift.RELAY)==INF,"nobody calls for a bus that is gone")
    s = _medic_heard(1360.0,false)
    s.act("fire_run")
    _until(s,1510.0)
    _run(s,["dial:0009","exchange_echo","hangup"])
    _until(s,1700.0)
    _check(_rows(s,"0009   /   no answer").is_empty(),"nobody repeats what she has asked for")

func _clinic_van() -> void:
    # Vega has just seen the yellow roof. Ora waits until he has said so.
    var van := "Pine Rest • clinic van on site. Call by 00:16:30."
    for step in STEPS:
        for saved in [false,true]:
            var s = _medic_heard(1499.0,saved)
            s._mark("motel_alarm")
            _until(s,Shift.VAN-0.125,step)
            _check(words==(["bus_confirm_0"] if saved else ["bus_lost_0"]) and s.ringing=="" and notes.is_empty(),"the river has the room at %s" % step)
            _until(s,Shift.VAN,step)
            _check(s.ringing=="beige" and s.incoming_number=="6211" and notes==[van] and _rows(s,"Clinic van at Pine Rest").size()==1,"then the clinic at %s" % step)
            _check(_rows(s,"Clinic van at Pine Rest")[0].begins_with("00:12:12"),"in the log when it rings")
    # Talking to her already, or quicker on the dial than she is.
    for at in [1490.0,1505.0]:
        var s = _medic_heard(at,false)
        s._mark("motel_alarm")
        s.act("dial:6211")
        _until(s,1560.0,0.25)
        _check("clinic_after_loss_0" in words and notes.is_empty() and s.state.contact=="6211","she says it on the line at %d" % at)
        s.act("hangup")
        while s.time < 1700.0:
            s.tick(0.25)
            _check(s.ringing!="beige" or s.incoming_number!="6211","and does not ring about it")

func _clearances() -> void:
    # The crew is due in the middle of Cal's ring.
    var s = _medic_heard(1322.0)
    _until(s,1498.0)
    s.act("beige")
    _until(s,Shift.VAN)
    _run(s,["motel_clinic","hangup"])
    var eta: float = s.state.medic_eta
    _next_bell(s,1540.0)
    _check(s.called_back=="medic" and s.time==1530.0,"half a minute after the bridge report")
    _run(s,["red","hangup"])
    var bell := _next_bell(s,1700.0)
    _check(s.incoming_number=="2174" and bell==eta+30.0,"half a minute after the clinic van")
    # A patrol car stopping in front of the glass.
    s = _medic_heard(1360.0)
    s.act("fire_run")
    _until(s,1560.0)
    s.state.seen[Shift.WINDOW_WARNING] = 1560.0
    _check(_next_bell(s,1700.0)==1605.0,"nobody rings into the headlights")
    # The idle pair repeating a number.
    s = _medic_heard(1360.0)
    s.act("fire_run")
    _until(s,1520.0)
    s.pair_repeats = 1590.0
    _check(_next_bell(s,1700.0)==1600.0,"nor over the keys of an empty set")
    s.pair_repeats = 1550.0
    s = _medic_heard(1360.0)
    s.act("fire_run")
    _until(s,1520.0)
    s.pair_repeats = 1550.0
    _check(_next_bell(s,1700.0)==1575.0,"once they are done he keeps his time")

func _the_car() -> void:
    # Vega drives past the front window half a minute after the order. Tess has
    # the line to herself, and the car is never suddenly half way along.
    for wait in [0.0,2.5,13.0,24.0,39.0,INF]:
        for held in [0.0,45.0]:
            _drive_past(1925.0,wait,held)
    # The other line is open until it is too late for her bell.
    _drive_past(2189.0,0.0,190.0)
    # An old tape is playing at the CRT until hers follows it.
    for played in [20.0,34.0,41.0]:
        _drive_past(1925.0,INF,0.0,played)

## Orders Vega out with a second line open for so long, and picks Tess up after
## so many seconds of her bell or plays her tape.
func _drive_past(at: float, wait: float, held: float, played := INF) -> void:
    var s = _exchange_heard(at)
    _run(s,["photo","approach:orchard","relay_police"])
    if held > 0.0:
        s.act("dial:6211")
    var ordered: float = s.time
    var rang := INF
    var lifted := INF
    var left := INF
    var age := -1.0
    while s.time < ordered+maxf(150.0,held+40.0):
        s.listening = played < INF and s.time-ordered > 4.0 and s.time-ordered < played+9.0
        s.tick(0.25)
        if held > 0.0 and s.time == ordered+held:
            s.act("hangup")
        if s.time == ordered+played:
            s.act("replay:relay")
            lifted = s.time
        if s.called_back == "relay":
            rang = minf(rang,s.time)
            if s.time >= rang+wait:
                s.act("red")
                lifted = s.time
        if lifted < INF and s.time == lifted+9.0:
            s.act("hangup")
        var next := Patrol.patrol_elapsed(s.state,s.time)
        if next >= 0.0:
            left = minf(left,s.time)
            _check(next == age+0.25 if age >= 0.0 else next < 0.25,"the car comes from the end of the road, not %.2f after %.2f" % [next,age])
            _check(s.called_back == "" and (s.time < rang or s.time >= lifted+10.0 or lifted == INF),"and not under Tess, %s after the bell" % (s.time-rang))
        age = next
    # Lifted, played, rung out or given up.
    var over := lifted
    if lifted == INF:
        over = rang+RingBack.RING if rang < INF else -float(s.state.rings.relay)
    var due := maxf(ordered+32.0,over+10.0)
    if due >= s.state.relay_eta:
        due = INF
    _check(left == due and age < 0.0,"half a minute after the order or once Tess is done, not %.2f" % (left-ordered))

func _asked_already() -> void:
    # She calls Cal while he is about to ring.
    var s = _medic_heard(1360.0)
    s.act("fire_run")
    _until(s,1570.0)
    _run(s,["dial:2174","cal_aftermath","hangup"])
    _check(_next_bell(s,Shift.RELAY)==INF and not s.state.rings.has("2174"),"never for something already asked")
    # Played at the CRT before the bell, or while it rings.
    for at in [1365.0,1375.0]:
        s = _medic_heard(1360.0)
        s.act("fire_run")
        _until(s,at)
        words.clear()
        s.act("replay:medic")
        _check(words.front()=="medic_saved_0" and s.ringing=="" and s.state.rings.medic==-s.time,"heard on the tape")
        _check(_next_bell(s,1500.0)==INF and _rows(s,"no answer").is_empty(),"so he need not ring")
    # An unanswered red phone brings the news itself.
    s = _watch()
    _until(s,Shift.BUS)
    _run(s,["red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    _until(s,Shift.MEDIC+4.0)
    beeps = 0
    s.act("fire_run")
    _check(s.ringing=="red" and s.called_back=="" and beeps==0 and s.state.rings.is_empty(),"the first bell goes on")
    _check("Answer the red telephone." in s.objective,"that one is still a task")
    words.clear()
    s.act("red")
    _check(words.front()=="medic_saved_0","and brings the news")
    _check(_next_bell(s,1500.0)==INF,"nothing to add")
    # Cal has to wait while that bell is going, and does not count as missed.
    s = _watch()
    _until(s,Shift.BUS)
    _run(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    _until(s,1322.0)
    s.act("fire_run")
    _until(s,1590.0)
    _check(s.ringing=="red" and s.called_back=="" and s.state.rings["2174"]>1590.0,"never under another bell")
    _run(s,["red","hangup"])
    var hung: float = s.time
    var bell := _next_bell(s,1700.0)
    _check(s.incoming_number=="2174" and bell>=hung+4.0 and bell<=hung+10.0,"his turn comes")
    _check(_rows(s,"no answer").is_empty(),"nobody was missed")

func _waits() -> void:
    # A wait stops when a bell starts and once more when it gives up. Its
    # label never says that somebody might ring.
    var s = _medic_heard(1360.0)
    _run(s,["fire_run"]+EVIDENCE)
    var label: String = s.options("crt").advance
    _check(label=="Wait for BUS 7 report • 00:12:00","the label names the report")
    s.act("advance")
    _check(s.time==1371.0 and s.ringing=="red","the wait ends at the bell")
    _check(s.options("crt").advance==label,"same label while it rings")
    s.act("advance")
    _check(s.time==1410.5 and s.ringing=="" and "no answer" in s.history.back(),"and when it gives up")
    s.act("advance")
    _check(s.time==1500.0 and words.has("bus_confirm_0"),"then the report")
    s.act("advance")
    _check(s.time==1575.0 and s.incoming_number=="2174","then Cal")
    _run(s,["beige","heard:cal_aftermath_1","hangup","advance"])
    _check(s.time==1750.0 and s.incoming_number=="0188","then the booth")
    s.act("advance")
    _check(s.time==1789.5 and s.ringing=="","let it ring")
    s.act("advance")
    _check(s.time==1860.0,"and the next stamp")
    # Something said in the room when she sits down is long over in the wait.
    s = _medic_heard(1360.0)
    s.act("fire_run")
    s.listening = true
    s.act("advance")
    _check(s.time==1371.0 and s.ringing=="red","a wait outlasts the last word")

func _saves() -> void:
    # Saved during a ring, before one, with the receiver up, after a missed one.
    var s = _medic_heard(1360.25)
    _run(s,["fire_run"]+EVIDENCE)
    for at in [1362.0,1371.25,1380.0,1410.5,1411.0,1500.0,1540.0,1575.0,1600.5,1700.0]:
        _until(s,at,0.25)
        var copy = _copy(s)
        _check(copy.dump()==s.dump() and copy.ringing==s.ringing and copy.incoming_number==s.incoming_number and
            copy.called_back==s.called_back and copy.pending_red==s.pending_red and copy.objective==s.objective and
            copy.screen==s.screen,"the same ring after loading at %.2f" % at)
        _until(copy,Shift.RELAY,1.0)
        var other = _copy(s)
        _until(other,Shift.RELAY,60.0)
        _check(copy.dump()==other.dump(),"and the same rest of the night from %.2f" % at)
    # Odd names in a file ring nothing and stop nothing.
    var data: Dictionary = s.dump()
    data.state.rings = {"bus":1710.0,"nobody":1720.5,"medic":1000.0}
    s.restore(data)
    _until(s,Shift.RELAY,7.0)
    _check(_rows(s,"nobody").is_empty() and _rows(s,"no answer").size()==2,"unknown callers stay unknown")
    # Nor does a last bell that never was keep the next one from coming.
    s = _medic_heard(1360.0)
    _run(s,["fire_run"])
    data = s.dump()
    for odd in [INF,-INF,NAN,"x",true,{}]:
        data.state.seen.last_ring = odd
        s.restore(data.duplicate(true))
        _check(_next_bell(s,1500.0)==1360.0+RingBack.SOON,"a last bell at %s" % odd)

func _older_saves() -> void:
    var s = _medic_heard(1360.0)
    _run(s,["fire_run"]+EVIDENCE)
    _until(s,1600.0)
    var old: Dictionary = s.dump()
    old.state.erase("rings")
    old.state.seen.erase("last_ring")
    old.history = old.history.filter(func(row): return "no answer" not in row)
    var copy = Shift.new()
    copy.restore(old)
    _check(copy.state.rings=={"2174":1640.0} and copy.ringing=="","an old night still has Cal to come")
    _check(_next_bell(copy,1700.0)==1640.0 and copy.incoming_number=="2174","later than usual")
    copy = Shift.new()
    copy.restore(old)
    copy.act("replay:medic")
    _check(copy.state.rings.keys()==["2174"],"rescues of an old night are not repeated")
    _until(s,1790.0)
    old = s.dump()
    old.state.erase("rings")
    old.state.seen.erase("cal_aftermath")
    copy.restore(old)
    _check(copy.state.rings.is_empty() and _next_bell(copy,Shift.RELAY)==INF,"too late to begin with it")
    var early = _watch()
    _until(early,700.0)
    old = early.dump()
    old.state.erase("rings")
    copy.restore(old)
    _check(copy.state.rings.is_empty(),"nothing before the first call")

func _random_nights() -> void:
    var rng := RandomNumberGenerator.new()
    var moves := ["red","beige","hangup","hangup","hangup","advance","breaker","fire_run","medic_go","motel_clinic",
        "relay_police","relay_fire","approach:orchard","approach:meter","dial:2174","dial:3103","dial:6211","dial:0009","dial:0188",
        "bus_hazard","crossing:Cider","bus_warn","pin:Cider","intercept","cal_aftermath","exchange_echo","booth_replay",
        "replay:medic","replay:relay","replay:bus","window:west","heard:bus_river_3","heard:bus_saved_1","heard:cal_aftermath_1"]
    for night in NIGHTS:
        rng.seed = 7100+night
        var s = Shift.new()
        var said := []
        s.line.connect(func(id,_who,_text): said.append(id))
        _until(s,Shift.BUS)
        if night%3:
            _run(s,["red","hangup"])
            if night%3==1: _run(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
            _until(s,Shift.MEDIC)
            _run(s,["red","hangup"])
            if night%2: _run(s,["fire_run"])
        var last := -INF
        var on := ""
        var since := 0.0
        while s.time < Shift.SELF and s.ending=="":
            s.listening = rng.randf()<0.3
            var free: bool = s.state.contact=="" and s._ready_to_wait()
            var quiet: bool = not s.listening
            var before: float = s.time
            var mode := rng.randf()
            if mode<0.42:
                s.tick(rng.randf_range(0.02,2.2))
            elif mode<0.47:
                s.tick(rng.randf_range(2.0,70.0))
            elif mode<0.475:
                var twin = _copy(s)
                _check(twin.dump()==s.dump() and twin.ringing==s.ringing and twin.called_back==s.called_back,"random save")
                var other = _copy(s)
                var ahead: float = s.time+rng.randf_range(20.0,160.0)
                _until(twin,ahead,0.7)
                _until(other,ahead)
                _check(twin.dump()==other.dump(),"the same night in small steps and in one")
            else:
                var move: String = moves[rng.randi()%moves.size()]
                if s.called_back!="" and rng.randf()<0.2:
                    move = s.ringing
                var rung: String = s.called_back
                var free_wait: bool = move=="advance" and s.options("crt").has("advance")
                var missed := _missed(s)
                said.clear()
                s.act(move)
                if free_wait:
                    quiet = true
                    var stops: Array = [Shift.BUS,Shift.MEDIC,1460.0,1500.0,1860.0,Shift.RELAY,2430.0,Shift.SELF]
                    # The one ring for an open name is a bell like the others.
                    var ended: bool = s.called_back!="" or s.knell!="" or (_missed(s)==missed+1 and s.time==float(s.state.seen.get("last_ring",-1.0)))
                    _check(s.time>before and (s.time in stops or ended),"a wait never stops for nothing • %.2f" % s.time)
                    _check(not "back" in s.options("crt").get("advance",""),"no hint in the label")
                elif rung!="" and ((move=="red" and rung in RingBack.RED) or (move=="beige" and rung in RingBack.BEIGE)):
                    answered[rung] = int(answered.get(rung,0))+1
                    _check(s.called_back=="" and not said.is_empty() and s.state.contact==(move if move=="red" else rung),"picked up "+rung)
            var step: float = s.time-before
            if s.called_back!=on:
                if s.called_back!="":
                    since = s.state.rings[s.called_back]
                    _check(since>=before and since<=s.time,"a bell starts in time")
                    if step<2.3: _check(free and quiet,"only into a free, quiet room")
                    _check(s._unheard()=="","and never under another bell")
                    _check(since-last>=RingBack.LULL or last==-INF,"a minute between rings • %.1f" % (since-last))
                    for event in [1500.0,s.state.medic_eta,s.state.relay_eta]:
                        _check(event<0. or since>=event+30.0 or event>=since+RingBack.RING+20.0,"clear of what speaks by itself")
                    var kept: bool = RingBack.BEIGE.has(s.called_back) or s._deadline(s.called_back)-20.0>=since+RingBack.RING
                    _check(kept,"over well before the stamp")
                on = s.called_back
            if s.called_back!="":
                _check(s.time<since+RingBack.RING,"never longer than seven bursts")
                var red: bool = s.called_back in RingBack.RED
                _check(s.ringing==("red" if red else "beige") and s.incoming_number==("6211" if red else s.called_back) and
                    s.pending_red==("%s/back/%d" % [s.called_back,s.state.records.size()] if red else ""),"the right set")
                _check(not "Answer the red telephone." in s.objective,"never a task")
            last = maxf(last,RingBack._since(s,"last_ring"))
            _check(s.state.rings.values().all(func(at): return at+RingBack.RING>s.time if at >= 0.0 else at <= -Shift.MEDIC and at >= -s.time),"no ring is left behind, %s at %s" % [s.state.rings,s.time])
