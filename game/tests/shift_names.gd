extends SceneTree
## The names on the clipboard. Who gets there and when, what the red pencil may
## do to them, and the one ring for a name that was left open.
## Run with godot --headless --path game --script res://tests/shift_names.gd

const Shift = preload("res://sim/shift.gd")
const Tally = preload("res://sim/tally.gd")
const WHO := {"bus":"Cal Mercer + 9","medic":"Amos Bell","relay":"Tess"}
const NIGHTS := 260
var checks := 0
var failures := 0
var words := []
var bells := 0
var rang := 0
var filed := 0
var lifted := 0

func _initialize() -> void:
    _names()
    _pencil()
    _one_ring()
    _lifted()
    _dialled_over()
    _waiting()
    _never()
    _cancelled()
    _last_nine()
    _clock()
    _saves()
    _older_saves()
    _damaged()
    _random_nights()
    print("Names on the clipboard • %d checks • %d random nights with %d rings, %d answered, %d filed • %d failures" % [checks,NIGHTS,rang,lifted,filed,failures])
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
    words.clear()
    bells = 0
    s.line.connect(func(id,_who,_text): words.append(id))
    s.alert.connect(func(_text): bells += 1)
    return s

## Every call heard and put down again. Whoever is not in the list is lost.
func _night(saved: Array, until := Shift.SELF):
    var s = _watch()
    for turn in [[Shift.BUS,"bus",["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]],
            [Shift.MEDIC,"medic",["fire_run"]], [Shift.RELAY,"relay",["approach:orchard","relay_police"]]]:
        if turn[0] >= until:
            break
        _until(s,turn[0])
        _run(s,["red","hangup"])
        if turn[1] in saved:
            _run(s,turn[2])
    _until(s,until)
    words.clear()
    return s

## Bus 7 is in the river, the rest of the board is covered.
func _open_bus(until := 2030.0):
    return _night(["medic","relay"],until)

func _rows(s, text: String) -> Array:
    return s.history.filter(func(row): return text in row)

func _copy(s):
    var other = Shift.new()
    other.restore(bytes_to_var(var_to_bytes(s.dump())))
    return other

func _names() -> void:
    for mask in 8:
        var saved := []
        for i in 3:
            if mask & (1<<i): saved.append(WHO.keys()[i])
        var s = _night(saved,Shift.BUS+Shift.LEAD-0.25)
        _check(Tally.rows(s).is_empty() and not s.unwritten and s.names().is_empty(),"nobody before the first stamp")
        s = _night(saved)
        var rows: Array = Tally.rows(s)
        _check(rows.map(func(row): return row.id)==["bus","medic","relay"],"in the order of the stamps %s" % mask)
        _check(rows.map(func(row): return row.at)==[1500.0,1860.0,2430.0],"with the time of the stamp")
        _check(rows.map(func(row): return row.who)==WHO.values(),"as the script calls them")
        for row in rows:
            _check(row.fate==("saved" if row.id in saved else "lost") and row.share==0.0,"%s for %s" % [row.fate,row.id])
            _check(Tally.open(s,row.id)==(row.id not in saved),"only the lost stay open")
            s.strike(row.id,0.5)
            _check(s.state.struck.has(row.id)==(row.id not in saved),"only an open row takes the pencil")
        # Nobody has turned away from the clipboard yet.
        _check(s.unwritten and s.names().is_empty(),"written when nobody looks")
        s.pen()
        _check(not s.unwritten and s.names().size()==3 and s.names()[0].who=="Cal Mercer + 9","all three at once")
    # A row at a time, each the next time the clipboard is out of view.
    var s = _night([],Shift.BUS+Shift.LEAD)
    _check(s.unwritten and s.names().is_empty(),"the stamp alone writes nothing")
    s.pen()
    _until(s,Shift.MEDIC+Shift.LEAD)
    _check(s.unwritten and s.names().size()==1,"the second name waits for its own moment")
    s.pen()
    _check(s.names().map(func(row): return row.id)==["bus","medic"] and not s.unwritten,"and joins the first")
    _check(Tally.called("Nita Park and four campers",5)=="Nita Park + 4","somebody and the others with them")
    for name in ["Mill cottages","Two county patients","Cecil Downs"]:
        _check(Tally.called(name,3)==name,"a name stays a name")

func _pencil() -> void:
    var s = _night([])
    s.strike("bus",0.4)
    _check(is_equal_approx(s.state.struck.bus,0.4) and Tally.open(s,"bus") and not s.state.seen.has("struck:bus"),"half a line")
    s.strike("bus",0.2)
    _check(is_equal_approx(s.state.struck.bus,0.4),"wax does not come off")
    for odd in [NAN,INF,-INF]:
        s.strike("bus",odd)
    _check(is_equal_approx(s.state.struck.bus,0.4),"no line without a hand")
    var copy = _copy(s)
    _check(copy.dump()==s.dump() and Tally.rows(copy)==Tally.rows(s),"half a line is in the save")
    copy.strike("bus",1.0)
    _check(copy.state.struck.bus==1.0 and not Tally.open(copy,"bus") and copy.state.seen["struck:bus"]==copy.time,"and goes on from there")
    copy.strike("bus",0.3)
    copy.strike("bus",1.0)
    _check(copy.state.struck.bus==1.0,"a finished line stays")
    _check(Tally.last_name(copy)=={"name":"Cal Mercer + 9","struck":true},"the last one crossed out")
    copy.strike("medic",0.9)
    _check(Tally.last_name(copy).name=="Cal Mercer + 9","half a line crosses nobody out")
    copy.tick(3.0)
    copy.strike("medic",1.0)
    _check(Tally.last_name(copy)=={"name":"Amos Bell","struck":true},"then Amos")
    _check(Tally.last_name(s)=={"name":"Tess","struck":false},"without a finished line the last open name")
    _check(Tally.last_name(_night(["bus","medic","relay"])).is_empty(),"nobody to name")
    var early = _night([],Shift.BUS+20.0)
    early.strike("bus",1.0)
    early.strike("nobody",1.0)
    _check(early.state.struck.is_empty(),"nobody is crossed out before the stamp")
    var before: Array = copy.history.duplicate()
    copy.strike("relay",1.0)
    _check(copy.history==before and copy.objective==s.objective,"nothing in the game says a word about it")

func _one_ring() -> void:
    var first := {}
    for step in [0.016,1.0,60.0]:
        var s = _open_bus()
        var goal: String = s.objective
        var from := INF
        var to := INF
        bells = 0
        while s.time < 2140.0:
            s.tick(minf(step,2140.0-s.time))
            if s.knell != "":
                from = minf(from,s.time)
                to = s.time
                _check(s.knell=="bus" and s.ringing=="beige" and s.incoming_number=="2174","the number of Bus 7")
                _check(s.called_back=="" and s.objective==goal,"nobody says what it is")
        if step < 2.0:
            _check(from>=2040.0 and from<=2040.0+step,"nine minutes to the second at %s: %s" % [step,from])
            _check(to<2048.0 and to>=2048.0-2.0*step,"one ring and a pause")
        _check(_rows(s,"No message")==["00:21:00   2174   /   No message."],"a row for it: %s" % [_rows(s,"No message")])
        _check(s.state.knells=={"bus":Tally.RANG} and s.ringing=="" and "line_dead_0" not in words,"once")
        _check(bells==0,"and no other sound")
        if first.is_empty():
            first = s.dump()
        _check(s.dump()==first,"the same night at a step of %s" % step)
        _until(s,Shift.SELF)
        _check(_rows(s,"No message").size()==1,"never again")

func _lifted() -> void:
    for after in [0.0,4.0,7.9]:
        var s = _open_bus()
        _until(s,2040.0+after)
        s.act("beige")
        _check(words==["line_dead_0"] and s.state.contact=="2174" and s.ringing=="","dead air")
        _check(s.state.ticking=="bus" and s.options("call").is_empty(),"nobody to ask anything")
        _until(s,2100.0,1.0)
        _check(s.state.contact=="2174" and words==["line_dead_0"],"nobody hangs up")
        _check(_rows(s,"No message").is_empty(),"nothing was missed")
        s.act("hangup")
        _check(s.state.contact=="" and s.state.ticking=="","until she does")
        s.act("dial:2174")
        _check(s.state.ticking=="" and s.state.contact=="2174","the number is the number it always was")
        s.act("hangup")
        _until(s,Shift.SELF)
        _check(_rows(s,"No message").is_empty() and s.state.knells.bus==Tally.RANG,"and it does not come back")
    # With an open line in her hand the red telephone can still be lifted.
    var s = _night(["medic","relay"],2040.0)
    s.act("beige")
    s.act("red")
    _check(s.state.ticking=="" and s.state.contact!="2174","one line at a time")

func _dialled_over() -> void:
    var s = _open_bus()
    _until(s,2042.0)
    s.act("dial:6211")
    _check(s.state.contact=="6211" and s.ringing=="" and s.state.ticking=="","she can dial out over it")
    _check(_rows(s,"No message")==["00:21:00   2174   /   No message."],"whoever it was has lost the line")

func _waiting() -> void:
    # A call in the hand. It waits, and not for the click of the receiver.
    var s = _open_bus()
    s.act("dial:6211")
    _until(s,2070.0,1.0)
    _check(s.knell=="" and _rows(s,"No message").is_empty(),"not into an open call")
    s.act("hangup")
    var hung: float = s.time
    while s.knell == "" and s.time < 2200.0:
        s.tick(0.25)
    _check(s.time>=hung+Tally.CLICK and s.time<=hung+Tally.CLICK+Tally.STEP,"soon after she hangs up: %s" % (s.time-hung))
    # A tape or a voice in the room.
    s = _open_bus()
    s.listening = true
    _until(s,2090.0,1.0)
    _check(s.knell=="" and _rows(s,"No message").is_empty(),"not under a tape")
    s.listening = false
    _until(s,2090.0+Tally.STEP,1.0)
    _check(s.knell=="bus","after it")
    # Somebody on the board still needs her. It rings all the same.
    s = _night(["medic"],2030.0)
    _check(not s._ready_to_wait(),"the exchange is open")
    _until(s,2039.75,0.25)
    _check(s.knell=="" and s.next_moment()==2040.0,"nine minutes are nine minutes")
    s.tick(0.25)
    _check(s.knell=="bus" and s.ringing=="beige" and "2174" not in s.objective,"it does not wait for the board")
    # Only not into the last minute that Tess has.
    s = _night(["bus"],2399.0)
    _check(not s._ready_to_wait(),"hers is still open")
    _until(s,2459.75,0.25)
    _check(s.knell=="" and _rows(s,"No message").is_empty(),"the last minute is hers")
    _until(s,Shift.SELF)
    _check(s.knell=="" and _rows(s,"No message")==["00:27:00   6211   /   No message."],"and then it is too late to ring")
    # Tess has come right in the meantime, and is quicker.
    s = _night(["medic"],2030.0)
    _run(s,["approach:orchard","relay_police"])
    while s.called_back == "" and s.time < 2130.0:
        s.tick(0.25)
    _check(s.called_back=="relay" and s.knell=="","somebody who came right is on the line")
    _run(s,["red","hangup"])
    # The room would have been taken longer if nobody had answered her.
    var quiet: float = s.time+Tally.LULL
    while s.knell == "" and s.time < 2220.0:
        s.tick(0.25)
    _check(s.knell=="bus" and s.time==quiet,"the other one a minute after her: %s" % s.time)

func _never() -> void:
    # Three minutes with a receiver in her hand.
    var s = _night(["medic"],2030.0)
    s.act("dial:3103")
    var before: Array = s.history.duplicate()
    _until(s,2219.75,1.0)
    _check(_rows(s,"No message").is_empty(),"three minutes")
    _check(is_equal_approx(s.next_moment(),2220.0) or s.next_moment()<2220.0,"the clock knows")
    _until(s,2220.0)
    _check(_rows(s,"No message")==["00:21:00   2174   /   No message."] and s.ringing=="" and s.state.knells.bus==Tally.FILED,"then it goes straight to the messages")
    _check(before.all(func(row): return row in s.history),"nothing else is touched")
    var at := []
    for row in s.history: at.append(s.read_clock(row))
    var sorted := at.duplicate()
    sorted.sort()
    _check(at==sorted,"a row goes in where it belongs")

func _cancelled() -> void:
    var s = _open_bus(2039.75)
    s.strike("bus",1.0)
    bells = 0
    _until(s,Shift.SELF,0.25)
    _check(_rows(s,"No message").is_empty() and s.state.knells.bus==Tally.NEVER,"crossed out in the last second")
    s = _open_bus(2039.75)
    s.strike("bus",0.99)
    _until(s,2041.0,0.25)
    _check(s.knell=="bus","half a line is an open name")
    s.strike("bus",1.0)
    s.tick(0.5)
    _check(s.knell=="bus" and s.state.struck.bus==1.0,"it does not stop for the pencil")
    _until(s,2050.0,0.25)
    _check(_rows(s,"No message").size()==1,"it rang")
    s = _open_bus(2100.0)
    s.strike("bus",1.0)
    _check(s.state.struck.bus==1.0 and _rows(s,"No message").size()==1,"a line after the ring changes the page and nothing else")
    s = _night(["bus","medic","relay"])
    _check(s.state.knells.is_empty() and _rows(s,"No message").is_empty() and s.state.struck.is_empty(),"a night without losses")

func _last_nine() -> void:
    # Amos has a minute between nine minutes and the last call, and Tess none.
    var s = _night(["bus","relay"],2399.0)
    _until(s,2400.0)
    _check(s.knell=="medic" and s.incoming_number=="6211","00:27:00 is early enough")
    s = _night(["bus","relay"],2399.0)
    s.listening = true
    _until(s,2412.0,1.0)
    s.listening = false
    var heard := false
    while s.time < Shift.SELF+Shift.LEAD-1.0:
        s.tick(0.5)
        heard = heard or s.knell!=""
    _check(not heard,"never in the last nine minutes")
    _check(_rows(s,"No message")==["00:27:00   6211   /   No message."],"it goes to the messages instead")
    s = _night(["bus","medic"])
    _check(not s.state.knells.has("relay"),"nobody rings about Tess in this shift")
    _until(s,Shift.SELF+Shift.LEAD-1.0,1.0)
    _check(_rows(s,"No message").is_empty(),"nor is anything filed")

func _clock() -> void:
    # Whoever sits still gets the ring at the speed of the room.
    var s = _open_bus(2031.0)
    _check(s.next_moment()==2040.0 and s._next_incident()==2040.0,"the ring is a moment: %s" % s.next_moment())
    var label: String = s.options("crt").advance
    s.act("advance")
    _check(s.time==2040.0 and s.knell=="bus" and s.ringing=="beige","a wait ends at the bell")
    _check(s.next_moment()==2048.0,"and so is its end")
    _check(s.options("crt").advance==label and "2174" not in label,"the label says nothing about it: "+label)
    s.act("advance")
    _check(s.time==2048.0 and s.ringing=="","and when it falls silent")
    _check(s.next_moment()>2048.0 and s._next_incident()>2048.0,"nothing after it")
    s = _open_bus(2031.0)
    s.strike("bus",1.0)
    _check(s.next_moment()!=2040.0 and s._next_incident()>2048.0,"nor for a name that is crossed out")
    s.act("advance")
    _check(s.knell=="" and s.time>2048.0,"the wait goes over it")

func _saves() -> void:
    var s = _open_bus(1990.0)
    for at in [2039.75,2040.0,2044.0,2047.75,2048.0,2100.0]:
        _until(s,at,0.25)
        var copy = _copy(s)
        _check(copy.dump()==s.dump() and copy.ringing==s.ringing and copy.knell==s.knell and copy.incoming_number==s.incoming_number,"the same ring after loading at %s" % at)
        _until(copy,Shift.SELF,1.0)
        var other = _copy(s)
        _until(other,Shift.SELF,60.0)
        _check(copy.dump()==other.dump(),"and the same rest of the night from %s" % at)
    s = _open_bus(2041.0)
    s.act("beige")
    var copy = _copy(s)
    _check(copy.state.ticking=="bus" and copy.options("call").is_empty(),"an open line is still open")
    var clean: Dictionary = s.dump()
    clean.state.contact = ""
    copy.restore(clean)
    _check(copy.state.ticking=="","without a receiver in the hand it is not")

func _older_saves() -> void:
    for at in [1700.0,2039.0,2041.0,2300.0]:
        var s = _open_bus(at)
        var old: Dictionary = s.dump()
        for key in ["struck","penned","knells","ticking"]:
            old.state.erase(key)
        old.history = old.history.filter(func(row): return "No message" not in row)
        var copy = Shift.new()
        copy.restore(old)
        _check(copy.names().size()==Tally.rows(s).size() and not copy.unwritten,"an old night has its page")
        _check(copy.state.struck.is_empty(),"and nothing on it is crossed out")
        _until(copy,2230.0,1.0) if at<2230.0 else copy.tick(60.0)
        _check(_rows(copy,"No message").size()==int(at<2040.0),"nobody rings about what is long past: %s" % at)

func _damaged() -> void:
    var s = _open_bus(2000.0)
    var data: Dictionary = s.dump()
    data.state.struck = {"bus":7.5,"medic":1.0,"nobody":0.5}
    data.state.penned = 90
    data.state.knells = {"nobody":2010.0,"medic":2020.0,"bus":1000.0}
    data.state.ticking = "nobody"
    s.restore(data)
    _check(Tally.rows(s).map(func(row): return row.share)==[1.0,0.0],"no more than a whole line, and none on the living")
    _check(s.names().size()==2 and s.state.ticking=="" and s.state.knells=={"bus":Tally.NEVER},"odd names in a file ring nothing: %s" % s.state.knells)
    data.state.struck = {"bus":-3.0}
    data.state.penned = -4
    s.restore(data)
    _check(Tally.rows(s)[0].share==0.0 and s.names().is_empty() and s.unwritten,"and nothing below nothing")
    _until(s,Shift.SELF,7.0)
    _check(_rows(s,"No message").is_empty(),"the night goes on")

func _random_nights() -> void:
    var rng := RandomNumberGenerator.new()
    var moves := ["red","beige","hangup","hangup","hangup","advance","breaker","fire_run","relay_police","relay_fire","approach:orchard",
        "dial:2174","dial:3103","dial:6211","dial:0009","bus_hazard","crossing:Cider","bus_warn","cal_aftermath","replay:medic","replay:bus","window:west"]
    for night in NIGHTS:
        rng.seed = 5400+night
        var s = Shift.new()
        for turn in [[Shift.BUS,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]],[Shift.MEDIC,["fire_run"]],[Shift.RELAY,["breaker"]]]:
            _until(s,turn[0])
            _run(s,["red","hangup"])
            if rng.randf()<0.35: _run(s,turn[1])
        var seen := {}
        var last := ""
        var since := 0.0
        while s.time < Shift.SELF+30.0 and s.ending=="":
            s.listening = rng.randf()<0.25
            var free: bool = s.state.contact==""
            var quiet: bool = not s.listening
            var done: Dictionary = s.state.struck.duplicate()
            var mode := rng.randf()
            if mode<0.5:
                s.tick(rng.randf_range(0.02,2.5))
            elif mode<0.53:
                s.tick(rng.randf_range(2.0,50.0))
                quiet = true
                free = true
            elif mode<0.54:
                var twin = _copy(s)
                _check(twin.dump()==s.dump() and twin.knell==s.knell and twin.ringing==s.ringing,"random save")
                var other = _copy(s)
                var ahead: float = s.time+rng.randf_range(20.0,120.0)
                _until(twin,ahead,0.7)
                _until(other,ahead)
                _check(twin.dump()==other.dump(),"the same night in small steps and in one")
            elif mode<0.6:
                s.strike(["bus","medic","relay"][rng.randi()%3],rng.randf()*1.1)
            else:
                var move: String = moves[rng.randi()%moves.size()]
                if s.knell!="" and rng.randf()<0.3:
                    move = "beige"
                    lifted += int(s.ringing=="beige")
                if move=="advance": quiet = true
                s.act(move)
            for id in done:
                _check(s.state.struck.get(id,0.0)>=done[id],"no line is ever undone")
            if s.knell != last:
                last = s.knell
                since = s.time
                if last != "":
                    rang += 1
                    _check(not seen.has(last),"one ring for each")
                    seen[last] = true
                    _check(free and quiet,"into a free moment")
                    _check(not s._active("relay") or s._relay_safe() or s.time+Tally.RING+Tally.BEFORE<=Shift.RELAY+Shift.LEAD-Tally.LAST,"not in anybody's last minute")
                    _check(Tally.open(s,last) and done.get(last,0.0)<1.0,"for an open name")
                    _check(s.time<Shift.SELF and s.time>=s._deadline(last)+Shift.LEAD and s.time<=s._deadline(last)+Shift.LEAD+Tally.WAIT+Tally.RING,"when it may")
            if last != "":
                _check(s.called_back=="" and s.time-since<=Tally.RING,"one bell at a time")
        filed += s.state.knells.values().count(Tally.FILED)
        _check(_rows(s,"No message").size()<=2 and seen.size()<=Tally.MOST,"at most three")
