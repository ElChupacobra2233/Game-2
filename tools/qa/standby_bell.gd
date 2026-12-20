extends SceneTree
## The alert remains on the desk until pickup, even when the bell rests.
const Shift = preload("res://sim/shift.gd")
const Sound = preload("res://sound/sound.gd")
var checks := 0
var failures := 0

func _init() -> void:
    run.call_deferred()

func check(ok: bool, why: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(why)

func route(s, codes: Array) -> void:
    for code in codes:
        s.act(code)

func sync(s, sound) -> void:
    sound.sync({"time":s.time, "ringing":s.ringing, "pending_red":s.pending_red, "covered":s.standby_ready})
    check(s.standby_ready == s.options("crt").has("advance"), "Wait label matches actual desk command")
    check(s.screen.split("\n").size() <= 9, "Colophon displaced desk information")
    check(("WAIT AVAILABLE" in s.screen) == (s.standby_ready and s.line_notice=="" and s.state.contact==""),
        "Only advertise an ordinary wait at an idle desk")

func cadence(sound, covered: bool) -> void:
    for n in 4:
        sound._process(sound._ring_interval+.01)
        check(sound._ring_count == n+1 and is_instance_valid(sound._ringer), "Missing red ring")
        var expected := 28. if n >= 2 and covered else 5.65
        check(is_equal_approx(sound._ring_interval,expected), "Red frequency on cycle %d" % n)
        check(sound._ringer.position == Sound.RED, "Distinctive bell at the red set")

func run() -> void:
    var sound := Sound.new()
    root.add_child(sound)
    sound.set_process(false)
    var editions := [Shift]
    if ResourceLoader.exists("res://campaign/campaign.gd"):
        editions.append(load("res://campaign/campaign.gd"))
    for edition in editions:
        sound.reset_timeline()
        var s = edition.new()
        sync(s,sound)
        route(s,["tape","radio:155.7","checkin","map","directory","dial:6211","heard:motel_1","hangup","file_count","file"])
        sync(s,sound)
        check("WAIT AVAILABLE" in s.screen, "Operator can wait after filing")
        s.tick(s.BUS)
        sync(s,sound)
        check(s.ringing=="red" and not s.standby_ready, "New emergency stays urgent")
        cadence(sound,false)
        route(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
        sync(s,sound)
        check(s.ringing=="red" and s.line_notice=="red" and s.standby_ready, "Covered call still visible")
        sound.reset_timeline()
        sync(s,sound)
        cadence(sound,true)
        var old: String = s.pending_red
        s.tick(s.MEDIC-s.time)
        sync(s,sound)
        check(s.pending_red!=old and not s.standby_ready and sound._ring_count==0 and sound._ring_interval==0.,
            "New emergency wakes an unanswered line")
        cadence(sound,false)
        route(s,["red"])
        sync(s,sound)
        check(not is_instance_valid(sound._ringer) and s.line_notice=="waiting", "No bell in an operator's ear")
        route(s,["hangup","red","hangup","radio:154.3","fire_run"])
        sync(s,sound)
        check("WAIT AVAILABLE" in s.screen, "Hold for the next report")
        s.tick(s.RELAY-s.time)
        route(s,["breaker"])
        sync(s,sound)
        check(s.standby_ready and s.ringing=="red", "Protected by a deliberate blackout")
        cadence(sound,true)
        s.act("breaker")
        sync(s,sound)
        check(not s.standby_ready and sound._ring_count==0 and sound._ring_interval==0., "Restoring the hazard restores urgency")
        if edition == Shift:
            s.tick(s.SELF-s.time)
            sync(s,sound)
            check(not s.standby_ready, "Never soften an unanswered knock")
    sound.sync({"ringing":"beige","covered":true})
    for i in 4:
        sound._process(sound._ring_interval+.01)
        check(sound._ring_interval==6. and sound._ringer.position==Sound.BEIGE, "Keep live callers audible")
    await sound.drain()
    sound.queue_free()
    await process_frame
    print("Standby and bell   %d checks   %d failures" % [checks,failures])
    quit(int(failures>0))
