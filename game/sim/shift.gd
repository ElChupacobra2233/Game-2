extends RefCounted
## Bellwether dispatch, Nov 15–16 1997. All dates are offsets (seconds)
## from the start of the shift. The host controls wall-clock pacing.

signal line(id: String, speaker: String, caption: String)
signal alert(message: String)
signal effect(id: String)
signal trace(id: String)
signal checkpoint

const RingBack = preload("res://sim/ring_back.gd")
const Stayed = preload("res://sim/stayed.gd")
const Tally = preload("res://sim/tally.gd")
const LEAD := 540.0
const BUS := 960.0          # 00:03 -> 00:12
const VAN := BUS + LEAD + 12.0 # At Pine Rest once Vega has said what he saw in the river.
const MEDIC := 1320.0       # 00:09 -> 00:18
const ACCESS_CUTOFF := MEDIC - 20.0 # Room to finish Lenora's two lines before the alarm.
const RELAY := 1890.0       # 00:18:30 -> 00:27:30
const SELF := 2460.0        # 00:28 -> 00:37
const WHEN := {"bus": BUS, "medic": MEDIC, "relay": RELAY, "self": SELF}
const NAMES := {"bus": "BUS 7", "medic": "MEDIC 3", "relay": "EXCHANGE", "self": "DISPATCH"}
const INDEX := [
    360.0, 720.0, BUS, MEDIC, 1460.0, BUS + LEAD, VAN,
    MEDIC + LEAD, RELAY, RELAY + LEAD, SELF, SELF + LEAD
]
const BUS_CLUES := {
    "heard:bus_river_0":"railroad crossing bell",
    "heard:bus_river_1":"", # Identifies the structure, not a location clue.
    "heard:bus_river_3":"", # The same emergency latch is heard again after the rescue.
    "heard:bus_river_4":"double fire siren",
    "heard:bus_river_5":"apple bins by the tracks"
}
# Local witnesses can corroborate the sounds without supplying a bridge
# name. The duplicate latch is deliberately left off the incident sheet.
const ROAD_NOTES := {
    "checkin_1":"", # Vega connects the nine children to the motel count.
    "cal_early_1":"Bus 7   /   a rabbit in the boy’s jacket",
    "clinic_call_1":"Pine Rest   /   the clinic needs the children’s rooms",
    "bridge_radio_0":"Fire 2   /   double horn near the freight gate",
    "vega_bus_1":"Vega   /   dam road. One vehicle at a time.",
    "bus_clue_0":"Cal   /   low road, rail arm by the shed",
    "cal_list_0":"Bus 7   /   eight for the Grange. His daughter stays aboard.",
    "motel_patient_1":"Ora   /   Amos in Room 6, by the ice machine",
    "bus_saved_1":"Bus 7   /   00:12. All nine aboard.",
    "bus_saved_3":"Bus 7   /   00:12. Air horn behind him.",
    "medic_blocked_0":"Medic 3   /   00:18. Air horn.",
    "cal_aftermath_1":""
}
const APPROACH_GRID := {"Ridge":"E1", "Cider":"E2", "Quarry":"E4"}
const FIELD_NOTES := {
    "E1":"DAM GATE   SINGLE LANE",
    "E2":"CO-OP   RAIL   FIRE 2",
    "E4":"ROCK HOPPER   BARRIER"
}
const OPENING_DETAILS := {
    "ridge_access_1":"pipe_walk",
    "medic_blocked_2":"oxygen_call", "medic_bridge_1":"oxygen_call",
    "motel_alarm_1":"oxygen_call", "motel_recognizes_1":"oxygen_call",
    "medic_ridge_1":"foot_route", "medic_taken_1":"foot_route",
    "medic_explain_0":"foot_route", "motel_hall_1":"foot_route",
    "cal_pass_1":"foot_route",
    "relay_shock_1":"relay_site", "relay_call_0":"relay_site",
    "relay_shock_3":"relay_feed", "relay_call_1":"relay_feed",
    "relay_dark_0":"relay_feed", "relay_isolated_0":"relay_feed",
    "relay_advice_0":"relay_feed", "relay_late_0":"relay_feed",
    "relay_detour_late_0":"relay_feed", "relay_guide_0":"meter_note",
    "relay_guide_1":"photo_note"
}
const SOURCE := "res://sim/lines.json"
const MAP_POINTS := {
    "Cider": "Cider Bridge", "Quarry": "Quarry Bridge", "Ridge": "Ridge Cut",
    "Pine": "Pine Rest", "other": "uncharted point", "none": "no fix"
}
# The person who sits in while the desk is held at the CRT. Never named.
const STAND_IN := {
    "bus":"Bus 7   /   asked for you. I said you’d stepped out.",
    "medic":"Pine Rest   /   Ora asked if I had a cold.",
    "door":"Front door   /   tried it. Bolted."
}
const LONG_WAIT := 60.0
const CABINET := "On watch. There are old dispatch records in the cabinet."
const CLINIC_TIME := 90.0
const PATROL_TIME := 120.0
const FOOT_TIME := 360.0
const AMBULANCE_TIME := 300.0
const DEPUTY_TIME := 240.0
const CREW_TIME := 300.0
const DETOUR_TIME := 180.0
const REPORT_CLEARANCE := 8.0
const DOOR_DECISION := "Choose a response at the front door."
const WINDOW_WARNING := "window_warning"
const WINDOW_LEAD := 30.0
const WHISPER_FALLBACK := 8.0
const METER_WARNING := "Downed wire at meter • detour adds 3 minutes."
const APPROACHES := {
    "orchard":"Apple trees • front steps",
    "meter":"Truck • office windows",
    "none":"Clear approach"
}
const LAST_DEPARTURES := [
    BUS + LEAD - PATROL_TIME, MEDIC + LEAD - FOOT_TIME,
    MEDIC + LEAD - AMBULANCE_TIME, MEDIC + LEAD - CLINIC_TIME,
    RELAY + LEAD - CREW_TIME, RELAY + LEAD - DEPUTY_TIME,
    RELAY + LEAD - CREW_TIME - DETOUR_TIME, RELAY + LEAD - DEPUTY_TIME - DETOUR_TIME
]
const DEFAULTS := {
    "seen": {}, "records": {}, "originals": {}, "read": {},
    "contact": "", "last_touch": "", "rolled_over": false, "pin": "none",
    "bus_route": "Cider", "bus_readback": "", "intercept_eta": -1.0, "medic_route": "",
    "medic_eta": -1.0, "ambulance_sent": false, "relay_unit": "", "relay_eta": -1.0,
    "bus_result": "", "medic_result": "", "relay_result": "", "approach": "none",
    "knock_eta": -1.0, "power": true,
    "skip": false, "warmup": false, "filing": false, "choices": [], "changed": 0,
    "trust": {"Cal": 0, "Ora": 0, "Vega": 0, "Tess": 0},
    "voice": "", "voice_log": {}, "rings": {}, "held": {}, "ending": "", "ending_id": "",
    "struck": {}, "penned": 0, "knells": {}, "ticking": ""
}

var time := 0.0
var power := true
var horror := 0
var rain := 0.35
var ringing := ""
var line_notice := ""
var pending_red := ""
# Whose number the beige set shows while it rings, and who is ringing back.
var incoming_number := "6211"
var called_back := ""
# The case whose open name rings the beige set, once.
var knell := ""
# A name that is not on the clipboard yet. The host knows when nobody looks.
var unwritten := false
var standby_ready := false
var ending := ""
var ending_id := ""
# Who she stayed on the line with, for the sheet beside tonight's names.
var remarks := PackedStringArray()
var objective := ""
var screen := ""
var history: Array = []
var town: Dictionary = {}
var state: Dictionary = DEFAULTS.duplicate(true)
# Whether the host lets the night pass while she sits still. Never saved.
# The simulation only has to know what to tell her.
var passes := true
# Whether something is being said or shown in the room just now, and when the
# idle pair repeats a number. Both are the host's. A caller waits for them.
var listening := false
var pair_repeats := INF
var _clips: Dictionary
var _second := -1
var _waiting := false
var _leaf := []
var _leaf_at := []

func _init() -> void:
    _clips = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
    _log("NIGHT DESK   /   15 NOV 1997")
    _refresh()

func dump() -> Dictionary:
    return {"version": 1, "time": time, "state": state.duplicate(true), "history": history.duplicate()}

func restore(data: Dictionary) -> void:
    if not (data.get("state") is Dictionary and data.get("history") is Array):
        return
    state = DEFAULTS.duplicate(true)
    state.merge(data.state.duplicate(true), true)
    if not data.state.has("ambulance_sent"):
        state.ambulance_sent = state.medic_route == "Ridge"
    history = data.history.duplicate()
    time = clampf(float(data.get("time", 0.0)), 0.0, SELF + LEAD)
    if not data.state.has("rings"):
        RingBack.plan(self)
    Tally.recall(self,data.state)
    _refresh()

func _clock(t: float, seconds := false) -> String:
    var sec := int(t) + 23 * 3600 + 47 * 60
    var stamp := "%02d:%02d" % [(sec / 3600) % 24, (sec / 60) % 60]
    return stamp + (":%02d" % [sec % 60] if seconds else "")

func _deadline(id: String) -> float:
    return float(WHEN[id]) + LEAD if WHEN.has(id) else -1.0

func _label(id: String) -> String:
    return NAMES.get(id,"")

func latest_forecast() -> Dictionary:
    # Only evidence already transmitted. Replaying an older entry cannot
    # move the field clock backwards. Save formats may reorder map keys.
    var id := ""
    var stamp := -1.0
    for key in state.records:
        var when := _deadline(key)
        if when>stamp and when<=time+LEAD:
            stamp = when
            id = key
    if id=="":
        return {}
    return {"id":id, "label":_label(id), "at":stamp-LEAD, "stamp":stamp,
        "time":_clock(stamp,true), "answered":state.read.has(id),
        "changed":is_revised(id)}

func is_revised(id: String) -> bool:
    # The breaker and patch cords can bring the original back. The number
    # of archived takes records history, not which one is playing now.
    var versions: Array = state.originals.get(id,[])
    return not versions.is_empty() and state.records.get(id,versions[0]) != versions[0]

