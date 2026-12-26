extends SceneTree
## Headless tests exercise the same Shift.act / Shift.tick entry points as play.
## Run with godot --headless --path game --script res://tests/shift_test.gd

const Shift = preload("res://sim/shift.gd")
var checks := 0
var failures := 0
var paths := 0
var observed := {}
var cues := []
var words := []
var saves := []
var catalog := {}

func _initialize() -> void:
    var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Shift.SOURCE))
    for scene_id in source:
        for i in source[scene_id].size():
            catalog["%s_%d" % [scene_id, i]] = source[scene_id][i]
    _timeline()
    _subseconds()
    _contacts()
    _listening()
    _interrupted_map()
    _readback()
    _passenger()
    _check_access()
    _standby()
    _redactions()
    _map_intercept()
    _final_minute()
    _oxygen_calls()
    _incident_log()
    _approaches()
    _crew_reports()
    _clinic()
    _dispatch_limits()
    _overlap()
    _power()
    _quiet_exchange()
    _operator()
    _restarted_whisper()
    _restore_bus_tape()
    _endings()
    _random_walk()
    print("Shift tests • %d checks • %d decision paths • %d failures" % [checks, paths, failures])
    print("Endings observed: ", observed)
    quit(1 if failures != 0 else 0)

func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        if failures <= 30:
            printerr("FAIL ", label)

func _run(s, actions: Array) -> void:
    for action in actions:
        s.act(action)

func _until(s, t: float) -> void:
    _check(t >= s.time, "test honors monotonic time")
    s.tick(t - s.time)

func _waits(s, t: float) -> Array:
    # Waits at the CRT up to a report or a stamp and leaves every phone alone.
    # Whoever rings back stops a wait twice, and so does an open name. Nobody
    # speaks meanwhile.
    var stops := []
    while s.time < t:
        var before: float = s.time
        words.clear()
        s.act("advance")
        _check(s.time > before and s.time <= t, "a wait moves on and never past the report")
        if s.time <= before:
            break
        if s.time < t:
            stops.append([s.time,s.called_back if s.knell == "" else "open:"+s.knell])
            var report: bool = s.time in [Shift.BUS+Shift.LEAD,Shift.MEDIC+Shift.LEAD]
            _check(words.is_empty() != report and s.ringing == ("beige" if s.knell != "" else "" if s.called_back == "" else "red" if s.called_back in Shift.RingBack.RED else "beige"),
                "only a report speaks into a wait")
    return stops

func _line(id: String, speaker: String, caption: String) -> void:
    words.append(id)
    _check(catalog.has(id), "unknown voice id " + id)
    if catalog.has(id):
        _check(catalog[id].speaker == speaker and catalog[id].text == caption, "caption drift " + id)

func _watch():
    var s = Shift.new()
    cues.clear()
    words.clear()
    saves.clear()
    s.effect.connect(func(id): cues.append(id))
    s.line.connect(_line)
    s.checkpoint.connect(func(): saves.append("checkpoint"))
    return s

func _round_trip(s, label: String) -> void:
    var data: Dictionary = bytes_to_var(var_to_bytes(s.dump()))
    var copy = Shift.new()
    copy.restore(data)
    _check(copy.dump() == s.dump(), label + " exact save")
    _check(copy.town == s.town and copy.screen == s.screen, label + " town reconstructed")
    _check(copy.objective == s.objective and copy.ringing == s.ringing, label + " HUD reconstructed")
    for context in ["call", "radio:154.3", "radio:155.7", "crt", "door", "photo"]:
        _check(copy.options(context) == s.options(context), label + " choices " + context)
    data.state.seen.test = 99
    _check(not s.state.seen.has("test") and not copy.state.seen.has("test"), label + " no shared mutation")

func _timeline() -> void:
    var s = _watch()
    _check("23:47:00" in s.screen and s.horror == 0, "opening")
    _until(s, 780.0)
    _check("00:00:00" in s.screen, "midnight")
    _until(s, Shift.BUS - 0.001)
    _check(s.ringing == "" and s.state.records.is_empty(), "no early calls")
    var training=Shift.new()
    _run(training,["dial:6211","hangup","file_count","file:4"])
    training.tick(Shift.BUS)
    _check(not training.state.filing and training.ringing=="red","opening automatically releases an unfinished count")
    training=Shift.new()
    _run(training,["skip_request","skip_accept"])
    _check(training.time==Shift.BUS and training.ringing=="red","room count is optional")
    var snap: Dictionary = s.dump()
    _until(s, Shift.BUS)
    _check(s.ringing == "red" and "RCD 00:03:00  STAMP 00:12:00" in s.screen, "red exactly 9 minutes ahead")
    _check(s.screen.split("\n").size()<=9,"time comparison fits vertical screen")
    for row in s.screen.split("\n"):
        _check(row.length()<=29,"time comparison fits CRT width")
    s.tick(-42)
    _check(s.time == Shift.BUS, "no negative time")
    _round_trip(s, "first ring")
    _until(s, Shift.SELF + Shift.LEAD)
    _check(saves.size() == 4, "checkpoint once per broadcast")
    _check(s.state.records.size() == 4, "no duplicated future calls")
    _check(s.state.bus_result == "lost" and s.state.medic_result == "lost" and s.state.relay_result == "lost", "inaction")
    _check(s.ending_id == "low_water", "passive ending")
    var before: Dictionary = s.dump()
    _run(s, ["red", "breaker", "open", "skip_request", "skip_accept"])
    s.tick(500)
    _check(s.dump() == before, "ending stable")
    var granular = Shift.new()
    granular.restore(snap)
    while granular.time < Shift.SELF + Shift.LEAD:
        granular.tick(0.3125)
    _check(granular.dump() == before, "fast-forward equals granular clock")
    _check(granular.town == s.town, "weather and roads deterministic")
    s.restore(snap)
    _until(s, Shift.BUS)
    _check(s.ringing == "red" and saves.size() == 5, "retry retriggers exactly once")

func _contacts() -> void:
    var s = _watch()
    _run(s, ["tape", "checkin", "map", "directory", "dial:6211"])
    _check("handover_0" in words and "motel_0" in words, "ordinary shift")
    _check("motel_patient" not in s.options("call"),"no husband disclosure before speech")
    _check(not str(s.history).contains("3 dry") and not str(s.options("crt")).contains("3 dry"),"no answer in desk log")
    s.act("heard:motel_1")
    _check("motel_patient" in s.options("call"), "optional interview")
    _run(s, ["motel_patient", "hangup", "file"])
    _check(not s.state.warmup and "file_count" in s.options("crt"),"count must be selected")
    _run(s, ["file_count","file:4"])
    _check(not s.state.warmup and "file" in s.options("crt") and s._seen("suite_occupied"),"suite is occupied")
    _round_trip(s,"incorrect count")
    s.act("file_back")
    _check("file_count" in s.options("crt"),"can back out and redial")
    _run(s,["file_count","file"])
    _check(s.state.warmup and "advance" in s.options("crt"), "standby after filing")
    _run(s, ["dial:9999", "hangup"])
    _check(words.back() == "wrong_0", "wrong number intercept")
    _run(s, ["dial:0009", "hangup"])
    _check(words.back() == "line_dead_0", "no supernatural exposition before first red")
    _run(s, ["advance", "red"])
    _check(s.time == Shift.BUS and s.ringing == "", "answer stops ring")
    _check(words.has("bus_river_0") and words.has("bus_river_4"), "audio clues")
    _run(s, ["hangup", "map", "directory", "clock", "dial:2174"])
    _check("bus_hazard" in s.options("call") and "bus_warn" not in s.options("call"), "no answer before identification")
    _round_trip(s, "active phone")
    _run(s, ["bus_clue", "bus_hazard", "crossing:Cider", "bus_wrong", "hangup"])
    _check(s.options("call").is_empty() and s.state.records.bus == "bus_river", "wrong route fails visibly")
    s.act("bus_warn")
    _check(s.state.bus_route == "Cider", "can't dispatch using hung-up line")
    _run(s, ["dial:2174", "bus_hazard", "crossing:Cider", "bus_warn", "hangup", "advance", "red", "hangup"])
    _until(s, 1460.0)
    _check(s.ringing == "beige", "ordinary callback")
    _run(s, ["beige"])
    _check(words.has("motel_recognizes_0") and s.state.contact == "6211", "Ora recalls earlier call")
    _run(s, ["motel_hall", "hangup"])
    _check(s.ringing == "", "incoming callback stops")
    _check("fire_run" in s.options("radio:154.3"), "foot rescue still available")
    s.act("fire_run")
    _check(not s.town.available.fire and s.town.available.medic, "fire unit allocated")
    _until(s, Shift.MEDIC + Shift.LEAD)
    _check(s.state.medic_result == "saved", "late but fair foot rescue")

