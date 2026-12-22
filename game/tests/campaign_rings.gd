extends SceneTree
## The first night of the longer shift has the same bells as the short one.
## After it a case that comes right makes no sound at all, and a beep only
## ever means that somebody is in danger again.
const Campaign = preload("res://campaign/campaign.gd")
const Shift = preload("res://sim/shift.gd")
const F = preload("res://tests/campaign_fixture.gd")
var s
var checks := 0
var failures := 0
var sounds := []
var notes := []

func check(ok: bool, label: String) -> void:
    checks += 1
    if ok:
        return
    failures += 1
    if failures < 25:
        printerr("FAIL %s  %s" % [s._clock(s.time,true),label])

func listen(to) -> void:
    to.effect.connect(func(id): sounds.append(id))
    to.alert.connect(func(text): notes.append(text))

func fresh() -> void:
    sounds.clear()
    notes.clear()

func about(id: String) -> Array:
    return notes.filter(func(text): return s._label(id) in text)

func _initialize() -> void:
    _first_night()
    _silent()
    _again()
    _asked()
    _mill()
    print("Bells in the longer shift • %d checks • %d failures" % [checks,failures])
    quit(int(failures > 0))

## Every way through the first chapter, step for step beside the short shift.
func _first_night() -> void:
    var rang := {}
    for bus in ["call","patrol","none"]:
        for medic in ["crew","clinic","medic","none"]:
            for relay in ["patrol","crew","blackout","none"]:
                var both := [Shift.new(),Campaign.new()]
                var seen := [[],[]]
                for i in 2:
                    s = both[i]
                    sounds.clear()
                    listen(s)
                    var last := ""
                    for item in _route(bus,medic,relay):
                        if item is String:
                            s.act(item)
                        # A bell that nobody answers, from its first second to its last.
                        while item is float and s.time < item:
                            s.tick(minf(2.,item-s.time))
                            if s.called_back != last:
                                last = s.called_back
                                if last != "":
                                    rang[last] = rang.get(last,0)+1
                                    seen[i].append([last,s.time,s.ringing,s.incoming_number if s.ringing=="beige" else ""])
                    seen[i].append(["sounds"]+sounds.duplicate())
                check(seen[0] == seen[1],"the same bells for %s, %s, %s: %s" % [bus,medic,relay,seen])
                check(s.chapter == 2 and s.called_back == "" and s.state.rings.values().all(func(at): return at < 0.0),
                    "none is taken into the second chapter: %s" % s.state.rings)
    check(rang.keys().size() == 4 and not rang.has("0188"),"who can ring without being asked anything: %s" % rang)

