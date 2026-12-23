extends SceneTree
## The names on the clipboard in the longer shift. Everybody a case was about
## gets a row, no more than three of them ring, and nobody rings into a case
## that is still open, a call of somebody living, the dispatcher's own voice
## or the last nine minutes.
const Campaign = preload("res://campaign/campaign.gd")
const Shift = preload("res://sim/shift.gd")
const Tally = preload("res://sim/tally.gd")
const F = preload("res://tests/campaign_fixture.gd")
const FIRST := ["bus","medic","relay"]
## Never out of the hands of the dispatcher, or nobody was ever found.
const NO_NUMBER := ["wren","ident","warning"]
var s
var checks := 0
var failures := 0
var heard := []
var book := {}

func check(ok: bool, label: String) -> void:
    checks += 1
    if ok:
        return
    failures += 1
    if failures < 30:
        printerr("FAIL %s  %s" % [s._clock(s.time,true) if s else "",label])

func _initialize() -> void:
    s = Campaign.new()
    book = s.book
    _directory()
    _first_night()
    _each_alone()
    _whole_nights()
    _mailbox()
    _saves()
    print("Names in the longer shift • %d checks • %d failures" % [checks,failures])
    quit(int(failures > 0))

func with_names() -> Array:
    return FIRST+book.keys().filter(func(id): return book[id].victim != "")

func _directory() -> void:
    var later = Campaign.new()
    F.until(later,5000.0)
    var board: Dictionary = later.dump()
    for id in book:
        var c: Dictionary = book[id]
        var number: String = c.get("line","")
        check((number == "") == (c.victim == "" or id in NO_NUMBER),"a number for everybody who had one • "+id)
        check(number == "" or (number.length() == 4 and number.is_valid_int()),"four digits • "+id)
        if c.victim == "":
            check(s._person(id).is_empty(),"nobody • "+id)
            continue
        var who: String = s._person(id).who
        check(who.split(" + ")[0] in c.victim and who.length() <= 28,"the wording of the script • "+who)
        if number != "":
            # Whoever looks it up gets somebody, or three falling tones.
            later.restore(board)
            later.state.voice = ""
            later.act("dial:"+number)
            check(later.state.voice != "" and later.state.contact == number,"it can be dialled • "+number)
    check(s._person("camp").who == "Nita Park + 4","Nita and the campers")