func finish_take(cue: String) -> void:
    # The desk stamps the ending before speech advances on the last frame.
    # A late caption cannot change the shot after Ruth has started her reply.
    if not ending.is_empty():
        return
    # Called by the dialogue queue on completion or an explicit caption
    # skip, never on selection or hang-up. A second call can be queued
    # while this one plays, so use the delivered cue rather than state.voice.
    var take := cue.left(cue.rfind("_"))
    var lines: Array = _clips.get(take,[])
    if lines.is_empty() or cue != "%s_%d" % [take,lines.size()-1]:
        return
    for id in state.originals:
        var versions: Array = state.originals[id]
        if take not in versions:
            continue
        var prefix := "listened:%s:" % id
        if _mark(prefix+take):
            for other in versions:
                if other != take and _seen(prefix+other):
                    _mark("compared:"+id)
                    break
            # A save on this frame must show the same instructions as a
            # reload, even if the clock has not reached the next second.
            _refresh()
        return

func revised_end(key:String) -> String:
    # A voluntary listen is complete only at the last caption of the
    # selected revision. A preserved copy or another clip ends the request.
    var versions:Array=state.originals.get(key,[])
    var take:String=state.records.get(key,"")
    if not is_revised(key) or take!=state.voice or take not in versions:
        return ""
    var lines:Array=_clips.get(take,[])
    return "%s_%d" % [take,lines.size()-1] if not lines.is_empty() else ""

func speaker_label(name: String) -> String:
    # The recordings retain their cast IDs. Before the encounter the
    # dispatcher can identify the circuit without knowing who is on it.
    # In the short shift, relief means admission. The longer shift can
    # also end with someone else at work behind a still-bolted door.
    var admitted:bool = state.get("door_reply","")=="open" if state.get("campaign",false) else state.ending_id=="relief"
    if name=="Operator" and not _seen("double") and not admitted:
        return "Return line"
    return name

func _trace_once(object: String, sound: String) -> void:
    # Observation spends the opportunity even if a live dispatch masks it.
    # The host director shares its other sound and scene exclusions.
    if horror<2 or state.changed==0 or state.records.has("self"):
        return
    if _mark("trace:"+object):
        trace.emit(sound)

func _log(message: String) -> void:
    history.append("%s   %s" % [_clock(time, true), message])

func _file(at: float, message: String) -> void:
    # A row about an earlier second goes in where it belongs.
    var place := history.size()
    while place > 0 and read_clock(str(history[place-1])) > at:
        place -= 1
    history.insert(place,"%s   %s" % [_clock(at,true),message])

## The second at the front of a row in the log.
static func read_clock(row: String) -> float:
    var hand := row.left(8).split_floats(":")
    return fposmod(hand[0]*3600.0+hand[1]*60.0+hand[2]-85620.0,86400.0) if hand.size() == 3 else 0.0

func _clip(scene_id: String) -> void:
    if not _clips.has(scene_id):
        push_error("Missing voice scene: " + scene_id)
        return
    state.voice = scene_id
    var i := 0
    for clip in _clips[scene_id]:
        line.emit("%s_%d" % [scene_id, i], clip.speaker, clip.text)
        i += 1

func _seen(id: String) -> bool:
    return state.seen.has(id)

func listens_for(clip:String) -> bool:
    # Only completed or consciously skipped captions can contribute details
    # to the incident journal. Never advance a contact on a dropped line.
    return ("heard:"+clip) in BUS_CLUES or clip in ROAD_NOTES or clip in OPENING_DETAILS

func _road_note(clip:String) -> void:
    # The host sends this receipt only after a complete line or deliberate
    # caption skip. Later calls can be queued while a tape is playing.
    if state.get("chapter",1)!=1:
        return
    var take:String=clip.rsplit("_",true,1)[0]
    if take in ["bus_saved","medic_blocked"]:
        if take not in state.originals.get(take.get_slice("_",0),[]):
            return
    elif take=="cal_aftermath":
        if not _seen("cal_aftermath"):
            return
    elif state.voice!=take:
        return
    if not _mark("heard:"+clip):
        return
    if ROAD_NOTES[clip]!="":
        _log(ROAD_NOTES[clip])
    RingBack.plan(self)
    _refresh()

func _detail(clip:String) -> void:
    var detail:String=OPENING_DETAILS[clip]
    if detail=="pipe_walk":
        # This is ordinary route knowledge. It cannot identify a patient,
        # start a dispatch or mark the emergency instructions as heard.
        if _seen("ridge_access") and _mark(detail):
            _log("Fire 2   /   pipe walk for supplies. No stretcher.")
            _refresh()
        return
    var incident:="medic" if detail in ["oxygen_call","foot_route"] else "relay"
    # A later archive replay still has its transcript. Never add a new
    # request for oxygen or a live relay hazard after the result is in.
    if not _active(incident) or not state.records.has(incident):
        return
    if clip=="motel_recognizes_1":
        _mark("named_amos")
    if not _mark(detail):
        return
    match detail:
        "oxygen_call":
            _log("Room 6   /   Amos needs oxygen" if _knows_amos() else "Pine Rest   /   Room 6 needs oxygen")
        "foot_route": _log("Fire 2   /   leave on foot by 00:12")
        "relay_site": _log("Fire 2   /   Old Exchange")
        "relay_feed": _log("Exchange feed switches at 00:27:30")
        "meter_note": _log("Exchange   /   wire down by the meter")
        "photo_note": _log("Exchange photo   /   3 min detour")
    _refresh()

func _mark(id: String) -> bool:
    if _seen(id):
        return false
    state.seen[id] = time
    return true

func _choice(id: String, detail: String) -> void:
    state.choices.append({"id": id, "time": time})
    _log(detail)

func _bus_safe() -> bool:
    return state.bus_route == "Ridge" or state.intercept_eta > 0.0

func _patrol_in_time() -> bool:
    return time + PATROL_TIME <= BUS + LEAD

func _bridge_reported() -> bool:
    # Opening the map or hearing just a crossing bell cannot establish
    # what collapsed. Older saves have only the later siren and bins.
    return _seen("heard:bus_river_1") or _seen("heard:bus_river_4") or _seen("heard:bus_river_5")

func _checked_crossings() -> bool:
    # A route marked before the first ring is usable evidence. The usual
    # Pine Rest practice pin still leaves the road card to investigate.
    return _seen("map_after") or (_seen("map") and state.pin in APPROACH_GRID)

func _can_read_mark() -> bool:
    # A local witness and three sounds are enough to read a pin directly.
    # Offer the same shortcut on every crossing. Cal can still disagree.
    return (state.pin in APPROACH_GRID and _checked_crossings() and
        _seen("heard:bus_river_0") and _seen("heard:bus_river_4") and _seen("heard:bus_river_5") and
        (_seen("heard:bus_clue_0") or _seen("heard:bridge_radio_0") or _seen("heard:vega_bus_1")))

func _read_crossing(point:String) -> void:
    _mark("crossing:"+point)
    state.bus_readback = "choose"
    if point == "Cider":
        state.bus_readback = point
        _log("Bus 7   /   Cider read back. Awaiting detour.")
    _clip("cross_" + point.to_lower())

func _knows_cab() -> bool:
    # Remember the directory match when Seven identifies the unit on the
    # red line. An early conversation in the cab also establishes its number.
    return (_seen("directory_after") or _seen("heard:cal_early_1") or
        (_seen("directory") and _seen("heard:bus_river_3")))

func _knows_amos() -> bool:
    return _seen("heard:motel_patient_1") or _seen("named_amos")

func _medic_safe() -> bool:
    return state.medic_route in ["catwalk", "clinic"] or (state.medic_route == "Ridge" and not _bus_safe())

func _foot_available() -> bool:
    return time + FOOT_TIME <= MEDIC + LEAD

func _ridge_available() -> bool:
    return not _bus_safe() and time + AMBULANCE_TIME <= MEDIC + LEAD

func _clinic_available() -> bool:
    # A clinic evacuating East Ridge arrives on the far side of the river.
    # Moving its patients indoors costs the motel's remaining dry beds.
    return time >= VAN and time + CLINIC_TIME <= MEDIC + LEAD and not _medic_safe()

func _relay_arrives() -> bool:
    return state.relay_eta > 0.0 and state.relay_eta <= RELAY + LEAD

func _relay_safe() -> bool:
    if state.relay_result != "":
        return state.relay_result == "saved"
    return _relay_arrives() or not state.power

func _relay_travel(police: bool) -> float:
    var base := DEPUTY_TIME if police else CREW_TIME
    return base + DETOUR_TIME if state.approach == "meter" else base

func _relay_choices(menu: Dictionary, police: bool) -> void:
    if not _active("relay") or state.relay_eta > 0.0:
        return
    if state.approach != "none":
        var unit := "Vega" if police else "Fire 2"
        var command := "relay_police" if police else "relay_fire"
        var travel := _relay_travel(police)
        var last := RELAY + LEAD - travel
        var label := "Send %s • %d min" % [unit, int(travel/60.0)]
        if police and state.intercept_eta > 0.0:
            label = "Request Vega • busy on Ridge"
        elif not police and state.medic_route == "catwalk":
            label = "Request crew • busy at motel"
        elif state.approach == "meter":
            label += " • detour +3"
            label += " • late, cut power" if time > last else " • by " + _clock(last,true)
        elif time > last:
            label = "Check ETA • " + unit + " too late"
        else:
            label += " • by " + _clock(last,true)
        menu[command] = label
    menu["relay_guide"] = "Tess • ask for the approach note"

func _active(id: String) -> bool:
    return time >= WHEN[id] and time < WHEN[id] + LEAD

func _version(id: String) -> String:
    match id:
        "bus": return "bus_saved" if _bus_safe() else "bus_river"
        "medic":
            if state.medic_route == "clinic":
                return "medic_clinic" if _bus_safe() else "medic_clinic_loss"
            if _medic_safe():
                return "medic_saved"
            return "medic_blocked" if _bus_safe() else "medic_bridge"
        "relay":
            if _relay_arrives():
                return "relay_crew"
            return "relay_dark" if _relay_safe() else "relay_shock"
    return "self"

func _new_record(id: String) -> void:
    # A confirmation cannot carry over into a new emergency.
    state.skip = false
    state.filing = false
    state.records[id] = _version(id)
    state.originals[id] = [state.records[id]]
    _log("RED   /   %s   /   stamped %s" % [NAMES[id], _clock(WHEN[id] + LEAD, true)])
    if id == "self":
        effect.emit("silence")
    _refresh()
    checkpoint.emit()

func _rewrite() -> void:
    for id in state.records:
        if not _active(id):
            continue
        var fresh := _version(id)
        if fresh == state.records[id]:
            continue
        state.records[id] = fresh
        if not fresh in state.originals[id]:
            state.originals[id].append(fresh)
        state.changed += 1
        var change := "%s tape changed. Compare on CRT." % NAMES[id] if is_revised(id) else "%s   /   original tape back on line." % NAMES[id]
        _log(change)
        if (id == "medic" and _medic_safe()) or (id == "relay" and _relay_safe()):
            # Nothing in the room says so. The people themselves will ring.
            RingBack.rescued(self,id)
            continue
        RingBack.undone(self,id)
        alert.emit(change)
        effect.emit("beep")