func _check_access() -> void:
    for path in ["call","patrol","none"]:
        var s = _watch()
        _until(s,Shift.BUS)
        _run(s,["red","hangup"])
        if path=="patrol":
            _run(s,["breaker","map","pin:Cider","radio:155.7","intercept"])
        elif path=="call":
            _run(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
        _check("RIDGE ACCESS" not in s.screen,"no new task before comparing "+path)
        _run(s,["replay:bus","heard:ridge_access_1"])
        _check(not s._seen("pipe_walk"),"no clue from an unrequested line "+path)
        if path=="none":
            _run(s,["dial:3103","ridge_access"])
            _check(s.state.voice=="medic_present" and not s._seen("ridge_access"),"no alternate route before action")
            continue
        _until(s,1095.)
        var save:Dictionary=s.dump()
        var travel:Dictionary=s.town.duplicate(true)
        var records:Dictionary=s.state.records.duplicate()
        var journal:int=s.history.size()
        var announcements:=words.size()
        _check("RIDGE ACCESS   COUNTY  3103" in s.screen and "On watch" in s.objective,"passive CRT lead "+path)
        _check("MEDIC 3" not in s.screen,"do not name the lights on starting playback "+path)
        s.act("heard:bus_saved_3")
        _check("RIDGE ACCESS   MEDIC 3 3103" in s.screen,"name the access contact after the horn "+path)
        _check("advance" in s.options("crt") and s.screen.split("\n").size()<=9,"no obstruction to standby")
        s.act("advance")
        _check(s.time==Shift.MEDIC and s.ringing=="red" and words.size()==announcements,"ordinary standby is quiet")
        _check(not s._seen("ridge_access") and "ridge_recording" not in s.options("crt"),"no phantom tape")
        s.restore(save)
        s.act("dial:3103")
        _check(s.state.voice=="medic_present" and "ridge_access" in s.options("call"),"Lenora still answers from County")
        s.act("ridge_access")
        _check(words.back()=="ridge_access_1" and s.history.size()==journal,"no early access clue")
        _check("Replay" in s.options("call").ridge_access,"repeat from the same call")
        _round_trip(s,"access requested")
        s.act("hangup")
        _check("RIDGE ACCESS" not in s.screen and "ridge_recording" in s.options("crt"),"no nag after interruption")
        _run(s,["ridge_recording","heard:ridge_access_1"])
        _check(s.history.size()==journal+1 and "pipe walk" in s.history.back(),"route goes on the sheet")
        _run(s,["dial:3103","ridge_access","heard:ridge_access_1","hangup"])
        _check(s.town==travel and s.state.records==records,"the call changes no orders")
        _check(s.history.size()==journal+1 and not s._seen("oxygen_call") and not s._seen("foot_route"),"no future patient or repeated clue")
        _until(s,Shift.ACCESS_CUTOFF-.125)
        s.act("dial:3103")
        _check("ridge_access" in s.options("call"),"still room for both lines")
        _until(s,Shift.ACCESS_CUTOFF)
        _check("ridge_access" not in s.options("call") and "ridge_recording" not in s.options("crt"),"leave air for next emergency")
        announcements=words.size()
        _run(s,["ridge_access","ridge_recording"])
        _check(words.size()==announcements,"stale command ignored")
        _until(s,Shift.MEDIC)
        _check(s.ringing=="red" and "medic_go" in s.options("call") and "ridge_access" not in s.options("call"),"Medic 3 available on held line")
        _run(s,["hangup","red","hangup"])
        _check("ridge_recording" in s.options("crt") and "oxygen" not in s.objective,"record returns without diagnosis")
        _run(s,["radio:154.3","fire_run"])
        _check(s._medic_safe() and s.state.medic_eta==Shift.MEDIC+360.,"access inquiry does not shorten the route")

func _passenger() -> void:
    for path in ["call","patrol","clinic","waiting","lost"]:
        var s = _watch()
        _until(s,Shift.BUS)
        _run(s,["red","hangup"])
        if path=="patrol":
            _run(s,["map","pin:Cider","radio:155.7","intercept"])
        elif path!="lost":
            _run(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
        _until(s,Shift.MEDIC)
        _run(s,["red","hangup"])
        if path not in ["clinic","waiting"]:
            s.act("fire_run")
        _until(s,Shift.BUS+Shift.LEAD-.125)
        s.act("dial:2174")
        _check("cal_aftermath" not in s.options("call"),"no memory from an unconfirmed rescue")
        s.act("hangup")
        _until(s,Shift.BUS+Shift.LEAD)
        _check("CALL BACK" not in s.screen,"let Cal finish reporting")
        if path=="clinic":
            _until(s,Shift.VAN)
            _run(s,["beige","motel_clinic","hangup"])
        _until(s,Shift.BUS+Shift.LEAD+20.)
        if path=="waiting":
            _check("CALL BACK" not in s.screen and "CLINIC   6211" in s.screen,"oxygen takes precedence")
            continue
        if path=="lost":
            _run(s,["dial:2174","cal_aftermath"])
            _check("CALL BACK" not in s.screen and s.state.voice=="wrong","no callback after loss")
            continue
        _check("CALL BACK 2174" in s.screen and "LOCAL  /  0009" in s.screen,"both passenger and archive numbers visible")
        _check("2174" not in s.objective and s.screen.split("\n").size()<=9,"CRT only")
        s.act("dial:2174")
        _check(s.options("call").get("cal_aftermath")=="Ask about the children","no advance disclosure")
        words.clear()
        s.act("cal_aftermath")
        _check(words==["cal_aftermath_0","cal_aftermath_1"],"two sentences only")
        _check("Replay" in s.options("call").get("cal_aftermath",""),"explicit replay label")
        _round_trip(s,"passenger answer")
        _run(s,["hangup","cal_aftermath"])
        _check(words.count("cal_aftermath_1")==1 and "CALL BACK" not in s.screen,"reminder retires once")
        _run(s,["dial:2174","cal_aftermath"])
        _check(words.count("cal_aftermath_1")==2,"manual replay")

func _listening() -> void:
    var s = _watch()
    s.act("heard:bus_river_4")
    _until(s,Shift.BUS)
    _check(cues==["creak","buzz"],"ordinary building sounds before the first call")
    var at_pickup: int = s.history.size()
    _run(s,["red","hangup"])
    _check(s.history.size()==at_pickup,"hanging up before the first word gives no clues")
    _check("twice" not in s.options("radio:154.3").bridge_radio,"siren count still unknown")
    _check("packing" not in s.options("radio:155.7").vega_bus,"landmark still unknown")
    var legacy := Shift.new()
    var old:Dictionary=s.dump()
    old.history.append("00:03:00   Bus 7   /   bell, double siren, apple bins")
    legacy.restore(old)
    _run(legacy,["replay:bus","heard:bus_river_0","heard:bus_river_4","heard:bus_river_5"])
    _check(old.history==legacy.history,"existing clue entry is preserved without duplication")
    _run(s,["replay:bus","heard:bus_river_0"])
    _check("Replay Bus 7" in s.objective and "bridge" not in s.objective,"the bell doesn't identify the hazard")
    _round_trip(s,"before the driver's first words")
    _run(s,["heard:bus_river_1","heard:bus_river_2"])
    _check("bridge" in s.objective,"Cal identifies a bridge in his first sentence")
    _check(s.history.size()==at_pickup+1 and "railroad" in s.history.back(),"bell alone on a partial listen")
    _round_trip(s,"first audible clue")
    s.restore(bytes_to_var(var_to_bytes(s.dump())))
    _run(s,["dial:2174","bus_hazard"])
    _check("double" not in s.objective and "siren" not in s.objective,"no unearned count on readback")
    _run(s,["crossing:Cider","bus_warn","hangup","earlier:bus:0"])
    var before: int = s.history.size()
    _run(s,["heard:bus_river_0","heard:bus_river_4"])
    _check(s.history.size()==before+1 and "double fire siren" in s.history.back(),"no duplicate bell on first copy")
    _check("twice" in s.options("radio:154.3").bridge_radio,"heard siren can be followed up")
    _run(s,["heard:bus_river_5","heard:bus_river_6","heard:bus_river_7","heard:bus_river_5"])
    _check(s.history.size()==before+2 and "apple bins" in s.history.back(),"earned packing clue once")
    var saved: Dictionary = s.dump()
    _until(s,1110)
    _until(s,2010)
    _check(not cues.has("wet_step"),"no scheduled footsteps over a caller")
    s.restore(saved)
    _run(s,["advance","red","hangup","fire_run"])
    _check(_waits(s,Shift.RELAY)==[[1331.0,"medic"],[1370.5,""],[1500.0,""],[1575.0,"2174"],[1614.5,""],[1860.0,""]],"stops of a night on standby")
    _run(s,["red","hangup","photo","approach:orchard","relay_police"])
    _waits(s,Shift.RELAY+Shift.LEAD)
    _check(s.time>2010 and not cues.has("wet_step"),"standby passes quietly")

func _interrupted_map() -> void:
    var s = _watch()
    _until(s,Shift.BUS)
    _run(s,["red","map","hangup"])
    _check("Replay Bus 7" in s.objective and "directory" in s.objective and "bridge" not in s.objective,
        "live chart does not replace Cal's warning")
    _round_trip(s,"chart during the first bell")
    s.act("directory")
    _check("Replay Bus 7" in s.objective and "00:10" in s.objective and "00:12" in s.objective,
        "replay and both deadlines after checking the directory")
    var interrupted := Shift.new()
    interrupted.restore(s.dump())
    _run(s,["replay:bus","heard:bus_river_1"])
    _check("Replay Bus 7" not in s.objective,"hearing the first words clears the reminder")
    _until(interrupted,Shift.MEDIC)
    _run(interrupted,["red","hangup"])
    _until(interrupted,Shift.BUS+Shift.LEAD-Shift.PATROL_TIME)
    _check("00:10" in interrupted.objective,"the last patrol second remains valid")
    var later: Dictionary = interrupted.dump()
    _run(interrupted,["pin:Cider","intercept"])
    _check(interrupted.state.records.bus=="bus_saved","patrol works without a replay")
    interrupted.restore(later)
    interrupted.tick(.01)
    _check("00:10" not in interrupted.objective and "00:12" in interrupted.objective and "Replay Bus 7" in interrupted.objective,
        "late patrol drops out of the replay prompt")
    _run(interrupted,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    _until(interrupted,Shift.BUS+Shift.LEAD)
    _check(interrupted.state.bus_result=="saved","a direct warning still works after patrol cutoff")

func _readback() -> void:
    var s = _watch()
    _check("bridge_radio" not in s.options("radio:154.3"),"no alarm giveaway before the storm call")
    _until(s,Shift.BUS)
    _check("bridge_radio" not in s.options("radio:154.3"),"ring alone does not identify the siren")
    _run(s,["red","hangup"])
    _check("bridge_radio" in s.options("radio:154.3"),"local alarms can still be researched after a hang-up")
    for point in ["Cider","Quarry","Ridge"]:
        _run(s,["pin:"+point,"dial:2174","bus_warn","bus_route","crossing:Cider"])
        var call: Dictionary=s.options("call")
        _check("bus_warn" not in call and "bus_route" not in call and not s._bus_safe(),"old commands cannot bypass a crossing")
        _check(not str(call.values()).contains("Cider"),"initial options omit the answer")
        s.act("bus_hazard")
        _check(s.options("call").keys()[0]=="crossing:"+point,"pin prioritizes "+point)
        _check("bus_warn" not in s.options("call"),"pin alone never orders a turn")
        s.act("bus_back")
        _check("bus_hazard" in s.options("call"),"back to questions")
        _run(s,["bus_hazard","crossing:Quarry"])
        _check(s.state.voice=="cross_quarry" and not s._bus_safe(),"Quarry correction")
        var wrong: Dictionary = s.dump()
        _round_trip(s, "incorrect crossing")
        _run(s,["crossing:Ridge","bus_warn"])
        _check(s.state.voice=="cross_ridge" and not s._bus_safe(),"Ridge correction")
        _run(s,["crossing:Cider"])
        _check("bus_warn" in s.options("call") and not s._bus_safe(),"confirmation required")
        _round_trip(s, "readback awaiting confirmation")
        _run(s,["bus_back","bus_warn"])
        _check(not s._bus_safe(),"withdrawing readback removes detour")
        _run(s,["crossing:Cider","hangup","dial:2174","bus_warn"])
        _check(not s._bus_safe(),"redial clears unconfirmed warning")
        s.restore(wrong)
        _check("bus_warn" not in s.options("call"),"wrong crossing save cannot leak answer")
        _run(s,["crossing:Cider","bus_warn"])
        _check(s._bus_safe() and s.state.changed==1,"single revision after correction")
        s.restore(wrong)
        s.act("hangup")
    _run(s,["dial:2174","bus_hazard","crossing:Cider"])
    _until(s,Shift.BUS+Shift.LEAD)
    s.act("bus_warn")
    _check(s.state.bus_result=="lost" and not s._bus_safe(),"pending confirmation expires")

func _standby() -> void:
    var s = _watch()
    _run(s,["skip_request","skip_accept","red","hangup","dial:2174",
        "bus_hazard","crossing:Cider","bus_warn","hangup","advance","red","hangup"])
    var before: Dictionary = s.dump()
    var bells := {"bus":[[1331.0,"medic"],[1370.5,""]], "medic":[[1575.0,"2174"],[1614.5,""]], "relay":[[1901.0,"relay"],[1940.5,""]]}
    s.act("fire_run")
    for id in ["bus","medic","relay"]:
        if id=="relay":
            words.clear()
            s.act("advance")
            _check(s.time==Shift.RELAY and s.ringing=="red" and words.is_empty(),"no report overlaps exchange ringing")
            _run(s,["red","hangup","photo","approach:orchard","relay_police"])
        var reports: int = s.state.voice_log.size()
        _check(_waits(s,Shift.WHEN[id]+Shift.LEAD)==bells[id],id+" wait stops at the bells and nowhere else")
        _check(s.time==Shift.WHEN[id]+Shift.LEAD and s.ringing=="",id+" report at own stamp")
        _check(s.state.voice_log.size()==reports+1,id+" report logged once")
        var scene: String = s.state.voice_log[id]
        _check(words.size()==s._clips[scene].size() and words.front()==scene+"_0",id+" exactly one spoken report")
        _check(s.options("crt").has("debrief:"+id),id+" available on CRT")
        _round_trip(s,id+" report")
        var n: int = s.history.size()
        words.clear()
        s.act("debrief:"+id)
        _check(words.front()==scene+"_0" and s.history.size()==n,id+" replay does not commit again")
    words.clear()
    s.act("advance")
    _check(s.time==Shift.SELF and s.ringing=="red" and words.is_empty(),"no report overlaps the final ring")
    s.restore(before)
    words.clear()
    _run(s,["skip_request","skip_accept"])
    _check(s.time==1460 and s.ringing=="beige","standby stops for Ora before bridge goes")
    _run(s,["beige","hangup"])
    words.clear()
    _run(s,["skip_request","skip_accept"])
    _check(s.time==1500 and s.ringing=="" and words==["bus_confirm_0"],"the bus report has the stamp to itself")
    _run(s,["skip_request","skip_accept"])
    _check(s.time==Shift.VAN and s.ringing=="beige" and words==["bus_confirm_0"],"and no wait passes the clinic's call")
    _check("debrief:bus" in s.options("crt"),"interrupted report retained")
    _run(s,["beige","motel_clinic","hangup","debrief:bus"])
    _check(words.back()=="bus_confirm_0","hear the earlier bus result after an urgent call")
    _check(_waits(s,1860.0)==[[1530.0,"medic"],[1569.5,""],[1632.0,"2174"],[1671.5,""]],"both calls clear of the report, the van and each other")
    _check(s.time==1860 and words.front()=="medic_confirm_0","standby omits superseded arrival chatter")

func _subseconds() -> void:
    var s = _watch()
    s.tick(0.71)
    _round_trip(s, "between weather samples")
    _until(s, Shift.BUS + 0.375)
    _run(s, ["red", "hangup", "pin:Cider", "intercept", "dial:2174"])
    _check(words.back() == "bus_present_1", "driver has not met patrol yet")
    _run(s, ["hangup"])
    _until(s, s.state.intercept_eta - 0.01)
    _round_trip(s, "just before patrol")
    _until(s, s.state.intercept_eta)
    _check(s.town.vehicles["Bus 7"] == "Ridge Cut", "location changes on fractional arrival")
    _round_trip(s, "at patrol")
    _until(s, Shift.MEDIC)
    _run(s, ["red", "hangup"])
    _until(s, Shift.MEDIC + Shift.LEAD - Shift.CLINIC_TIME)
    _check(s.ringing == "beige", "clinic offer still open exactly at cutoff")
    s.tick(0.001)
    _check(s.ringing == "", "expired clinic call stops immediately")
    _round_trip(s, "subsecond clinic cutoff")

func _redactions() -> void:
    var s = _watch()
    _until(s, Shift.BUS)
    _run(s, ["red", "hangup", "dial:2174", "bus_hazard", "crossing:Cider", "bus_warn", "hangup"])
    _check(s.state.originals.bus == ["bus_river", "bus_saved"], "original survives alteration")
    _check(s.state.changed == 1, "one actual rewrite")
    _check(s.state.bus_result == "", "forecast is not an immediate outcome")
    _run(s, ["replay:bus"])
    _check(words.slice(-3)==["bus_saved_1","bus_saved_2","bus_saved_3"], "revised count, lights and horn")
    _run(s, ["earlier:bus:0"])
    _check(words.back() == "bus_river_7", "original evidence")
    _round_trip(s, "altered tape")
    _until(s, Shift.MEDIC)
    _check(s.state.records.medic == "medic_blocked", "rerouted bus blocks medic")
    _until(s, Shift.BUS + Shift.LEAD - 0.01)
    _check(s.state.bus_result == "", "no early commit")
    _until(s, Shift.BUS + Shift.LEAD)
    _check(s.state.bus_result == "saved" and s.town.roads.Cider == "collapsed", "collapse committed")
    _check(s.town.bridge_integrity == 0.0 and s.town.roads.Ridge == "blocked", "roads updated")

func _dispatch_limits() -> void:
    for late in [0.0, 0.01]:
        var s = Shift.new()
        _until(s, Shift.BUS + Shift.LEAD - 120.0 + late)
        _run(s, ["pin:Cider", "intercept"])
        _check(s.town.available.police == (late > 0.0), "sheriff time limit")
        _until(s, Shift.BUS + Shift.LEAD)
        _check((s.state.bus_result == "saved") == (late == 0.0), "intercept arrival boundary")
        s = Shift.new()
        _until(s, Shift.MEDIC + Shift.LEAD - 360.0 + late)
        s.act("fire_run")
        _until(s, Shift.MEDIC + Shift.LEAD)
        _check((s.state.medic_result == "saved") == (late == 0.0), "fire arrival boundary")
        s = Shift.new()
        _until(s, Shift.MEDIC + Shift.LEAD - 300.0 + late)
        _run(s, ["dial:3103", "medic_go", "hangup"])
        _until(s, Shift.MEDIC + Shift.LEAD)
        _check((s.state.medic_result == "saved") == (late == 0.0), "medic arrival boundary")
        for dispatch in ["relay_police", "relay_fire"]:
            s = Shift.new()
            var travel := 240.0 if dispatch == "relay_police" else 300.0
            _until(s, Shift.RELAY + Shift.LEAD - travel + late)
            _run(s,["photo","approach:orchard",dispatch])
            _until(s, Shift.RELAY + Shift.LEAD)
            _check((s.state.relay_result == "saved") == (late == 0.0), dispatch + " arrival boundary")

func _final_minute() -> void:
    var s = _watch()
    _until(s,Shift.BUS)
    _run(s,["red","hangup","map","directory"])
    _until(s,Shift.MEDIC)
    _run(s,["red","hangup"])
    _until(s,Shift.BUS+Shift.LEAD-Shift.PATROL_TIME)
    _check("Sheriff" in s.objective,"exact last patrol departure")
    s.tick(.001)
    _check("directly" in s.objective,"no patrol prompt after last departure")
    _round_trip(s,"expired patrol")
    _until(s,Shift.BUS+Shift.LEAD-30.)
    _check("directly" in s.objective and "too late" in s.options("radio:155.7").intercept,"call Cal with thirty seconds left")
    _run(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    _until(s,Shift.MEDIC+Shift.LEAD-30.)
    _check("No unit" in s.objective,"honest oxygen cutoff")
    _until(s,Shift.RELAY)
    _run(s,["red","hangup"])
    _until(s,Shift.RELAY+Shift.LEAD-30.)
    _check("154.3" in s.objective and "power" not in s.objective,"late exchange points to live help")
    _run(s,["radio:154.3","fire_check","heard:relay_call_1"])
    _check(words.back()=="relay_call_1" and "Cut power" in s.objective,"late exchange still has the breaker")
    s.act("breaker")
    _check("Keep the breaker" in s.objective,"keep power isolated")
    _until(s,Shift.SELF)
    _run(s,["red","heard:self_0","hangup"])
    _until(s,Shift.SELF+Shift.LEAD-30.)
    _check("looking is optional" in s.objective and s.options("door").has("hold"),"hold the door at the last minute")

func _oxygen_calls() -> void:
    var s=_watch()
    _until(s,Shift.BUS)
    _run(s,["red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    _until(s,Shift.MEDIC)
    _run(s,["red","hangup","dial:3103"])
    _check("Ask Medic 3" in s.objective and "dial" not in s.objective,"already on Lenora’s line")
    var unheard:Dictionary=s.dump()
    _run(s,["hangup","dial:2174","cal_pass","heard:cal_pass_1"])
    _check(s._seen("foot_route") and "Fire 2" in s.objective and "leave on foot by 00:12" in s.history.back(),
        "Cal can supply the route with the same deadline")
    var dispatch:Dictionary=s.dump()
    _until(s,1460.)
    _check(s.ringing=="" and "calling" not in s.objective,"no callback on the occupied beige line")
    _until(s,1500.)
    _check("cal_pass" in s.options("call"),"last possible foot departure")
    s.tick(.001)
    _check("cal_pass" not in s.options("call") and "cal_aftermath" in s.options("call"),
        "Cal's passenger story stays available after the shortcut closes")
    _check(s.objective=="Nobody gets there on foot now.","and the desk stops asking for it before the van is there")
    _round_trip(s,"between the crossing and the van")
    _until(s,Shift.VAN)
    _check(s.ringing=="" and "calling" not in s.objective,"no clinic ring while talking to Cal")
    _round_trip(s,"pending clinic callback")
    s.act("hangup")
    _check(s.ringing=="beige" and "calling" in s.objective,"clinic rings back when the line is free")
    s.act("beige")
    _check("Decide with Ora" in s.objective and "6211" not in s.objective,"do not redial a connected motel")
    _run(s,["hangup","dial:3103"])
    _check("medic_go" not in s.options("call") and "medic_explain" not in s.options("call"),
        "a blocked unit cannot offer an expired route")
    _check(words.back()=="medic_van_0" and "6211" in s.objective,"clinic after foot deadline")
    _round_trip(s,"blocked ambulance")
    _run(s,["hangup","dial:6211"])
    _until(s,1770.01)
    _check("No unit" in s.objective and "on the line" in s.objective,"no false clinic deadline")
    s.restore(dispatch)
    _run(s,["hangup","dial:6211"])
    var alerts: Array = []
    s.alert.connect(func(note): alerts.append(note))
    words.clear()
    _until(s,Shift.VAN-.125)
    _check(words.is_empty() and s.state.voice_log.bus=="bus_confirm" and s.options("call").has("motel_hall"),
        "nobody else comes on while Ora is on the line")
    _until(s,Shift.VAN)
    _check(alerts.is_empty() and words==["clinic_call_0","clinic_call_1"] and "motel_clinic" in s.options("call"),
        "a live call to Ora can continue straight to the clinic offer")
    _run(s,["hangup","debrief:bus"])
    _check(words.back()=="bus_confirm_0","the bridge report remains on tape")
    var lost = _watch()
    _until(lost,Shift.BUS)
    _run(lost,["red","hangup"])
    _until(lost,Shift.MEDIC)
    _run(lost,["red","hangup"])
    _until(lost,Shift.VAN-1.)
    _check(lost.objective=="Medic 3 on 3103 by 00:13." and lost._ridge_available(),"with the bus gone the Ridge is still open to Medic 3")
    lost.act("dial:3103")
    _check(lost.objective=="Medic 3 can leave by 00:13." and "medic_go" in lost.options("call"),"and nobody dials a line that is open")
    s.restore(unheard)
    _until(s,Shift.VAN+1.)
    s.act("heard:medic_ridge_1")
    _check("leave on foot by 00:12" in s.history.back() and "6211" in s.objective,
        "a foot-access caption that finishes late cannot displace the clinic")
    for action in ["fire_run","motel_clinic"]:
        for gap in [0.,Shift.REPORT_CLEARANCE,Shift.REPORT_CLEARANCE+.001,14.]:
            s.restore(dispatch)
            s.act("hangup")
            _until(s,(1500. if action=="fire_run" else 1770.)-gap)
            if action=="motel_clinic": s.act("beige")
            _run(s,[action,"hangup"])
            words.clear()
            _until(s,1860.)
            var arrival:="fire_safe_0" if action=="fire_run" else "clinic_confirm_0"
            _check(words.count(arrival)==int(gap>Shift.REPORT_CLEARANCE) and words.count("medic_confirm_0")==1,
                "only one confirmation at the stamp "+action)
            _check(s._seen("oxygen") and s.state.medic_result=="saved" and "debrief:medic" in s.options("crt"),
                "report remains available at any arrival time")
    s=_watch()
    _until(s,1510.)
    _run(s,["red","hangup","beige","hangup","dial:3103"])
    _check("medic_go" in s.options("call") and words.back()=="medic_present_0",
        "the clear Ridge still has its own later departure")
    _until(s,1560.)
    _check("Send Medic 3" in s.objective,"do not redial an available unit")
    s.tick(.001)
    _check("medic_go" not in s.options("call") and "6211" in s.objective,"after last Ridge departure")
    s=_watch()
    _until(s,Shift.MEDIC)
    _run(s,["red","hangup","red","hangup","dial:3103","medic_go","hangup",
        "dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    _until(s,1800.)
    s.act("dial:3103")
    _check(words.back()=="medic_late_0","a diverted ambulance never refers late callers to the catwalk")

func _incident_log() -> void:
    var s = _watch()
    for clip in Shift.OPENING_DETAILS:
        _check(clip in catalog and s.listens_for(clip),"authored receipt "+clip)
    _check(not s.listens_for("relay_shock_9") and not s.listens_for("medic_blocked_1"),"no inference from unrelated scenes")
    _run(s,["heard:relay_shock_3","heard:medic_blocked_2"])
    _check(not s._seen("relay_feed") and not s._seen("oxygen_call"),"no cases before arrival")
    _until(s,Shift.BUS)
    _run(s,["red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    _until(s,Shift.MEDIC)
    var first_ring:Dictionary=s.dump()
    for listen in ["red","replay:medic"]:
        s.restore(first_ring)
        _run(s,["fire_run",listen])
        _check(s.state.records.medic=="medic_saved" and s.state.read.has("medic"),
            "early Fire 2 dispatch is audible on "+listen)
        _check("Leave by 00:12" not in str(s.history) and "ON FOOT" not in s.screen,
            "a crew already on the way needs no departure reminder on "+listen)
    s.restore(first_ring)
    _run(s,["red","hangup","breaker"])
    _check("Leave by 00:12" in str(s.history),"unassigned crew keeps the on-foot deadline in the journal")
    _check("ON FOOT" in s.screen and "BY 00:12" in s.screen and not s.power,"battery preserves six-minute cutoff")
    _check("Room 6" not in str(s.history) and "3103" in s.objective,"no clinical diagnosis on pickup")
    var medic:Dictionary=s.dump()
    _run(s,["dial:3103","heard:medic_ridge_1"])
    _check("Fire 2" in s.objective and "Room 6" not in str(s.history),"medic gives service but no room number")
    _round_trip(s,"heard the walk")
    s.restore(medic)
    _run(s,["dial:6211","heard:motel_alarm_1","hangup"])
    _check("Room 6" in s.history.back() and "map" in s.objective,"Ora can give the same clue")
    var size:int=s.history.size()
    _run(s,["replay:medic","heard:medic_blocked_2","map"])
    _check("Fire 2" in s.objective and s.history.size()==size,"map and two accounts, one journal entry")
    s.restore(medic)
    _until(s,Shift.VAN)
    _check("6211" in s.screen and "6211" in s.objective,"battery preserves clinic fallback even after hanging up")
    _until(s,Shift.MEDIC+Shift.LEAD)
    s.act("heard:medic_blocked_2")
    _check(not s._seen("oxygen_call"),"old recordings cannot create live requests")
    s.act("breaker")
    _until(s,Shift.RELAY)
    _run(s,["red","heard:relay_shock_1","hangup"])
    _check("power" not in s.objective and "switches" not in str(s.history),"Tess supplied only the location")
    _round_trip(s,"partial exchange")
    var unbriefed:Dictionary=s.dump()
    s.act("breaker")
    _check("Main breaker off" in s.objective and "Exchange tape" in s.objective and "154.3" in s.objective,"battery replay or live help before switching advice")
    _check("Keep" not in s.objective and "replay:relay" in s.options("crt"),"safety still actionable without preempting Tess")
    _round_trip(s,"breaker before feed advice")
    _run(s,["replay:relay","heard:relay_dark_0"])
    _check("Keep the breaker off" in s.objective and "00:27:30" in s.objective,"revised tape confirms the isolation")
    _round_trip(s,"heard revised battery tape")
    s.restore(unbriefed)
    _run(s,["radio:154.3","fire_check","heard:relay_call_1"])
    _check("cut power" in s.objective and "switches" in s.history.back(),"live call confirms switch")
    _round_trip(s,"confirmed switch")

func _map_intercept() -> void:
    var s = _watch()
    _run(s, ["map", "pin:Pine", "dial:0188", "hangup"])
    _check(words.back() == "line_dead_0", "booth silent before rescue")
    _until(s, Shift.BUS)
    _run(s, ["red", "hangup", "intercept"])
    _check(words.back() == "vega_other_0" and s.town.available.police, "Pine Rest is not a crossing")
    for fix in ["Quarry", "Ridge", "none", "other"]:
        _run(s, ["pin:" + fix, "radio:155.7", "intercept"])
        _check(s.state.pin == fix, "last marker selected " + fix)
        _check(s.town.available.police and s.state.records.bus == "bus_river", "bad fix never commits a unit")
        _check(words.back().begins_with("vega_"), "bad fix has a voiced hint")
    _run(s, ["pin:Cider", "pin:unknown"])
    _round_trip(s, "pin retained")
    _check(s.state.pin == "Cider", "unknown map input ignored")
    s.act("intercept")
    _check(not s.town.available.police and s.state.records.bus == "bus_saved", "correct fix unlocks intercept")
    _run(s, ["dial:0188", "hangup"])
    _check(words.back() == "booth_2", "dead timeline at the payphone")
    var spoken:=words.size()
    s.act("dial:0188")
    _check(words.size()==spoken and s.state.voice=="" and "booth_replay" in s.options("call"),"quiet west booth on redial")
    _round_trip(s,"quiet west booth")
    s.act("booth_replay")
    _check(words.size()==spoken+3 and words.back()=="booth_2","earlier call available deliberately")
    _run(s,["hangup","booth_replay"])
    _check(words.size()==spoken+3,"no phantom call after hangup")

func _crew_reports() -> void:
    for unit in ["relay_police","relay_fire"]:
        for situation in ["clear","connected","ringing","standby","checked","near_stamp","late"]:
            var s = _watch()
            var travel := Shift.DEPUTY_TIME if unit == "relay_police" else Shift.CREW_TIME
            if situation == "late":
                travel += Shift.DETOUR_TIME
            var departure := Shift.RELAY + 0.125
            if situation in ["near_stamp","late"]:
                departure = Shift.RELAY + Shift.LEAD - travel + (1.0 if situation == "late" else -8.0)
            _until(s,departure)
            if situation != "ringing":
                _run(s,["red","hangup"])
            _run(s,["photo","approach:meter" if situation == "late" else "approach:orchard",unit])
            _check(s.state.relay_eta == departure + travel,"crew report scheduled")
            if situation == "connected":
                s.act("dial:6211")
            if situation == "checked":
                _until(s,s.state.relay_eta-3.0)
                s.act("fire_check")
            if situation == "standby":
                # Bus 7 and Amos Bell are open names in this night.
                _check(_waits(s,Shift.RELAY+Shift.LEAD)==[[1901.125,"relay"],[1940.625,""],[2040.0,"open:bus"],[2048.0,""],
                    [2400.0,"open:medic"],[2408.0,""]],"the crew's arrival does not stop a wait")
                _check(s.time==Shift.RELAY+Shift.LEAD,"standby ends at original result")
            else:
                _until(s,s.state.relay_eta)
            _check(words.count("relay_cleared_0")==int(situation=="clear"),"crew report priority • "+situation)
            var save: Dictionary = s.dump()
            s.restore(save)
            s.tick(0.25)
            _check(words.count("relay_cleared_0")==int(situation=="clear"),"no duplicate after crew save")
            _check(s._seen("out") == (situation!="late"),"arrival and outcome agree")
            if s.time < Shift.RELAY+Shift.LEAD:
                _until(s,Shift.RELAY+Shift.LEAD)
            var result := "relay_grief_0" if situation=="late" else "relay_thanks_0"
            _check(words.count(result)==1,"final exchange report plays exactly once")

func _approaches() -> void:
    for who in ["relay_police","relay_fire"]:
        var travel := Shift.DEPUTY_TIME if who=="relay_police" else Shift.CREW_TIME
        var radio := "radio:155.7" if who=="relay_police" else "radio:154.3"
        for late in [false,true]:
            for isolate in [false,true]:
                var s = _watch()
                _run(s,["photo","approach:meter"])
                _check(s.state.approach=="none" and s.options("photo").is_empty(),"no approach before the incident")
                _until(s,Shift.RELAY)
                _run(s,["red","hangup",radio,who])
                _check(s.state.relay_eta<0 and who not in s.options(radio),"route required before commitment")
                s.act("relay_guide")
                s.act("heard:relay_guide_0")
                _check("photograph" not in s.objective and "meter" in s.history.back(),"only the wire is known")
                s.act("heard:relay_guide_1")
                _check("photograph" in s.objective and words.back()=="relay_guide_1","spoken approach instruction")
                _run(s,["photo","approach:meter","approach:none"])
                _check(s.state.approach=="none" and who not in s.options(radio),"marker can be cleared")
                _run(s,["approach:orchard",radio])
                _check("detour" not in s.options(radio)[who],"direct approach timing")
                _run(s,["photo","approach:meter",radio])
                _round_trip(s,"meter route")
                var stamp := Shift.RELAY + Shift.LEAD
                var departure := stamp-travel-Shift.DETOUR_TIME
                _until(s,departure+(0.125 if late else 0.0))
                var label: String = s.options(radio)[who]
                _check("detour +3" in label and ("late" in label)==late,"explicit detour and cutoff")
                s.act(who)
                _check(s.state.relay_eta==stamp+(0.125 if late else 0.0),"exact detour time")
                _check(s.state.records.relay==("relay_shock" if late else "relay_crew"),"predicted arrival affects tape")
                _run(s,["approach:orchard","relay_police","relay_fire"])
                _check(s.state.approach=="meter" and s.options("photo").is_empty(),"cannot move committed unit")
                if isolate:
                    s.act("breaker")
                _round_trip(s,"unit in transit")
                _until(s,stamp)
                var result := "saved" if not late or isolate else "lost"
                _check(s.state.relay_result==result,"late unit needs isolated power")
                _check(s.state.rolled_over==isolate,"power trade-off survives detour")
                _until(s,stamp+1.0)
                _check(s._seen("late_unit")==late,"arrival accounted for exactly once")
                _check((s.town.civilians.Tess=="street")==(result=="saved"),"late arrival cannot reverse a death")
                if late:
                    s.act("breaker")
                    _check(s._relay_safe()==isolate,"committed late result is permanent")

func _clinic() -> void:
    for late in [0.0, 0.001]:
        var s = _watch()
        _until(s, Shift.BUS)
        _run(s, ["red", "hangup", "dial:2174", "bus_hazard", "crossing:Cider", "bus_warn", "hangup"])
        _until(s, Shift.MEDIC)
        _run(s, ["red", "hangup", "dial:6211"])
        _check(not s.options("call").has("motel_clinic"), "clinic still in transit")
        s.act("hangup")
        _until(s, Shift.VAN - .125)
        _check(s.ringing == "" and "6211" not in s.objective + s.screen, "nobody mentions the clinic into the report from the river")
        _until(s, Shift.VAN)
        _check(s.ringing == "beige" and "6211" in s.objective, "late rescue signposted")
        s.act("beige")
        _check(words.back() == "clinic_call_1", "cost voiced before consent")
        _check("beds" in s.options("call").motel_clinic, "cost visible in option")
        _until(s, Shift.MEDIC + Shift.LEAD - Shift.CLINIC_TIME + late)
        s.act("motel_clinic")
        _check(s.town.motel_rooms_requisitioned == (late == 0.0), "clinic cutoff")
        s.act("hangup")
        _until(s, Shift.RELAY)
        _check((s.state.medic_result == "saved") == (late == 0.0), "clinic arrival boundary")
        _check(s.town.available.fire, "clinic leaves fire crew available")
        _run(s,["photo","approach:orchard","relay_fire"])
        _until(s, Shift.SELF)
        _run(s, ["red", "heard:self_0", "hangup"])
        s.tick(3.0)
        s.act("hold")
        _check(s.ending == "", "a held door still has to reach the stamp")
        _until(s, Shift.SELF + Shift.LEAD)
        _check(s.ending_id == ("folding_chairs" if late == 0.0 else "carbon"), "clinic ending")

func _overlap() -> void:
    var s = _watch()
    _until(s, Shift.MEDIC)
    s.act("red")
    _check(s.ringing == "", "an occupied receiver cannot ring")
    s.act("hangup")
    _check(s.ringing == "red", "next call waiting")
    _run(s, ["red", "hangup"])
    _check(s.state.read.size() == 2 and s.ringing == "", "two outstanding forecast calls")
    _run(s, ["dial:3103", "medic_go", "hangup"])
    _check(s.state.records.medic == "medic_saved", "Ridge initially open")
    _check("fire_run" not in s.options("radio:154.3"), "no duplicate crew on a solved call")
    _run(s, ["dial:2174", "bus_hazard", "crossing:Cider", "bus_warn", "hangup"])
    _check(s.state.records.medic == "medic_blocked", "late reroute invalidates Ridge")
    _check("fire_run" in s.options("radio:154.3"), "recovery offered")
    s.act("fire_run")
    _check(s.state.records.medic == "medic_saved", "corrected emergency")
    _check(s.town.vehicles["Medic 3"] == "Ridge Cut", "ambulance remains on its own route")
    _check(s.state.originals.medic.size() == 3, "all unique versions retained")
    _round_trip(s, "overlap")
    _until(s, Shift.RELAY)
    _check(s.state.bus_result == "saved" and s.state.medic_result == "saved", "both live after correction")
    _check(s.town.vehicles["Medic 3"] == "blocked", "ambulance has not been teleported by foot rescue")
    _run(s, ["photo","approach:orchard","relay_fire"])
    _check(s.state.relay_eta < 0.0, "busy crew cannot duplicate")
    _check("relay_police" in s.options("radio:155.7"), "alternative unit available")
    s.act("relay_police")
    _check("relay_fire" not in s.options("radio:154.3"), "incident only dispatched once")
    _round_trip(s, "en route")

func _power() -> void:
    var s = _watch()
    _until(s, Shift.RELAY)
    _run(s, ["breaker", "breaker", "breaker", "breaker"])
    _check(s.state.records.relay == "relay_shock", "restored current restores danger")
    _check(s.state.originals.relay.size() == 2, "repeated switch does not duplicate evidence")
    _until(s, Shift.RELAY + Shift.LEAD - 0.1)
    s.act("breaker")
    _until(s, Shift.RELAY + Shift.LEAD)
    _run(s, ["breaker"])
    _check(s.state.relay_result == "saved" and s.state.rolled_over, "valley cost committed")
    _check(s.town.dispatch_board == "0009" and s.power, "power restoration does not recall calls")
    s = Shift.new()
    _until(s, Shift.RELAY + Shift.LEAD)
    s.act("breaker")
    _check(s.state.relay_result == "lost", "cannot resurrect committed death")

func _quiet_exchange() -> void:
    var s = _watch()
    _until(s,Shift.MEDIC)
    _run(s,["dial:0009"])
    _check(words.has("archive_0") and "dead_air" in s.options("call"),"first 1965 test presented")
    _run(s,["hangup"])
    words.clear()
    _run(s,["dial:0009"])
    _check(words.is_empty() and s.state.contact=="0009","return line open without forcing the full test")
    _check("operator" in s.options("call") and "dead_air" in s.options("call"),"same choice and evidence remain")
    _round_trip(s,"quiet exchange line")
    s.act("dead_air")
    _check(words.has("archive_0") and words.back()=="archive_"+str(s._clips.archive.size()-1),"full test on demand")

func _operator() -> void:
    var s = _watch()
    _until(s, Shift.MEDIC)
    _run(s, ["notes", "dial:0009", "operator", "hangup"])
    _check(words.back() == "operator_notes_0", "observed writing")
    _run(s, ["photo", "dead_air", "operator"])
    _check(words.back() == "operator_photo_0", "observed photograph")
    var early = _watch()
    _until(early,Shift.MEDIC)
    early.act("notes")
    _until(early,Shift.SELF-Shift.LEAD-.01)
    _run(early,["radio:150.9","operator"])
    _check(not words.has("operator_steps_0") and not words.has("operator_notes_0"),
        "neither a stale gesture nor an early arrival")
    early.tick(.01)
    _round_trip(early,"approach boundary")
    _run(early,["radio:150.9","operator","operator"])
    _check(words.count("operator_steps_0")==1,"one possible approach in the last nine minutes")
    early.act("notes")
    _round_trip(early,"current gesture")
    early.act("operator")
    _check(words.back()=="operator_notes_0","a new glance can still draw attention")
    words.clear()
    cues.clear()
    _until(s, Shift.SELF)
    _check(s.options("door").is_empty(), "door locked before contact")
    _run(s, ["red", "heard:self_0"])
    s.tick(2.999)
    _check(not cues.has("knock"), "not early")
    _round_trip(s, "before knock")
    _run(s, ["heard:self_0"])
    _until(s, Shift.SELF + 3.0)
    _check(cues.count("knock") == 1, "exactly three seconds after whisper")
    _run(s, ["heard:self_0", "replay:self", "heard:self_0"])
    s.tick(10.0)
    _check(cues.count("knock") == 1 and s.horror == 5, "knock never repeats")
    _check(not s.options("door").has("readback"), "secret requires both clues")
    _check("dispatcher" not in s.options("door").open and "looking is optional" in s.objective, "no automatic identification")
    var door_before: Dictionary = s.options("door")
    _run(s, ["archive", "peephole"])
    var door_after: Dictionary = s.options("door")
    _check(door_after.open == door_before.open and door_after.hold == door_before.hold, "the viewer cannot identify the visitor for us")
    _check(s._seen("double") and s.objective == Shift.DOOR_DECISION, "inspection advances guidance without naming a replacement")
    _check(s.options("door").has("readback") and words.has("behind_0"), "file plus dead channel unlock")
    _run(s,["hangup","dial:0009","operator","hangup"])
    _check(not words.has("operator_steps_0"),"no claim of still approaching after the knock")
    _round_trip(s, "door")
    s = _watch()
    _until(s, Shift.SELF)
    _run(s, ["red", "hangup"])
    s.tick(8.1)
    _check(cues.count("knock") == 1, "hangup cannot lose finale")

func _restore_bus_tape() -> void:
    var s := Shift.new()
    var first := {"id":"bus_saved_2","speaker":"Cal","text":s._clips.bus_saved[2].text,"logged":true}
    var other := {"id":"motel_0","speaker":"Ora","text":s._clips.motel[0].text}
    var old := [first,other]
    var queued := s.restored_speech(old,[])
    _check(queued.map(func(row): return row.id)==["bus_saved_2","bus_saved_3","motel_0"],"Horn follows Cal before the next call")
    _check(queued.front()==first and old==[first,other] and old.size()==2,"Restoring a sentence preserves the saved queue")
    _check(s.restored_speech(queued,[])==queued,"Repeat load keeps a single horn")
    _check(s.restored_speech([],[]).is_empty() and s.restored_speech([other],[])==[other],"No hanging up into a new sound")

func _restarted_whisper() -> void:
    var s = _watch()
    _until(s,Shift.SELF)
    var sentence := [{"id":"self_0"}]
    s.resume_whisper(sentence)
    _check(s.state.knock_eta<0.,"an unearned whisper cannot start a knock")
    s.act("red")
    s.tick(1.)
    s.act("hangup")
    s.tick(5.)
    var interrupted: Dictionary = s.dump()
    for queue in [[],["self_0"],[null],[{}],[{"id":"self_1"}],[{"id":"behind_0"},{"id":"self_0"}]]:
        s.resume_whisper(queue)
        _check(s.state.knock_eta==Shift.SELF+8.,"only a restarted first sentence can delay fallback")
    s.act("replay:self")
    s.tick(3.25)
    _check(not s._seen("knocked"),"let the first full CRT whisper finish")
    s.act("heard:self_0")
    var knock: float = s.time+3.
    s.tick(.875)
    s.resume_whisper(sentence)
    _run(s,["replay:self","heard:self_0"])
    _check(s.state.knock_eta==knock,"no delay after first completion or Skip")
    _until(s,knock)
    _check(cues.count("knock")==1,"recovered knock on time")
    for legacy in [false,true]:
        cues.clear()
        var point:=interrupted.duplicate(true)
        if legacy:
            point.state.seen.erase("whisper_start")
        s.restore(point)
        for _i in 20:
            s.resume_whisper(sentence)
            s.act("replay:self")
            s.restore(bytes_to_var(var_to_bytes(s.dump())))
            _check(s.state.knock_eta<=Shift.SELF+16.,"fallback cannot drift under repeated retries")
            s.tick(.5)
        _check(cues.count("knock")==1 and s._seen("knocked"),"fallback fires even through replay spam and loads")
        s.resume_whisper(sentence)
        _run(s,["replay:self","heard:self_0"])
        s.tick(20.)
        _check(cues.count("knock")==1,"no duplicate knock after fallback")

func _endings() -> void:
    var s = Shift.new()
    var blank: Dictionary = s.dump()
    for bus in ["bus_warn", "corrected", "intercept", "bus_wrong", "ignore"]:
        for rescue in ["fire_run", "medic_go", "motel_clinic", "ignore"]:
            for relay in ["relay_fire", "relay_police", "breaker", "ignore"]:
                for decision in ["open", "hold", "readback"]:
                    s.restore(blank)
                    paths += 1
                    var trace := str([bus, rescue, relay, decision])
                    _until(s, Shift.BUS)
                    _run(s, ["red", "hangup"])
                    if bus == "intercept":
                        _run(s, ["map", "pin:Cider", "radio:155.7", "intercept"])
                    elif bus != "ignore":
                        _run(s, ["dial:2174","bus_hazard"])
                        if bus=="corrected":
                            _run(s, ["crossing:Quarry","crossing:Ridge"])
                        _run(s, ["crossing:Cider","bus_warn" if bus=="corrected" else bus,"hangup"])
                    _until(s, Shift.MEDIC)
                    _run(s, ["red", "hangup"])
                    if rescue == "fire_run":
                        _run(s, ["radio:154.3", "fire_run"])
                    elif rescue == "motel_clinic":
                        _until(s, Shift.VAN)
                        _run(s, ["beige", rescue, "hangup"])
                    elif rescue != "ignore":
                        _run(s, ["dial:3103", rescue, "hangup"])
                    _until(s, Shift.RELAY)
                    _run(s, ["red", "hangup"])
                    if relay != "ignore":
                        if relay != "breaker":
                            _run(s,["photo","approach:orchard"])
                        s.act(relay)
                    _run(s, ["archive", "radio:150.9", "dead_air"])
                    _until(s, Shift.SELF)
                    _run(s, ["red", "heard:self_0", "hangup"])
                    s.tick(3.0)
                    var bus_ok: bool = bus in ["bus_warn", "corrected", "intercept"]
                    var medic_ok: bool = rescue in ["fire_run", "motel_clinic"] or (rescue == "medic_go" and not bus_ok)
                    var tess_ok: bool = relay == "breaker" or (relay == "relay_fire" and rescue != "fire_run") or (relay == "relay_police" and bus != "intercept")
                    _check((s.state.bus_result == "saved") == bus_ok, trace + " bus")
                    _check((s.state.medic_result == "saved") == medic_ok, trace + " medic")
                    _check((s.state.relay_result == "saved") == tess_ok, trace + " relay")
                    _check(decision in s.options("door"), trace + " door accessible")
                    var answered: float = s.time
                    s.act(decision)
                    if decision == "hold":
                        _check(s.ending == "" and s.time == answered, trace + " bolt held, night not over")
                        _until(s, Shift.SELF + Shift.LEAD)
                    _check(s.time == (Shift.SELF + Shift.LEAD if decision == "hold" else answered), trace + " stamp")
                    var expected := "nine_minutes"
                    if decision == "open":
                        expected = "relief"
                    elif decision == "readback":
                        expected = "first_entry" if bus_ok and medic_ok and tess_ok else "roll_call"
                    elif not bus_ok:
                        expected = "low_water"
                    elif not medic_ok or not tess_ok:
                        expected = "carbon"
                    elif relay == "breaker":
                        expected = "no_carrier"
                    elif rescue == "motel_clinic":
                        expected = "folding_chairs"
                    _check(s.ending_id == expected, trace + " ending")
                    if expected=="nine_minutes":
                        _check("parking lot" not in s.ending and "chair" not in s.ending,
                            "Vega's question stays unanswered")
                    elif expected=="carbon":
                        var signature := "Tess" if medic_ok else "Amos Bell"
                        _check(signature in s.ending and "00:37" in s.ending,
                            "informant and original stamp match the certificate")
                    elif expected=="folding_chairs":
                        _check("Cal" in s.ending and "belt" in s.ending,"Cal makes the two chairs safe")
                    if rescue == "motel_clinic":
                        _check("clinic" in s.ending, "cost retained in " + expected)
                        if expected!="folding_chairs":
                            var part: PackedStringArray = s.ending.split("\n\n")
                            _check(part.size()==3 and "clinic" in part[1] and "clinic" not in part[2],
                                "report closes on its own last line in " + expected)
                    observed[s.ending_id] = int(observed.get(s.ending_id, 0)) + 1
    _check(observed.size() == 8, "all eight outcomes reachable")

func _random_walk() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 19971116
    var s = Shift.new()
    var baseline: Dictionary = s.dump()
    for run_index in 100:
        paths += 1
        s.restore(baseline)
        var iterations := 0
        while s.ending == "" and iterations < 200:
            iterations += 1
            var actions := ["red", "beige", "dial:6211", "dial:2174", "dial:3103", "dial:0009", "dial:0188", "archive", "breaker", "hangup", "photo", "notes", "pin:Cider", "pin:Quarry"]
            for context in ["call", "crt", "radio:155.7", "radio:154.3", "radio:150.9", "door", "photo"]:
                actions.append_array(s.options(context).keys())
            s.act(actions[rng.randi_range(0, actions.size() - 1)])
            var before: float = s.time
            s.tick(rng.randf_range(1.0, 95.0))
            _check(s.time >= before and s.time <= Shift.SELF + Shift.LEAD, "time bounded")
            _check(s.state.records.size() <= 4 and s.horror <= 5, "events bounded")
            _check(s.state.relay_unit != "fire" or s.state.medic_route != "catwalk", "no duplicate fire unit")
            _check(s.state.relay_unit != "police" or s.state.intercept_eta < 0.0, "no duplicate deputy")
        _check(s.ending != "", "no soft lock " + str(run_index))