## The first chapter keeps the same page as the short shift, row for row.
func _first_night() -> void:
    for bus in ["call","none"]:
        for medic in ["crew","none"]:
            for relay in ["patrol","none"]:
                var pages := []
                for script in [Shift,Campaign]:
                    s = script.new()
                    for turn in [[Shift.BUS,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"] if bus == "call" else []],
                            [Shift.MEDIC,["radio:154.3","fire_run"] if medic == "crew" else []],
                            [Shift.RELAY,["radio:154.3","relay_guide","photo","approach:orchard","radio:155.7","relay_police"] if relay == "patrol" else []]]:
                        F.until(s,turn[0])
                        F.acts(s,["red","hangup"]+turn[1])
                    F.until(s,Shift.RELAY+Shift.LEAD)
                    pages.append([Tally.rows(s),s.history.filter(func(row): return "No message" in row)])
                    if s is Campaign:
                        check(s.state.knells.has("relay") == (relay == "none"),"there is time for Tess in the longer shift")
                check(pages[0][1].size() <= int(bus == "none")+int(medic == "none"),"one row for each at most")
                check(pages[0] == pages[1],"the same three names %s %s %s: %s" % [bus,medic,relay,pages])

## One dispatcher who needs a while for every case, and who loses some. The
## clock can start from any moment of another night.
func night(lost: Array, pause := 45.0, answer := false, until := Campaign.FINISH-1.0, from := {}, keep := {}) -> Array:
    s = Campaign.new()
    var rings := []
    if from.is_empty():
        F.opening(s,"none" if "bus" in lost else "call","none" if "medic" in lost else "crew","none" if "relay" in lost else "patrol")
    else:
        s.restore(from)
    var plan := []
    for id in book:
        plan.append([float(book[id].at),id,true])
        plan.append([float(book[id].at)+pause,id,false])
    plan.sort_custom(func(a,b): return a[0] < b[0])
    plan.append([until,"",false])
    var last: String = s.knell
    for step in plan:
        if step[0] < s.time:
            continue
        if step[2]:
            # Nothing rings in a good night, so it can be cut anywhere.
            if s.time < step[0]-0.5 and s.state.knells.is_empty():
                F.until(s,minf(step[0]-0.5,until))
                keep[step[1]] = s.dump()
        while s.time < minf(step[0],until):
            var ready: bool = s.state.contact == ""
            s.tick(minf(3.0,step[0]-s.time))
            if s.knell == last:
                continue
            last = s.knell
            if last == "":
                continue
            rings.append([last,s.state.knells[last]])
            _fits(last,ready)
            if answer:
                s.act("beige")
                check(s.state.voice == "line_dead" and s.state.contact == s._person(last).number and s.options("call").is_empty(),"dead air • "+last)
                s.act("hangup")
                last = s.knell
        if step[1] == "" or s.time >= until:
            break
        if step[2]:
            F.receive(s)
        elif step[1] not in lost:
            for action in F.BEST[step[1]]:
                F.command(s,step[1],action)
    return rings

func _fits(id: String, ready: bool) -> void:
    var at: float = s.state.knells[id]
    var end := at+Tally.RING
    var due: float = s._deadline(id)+Shift.LEAD
    check(s.ringing == "beige" and s.incoming_number == s._person(id).number and s.called_back == "","the right number • "+id)
    check(at >= due and at <= due+Tally.WAIT,"nine minutes, or as soon as it may • %s +%d" % [id,at-due])
    check(ready and s.state.contact == "" and s.time >= s.state.incoming.get("until",0.0),"a free moment • %s at %s, now %s active %s incoming %s" % [id,at,s.time,s.state.active,s.state.incoming])
    check(Tally.open(s,id) and not "beige" in s.objective,"an open name and not a word about it • "+id)
    for other in s.state.active if at >= Campaign.TRANSITIONS[1] else []:
        check(s._solved(other) or end+Tally.BEFORE <= s._deadline(other)-Tally.LAST,"nobody's last minute • %s in %s" % [id,other])
    if at < Campaign.TRANSITIONS[1]:
        return
    for moment in s._schedule:
        check(moment >= end+Tally.BEFORE or moment <= at-Tally.AFTER,"clear of what is due • %s at %d, %d" % [id,at,moment])
        if s._callbacks.has(moment):
            check(moment >= end+Tally.BEFORE or at >= s._callbacks[moment].until+Tally.LULL,"clear of whoever wants to talk • "+id)
    var mine := [float(book.self.at),s._deadline("self")+Campaign.SELF_REPORT_GAP]
    check(end < mine[0] or at > mine[1],"not while the other voice is on the line • "+id)
    check(end < book.last.at,"nor in the last nine minutes • "+id)

func _each_alone() -> void:
    var rang := []
    var good := {}
    check(night([],45.0,false,Campaign.FINISH-1.0,{},good).is_empty() and s.state.knells.is_empty(),"nobody rings when everybody lives")
    check(Tally.rows(s).map(func(row): return row.id) == with_names(),"everybody in the order of the stamps")
    check(Tally.rows(s).all(func(row): return row.fate == "saved" and row.at == s._deadline(row.id)),"and the page is full of ticks")
    for id in with_names():
        # The gate of a good night already keeps the lower bank dry.
        if id in FIRST+["slope"]:
            continue
        # The road from the last call before this case to well after its ring.
        var due: float = s._deadline(id)+Shift.LEAD
        var bells := night([id],45.0,false,minf(due+Tally.WAIT+Tally.RING+1.0,Campaign.FINISH-1.0),good[id])
        var rows: Array = Tally.rows(s).filter(func(row): return row.id == id)
        check(rows.size() == 1 and rows[0].fate == ("missing" if id in ["wren","ident"] else "lost"),"no tick • %s %s" % [id,rows])
        s.strike(id,0.4)
        check(s.state.struck.has(id) == (id not in ["wren","ident"]),"the pencil is for the lost • "+id)
        if id in NO_NUMBER+["roll"]:
            check(bells.is_empty() and not s.state.knells.has(id),"nobody rings • "+id)
            continue
        var heard: bool = bells.any(func(bell): return bell[0] == id)
        check(s.state.knells[id] == (Tally.RANG if heard else Tally.FILED) and s.state.messages.has("open:"+id),"it rings, or it goes to the messages • %s %s" % [id,s.state.knells])
        if heard: rang.append(id)
    check(rang.size() >= 14,"hardly anybody is left without a ring: %s" % [rang])

func _whole_nights() -> void:
    night(with_names())
    check(s.state.knells.values().count(Tally.RANG) <= Tally.MOST and s.state.messages.keys().filter(func(key): return key.begins_with("open:")).size() <= 2*Tally.MOST,"no more than three and three")
    var rng := RandomNumberGenerator.new()
    for seed_number in 5:
        rng.seed = 1997+seed_number
        var lost := with_names().filter(func(_id): return rng.randf() < 0.3)
        var ids := night(lost,rng.randf_range(20.0,130.0),seed_number%2 == 1).map(func(bell): return bell[0])
        var rang: int = s.state.knells.values().count(Tally.RANG)
        check(rang > 0 and rang <= Tally.MOST and s.state.knells.values().count(Tally.FILED) <= Tally.MOST,"three at most: %s" % s.state.knells)
        for id in ids: check(ids.count(id) == 1,"once for each")

func _mailbox() -> void:
    night(["spur"],45.0,false,4000.0)
    var key := "open:spur"
    check(s.state.knells.spur == Tally.RANG and s.state.messages.has(key),"a missed ring leaves a message")
    var rang: float = s.state.messages[key].time
    check(s.history.has("%s   6550   /   No message." % s._clock(rang,true)),"and a row in the log")
    var unheard: int = s.state.messages.values().filter(func(item): return not item.heard).size()
    check(" %d new" % unheard in s.options("crt").mailbox and not s.state.messages[key].heard,"the terminal counts it: "+s.options("crt").mailbox)
    s.act("mailbox")
    var row: String = s.options("crt").get("mail:"+key,"")
    check(row.begins_with("%s  6550  No message." % s._clock(rang,true)) and row.ends_with(" NEW") and row.length() == 36,"in the list of messages: "+row)
    s.act("mail:"+key)
    check(s.state.voice == "line_dead" and s.state.messages[key].heard and not s.state.messages[key].has("partial"),"nothing is on it")
    check(s.options("crt").get("mail:"+key,"").ends_with("PLAY"),"it can be played again")
    # The same name crossed out before the nine minutes are over.
    night(["spur"],45.0,false,s._deadline("spur")+Shift.LEAD-2.0)
    s.strike("spur",1.0)
    F.until(s,4000.0)
    check(s.state.knells.spur == Tally.NEVER and not s.state.messages.has(key),"no ring and no message for a finished line")

func _saves() -> void:
    for at in [2800.0,3950.0,3954.0,6200.0]:
        night(["relay","spur","ward","badge"],60.0,false,at)
        s.pen()
        s.strike("spur",0.5)
        var data: Dictionary = bytes_to_var(var_to_bytes(s.dump()))
        var copy = Campaign.new()
        copy.restore(data)
        check(copy.dump() == s.dump() and copy.knell == s.knell and copy.names() == s.names(),"the same page after loading at %d" % at)
        F.until(copy,minf(at+700.0,Campaign.FINISH-1.0))
        F.until(s,minf(at+700.0,Campaign.FINISH-1.0))
        check(copy.dump() == s.dump(),"and the same hours after it")
        # A save from before there was such a page.
        for key in ["struck","penned","knells","ticking"]: data.state.erase(key)
        for key in data.state.messages.keys():
            if key.begins_with("open:"): data.state.messages.erase(key)
        copy = Campaign.new()
        copy.restore(data)
        check(copy.names().size() == Tally.rows(copy).size() and copy.state.struck.is_empty(),"its page is written")
        for id in copy.state.knells:
            var planned: float = copy.state.knells[id]
            check(planned == Tally.NEVER if copy._deadline(id)+Shift.LEAD <= at else planned == copy._deadline(id)+Shift.LEAD,"and nobody rings about what is long past • "+id)