func _answer(id: String) -> void:
    if not state.records.has(id):
        return
    if id=="medic" and not state.read.has(id) and not _medic_safe() and _foot_available():
        _log("Medic 3   /   6 min on foot. Leave by 00:12.")
    state.read[id] = true
    _clip(state.records[id])
    if id == "self":
        _arm_whisper()

func restored_speech(saved: Array, transcript: Array) -> Array:
    # Audio is looked up by ID. Only pending words follow the installed
    # recording. Keep earlier testimony and its original timestamps intact.
    var rows: Array = []
    for i in saved.size():
        var row: Dictionary = saved[i].duplicate()
        rows.append(row)
        var id: String = row.id
        var cut := id.rfind("_")
        if cut <= 0 or not id.substr(cut+1).is_valid_int():
            continue
        var take := id.left(cut)
        var lines: Array = _clips.get(take, [])
        var index := id.substr(cut+1).to_int()
        if index < 0 or index >= lines.size():
            continue
        var clip: Dictionary = lines[index]
        if i == 0 and row.get("logged", false) and row.text != clip.text:
            # The current sentence was logged when it started. Restarting
            # it must not create a second entry or expose a future reply.
            for j in range(transcript.size()-1, -1, -1):
                var entry: Variant = transcript[j]
                if entry is Dictionary and entry.get("cue") == id:
                    if entry.get("words") == row.text:
                        entry.words = clip.text
                    break
        row.speaker = clip.speaker
        row.text = clip.text
        # Two takes from 924b2113 were extended. Restore their final cue
        # only when still on the line, never after the player hung up.
        if id not in ["bus_saved_2", "c4_check_lenora_0_0"] or index+1 >= lines.size():
            continue
        var next_id := "%s_%d" % [take, index+1]
        if i+1 == saved.size() or saved[i+1].id != next_id:
            var tail: Dictionary = lines[index+1]
            rows.append({"id":next_id, "speaker":tail.speaker, "text":tail.text})
    return rows

func resume_whisper(queue: Array) -> void:
    # A restored sentence starts from its first word. A save made after
    # hanging up has no such sentence and retains its original fallback.
    if not queue.is_empty() and queue[0] is Dictionary and queue[0].get("id")=="self_0":
        # Before the pending marker existed, only a sentence still on
        # the red handset is unambiguously live after the stamp.
        var stamp := _deadline("self")
        if time>=stamp and time<stamp+WHISPER_FALLBACK and state.contact=="red" and state.read.has("self"):
            if not _seen("heard_self") and not _seen("knocked") and not _seen("late_knock"):
                _mark("whisper_pending")
        _arm_whisper()

func _arm_whisper() -> void:
    if not state.read.has("self") or _seen("heard_self") or _seen("knocked") or time>=_deadline("self"):
        return
    # A live sentence may finish on the far side of the stamp. A tape
    # first played after the incident closes is an ordinary recording.
    _mark("whisper_pending")
    # A player who hung up early can hear the full whisper at the CRT.
    # Allow one extra fallback interval total, even across repeated loads.
    # For legacy saves recover the original pickup from its existing ETA.
    var start: Variant = state.seen.get("whisper_start")
    if not (start is float or start is int) or not is_finite(start) or start>time or start+2.*WHISPER_FALLBACK<=time:
        state.seen.whisper_start = time if state.knock_eta<=time else minf(time,state.knock_eta-WHISPER_FALLBACK)
    state.knock_eta = minf(time+WHISPER_FALLBACK,state.seen.whisper_start+2.*WHISPER_FALLBACK)

func _refresh_line() -> void:
    # A second forecast is visible while the handset is off the hook.
    # Only a free line can drive the actual ringer or be answered.
    pending_red = ""
    called_back = ""
    knell = ""
    line_notice = _incoming_line()
    ringing = "" if line_notice=="waiting" else line_notice
    if pending_red!="":
        # A second entry can arrive while the first is still unanswered.
        pending_red += "/" + str(state.records.size())
    # Calculate this with the log, not once per rendered frame. The
    # standalone door decision has no ordinary standby button.
    standby_ready = ending == "" and (time < SELF or state.get("chapter",1)>1) and _ready_to_wait()

func _watch_strip() -> String:
    # Use the empty divider. Don't move the numbers, disclose the next
    # emergency or advertise waiting over a caller who's still talking.
    if standby_ready and line_notice == "" and state.contact == "" and not state.skip:
        return "-- CRT / WAIT AVAILABLE --"
    return "--------------------------"

func _unheard() -> String:
    # The first forecast on the red line that nobody has picked up yet.
    for id in WHEN:
        if _active(id) and state.records.has(id) and not state.read.has(id):
            return id
    return ""

func _incoming_line() -> String:
    incoming_number = "6211"
    if ending != "":
        return ""
    var unheard := _unheard()
    if unheard != "":
        pending_red = unheard
        return "waiting" if state.contact == "red" else "red"
    # There is only one outside line. Ora can ring a free phone or
    # wait for Cal or Lenora to hang up while her offer is still open.
    var free: bool = state.contact in ["", "red"]
    if free and _clinic_available() and not _seen("clinic_alarm"):
        return "beige"
    if free and 1460.0 <= time and time < BUS + LEAD and not _medic_safe() and not _seen("motel_alarm"):
        return "beige"
    # Everybody in trouble goes first.
    var caller := RingBack.calling(self)
    if caller in RingBack.RED and state.contact != "red":
        called_back = caller
        pending_red = caller + "/back"
        return "red"
    if RingBack.BEIGE.has(caller) and free:
        called_back = caller
        incoming_number = caller
        return "beige"
    return _one_ring() if free else ""

func _one_ring() -> String:
    knell = Tally.ringing(self)
    if knell == "":
        return ""
    incoming_number = _person(knell).number
    return "beige"

func _line_taken() -> bool:
    return _unheard() != "" or RingBack.calling(self) != ""

func _spoken_for() -> Array:
    # When the room belongs to somebody else, as far as the board knows. The
    # last call is the dispatcher's own, and nobody rings after it.
    var taken := [[pair_repeats,pair_repeats+Tally.PAIR], [_last_call(),INF]]
    for at in [MEDIC, RELAY, BUS+LEAD, MEDIC+LEAD, RELAY+LEAD, state.medic_eta, state.relay_eta]:
        taken.append([at,at+Tally.AFTER])
    for at in state.rings.values():
        if at >= 0.0:
            taken.append([at,at+RingBack.RING+RingBack.LULL])
    if _active("relay") and not _relay_safe():
        taken.append([RELAY+LEAD-Tally.LAST,RELAY+LEAD])
    return taken

func _last_call() -> float:
    return SELF

func _outcomes() -> Dictionary:
    return {"bus":state.bus_result, "medic":state.medic_result, "relay":state.relay_result}

func _person(id: String) -> Dictionary:
    return Tally.FIRST.get(id,{})

func _unanswered(_id: String, number: String, at: float) -> void:
    _file(at,number+"   /   No message.")

func names() -> Array:
    # The leaf on the clipboard, down to the last row anybody could have read.
    # The desk asks for it in every frame.
    if _leaf_at != [state.penned,state.struck]:
        _leaf_at = [state.penned,state.struck.duplicate()]
        _leaf = Tally.rows(self).slice(0,int(state.penned))
    return _leaf

func pen() -> void:
    state.penned = Tally.rows(self).size()
    unwritten = false

func strike(id: String, share: float) -> void:
    Tally.strike(self,id,share)

func tick(delta: float) -> void:
    if delta <= 0.0 or ending != "":
        return
    var start := time
    var target := minf(time + delta, SELF + LEAD)
    while time < target and ending == "":
        var next := target
        for point in INDEX:
            if point > time and point < next:
                next = point
        for eta in [state.intercept_eta, state.medic_eta, state.relay_eta, state.knock_eta] + RingBack.moments(state.rings) + Tally.moments(state.knells):
            if eta > time and eta < next:
                next = eta
        time = next
        _at_time()
    if _second != int(time):
        _refresh()
    else:
        # Departing exactly on a cutoff is valid. Invalidate the prompt on
        # the very next frame even when both instants display the same second.
        for last in LAST_DEPARTURES:
            if start <= last and time > last:
                _refresh()
                break

func _report(id: String, take: String) -> void:
    if id in state.voice_log:
        return
    state.voice_log[id] = take
    state.skip = false
    # Never put Cal's voice between Ora describing her husband's room
    # and the van pulling in. The bridge report still goes on tape.
    if id == "bus" and state.contact == "6211" and _active("medic") and not _medic_safe():
        return
    # Whoever is on the line with him when it happens hears it there. Nobody
    # reads a report into a receiver that lies on a table somewhere else.
    if id == "bus" and state.contact == "2174" or Stayed.live(state) != "":
        return
    if _waiting and (state.contact != "" or _incoming_line() != ""):
        return
    _clip(take)

func _exchange_arrival() -> void:
    if time != state.relay_eta:
        return
    _second = -1
    if _relay_arrives():
        if _mark("out"):
            _log("Tess clear of exchange.")
            # The walkie comes through between calls, never over the final
            # report or a status enquiry the dispatcher has just made.
            var clear_line: bool = not _waiting and state.contact == "" and _incoming_line() == ""
            var checked := float(state.seen.get("tess_checked", -1.0))
            if clear_line and time - checked > REPORT_CLEARANCE and time < RELAY + LEAD - REPORT_CLEARANCE:
                _clip("relay_cleared")
    elif _mark("late_unit"):
        _log("Responder arrived after the exchange switch.")