func _route(bus: String, medic: String, relay: String) -> Array:
    var list := ["tape","radio:155.7","checkin","map","directory","dial:6211","heard:motel_1","hangup","file_count","file",960.0,"red","hangup"]
    match bus:
        "call": list.append_array(["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
        "patrol": list.append_array(["map","pin:Cider","radio:155.7","intercept"])
    list.append_array([1320.0,"red","hangup"])
    match medic:
        "crew": list.append_array(["radio:154.3","fire_run"])
        "clinic": list.append_array([1500.5,"beige","motel_clinic","hangup"])
        "medic": list.append_array(["dial:3103","medic_go","hangup"])
    list.append_array([1890.0,"red","hangup"])
    if relay in ["patrol","crew"]:
        list.append_array(["radio:154.3","relay_guide","photo","approach:orchard"])
    match relay:
        "patrol": list.append_array(["radio:155.7","relay_police"])
        "crew": list.append_array(["radio:154.3","relay_fire"])
        "blackout": list.append("breaker")
    return list+[2440.0]

## The best answer to every case. Not a sound, not a word on the glass, and
## the terminal has it in writing.
func _silent() -> void:
    s = Campaign.new()
    listen(s)
    F.opening(s)
    var opening: Dictionary = s.state.rings.duplicate()
    var solved := 0
    for id in s.book:
        F.until(s,s.book[id].at)
        F.receive(s)
        for action in F.BEST[id]:
            var open: Array = s.state.active.filter(func(entry): return not s._solved(entry))
            fresh()
            F.command(s,id,action)
            for entry in open:
                if entry == "self" or not s._solved(entry):
                    continue
                solved += 1
                var row: String = s._label(entry)
                check(not "beep" in sounds,row+" comes right without a sound, not "+str(sounds))
                check(about(entry).is_empty(),row+" is not announced: "+str(notes))
                if entry in s.state.active and s.is_revised(entry):
                    check("%s   /   red tape revised" % row in "\n".join(s.history),row+" in the log")
                    check(("*%s  %s" % [s._clock(s._deadline(entry),true),row]) in s.screen,row+" marked at the CRT")
                    check("REVISED" in str(s.options("crt").values()),row+" to be compared")
        check(s._solved(id) or id not in s.state.active,id+" is covered")
        check(s.called_back == "" and s.state.rings == opening,id+" rings nobody up")
    F.until(s,Campaign.FINISH)
    check(solved > 15 and s.state.casualties == 0,"the whole shift, %d cases" % solved)

## Danger that comes back still beeps and says so, and a second rescue is as
## silent as the first.
func _again() -> void:
    s = Campaign.new()
    listen(s)
    F.opening(s)
    F.route(s,"tower")
    F.receive(s)
    fresh()
    F.command(s,"tower","carrier")
    check(s._solved("tower") and sounds.count("beep") == 0 and about("tower").is_empty(),"the carrier stands, quietly")
    fresh()
    var plugs: Array = s.state.patch.duplicate()
    for i in 6:
        s.act("unplug:%d" % (i+1))
    check(not s._solved("tower"),"every cord pulled")
    check(sounds.count("beep") == 1 and about("tower").size() == 1 and "Original tape" in notes.back(),"one beep, one line: %s %s" % [sounds,notes])
    fresh()
    for i in 6:
        if plugs[i] != 0:
            s.act("patch:%d:%d" % [i+1,plugs[i]])
    check(s._solved("tower") and sounds.count("beep") == 0 and notes.is_empty(),"and quiet again: %s %s" % [sounds,notes])

## She is told how long the settings count, not that she did well.
func _asked() -> void:
    s = Campaign.new()
    F.opening(s)
    F.respond(s,"grange",["yard"])
    check(s._solved("grange") and s._clock(s._deadline("grange"),true) in s.objective,"somebody under way, and the hour of the report")
    F.respond(s,"spur",["drag"])
    F.respond(s,"release",["telemetry:2"])
    check(s._solved("release") and s.is_revised("release"),"a gate and nobody under way")
    var note: String = s._watch_note("release")
    print("   ",note)
    check(note == "%s • report due %s. Settings count until then." % [s._label("release"),s._clock(s._deadline("release"),true)],"a neutral line")
    for id in s.book:
        F.until(s,s.book[id].at)
        for open in s.state.active:
            var line: String = s._watch_note(open)
            check(not "revised" in line and not "Compare" in line or open == "masons","no word of a tape for "+open+": "+line)
        F.respond(s,id,F.BEST[id] if s.book[id].at >= s.time else [])

## The spillway selector clicks. A beep means something else.
func _mill() -> void:
    s = Campaign.new()
    listen(s)
    F.opening(s)
    F.respond(s,"grange",["yard"])
    F.respond(s,"spur",["drag"])
    F.until(s,s.book.release.at)
    F.receive(s)
    fresh()
    s.act("telemetry:2")
    check(s._solved("release") and "click" in sounds and not "beep" in sounds,"the right gate: %s" % str(sounds))
    fresh()
    s.act("telemetry:0")
    check(not s._solved("release") and sounds.count("beep") == 1 and "click" in sounds,"the wrong one: %s" % str(sounds))