func _at_time() -> void:
    if time == state.intercept_eta and _mark("intercepted"):
        _second = -1
        state.bus_route = "Ridge"
        _log("Vega has Bus 7. Escorted to the Ridge.")
    if time == state.medic_eta and _medic_safe() and _mark("oxygen"):
        _second = -1
        _log("Room 6   /   oxygen delivered")
        # On a last-second dispatch the incident report is also the arrival
        # call. Keep the stamp and its replay even when a handset is in use.
        if not _waiting and state.contact == "" and _incoming_line() == "" and time < MEDIC + LEAD - REPORT_CLEARANCE:
            if state.medic_route == "catwalk":
                _clip("fire_safe")
            elif state.medic_route == "clinic":
                _clip("clinic_confirm")
    _exchange_arrival()
    if time == state.knock_eta and time < _deadline("self") and _mark("knocked"):
        state.seen.erase("whisper_pending")
        effect.emit("knock")
        _log("CONTACT   /   FRONT DOOR")
        _refresh()
    if time == 360.0:
        effect.emit("creak")
    elif time == 720.0:
        effect.emit("buzz")
        _log("Quarry Bridge CLOSED   /   bank failure")
    elif time == BUS:
        _new_record("bus")
    elif time == MEDIC:
        _new_record("medic")
    elif time == BUS + LEAD:
        state.bus_readback = ""
        state.bus_result = "saved" if _bus_safe() else "lost"
        state.trust.Cal += 1 if _bus_safe() else -1
        _log("Cider down   /   Bus 7 %s" % state.bus_result)
        _report("bus","bus_confirm" if _bus_safe() else "bus_lost")
        Tally.stamp(self,"bus")
        RingBack.plan(self)
    elif time == VAN:
        _clinic_van()
    elif time == MEDIC + LEAD:
        state.medic_result = "saved" if _medic_safe() else "lost"
        state.trust.Ora += 1 if _medic_safe() else -1
        _log("Pine Rest   /   Amos Bell %s" % state.medic_result)
        _report("medic","medic_confirm" if _medic_safe() else "medic_lost")
        Tally.stamp(self,"medic")
    elif time == RELAY:
        _new_record("relay")
    elif time == RELAY + LEAD:
        state.relay_result = "saved" if _relay_safe() else "lost"
        state.rolled_over = not state.power
        if state.rolled_over:
            _log("Valley calls transferred to board 0009.")
        state.trust.Tess += 1 if _relay_safe() else -1
        _log("Exchange   /   Tess %s" % state.relay_result)
        _report("relay","relay_thanks" if _relay_safe() else "relay_grief")
        Tally.stamp(self,"relay")
    elif time == SELF:
        _new_record("self")
    elif time == SELF + LEAD:
        _end("hold")
    RingBack.at_time(self)
    Tally.at_time(self)

func _clinic_van() -> void:
    if not _clinic_available() or _seen("clinic_alarm"):
        return
    _log("Clinic van at Pine Rest. Call 6211 by 00:16:30.")
    if state.contact == "6211":
        _dial("6211")
    else:
        alert.emit("Pine Rest • clinic van on site. Call by 00:16:30.")

func _refresh() -> void:
    _second = int(time)
    power = state.power
    ending = state.ending
    ending_id = state.ending_id
    horror = state.records.size() + int(_seen("knocked"))
    # The instrument readouts sample once per second. A restore between
    # samples must show the same readings as the frame before the save.
    rain = clampf(0.35 + _second / 3200.0, 0.35, 1.0)
    _refresh_line()
    unwritten = Tally.rows(self).size() > state.penned
    objective = _objective()
    screen = _screen()
    town = _town()

func _town() -> Dictionary:
    var bridge := clampf((BUS + LEAD - _second) / 800.0, 0.0, 1.0)
    var blocked := _bus_safe() and time >= BUS + LEAD
    var cal := "school" if time < BUS else "low road"
    if state.bus_route == "Ridge":
        cal = "Ridge Cut"
    if state.bus_result == "lost":
        cal = "river"
    var medic := "hospital"
    if state.ambulance_sent:
        # A later foot rescue cannot teleport a blocked ambulance home.
        medic = "blocked" if blocked else "Ridge Cut"
        if state.medic_route == "Ridge" and _seen("oxygen"):
            medic = "Pine Rest"
    elif blocked and state.medic_route != "catwalk":
        medic = "blocked"
    elif time > MEDIC + LEAD - AMBULANCE_TIME and (not _medic_safe() or (
            state.medic_route == "clinic" and state.medic_eta - CLINIC_TIME > MEDIC + LEAD - AMBULANCE_TIME)):
        medic = "Cider Bridge"
    var fire := "Fire 2"
    if state.medic_route == "catwalk":
        fire = "Pine Rest" if _seen("oxygen") else "catwalk"
    elif state.relay_unit == "fire":
        fire = "Exchange" if _seen("out") or _seen("late_unit") else "en route"
    var police := "Sheriff"
    if state.intercept_eta > 0:
        police = "Ridge Cut" if _seen("intercepted") else "school turn"
    elif state.relay_unit == "police":
        police = "Exchange" if _seen("out") or _seen("late_unit") else "en route"
    var future: Dictionary = {}
    for id in WHEN:
        if time < WHEN[id] + LEAD:
            future[id] = {"deadline": WHEN[id] + LEAD, "scene": _version(id)}
    return {
        "weather": rain, "flood_m": snappedf(2.1 + _second * 0.0018, 0.01),
        "bridge_integrity": bridge, "power": power, "tower": power, "local_line": true,
        "dispatch_board": "0009" if state.rolled_over else "Bellwether",
        "clinic": "Pine Rest" if time >= VAN else "East Ridge",
        "motel_rooms_requisitioned": state.medic_route == "clinic",
        "roads": {"Quarry": "closed", "Cider": "open" if bridge > 0.0 else "collapsed",
            "Ridge": "blocked" if blocked else "open", "catwalk": "foot only"},
        "vehicles": {"Bus 7": cal, "Medic 3": medic, "Sheriff": police},
        "responders": {"Vega": police, "Lenora": medic, "Fire 2": fire},
        "available": {"police": police == "Sheriff", "fire": fire == "Fire 2", "medic": medic == "hospital"},
        "civilians": {"children": cal, "Cal": cal, "Amos": "Pine Rest",
            "Tess": "street" if _seen("out") or state.relay_result == "saved" else "Exchange"},
        "survival": {"bus": state.bus_result, "Amos": state.medic_result, "Tess": state.relay_result},
        "timeline": future, "decisions": state.choices.duplicate(true), "trust": state.trust.duplicate()
    }

func _objective() -> String:
    if ending != "":
        return ""
    if _seen("door_hold"):
        return "Bolt on. The call was stamped %s. Wait at the desk." % _clock(SELF + LEAD,true)
    if _seen("knocked"):
        if _seen("double"):
            return DOOR_DECISION
        return "Front door at the end of the hall • looking is optional."
    if state.read.has("self"):
        return "Listen."
    if line_notice=="waiting":
        return "Another call is waiting. Hang up the red line."
    if ringing == "red" and called_back == "":
        return "Answer the red telephone."
    if time < BUS:
        if not _seen("tape"):
            return "Play Kit’s handover cassette behind the red phone."
        if not _seen("checkin"):
            return "Check in with Vega on the radio • 155.7"
        if not _seen("map"):
            return "Try a pin at Pine Rest on the desk or wall map."
        if not _seen("directory"):
            return "Look up Pine Rest in the desk directory."
        if not _seen("motel"):
            return "Call the Pine Rest on the beige phone."
        if state.filing:
            return "Enter the number of rooms available for evacuees."
        if not state.warmup:
            # Ora corrects her first answer on the next line. A hang-up
            # keeps the filing controls available without revealing why.
            if not _seen("heard_motel") and not _seen("suite_occupied"):
                if state.contact == "6211":
                    return "Check how many rooms Ora can offer."
                return "Call Pine Rest back on 6211 to confirm the room count."
            return "File the room count at the CRT."
        if passes:
            return "On watch. Check the files, or sit still and the night passes."
        return "On watch. Check the files or wait at the CRT."
    if _active("bus") and not _bus_safe():
        if state.contact == "2174":
            if state.bus_readback == "Cider":
                return "Confirm a detour with Cal before 00:12."
            if state.bus_readback == "choose":
                return "Which crossing is in danger? Check the call and the map."
            if not _bridge_reported():
                return "Ask about Cal’s route or replay Bus 7 at the CRT."
            return "Ask about his route and warn him before 00:12."
        if _seen("fix_requested") and _patrol_in_time():
            if state.pin not in APPROACH_GRID:
                return "Pin a crossing on the map for Vega by 00:10."
            return "Give Vega your map mark on 155.7 by 00:10."
        if not _bridge_reported():
            if not _checked_crossings():
                return "Replay Bus 7 at the CRT or check either map • 00:12."
            if not _knows_cab():
                return "Replay Bus 7 at the CRT or use the desk directory. Call by 00:12."
            if not _patrol_in_time():
                return "Call the driver directly by 00:12. Replay Bus 7 at the CRT if needed."
            return "Replay Bus 7 at the CRT • Sheriff 155.7 by 00:10 • Driver by 00:12."
        if not _checked_crossings():
            if not _patrol_in_time():
                return "Check the bridge on the map. Call Bus 7 before 00:12."
            return "Match the sounds to a bridge. Both maps have a road card."
        if not _knows_cab():
            return "Find Bus 7 in the desk directory. Call before 00:12."
        if not _patrol_in_time():
            return "Patrol can’t get there. Call Bus 7 on 2174 before 00:12."
        return "Sheriff 155.7 by 00:10 • Bus 7 on 2174 before 00:12."
    if _active("medic") and not _medic_safe():
        if _clinic_available():
            if state.contact == "6211":
                if _ridge_available():
                    return "Medic 3 can leave by 00:13. Decide on the van by 00:16:30."
                return "Decide with Ora about the clinic van by 00:16:30."
            if _ridge_available():
                if state.contact == "3103":
                    return "Send Medic 3 by 00:13 or call Ora on 6211."
                return "Medic 3 on 3103 by 00:13 • clinic on 6211 by 00:16:30."
            if ringing == "beige":
                return "Pine Rest calling • 6211. Clinic van available until 00:16:30."
            return "Clinic van at Pine Rest. Call 6211 by 00:16:30."
        if time > MEDIC + LEAD - CLINIC_TIME:
            if state.contact == "6211":
                return "No unit can arrive in time. Ora is on the line."
            return "No unit can arrive in time. Check on Ora."
        if not _foot_available():
            if ringing == "beige":
                return "Pine Rest is calling."
            if not _ridge_available():
                return "Nobody gets there on foot now."
            return "Medic 3 can leave by 00:13." if state.contact == "3103" else "Medic 3 on 3103 by 00:13."
        if ringing == "beige":
            return "Pine Rest is calling. On foot by 00:12."
        if not _seen("oxygen_call"):
            if _seen("foot_route"):
                return "Call Fire 2 on 154.3. On foot by 00:12."
            if state.contact == "3103":
                return "Ask Medic 3 about foot access. Leave by 00:12."
            return "Replay Medic 3 at the CRT or dial 3103. On foot by 00:12."
        if _bus_safe():
            if _seen("pipe_walk"):
                return "Fire 2 • Lenora’s pipe walk. Leave on foot by 00:12."
            if _seen("foot_route") or _seen("medic_map"):
                return "Fire 2 can carry oxygen. Leave on foot by 00:12."
            return "Pine Rest needs oxygen. Check the map. On foot by 00:12."
        return "Pine Rest needs oxygen. Call Medic 3."
    if _active("relay") and not _relay_safe():
        var feed := _seen("relay_feed")
        if state.relay_eta > RELAY + LEAD:
            return "The detour is late. Cut power by 00:27:30." if feed else "The detour is late. Contact Fire 2 on 154.3 now."
        var fastest := DEPUTY_TIME if state.intercept_eta <= 0.0 else CREW_TIME
        if time + fastest > RELAY + LEAD or (state.intercept_eta > 0.0 and state.medic_route == "catwalk"):
            if not feed:
                return "No crew in time. Reach Fire 2 on 154.3 before 00:27:30."
            return "No crew can reach Tess in time. Cut power by 00:27:30."
        if state.approach == "none":
            if _seen("photo_note"):
                return "Mark the exchange photograph or cut power." if feed else "Mark an approach on the exchange photograph."
            if not feed:
                return "Replay Exchange at the CRT or reach Fire 2 on 154.3."
            return "Get the approach note on 154.3 or cut power."
        if state.approach == "meter" and time + fastest + DETOUR_TIME > RELAY + LEAD:
            return "Detour too late. Recheck the photo or cut power." if feed else "Detour too late. Recheck the photo or call 154.3."
        return "Send a unit or cut power by 00:27:30." if feed else "Send a crew or check with Fire 2 on 154.3."
    if _active("relay") and not state.power and not _relay_arrives():
        if not _seen("relay_feed"):
            return "Main breaker off. Check the Exchange tape or call Fire 2 on 154.3."
        return "Keep the breaker off until 00:27:30. Check the CRT."
    if not _seen("compare") and state.records.keys().any(func(id): return is_revised(id) and not RingBack.expected(self,id)):
        return "The tape has changed. Compare it at the CRT."
    if time >= MEDIC and not _seen("archive"):
        return CABINET
    if _seen("archive") and not _seen("dead_air"):
        return "Trace the old exchange • 150.9 or 0009"
    return "On watch. Sit still and the night passes." if passes else "On watch. Review the log or wait at the CRT."

func _ridge_window() -> bool:
    return time<ACCESS_CUTOFF and state.records.get("bus")=="bus_saved" and _seen("compare")

func _booth_evidence() -> bool:
    # A trace of the other driver. Checking the caller's story against both
    # tapes can put his unit in two places. Never assign a task.
    return (state.power and state.bus_result=="saved" and _medic_safe() and
        _seen("heard:bus_river_3") and _seen("heard:bus_saved_1") and
        _seen("heard:cal_aftermath_1") and not _seen("heard_booth"))

func _booth_hold() -> bool:
    return (BUS+LEAD+20.<=time and time<MEDIC+LEAD-30. and
        state.contact=="" and line_notice=="" and _booth_evidence())

func _road_check(rows: PackedStringArray) -> void:
    # Put the last field mark next to the sound notes, even if it is the
    # wrong crossing. The dispatcher makes the match. Keep the space free
    # as soon as a second emergency is on the board.
    if time>=MEDIC or _bus_safe():
        return
    var sounds:=PackedStringArray()
    if _seen("heard:bus_river_0"): sounds.append("BELL")
    if _seen("heard:bus_river_4"): sounds.append("2 BLASTS")
    if _seen("heard:bus_river_5"): sounds.append("BINS")
    if sounds.is_empty():
        return
    rows.append("TAPE  "+"  ".join(sounds))
    if state.pin in APPROACH_GRID:
        var grid:String=APPROACH_GRID[state.pin]
        rows.append("PIN "+grid+" "+FIELD_NOTES[grid])

func _access_tape(menu: Dictionary) -> void:
    if not _seen("ridge_access"):
        return
    # Do not crowd the next incoming call. The original field check
    # returns below the emergency tapes after pickup or a missed stamp.
    if time>=ACCESS_CUTOFF and time<MEDIC+LEAD and not state.read.has("medic"):
        return
    menu["ridge_recording"] = _clock(state.seen.ridge_access,true)+"  /  Ridge access • 3103"

func _screen() -> String:
    var rows := PackedStringArray()
    rows.append("BELLWETHER   %s" % _clock(time, true))
    rows.append("TOWER %s    RIVER %.1f m" % ["ON " if power else "OFF", 2.1 + _second * 0.0018])
    rows.append(_watch_strip())
    if state.records.is_empty():
        rows.append("QUARRY CLOSED / BANK LOST")
        rows.append("FIRE TWO 154.3   SO 155.7")
        rows.append("MEDIC 3           EXT3103")
        rows.append("")
        if state.warmup and _seen("heard:checkin_1"):
            # A routine accommodation check can lead to Cal while he is
            # still loading. The dispatcher's option to wait stays put.
            rows.append("PINE REST   /   3 ROOMS FILED")
            rows.append("BUS 7   9 CHILDREN" + ("   EXT2174" if _seen("directory") else ""))
        else:
            rows.append("NIGHT DESK   /   KIT")
            rows.append("LOG FILED" if state.warmup else "ROOM COUNT PENDING")
    else:
        var changed := false
        for id in state.records:
            var mark := "*" if is_revised(id) else " "
            changed = changed or mark=="*"
            if id == "bus" and state.records.size() == 1:
                var cab:="  EXT2174" if _knows_cab() and not _bus_safe() else ""
                rows.append(mark + "BUS 7  /  RECORD 01" + cab)
                rows.append("RCD %s  STAMP %s" % [_clock(BUS,true),_clock(BUS+LEAD,true)])
            else:
                rows.append("%s%s  %s" % [mark, _clock(WHEN[id] + LEAD, true), NAMES[id]])
        rows.append("* TAPE HAS CHANGED" if changed else "RED / INCOMING LOG")
        if _clinic_available():
            if _ridge_available():
                rows.append("RIDGE    3103 BY 00:13")
            rows.append("CLINIC   6211 BY 00:16:30")
        elif _active("medic") and not _medic_safe() and _foot_available():
            rows.append("ON FOOT   6 MIN   BY 00:12")
        elif state.rolled_over:
            rows.append("VALLEY CALLS  >>>  0009")
        elif not power:
            rows.append("RELAY ON BATTERY")
        else:
            rows.append("LOCAL  /  0009")
        _road_check(rows)
        if _ridge_window() and not _seen("ridge_access") and state.contact=="" and ringing=="":
            # The first sound of the horn belongs to the bus. Let it land
            # before naming the unit on the other end of the access number.
            rows.append("RIDGE ACCESS   MEDIC 3 3103" if _seen("heard:bus_saved_3") else "RIDGE ACCESS   COUNTY  3103")
        # Wait until Cal has reported in and an oxygen route is covered.
        # Add a desk entry without replacing the archive or a deadline.
        if BUS + LEAD + 20. <= time and time < MEDIC + LEAD - 30.:
            if state.bus_result=="saved" and _medic_safe() and not _seen("cal_aftermath") and state.contact=="" and ringing=="":
                rows.append("BUS 7  /  CALL BACK 2174")
            if _booth_hold():
                rows.append("BUS 7  /  WEST BOOTH  /  HOLD")
    return "\n".join(rows)

func _ready_to_wait() -> bool:
    if time < BUS:
        return state.warmup
    if _active("bus") and not _bus_safe():
        return false
    if _active("medic") and not _medic_safe():
        return false
    if _active("relay") and not _relay_safe():
        return false
    return true

func _window_until() -> float:
    # Leave the first 195 seconds of the bus call to the road investigation.
    # Protect the next forecast, Cal's confirmation and the oxygen delivery.
    if time>=BUS+195. and time<MEDIC:
        return MEDIC
    if time<BUS+LEAD+45. or time>=MEDIC+LEAD or not _medic_safe():
        return -1.
    if state.medic_eta>0.:
        if time<state.medic_eta:
            return minf(state.medic_eta-6.,MEDIC+LEAD)
        if time<state.medic_eta+25.:
            return -1.
    return MEDIC+LEAD

func window_present() -> bool:
    # Rechecked on every frame of a live cue. The reserve sedan stays
    # parked. Never stage the headlights over a dispatch or a signal test.
    if ending!="" or _waiting or time>=_window_until() or not state.power or state.rolled_over:
        return false
    if not town.get("tower",false) or not town.get("local_line",false):
        return false
    if not town.available.police or town.vehicles.Sheriff!="Sheriff":
        return false
    if not _bus_safe() or not state.read.has("bus") or state.records.get("bus")!="bus_saved":
        return false
    if state.changed<1 or not _ready_to_wait() or ringing!="" or state.contact not in ["","red"]:
        return false
    return not _seen(WINDOW_WARNING) or time<=state.seen[WINDOW_WARNING]+45.

func window_open() -> bool:
    # Whether a player is listening to an open line or an altered recording
    # belongs to the host. Never spend the cue unless the host chooses it.
    return not _seen(WINDOW_WARNING) and not state.skip and time<=_window_until()-WINDOW_LEAD and window_present()

func _next_incident() -> float:
    # End each jump at a report or a call. The host can resume after the
    # report finishes. A still-ringing red phone outranks the motel callback.
    return minf(minf(_next_report(),RingBack.next(self)),Tally.next(self))

func _next_report() -> float:
    if time < BUS:
        return BUS
    if time < MEDIC:
        return MEDIC
    if not _medic_safe() and state.read.has("medic"):
        if time < 1460.0 and not _seen("motel_alarm"):
            return 1460.0
        if BUS+LEAD <= time and time < VAN:
            return VAN
    for t in [BUS+LEAD,MEDIC+LEAD,RELAY,RELAY+LEAD,SELF]:
        if time < t:
            return t
    return SELF + LEAD

func next_moment() -> float:
    # Whatever happens by itself next, down to a creak or an arrival. A wait
    # at the CRT jumps over the small things. A clock that runs in front of
    # the dispatcher has to come back to its own pace for each of them.
    var next := minf(_next_incident(),Tally.filed(self))
    for point in INDEX:
        # Nobody rings about oxygen that is already on its way.
        if point > time and point < next and (point != 1460.0 or not _medic_safe()):
            next = point
    for eta in [state.intercept_eta, state.medic_eta, state.relay_eta, state.knock_eta]:
        if eta > time and eta < next:
            next = eta
    return next

## Whose receiver stays off the hook when the talking on the beige phone is
## done. Cal needs both hands for the Ridge.
func open_line() -> String:
    if state.contact == "2174" and state.bus_route == "Ridge" and _active("bus"):
        return "cal"
    return ""

func far_end(id: String) -> Dictionary:
    return Stayed.CALLS.get(id,{})

## The second in which the other end picks its receiver up again, or cannot.
func back_at(id: String) -> float:
    return BUS+LEAD if id == "cal" else INF

## The next thing that would reach somebody with the receiver at her ear.
func next_for_listener() -> float:
    return _next_incident()

## What became of whoever put it down. Empty until that second.
func came_back(id: String) -> String:
    return state.bus_result if id == "cal" else ""

## Whose line is still up when she lifts the beige phone, because she only put
## it down for the red one and somebody has yet to come back to the other end.
func left_open() -> String:
    for id in state.held:
        if Stayed.left(state,id) and came_back(id) == "":
            return id
    return ""

func take_up(id: String) -> void:
    state.contact = far_end(id).number
    Stayed.begin(state,id,time)

func at_rest() -> bool:
    # Every call on the board is covered and none needs a decision. Only
    # then can the night pass without her. Checked on the frame itself.
    return standby_ready and _ready_to_wait()

func _standby() -> void:
    if _waiting:
        return
    _waiting = true
    # Whatever was being said is over long before the wait is.
    listening = false
    _log("Desk held on standby.")
    var ends := _next_incident()
    var row := _stand_in(ends)
    if row != "":
        tick((ends-time)*0.4)
        _mark("stand_in:"+row)
        _log(STAND_IN[row])
        alert.emit(STAND_IN[row])
    tick(ends-time)
    _waiting = false

func _stand_in(ends: float) -> String:
    # Somebody keeps the log meanwhile, in the first person. Once for each
    # row, and only about people who really could have called.
    if ends-time < LONG_WAIT or state.get("chapter",1) > 1:
        return ""
    var id := ""
    match ends:
        MEDIC: id = "bus" if _bus_safe() else ""
        BUS+LEAD, MEDIC+LEAD: id = "medic" if _medic_safe() else ""
        RELAY+LEAD: id = "door"
    return "" if id == "" or _seen("stand_in:"+id) else id

func _wait_label() -> String:
    # Never who else might ring in the meantime.
    var next := _next_report()
    for id in WHEN:
        if next == WHEN[id] + LEAD:
            return "Wait for %s report • %s" % [NAMES[id],_clock(next,true)]
    return "Wait for the next incident"

func _has_evidence() -> bool:
    return _seen("archive") and _seen("dead_air")

func _crt_options() -> Dictionary:
    var menu := {}
    if state.skip:
        menu["skip_cancel"] = "Return to the desk log"
        menu["skip_accept"] = "Wait anyway • leave calls unresolved"
        return menu
    if time < BUS and _seen("motel") and not state.warmup:
        if state.filing:
            return {
                "file:4":"Pine Rest • 4 available rooms",
                "file":"Pine Rest • 3 available rooms",
                "file_back":"Return to the desk log"
            }
        menu["file_count"] = "File the room count…"
    if time < SELF:
        if _ready_to_wait():
            menu["advance"] = _wait_label()
        else:
            menu["skip_request"] = "Wait without intervening…"
    elif _seen("door_hold"):
        # Nothing is left to jump to. The host puts her back in the chair.
        menu["sit"] = "Sit and wait for " + _clock(SELF + LEAD,true)
    var ordered: Array = state.records.keys()
    ordered.reverse()
    for id in ordered:
        var prefix := "%s  %s" % [_clock(WHEN[id] + LEAD, true), NAMES[id]]
        var versions: Array = state.originals[id]
        menu["replay:" + id] = prefix + ("  • REVISED" if is_revised(id) else "  • PLAY")
        for i in versions.size():
            if versions[i] != state.records[id]:
                menu["earlier:%s:%d" % [id, i]] = prefix + "  /  COPY %d" % [i + 1]
        if state.voice_log.has(id):
            menu["debrief:" + id] = prefix + "  /  REPORT"
    _access_tape(menu)
    if _seen("tape"):
        menu["tape"] = "Replay Kit's handover"
    return menu

func _radio_options(channel: String) -> Dictionary:
    var menu := {}
    match channel:
        "155.7":
            if time < BUS:
                if _seen("checkin"):
                    menu["vega_report"] = "Ask about Kit's shift"
                menu["checkin"] = "Check in with Sheriff Vega"
            elif _active("bus") and not _bus_safe():
                var point: String = MAP_POINTS[state.pin]
                menu["intercept"] = "Intercept Bus 7 • %s [2 min]" % point
                if not _patrol_in_time():
                    menu["intercept"] = "Check ETA • interception too late"
                menu["vega_bus"] = "Ask about the packing house" if _seen("heard:bus_river_5") else "Ask about the low road"
            _relay_choices(menu,true)
            if time >= MEDIC:
                menu["vega_tower"] = "Ask about losing the tower"
            menu["police_status"] = "Unit status • Sheriff"
        "154.3":
            if _active("medic") and not _medic_safe():
                if not _foot_available():
                    menu["fire_run"] = "Check ETA • foot crew too late"
                elif _seen("oxygen_call"):
                    var patient:="Amos" if _knows_amos() else "Pine Rest"
                    var route:="via pipe" if _seen("pipe_walk") else "on foot"
                    menu["fire_run"] = "%s • oxygen • both %s [6 min]" % [patient,route]
                else:
                    menu["fire_run"] = "Assist Medic 3 • both on foot [6 min]"
            _relay_choices(menu,false)
            if time < BUS + LEAD and state.read.has("bus"):
                menu["bridge_radio"] = "Ask which alarm sounded twice" if _seen("heard:bus_river_4") else "Ask about local warning signals"
            if _active("relay"):
                menu["relay_advice"] = "Ask about the common feed"
            menu["fire_check"] = "Speak to Tess • Fire 2"
            menu["fire_status"] = "Unit status • Fire 2"
        "162.4":
            menu["weather"] = "Listen to the flood bulletin"
        "150.9":
            menu["dead_air"] = "Open the unassigned channel"
            if _seen("dead_air") and time >= MEDIC:
                menu["operator"] = "Keep listening"
    return menu

func _passenger_check(menu: Dictionary) -> void:
    if state.contact=="2174" and state.bus_result=="saved":
        var question:="Ask about the boy with the rabbit" if _seen("heard:cal_early_1") else "Ask about the children"
        menu["cal_aftermath"] = "Replay Cal’s answer about the children" if _seen("cal_aftermath") else question

func _booth_replay(menu: Dictionary) -> void:
    if _seen("heard_booth"):
        menu["booth_replay"] = "Replay the first booth call"

func _call_options() -> Dictionary:
    var menu := {}
    match state.contact:
        "2174":
            var can_warn:=_active("bus") and not _bus_safe()
            var pin_ready:=can_warn and _can_read_mark()
            if can_warn:
                if state.bus_readback == "choose":
                    # North to south unless the player has marked a crossing.
                    # A pin reorders the list without making a decision.
                    var crossings := APPROACH_GRID.keys()
                    if state.pin in crossings:
                        crossings.erase(state.pin)
                        crossings.push_front(state.pin)
                    for point in crossings:
                        var pin := " • map pin" if state.pin == point else ""
                        var grid:String = APPROACH_GRID[point]+"  /  " if _checked_crossings() else ""
                        menu["crossing:" + point] = grid + MAP_POINTS[point] + pin
                    menu["bus_back"] = "Ask Cal another question"
                    return menu
                if state.bus_readback == "Cider":
                    return {
                        "bus_warn":"Take Ridge Cut • turn before 00:12",
                        "bus_wrong":"Take Quarry Road • turn before 00:12",
                        "bus_back":"Correct the crossing"
                    }
                if _seen("heard:bus_clue_0"):
                    menu["bus_clue"] = "Have Cal repeat his route"
                else:
                    menu["bus_clue"] = "Ask about the packing sheds" if _seen("heard:bus_river_5") else "Ask which road he's on"
                if pin_ready:
                    menu["bus_hazard"] = "Name a crossing yourself…"
                else:
                    menu["bus_hazard"] = "Warn Cal about the crossing…" if _bridge_reported() else "Report a road hazard…"
            if _active("medic") and _foot_available() and state.bus_route == "Ridge" and not _medic_safe():
                if _seen("heard:bus_saved_3") and _seen("heard:medic_blocked_0"):
                    menu["cal_pass"] = "Can you let those lights past?"
                else:
                    menu["cal_pass"] = "Ask him to let the ambulance pass" if _seen("oxygen_call") else "Ask if anyone can get past"
            _passenger_check(menu)
            if state.bus_result == "":
                menu["cal_list"] = "Check the passenger list again" if _seen("heard:cal_list_0") else "Check the passenger list"
            # Cal's last word can unlock this while the pointer rests on
            # another question. Keep those actions in their original rows.
            if pin_ready:
                menu["bus_mark"] = "Read back my pin • %s  /  %s" % [APPROACH_GRID[state.pin], MAP_POINTS[state.pin]]
        "6211":
            if _clinic_available():
                if state.warmup and _seen("heard:clinic_call_1"):
                    menu["motel_clinic"] = "Give clinic the kids’ rooms by 00:16:30 [90 s]"
                else:
                    menu["motel_clinic"] = "Give clinic all dry beds by 00:16:30 [90 s]"
            elif _active("medic") and not _medic_safe() and time < VAN:
                menu["motel_hall"] = "Ask what Ora has on hand"
            if time < MEDIC and _seen("heard_motel"):
                menu["motel_patient"] = "Check Amos’s room again" if _seen("heard:motel_patient_1") else "Ask about her husband"
            if time < MEDIC or state.medic_result == "saved":
                menu["motel_past"] = "Ask about the old exchange"
        "3103":
            if _ridge_window():
                menu["ridge_access"] = "Replay Lenora’s access check" if _seen("ridge_access") else "Can a vehicle pass the bus on Ridge Cut?"
            if _active("medic") and not _medic_safe():
                if _foot_available():
                    menu["medic_explain"] = "Ask about emergency foot access"
                # A blocked driver suggests the catwalk. Don't send the
                # player there once that advice can no longer help Amos.
                if state.medic_route != "Ridge":
                    if _ridge_available():
                        var verb := "Take oxygen over" if _seen("oxygen_call") else "Take"
                        menu["medic_go"] = verb + " the Ridge by 00:13 [5 min]"
                    elif _foot_available():
                        menu["medic_go"] = "Ask about taking the Ridge"
        "0188":
            _booth_replay(menu)
        "0009":
            if time >= BUS:
                menu["exchange_echo"] = "Ask who called about the bus"
            if time >= MEDIC:
                menu["operator"] = "Listen to the return circuit"
            if _seen("dead_air"):
                menu["dead_air"] = "Replay the exchange test"
    return menu

func options(context: String) -> Dictionary:
    if ending != "":
        return {}
    if context.begins_with("radio:"):
        return _radio_options(context.trim_prefix("radio:"))
    match context:
        "crt":
            return _crt_options()
        "call":
            # Nobody is on an open line to be asked anything.
            return _call_options() if state.ticking == "" else {}
        "door":
            if _seen("knocked"):
                var menu := _door_choices()
                if _has_evidence():
                    menu["readback"] = "Ask for the first entry • 1965"
                return menu
        "photo":
            if _active("relay") and state.relay_eta <= 0.0:
                var options := {}
                for point in APPROACHES:
                    options["approach:"+point] = APPROACHES[point]
                return options
        "cabinet":
            return {"archive": "Read the 1965 exchange report"}
    return {}

func _door_choices() -> Dictionary:
    # The viewer changes what the operator has seen, never what the bolt does.
    var menu := {"hold":"Keep the door bolted", "open":"Unbolt the door"}
    if _seen("door_hold"):
        menu.erase("hold")
    return menu

func _pick_up(number: String) -> void:
    if knell != "":
        Tally.answer(self)
        return
    # He rang her. There is nothing to ask first.
    if number == "6211":
        _dial(number)
        return
    RingBack.heard(self,number)
    state.bus_readback = ""
    state.contact = number
    match number:
        "2174":
            _mark("cal_aftermath")
            _clip("cal_aftermath")
        "0188":
            _mark("heard_booth")
            _clip("booth")
        "0009":
            _mark("exchange_grief")
            _clip("exchange_grief")

func _dial(number: String) -> void:
    if called_back == incoming_number:
        # The set was already ringing. Whoever it was has lost the line.
        RingBack.heard(self,called_back)
    Tally.cut(self)
    state.bus_readback = ""
    state.contact = number
    match number:
        "2174":
            if time < BUS:
                _clip("cal_early")
            elif state.bus_result == "lost":
                _clip("wrong")
            elif state.medic_route == "clinic":
                _clip("clinic_driver")
            elif state.bus_route == "Ridge":
                _clip("cal_ridge")
            elif _mark("cal") and _patrol_in_time():
                # His first greeting places him at the school turn. Once
                # patrol can't catch him there, use the moving cab instead.
                _clip("bus_present")
            else:
                _clip("bus_repeat")
        "6211":
            if state.medic_result != "":
                _clip("motel_saved" if state.medic_result == "saved" else "motel_lost")
            elif _clinic_available():
                _mark("clinic_alarm")
                _clip("clinic_call" if _bus_safe() else "clinic_after_loss")
            elif _seen("oxygen"):
                _clip("motel_saved")
            elif state.medic_route == "clinic":
                _clip("clinic_run")
            elif _active("medic"):
                _mark("motel_alarm")
                _clip("motel_recognizes" if state.warmup else "motel_alarm")
            else:
                if _mark("motel"):
                    _log("Pine Rest   /   room count requested")
                    state.trust.Ora += 1
                _clip("motel")
        "3103":
            if state.medic_result != "":
                _clip("medic_confirm" if state.medic_result == "saved" else "medic_lost")
            elif _seen("oxygen"):
                _clip("medic_confirm")
            elif _clinic_available():
                _clip("medic_present" if _ridge_available() else "medic_van")
            elif state.medic_route == "clinic":
                _clip("medic_rolling")
            elif state.medic_route == "catwalk":
                _clip("medic_fire")
            elif _active("medic") and not _medic_safe() and time > MEDIC + LEAD - CLINIC_TIME:
                _clip("medic_late")
            elif state.medic_route == "Ridge":
                if state.intercept_eta > time:
                    _clip("medic_ridge")
                else:
                    _clip("medic_rolling" if not _bus_safe() else "medic_taken")
            elif _active("medic") and _bus_safe():
                _clip("medic_ridge")
            else:
                _clip("medic_present")
        "0009":
            # First contact plays the complete test. Later connections stay
            # open for questions, with the same tape one action away.
            if _seen("dead_air"):
                state.voice = ""
            else:
                _dead_air()
        "0188":
            if not _bus_safe():
                _clip("line_dead")
            elif _mark("heard_booth"):
                _clip("booth")
            else:
                state.voice = ""
        _:
            _clip("wrong")

func _dead_air() -> void:
    if time < BUS:
        _clip("line_dead")
        return
    if _mark("dead_air"):
        _log("150.9   /   exchange tape. Ask for first entry.")
    _clip("archive")

func _operator() -> void:
    # Only an open line can speak. The Operator knows the hands at the desk
    # and the entries that were removed from a previous version of the log.
    var candidates := []
    if state.rolled_over:
        candidates.append("operator_dark")
    # After a long shift the photo can still be the last prop in hand.
    # Present-tense comments are only credible near the actual gesture.
    var touched:Variant = state.seen.get("last_touch", -1.0)
    if state.last_touch in ["photo", "notes"] and (touched is int or touched is float):
        if touched >= 0.0 and touched <= time and time - touched < LEAD:
            candidates.append("operator_" + state.last_touch)
    if state.medic_result == "saved" and state.warmup and state.medic_route != "clinic":
        candidates.append("operator_motel")
    # The return line can anticipate the knock. Never announce a second
    # approach after the visitor has arrived or over the warning itself.
    var self_call := _deadline("self") - LEAD
    if self_call - LEAD <= time and time < self_call - REPORT_CLEARANCE:
        candidates.append("operator_steps")
    candidates.append("operator_air")
    for take in candidates:
        if _mark(take):
            _clip(take)
            return
    _mark("idle_exchange")
    _clip("exchange")

func _idle_return() -> void:
    # Leave Chapter 2’s open receiver free for the parked-car encounter,
    # including lifts just before an officer's return or the Grange stamp.
    # The old desk may answer once between calls. Listening deliberately
    # through 0009 or the spare frequency remains available afterwards.
    var quiet: bool = time >= RELAY and state.get("chapter",1)!=2 and not state.records.has("self")
    if quiet and ringing=="" and _ready_to_wait() and _next_incident()-time>WINDOW_LEAD:
        if absf(state.relay_eta-time)>15. and _mark("idle_exchange"):
            _clip("exchange")
            return
    effect.emit("static")

func _check_fire() -> void:
    state.seen["tess_checked"] = time
    if state.relay_result == "lost":
        _clip("fire_missing")
    elif state.relay_result == "saved" or _seen("out"):
        _clip("relay_cleared")
    elif state.relay_eta > RELAY + LEAD:
        _clip("relay_detour_late" if state.power else "relay_isolated")
    elif state.relay_eta > 0.0:
        _clip("relay_coming")
    elif _active("relay"):
        _clip("relay_call" if state.power else "relay_isolated")
    elif state.medic_route == "catwalk":
        _clip("fire_safe" if _seen("oxygen") else "fire_on_foot")
    else:
        _clip("fire_check")

func _dispatch(id: String) -> void:
    match id:
        "bus_warn":
            state.bus_readback = ""
            state.bus_route = "Ridge"
            _choice(id, "Bus 7 diverted to Ridge Cut.")
            _clip("bus_warn")
        "bus_wrong":
            state.bus_readback = ""
            _choice(id, "Quarry closed. Bus 7 still on low road.")
            _clip(id)
        "intercept":
            if not _patrol_in_time():
                _clip("too_late")
            elif state.pin != "Cider":
                _mark("fix_requested")
                var hints := {"Quarry": "vega_quarry", "Ridge": "vega_ridge", "none": "vega_pin"}
                _clip(hints.get(state.pin, "vega_other"))
            else:
                state.intercept_eta = time + PATROL_TIME
                _choice(id, "Sheriff committed to Bus 7. ETA " + _clock(state.intercept_eta, true))
                _clip(id)
        "medic_go":
            if _bus_safe() and _foot_available():
                # The red line already includes the interception. Lenora
                # can't see a yellow bumper before Vega reaches the turn.
                _clip("medic_explain" if state.intercept_eta > time else "medic_taken")
            elif _ridge_available():
                state.medic_route = "Ridge"
                state.ambulance_sent = true
                state.medic_eta = time + AMBULANCE_TIME
                _choice(id, "Medic 3 over Ridge. ETA " + _clock(state.medic_eta, true))
                _clip(id)
            else:
                _clip("medic_late")
        "fire_run":
            if _foot_available():
                state.medic_route = "catwalk"
                state.medic_eta = time + FOOT_TIME
                _choice(id, "Fire 2 committed to room 6. ETA " + _clock(state.medic_eta, true))
                _clip(id)
            else:
                _clip("fire_late")
        "motel_clinic":
            state.medic_route = "clinic"
            state.medic_eta = time + CLINIC_TIME
            _choice(id, "Pine Rest given to clinic. ETA " + _clock(state.medic_eta, true))
            if _bus_safe():
                _log("No beds for Bus 7. Keep the Grange open.")
            _clip("clinic_run")
        "relay_police", "relay_fire":
            var police := id == "relay_police"
            var travel := _relay_travel(police)
            if police and state.intercept_eta > 0.0:
                _clip("relay_busy")
            elif not police and state.medic_route == "catwalk":
                _clip("fire_busy")
            elif time + travel <= RELAY + LEAD or state.approach == "meter":
                state.relay_unit = "police" if police else "fire"
                state.relay_eta = time + travel
                _choice(id, "Exchange response. ETA " + _clock(state.relay_eta, true))
                _clip(id + "_detour" if state.approach == "meter" else id)
                if not _relay_arrives():
                    alert.emit("Late arrival. Keep the power off through 00:27:30.")
                    if state.power:
                        _clip("relay_detour_late")
            else:
                _clip("relay_late")
    _rewrite()

func act(id: String) -> void:
    if ending != "":
        return
    if id.begins_with("heard:") and id.substr(6) in ROAD_NOTES:
        _road_note(id.substr(6))
        return
    if id.begins_with("heard:") and id.substr(6) in OPENING_DETAILS:
        _detail(id.substr(6))
        return
    if id.begins_with("heard:bus_river_"):
        # Accept completed captions, including deliberate line skips. A
        # hang-up clears the queue without revealing the remaining clues.
        # A preserved copy might be the first time the player hears them.
        if id in BUS_CLUES and "bus_river" in state.originals.get("bus",[]) and _mark(id):
            if BUS_CLUES[id]=="":
                RingBack.plan(self)
                _refresh()
                return
            for row in history:
                if str(row).ends_with("Bus 7   /   bell, double siren, apple bins"):
                    _refresh()
                    return # Combined clue entry from an older save.
            _log("Bus 7   /   " + BUS_CLUES[id])
            _refresh()
        return
    if id==WINDOW_WARNING:
        if window_open() and _mark(id):
            _clip(id)
        return
    if id == "skip_accept" and not state.skip:
        return
    if id != "skip_request":
        state.skip = false
    if id in ["red","beige"] or id.begins_with("dial:"):
        state.ticking = ""
        if id != "red":
            Stayed.give_up(state)
    if id.begins_with("dial:"):
        _dial(id.trim_prefix("dial:"))
    elif id.begins_with("approach:"):
        if options("photo").has(id):
            var point := id.trim_prefix("approach:")
            if point != state.approach:
                state.approach = point
                _choice(id, "Exchange   /   " + APPROACHES[point])
                if point == "meter":
                    alert.emit(METER_WARNING)
    elif id.begins_with("pin:"):
        var place := id.trim_prefix("pin:")
        if place in MAP_POINTS:
            state.pin = place
            _mark(id)
    elif id.begins_with("radio:"):
        _mark(id)
    elif id.begins_with("replay:") and options("crt").has(id):
        var which := id.trim_prefix("replay:")
        RingBack.heard(self,which)
        _answer(which)
        if state.originals[which].size() > 1:
            _mark("compare")
    elif id.begins_with("debrief:") and options("crt").has(id):
        _clip(state.voice_log[id.trim_prefix("debrief:")])
    elif id.begins_with("earlier:") and options("crt").has(id):
        var parts := id.split(":")
        _clip(state.originals[parts[1]][int(parts[2])])
        _mark("compare")
    elif id in ["bus_hazard","bus_back","bus_mark"] or id.begins_with("crossing:"):
        if options("call").has(id):
            if id == "bus_hazard":
                state.bus_readback = "choose"
            elif id == "bus_back":
                state.bus_readback = "choose" if state.bus_readback == "Cider" else ""
            else:
                _read_crossing(state.pin if id == "bus_mark" else id.trim_prefix("crossing:"))
    elif id in ["bus_warn", "bus_wrong", "intercept", "medic_go", "fire_run", "motel_clinic", "relay_police", "relay_fire"]:
        if options("call").has(id) or options("radio:155.7").has(id) or options("radio:154.3").has(id):
            _dispatch(id)
    else:
        match id:
            "red":
                state.contact = "red"
                if called_back in RingBack.RED:
                    RingBack.heard(self,called_back)
                    _mark("compare")
                    _answer(called_back)
                elif ringing == "red":
                    for entry in WHEN:
                        if _active(entry) and not state.read.has(entry):
                            _answer(entry)
                            break
                else:
                    _idle_return()
            "beige":
                if ringing == "beige":
                    _pick_up(incoming_number)
            "hangup":
                if state.contact == "red":
                    state.seen.erase("whisper_pending")
                state.contact = ""
                state.bus_readback = ""
                RingBack.hung_up(self)
                Tally.hung_up(self)
            "tape":
                _mark(id)
                _clip("handover")
            "checkin":
                if time < BUS:
                    if _mark(id):
                        _log("Vega   /   check motel capacity for Bus 7")
                        state.trust.Vega += 1
                    _clip(id)
            "map", "directory":
                _mark(id)
                if time >= BUS:
                    _mark(id + "_after")
                if id=="map" and _active("medic"):
                    _mark("medic_map")
            "heard:motel_1":
                if state.contact == "6211" and _seen("motel"):
                    _mark("heard_motel")
            "file_count":
                if options("crt").has(id):
                    state.filing = true
            "file_back", "skip_cancel":
                state.filing = false
            "file:4":
                if options("crt").has(id):
                    if _mark("suite_occupied"):
                        _log("Pine Rest   /   office suite occupied")
                    alert.emit("The suite is occupied. Recheck the room count.")
                    effect.emit("buzz")
            "file":
                if options("crt").has(id):
                    state.filing = false
                    state.warmup = true
                    _choice(id, "Pine Rest   /   3 available rooms filed.")
                    # Nobody should still be told to count again.
                    if _seen("suite_occupied"):
                        alert.emit("Room count filed.")
                    effect.emit("beep")
            "skip_request":
                if time < SELF:
                    state.skip = true
            "advance", "skip_accept":
                if time < SELF and (id == "skip_accept" or _ready_to_wait()):
                    _standby()
            "bus_clue", "motel_hall", "medic_explain", "motel_patient", "motel_past", "cal_list", "cal_pass", "cal_aftermath":
                if options("call").has(id):
                    if id=="cal_aftermath":
                        _mark(id)
                    _clip(id)
            "bridge_radio":
                if options("radio:154.3").has(id):
                    _clip(id)
            "vega_bus", "vega_report", "vega_tower":
                _clip(id)
            "weather":
                _clip("river_report" if time >= BUS + LEAD else "weather")
            "fire_check":
                _check_fire()
            "relay_guide":
                if options("radio:154.3").has(id):
                    _mark(id)
                    _clip(id)
            "relay_advice":
                if _active("relay"):
                    _clip("relay_advice")
            "fire_status", "police_status":
                var unit := "Vega" if id == "police_status" else "Fire 2"
                alert.emit("%s  /  %s" % [unit, town.responders[unit]])
            "dead_air":
                _dead_air()
            "operator":
                if time >= MEDIC:
                    _operator()
            "ridge_access":
                if options("call").has(id):
                    _mark(id)
                    _clip(id)
            "ridge_recording":
                if options("crt").has(id):
                    _clip("ridge_access")
            "booth_replay":
                if options("call").has(id):
                    _clip("booth")
            "exchange_echo":
                if time >= BUS:
                    if not _bus_safe():
                        _mark("exchange_grief")
                    _clip("exchange_bus" if _bus_safe() else "exchange_grief")
            "archive":
                if _mark(id):
                    _log("1965   /   Ruth Rowe. Dead exchange • 150.9")
            "window:west":
                if _booth_hold() or called_back == "0188":
                    if _mark("booth_plate"):
                        _log("West booth   /   0188")
                    alert.emit("[ The west booth is empty. Above the door, 0188. ]")
            "clock":
                if state.read.has("bus") and _mark("clock_after"):
                    _log("Bus 7   /   00:03 received, 00:12 stamped")
            "cabinet", "photo", "window", "notes", "drawer", "switch", "fan", "lamp":
                state.last_touch = id
                if id in ["photo", "notes"]:
                    state.seen.last_touch = time
                if id=="photo" and not (_seen("photo2") or _seen("photo3")):
                    _trace_once(id,"breath")
                _mark(id + str(horror))
            "breaker":
                state.power = not state.power
                _choice(id, "Grid restored." if state.power else "Tower down. Local battery only.")
                if state.rolled_over and state.power:
                    alert.emit("Power restored. Valley calls still routed to 0009.")
                else:
                    alert.emit("Tower online." if state.power else "Tower offline. Local radio on battery.")
                effect.emit("switch")
                if not state.power and horror >= 2 and _mark("power_horror"):
                    effect.emit("silence")
                _rewrite()
            "heard:self_0":
                var live := time < _deadline("self") or _seen("whisper_pending")
                if live and state.read.has("self") and not _seen("knocked") and _mark("heard_self"):
                    state.knock_eta = time + 3.0
                state.seen.erase("whisper_pending")
            "door":
                if not _seen("knocked"):
                    alert.emit("Bolted from inside.")
                    effect.emit("creak")
            "peephole":
                if not _seen("knocked"):
                    _trace_once(id,"wet_step")
                elif not _seen("door_hold") and _mark("double"):
                    # A bolt kept on without a look stays that way. Nobody
                    # speaks to her through the glass afterwards.
                    _clip("behind")
            "hold":
                # The call was stamped nine minutes ahead, like all the
                # others. The night still has to get there.
                if options("door").has(id) and _mark("door_hold"):
                    _log("Front door   /   bolt held")
            "open", "readback":
                if options("door").has(id):
                    _end(id)
    RingBack.plan(self)
    _refresh()

func _end(choice: String) -> void:
    if not _seen("knocked"):
        state.knock_eta = -1.0
        state.seen.erase("whisper_pending")
    _choice(choice, "Line cleared   /   " + choice.to_upper())
    var all_safe: bool = state.bus_result == "saved" and state.medic_result == "saved" and state.relay_result == "saved"
    if choice == "open":
        state.ending_id = "relief"
        state.ending = "CHANGE OF SHIFT\n\nYou drew the bolt. Nobody had to ask where the cup goes.\nOutside, there are two sets of tracks coming up the steps.\nNeither goes down."
        _clip("operator_open")
    elif choice == "readback" and all_safe:
        state.ending_id = "first_entry"
        state.ending = "THE FIRST ENTRY\n\nRuth finds your shift in the night register.\nThe time is right, down to the minute.\nThe date on the carbon is November 15, 1965."
        _clip("readback")
    elif choice == "readback":
        state.ending_id = "roll_call"
        state.ending = "ROLL CALL\n\nRuth reads down the list of the missing.\nAt the bottom she says your name.\nYour answer is already on the tape."
        effect.emit("breath")
    elif state.bus_result == "lost":
        state.ending_id = "low_water"
        state.ending = "LOW WATER\n\nBus 7 never reaches the Grange.\nThe school takes attendance over the red line.\nThere are nine marks in the PRESENT column."
    elif not all_safe:
        state.ending_id = "carbon"
        var who := "Amos Bell" if state.medic_result == "lost" else "Tess"
        state.ending = "CARBON PAPER\n\nThe coroner’s copy lists the night dispatcher under DECEDENT.\nThe time on the form is 00:37.\nUnder INFORMANT is %s’s signature." % who
    elif state.rolled_over:
        state.ending_id = "no_carrier"
        state.ending = "NO CARRIER\n\nThe children are safe. Amos has his oxygen. Tess is outside.\nRuth takes the valley calls at the old exchange.\nBy morning the waiting light goes out."
    elif state.medic_route == "clinic":
        state.ending_id = "folding_chairs"
        state.ending = "FOLDING CHAIRS\n\nThe clinic takes every dry bed at the Pine Rest.\nAt the Grange, Cal makes his daughter a bed on two chairs.\nHe ties the legs together with his belt."
    else:
        state.ending_id = "nine_minutes"
        state.ending = "NINE MINUTES\n\nVega counts nine children. You put down nine.\nHe keeps his radio keyed a little longer.\nYou can hear the rain where he is."
    if state.medic_route == "clinic" and state.ending_id != "folding_chairs":
        # Under the title. The report still closes on its own last line.
        state.ending = state.ending.replace("\n\n", "\n\nPine Rest became a clinic. No dry beds remain.\n\n")
    remarks = Stayed.lines(self)
    ending = state.ending
    ending_id = state.ending_id
