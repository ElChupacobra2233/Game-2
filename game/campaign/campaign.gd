extends "res://sim/shift.gd"
## The full shift uses the verified demo through the exchange rescue. The
## deadline for each later recording remains nine minutes from transmission.
signal chapter_changed(index: int, title: String)

const LampTest := preload("res://campaign/lamp_test.gd")
const Claim := preload("res://campaign/claim.gd")
const Guidance := preload("res://campaign/guidance.gd")
const Evidence := preload("res://campaign/evidence.gd")
const Relief := preload("res://campaign/relief.gd")
const OpenLines := preload("res://campaign/open_lines.gd")
const CASES := "res://campaign/cases.json"
const VOICES := "res://campaign/lines.json"
const CALLBACKS := "res://campaign/callbacks.json"
const CHECKINS := "res://campaign/checkins.json"
const DUB_PARTS := ["line1","desk1","line2","desk2","line3","desk3"]
const TRANSITIONS := [0.0, 2430.0, 4620.0, 7140.0, 9660.0, 11760.0]
const TITLES := ["THE WRONG TIME", "THE WATER RISES", "DEAD AIR",
    "THE OTHER DISPATCHER", "NINE MINUTES", "THE LAST CALL"]
const HANDOVER := ["handover", "c2_transfer", "c3_transfer",
    "c4_transfer", "c5_transfer", "c6_transfer"]
const MIDNIGHT := 780.0
const LAST_CREST := 12315.0 # 03:12:15
const BUS_UNLOAD := 2520.0 # 00:29
const BOARDING := 45.0
const CLIMB := 20.0 # Mari, from the receiver to the shoulder of the road.
const DRIVE_BY := 12.0
const SELF_REPORT_GAP := 8.0
const KNOCK_CLEARANCE := 3.0 # Leaves room for the 2.56 s recording of the three knocks.
const FINISH := 13500.0 # 03:32
const ROSTER := ["4820","6550","4419","4170","5036","0037","1406"]
const GREETINGS := {
    "5036":"Repeat Lyle’s greeting", "6550":"Repeat Ira’s greeting",
    "3103":"Repeat Lenora’s greeting", "0009":"Repeat the exchange greeting",
    "2174":"Repeat Cal’s greeting", "4170":"Repeat the Grange greeting",
    "4419":"Repeat Bea’s greeting", "6211":"Repeat Ora’s greeting",
    "4820":"Repeat June’s greeting", "0188":"Repeat the answer on this line"
}
## In the place of a greeting, for as long as she listens to the tone.
const BUSY := "busy"
const CONTACTS := {
    "2174":"BUS 7", "6211":"PINE REST", "3103":"MEDIC 3", "6550":"PACKING",
    "4419":"BEA / MARKET", "5036":"FITCH", "4170":"GRANGE", "0009":"EXCHANGE",
    "0188":"WEST LOT", "4820":"HYDRO"
}
const SOURCES := ["DAM", "SPUR", "GRANGE", "EAST", "DESK", "OLD"]
const OUTPUTS := ["SHERIFF", "FIRE", "TOWER", "MEDIC", "TAPE", "SHUNT"]
const GATES := ["HOLD", "NORTH", "MILL", "SOUTH"]
const FEEDS := ["SPUR", "DAM", "GRANGE", "TOWER"]
const BINDER := {
    "roster": "Night roster", "routes": "Field approaches", "gates": "Spillway selector",
    "pairs": "Line identification", "inquest": "Exhibit C", "relief": "Night relief test"
}
const UNITS := {"police": "Vega", "medic": "Medic 3", "fire": "Fire 2"}
const BASES := {"police": "Sheriff", "medic": "Hospital", "fire": "Fire 2"}
const EXTRA := {
    "campaign": true, "chapter": 1, "active": [], "results": {}, "orders": {},
    "people": {}, "flags": {}, "units": {}, "channel": "162.4",
    "feed": 1, "water": 2.1, "rain": 0.35, "patch": [0, 0, 0, 0, 0, 0],
    "patch_source": 0, "door_reply": "", "page": 0, "casualties": 0,
    "coat": Claim.INITIAL, "lamp": LampTest.INITIAL, "traffic": {},
    "panel": {"gate": 0, "head": 7.5, "trend": 0.0, "battery": false, "fault": false},
    "follow_open": false, "follow_key": "",
    "self_report_pending": false, "greeting": "",
    "incoming": {}, "messages": {}, "checkins": {}, "mail_open": false, "tapes_only": false,
    "original_board": "", "room_cost": false, "away": ""
}

var chapter := 1
var chapter_title := "THE WRONG TIME"
var book: Dictionary = {}
var _schedule := []
var _at := {}
var _due := {}
var _callbacks := {}
var _checkins := {}
var _mail_ends := {}
var _leads := {}

func _init() -> void:
    super()
    state.merge(EXTRA.duplicate(true))
    _clips.merge(JSON.parse_string(FileAccess.get_file_as_string(VOICES)))
    for definition in JSON.parse_string(FileAccess.get_file_as_string(CASES)):
        var t: float = definition.at
        book[definition.id] = definition
        for cue in definition.get("lead",{}).get("after",[]):
            _leads[cue] = definition.id
        _at[t] = definition.id
        _due[t + LEAD] = definition.id
    for event in JSON.parse_string(FileAccess.get_file_as_string(CALLBACKS)):
        _callbacks[float(event.at)] = event
    for prompt in JSON.parse_string(FileAccess.get_file_as_string(CHECKINS)):
        _checkins[prompt.id] = prompt
    for prompt in _callbacks.values() + _checkins.values():
        for take in prompt.variants:
            var last: int = _clips.get(take.scene,[]).size() - 1
            _mail_ends["%s_%d" % [take.scene,last]] = prompt.id
    _schedule = _at.keys() + _due.keys() + TRANSITIONS.slice(1) + [FINISH]
    _schedule.append(_deadline("self")+SELF_REPORT_GAP)
    for event in _callbacks:
        _schedule.append(event)
    _schedule.sort()
    _refresh()

func restore(data: Dictionary) -> void:
    if not data.get("state") is Dictionary:
        return
    # The base class clamps time at the end of its own shorter shift.
    var data_copy := data.duplicate(true)
    var fields := EXTRA.duplicate(true)
    fields.merge(data_copy.state, true)
    data_copy.state = fields
    if not data_copy.get("history") is Array:
        return
    state = DEFAULTS.duplicate(true)
    state.merge(fields, true)
    time = clampf(float(data_copy.time), 0.0, FINISH)
    history = data_copy.history
    if "self" in state.results:
        # Older saves could have sounded the contact after the door was
        # decided. Keep the sound in the past, without starting a visitor.
        var at: Variant = state.seen.get("knocked")
        if (at is int or at is float) and at >= _deadline("self"):
            state.seen.late_knock = at
            state.seen.erase("knocked")
            state.seen.erase("whisper_pending")
        _retire_fallback()
    # Preserve superseded takes from saves made before the cup and relief
    # variations. A finished case always keeps the recording it stamped.
    if "self" in state.active and state.records.get("self")!=_future("self"):
        _reevaluate(true)
    if "last" in state.active and state.records.get("last")!=_future("last"):
        _reevaluate()
    if state.chapter == 1 and not data.state.has("rings"):
        RingBack.plan(self)
    if not (state.away is String and OpenLines.CALLS.has(state.away)):
        state.away = ""
    Tally.recall(self,data.state)
    _refresh()

func _deadline(id: String) -> float:
    return float(book[id].at) + LEAD if book.has(id) else super._deadline(id)

func _label(id: String) -> String:
    return str(book[id].label) if book.has(id) else super._label(id)

func _transition(which: int) -> void:
    state.chapter = which
    state.page = 0
    state.mail_open = false
    state.tapes_only = false
    state.follow_open = false
    state.follow_key = ""
    state.skip = false
    if which == 2:
        state.flags = {
            "code": _flag("code"), "dub_matched": false,
            "bus_saved": state.bus_result == "saved",
            "medic_saved": state.medic_result == "saved",
            "tess_alive": state.relay_result == "saved",
            "tower_live": state.power and not state.rolled_over,
            "clinic": state.medic_route == "clinic"
        }
        state.room_cost = state.flags.clinic
        state.casualties = (0 if state.flags.bus_saved else 10) + int(not state.flags.medic_saved) + int(not state.flags.tess_alive)
        state.original_board = "0009" if state.rolled_over else "Bellwether"
        for unit in UNITS:
            state.units[unit] = {"until": 0.0, "place": BASES[unit], "case": ""}
        if state.intercept_eta > 0.0:
            _assign("police", "bus", 2660.0)
        if state.medic_route == "catwalk":
            _assign("fire", "medic", 2580.0)
        if state.relay_unit != "":
            _assign(state.relay_unit, "relay", maxf(2650.0,state.relay_eta+220.0))
        _assign("medic", "medic", 2670.0)
    _log("CH. %d   /   %s" % [which, TITLES[which - 1]])
    _refresh()
    chapter_changed.emit(chapter, chapter_title)
    _play_handover(which)
    checkpoint.emit()

func _handover_scenes(which: int) -> Array:
    # Kit's opening belongs to the physical tape. Every field transfer
    # starts on its own immutable clock edge, after the exchange stamps.
    if which<2 or which>chapter:
        return []
    var scenes := [HANDOVER[which-1]]
    if which==2 and state.relay_result=="lost":
        scenes.append("c2_transfer_loss")
    return scenes

func _play_handover(which: int) -> void:
    for scene in _handover_scenes(which):
        _clip(scene)

func checkpoint_briefing() -> Array:
    # Build only the incoming speech. Re-entering _transition would stamp
    # a second handover and reset dispatch orders and assignments.
    if chapter<2 or time!=TRANSITIONS[chapter-1]:
        return []
    var scenes := _handover_scenes(chapter)
    if state.voice!=scenes.back():
        return []
    var rows := []
    for scene in scenes:
        for index in _clips[scene].size():
            var clip: Dictionary = _clips[scene][index]
            rows.append({"id":"%s_%d" % [scene,index], "speaker":clip.speaker, "text":clip.text})
    return rows

func _assign(unit: String, id: String, until: float) -> void:
    state.units[unit] = {"until": until, "place": _label(id), "case": id}

func _medic_hold() -> bool:
    # After Ansel's loss, Lenora asks for a minute. The callback is when
    # she puts herself back in service, even if it goes to voicemail.
    return state.results.get("party") == "lost" and not state.messages.has("c3_shoes")

func _free(unit: String) -> bool:
    if unit == "medic" and _medic_hold():
        return false
    return time >= float(state.units[unit].until)

func _field_location(unit: String) -> String:
    if unit == "medic" and _medic_hold():
        return "West Bench"
    if _free(unit):
        return BASES[unit]
    var duty: Dictionary = state.units[unit]
    if duty.case == "recall":
        return "To " + str(duty.place)
    var job: Dictionary = state.orders.get(duty.case, {})
    var arrival: float = state.relay_eta if duty.case == "relay" else job.get("eta",0.0)
    return ("To " if arrival > time else "") + str(duty.place)

func _flag(key: String) -> bool:
    return bool(state.flags.get(key, false))

func _predicted(key: String) -> bool:
    # In the overlap, the newer tape hears what will happen if the present
    # wiring and selector are left untouched. Physical flags wait for the stamp.
    if key=="ridge_wet" and "release" in state.active:
        return state.panel.gate==1 or not _solved("release")
    if key=="camp_wet" and "release" in state.active:
        return state.panel.gate==3 or not _solved("release")
    if key=="old_carrier" and "warning" in state.active:
        return state.patch[5]==3
    return _flag(key)

func _test(term: String, id: String) -> bool:
    var negate := term.begins_with("!")
    var rule := term.trim_prefix("!").split(":")
    var found := false
    match rule[0]:
        "flag":
            found = _predicted(rule[1])
        "seen":
            found = _seen(rule[1])
        "case":
            # The authoring check permits only an earlier forecast here.
            if state.results.has(rule[1]):
                found = state.results[rule[1]] == "saved"
            elif rule[1] in state.active:
                found = _solved(rule[1])
        "gate":
            found = state.panel.gate == int(rule[1])
        "patch":
            found = state.patch[int(rule[1])-1] == int(rule[2])
        "power":
            found = state.power
        "door":
            found = state.door_reply == rule[1]
        "order":
            var order: Dictionary = state.orders.get(id, {})
            found = order.get("id") == rule[1] and order.get("eta", INF) <= _deadline(id)
        "trust":
            found = state.trust.get(rule[1],0) >= int(rule[2])
        "evidence":
            found = _evidence() >= int(rule[1])
        "losses":
            found = state.casualties <= int(rule[1])
        "ending":
            found = id=="last" and Relief.verdict(self)==rule[1]
        _:
            push_error("Unknown case condition: " + term)
    return not found if negate else found

func _all(terms: Array, id: String) -> bool:
    for term in terms:
        if not _test(term, id):
            return false
    return true

func _solved(id: String) -> bool:
    for path in book[id].rules:
        if _all(path, id):
            return true
    return false

func _future(id: String) -> String:
    var c: Dictionary = book[id]
    for variant in c.get("versions", []):
        if _all(variant.when, id):
            return variant.scene
    return c.safe if _solved(id) else c.danger

func _evidence() -> int:
    return int(_seen("archive")) + int(_flag("code")) + int(_flag("carbon_tape")) + int(_flag("names_saved")) + int(_flag("dispatch_proof"))

func _broadcast(id: String) -> void:
    state.skip = false
    state.page = 0
    state.mail_open = false
    state.tapes_only = false
    state.follow_open = false
    state.follow_key = ""
    state.active.append(id)
    if id == "tower":
        state.flags.dark_pair = state.rolled_over or not state.power
    if id == "warning":
        state.flags.final_dark = not _flag("desk_dry") or not state.power
    if id == "self":
        effect.emit("silence")
    state.records[id] = _future(id)
    state.originals[id] = [state.records[id]]
    _log("RED   /   %s   /   stamped %s" % [_label(id), _clock(_deadline(id), true)])
    _refresh()
    checkpoint.emit()

func _return_call(event: Dictionary) -> void:
    # An older shift may have filed the same call a minute earlier.
    # Keep its actual take, timestamp and unread or partial status.
    if state.messages.has(event.id):
        return
    # Snapshot the actual take here. Later decisions never replace an
    # ordinary message with a different branch of the original conversation.
    for take in event.variants:
        if _all(take.when, ""):
            state.messages[event.id] = {
                "number": take.number, "scene": take.scene, "time": time, "heard": false
            }
            state.incoming = {"id":event.id, "number":take.number, "until":event.until}
            _log("Message   /   " + take.number)
            return

# Do not ask a caller about supper while they need an order. Only defer
# topics at the affected line. Operational evidence stays available, as
# do already-recorded answers and calls the player has started hearing.
func _line_busy(via: String, relevant: Array = []) -> bool:
    for id in state.active:
        if id in relevant or _solved(id):
            continue
        var incident: Dictionary = book[id]
        if via in incident.calls:
            return true
        for route in incident.choices:
            if route.via == via:
                return true
    return false

func _can_ask(q: Dictionary) -> bool:
    if q.id in state.checkins:
        return false
    if q.after != "opening" and not state.results.has(q.after):
        return false
    if q.via=="3103" and _medic_hold():
        return false
    return _all(q.needs,"") and not _line_busy(q.via,q.get("during",[]))

func _checkin_menu(via: String) -> Dictionary:
    var menu := {}
    for prompt in _checkins.values():
        if via==prompt.via and _can_ask(prompt):
            menu["personal:"+prompt.id] = prompt.label
    return menu

func _on_file(prompt: Dictionary) -> bool:
    # File early enough for a player to make their own calls. Let the
    # previous report settle before putting a reminder on the live display.
    return time>=prompt.get("file_at",prompt.suggest[0]) and _can_ask(prompt)

func _followups() -> Dictionary:
    # Standby can pass the whole of a suggested window. Keep its number
    # until the player actually reaches the person on their own equipment.
    var offered := []
    for prompt in _checkins.values():
        if _on_file(prompt):
            offered.append(prompt)
    offered.sort_custom(func(a,b): return a.suggest[0]>b.suggest[0])
    var menu := {}
    for q in offered:
        var mark := "* " if q.id==state.follow_key else ""
        menu["follow:"+q.id] = "%s%s  %s  /  %s" % [mark,q.via,q.bond,q.topic]
    return menu

func _mark_followup(code: String) -> void:
    if not state.follow_open or not _followups().has(code):
        return
    var key := code.trim_prefix("follow:")
    state.follow_open = false
    if key==state.follow_key:
        state.follow_key = ""
        alert.emit("Reminder cleared. The number stays on file.")
        return
    var q: Dictionary = _checkins[key]
    state.follow_key = key
    var action := "Tune" if "." in q.via else "Dial"
    var note := "%s %s   /   %s   /   %s" % [action,q.via,q.bond,q.topic]
    if _mark(code):
        _log(note)
    alert.emit(note)

func _quiet_contact() -> Dictionary:
    if state.contact!="" or ringing!="" or not _ready_to_wait():
        return {}
    var requested: Dictionary = _checkins.get(state.follow_key,{})
    if not requested.is_empty() and _can_ask(requested):
        return requested
    for prompt in _checkins.values():
        if time >= prompt.suggest[0] and time < prompt.suggest[1] and _can_ask(prompt):
            return prompt
    return {}

func _ask_personal(code: String) -> void:
    # Preserve the actual answer even if the two later become close.
    var via: String = state.contact if state.contact != "" else state.channel
    if not _checkin_menu(via).has(code):
        return
    var key := code.trim_prefix("personal:")
    var prompt: Dictionary = _checkins[key]
    for take in prompt.variants:
        if _all(take.when,""):
            if key==state.follow_key:
                state.follow_key = ""
            state.checkins[key] = {"number":via, "scene":take.scene, "time":time, "heard":true, "partial":true}
            _log("Personal   /   %s   /   %s" % [prompt.bond,via])
            _clip(take.scene)
            return

func _cassette(part: String) -> void:
    # The deck handles alignment. It can only authenticate the time after
    # the earlier testimony has been committed or erased on the county copy.
    if not state.results.has("carbon"):
        return
    if part in DUB_PARTS:
        _clip("c3_dub_"+part)
    elif part == "matched" and not _flag("dub_matched"):
        state.flags.dub_matched = true
        _choice("dub:matched","Fir Bend   /   00:46. Ask Lyle about the bus on 5036.")
        alert.emit("00:46 • Ask Lyle about the bus on 5036.")

func _message(key: String) -> void:
    if state.checkins.has(key):
        _clip(state.checkins[key].scene)
        return
    if not state.messages.has(key):
        return
    var message: Dictionary = state.messages[key]
    if not message.heard:
        # Picking up releases the circuit. Only finishing the take clears
        # its reminder. A later interrupted replay never resets that state.
        message.heard = true
        if key in _mail_ends.values():
            message.partial = true
        if key == "c2_baby" and _flag("camp_clear") and time < _deadline("gravel"):
            state.flags.word_requested = true
    if state.incoming.get("id") == key:
        state.incoming = {}
    _clip(message.scene)

func _heard_message(clip: String) -> void:
    var key: String = _mail_ends[clip]
    var row: Dictionary = state.messages.get(key,state.checkins.get(key,{}))
    if row.get("scene","") != clip.left(clip.rfind("_")):
        return
    # The earlier edition filed the breakfast line by itself. Replaying
    # that message now can still deliver the offer on its second line.
    if clip=="c4_check_lenora_0_1" and _can_send_van() and _mark("dean_offer"):
        state.flags.pike_van = true
        _log("Lenora   /   3103. Dean can drive. Ansel’s van has a chair lift.")
    elif not row.get("partial",false):
        return
    row.erase("partial")
    if key=="c2_baby" and _delivery_available() and _mark("word_requested"):
        _log("Bea   /   tell Sol the baby is safe." if _seen("arrived:gravel") else
            "Bea   /   tell Ira to keep Sol by the phone.")
    _refresh()

func _reevaluate(quiet:=false) -> void:
    _update_camp_approach()
    var notices := PackedStringArray()
    var restored := PackedStringArray()
    for id in state.active:
        var now := _future(id)
        if now == state.records[id]:
            continue
        state.records[id] = now
        if not now in state.originals[id]:
            state.originals[id].append(now)
        state.changed += 1
        state.page = 0
        var revised := is_revised(id)
        _log(_label(id) + ("   /   red tape revised" if revised else "   /   original tape back on line"))
        # Leave Ruth's readback and the visitor alone. If admitting the
        # visitor also puts Pat in danger, that separate warning still rings.
        # Nobody rings back tonight, and nothing sounds when a case comes
        # right. From here on a beep means that somebody still needs her.
        if id!="self" and not _solved(id):
            if revised: notices.append(_label(id))
            else: restored.append(_label(id))
    if not quiet and not (notices.is_empty() and restored.is_empty()):
        var updates := PackedStringArray()
        if not notices.is_empty(): updates.append("Tape revised   /   " + ", ".join(notices))
        if not restored.is_empty(): updates.append("Original tape   /   " + ", ".join(restored))
        alert.emit(" • ".join(updates))
        effect.emit("beep")

func _retire_fallback() -> void:
    # No unfinished pickup can summon a visitor after the stamp. A sentence
    # already playing can still finish and set its own three-second timer.
    if not _seen("knocked") and not _seen("heard_self"):
        state.knock_eta = -1.0

func _resolve(id: String) -> void:
    var c: Dictionary = book[id]
    var saved := _solved(id)
    state.active.erase(id)
    state.results[id] = "saved" if saved else "lost"
    state.flags[c.flag] = saved
    if c.victim != "":
        state.people[c.victim] = state.results[id]
    if not saved:
        state.casualties += int(c.count)
    if id == "release":
        state.flags.ridge_wet = state.panel.gate == 1 or not saved
        state.flags.mill_wet = state.panel.gate == 2 or not saved
        state.flags.camp_wet = state.panel.gate == 3 or not saved
        if state.flags.ridge_wet:
            _recall_engine()
        var side: String = "All three channels" if not saved else GATES[state.panel.gate]
        _log("%s   /   water over the service road" % side)
    if id == "grange":
        state.flags.grange_burned = not saved
    if id in ["wren","ident"]:
        state.flags.wren_found = saved
        state.people["Wren Snow"] = "saved" if saved else "unconfirmed"
    if id == "self":
        _retire_fallback()
        if state.door_reply == "":
            state.door_reply = "silent"
            Claim.deliver(self)
    if id == "warning":
        state.flags.old_carrier = state.patch[5] == 3
    if c.has("bond"):
        state.trust[c.bond] = state.trust.get(c.bond, 0) + (1 if saved else -1)
    # File only what this desk could verify on the stamped second.
    var note: String = c.won if saved else c.lost
    for row in c.get("ledger",[]):
        if _all(row.when,id):
            note = row.entry
            break
    _log(note)
    var outcome: String = c.get("report" if saved else "loss", "")
    if id=="self" and not _waiting:
        # Stamp the result immediately. Give the optional acoustic return
        # clear air at +540. The report remains accessible on tape throughout.
        state.voice_log[id] = outcome
        state.self_report_pending = true
        state.skip = false
    elif outcome != "":
        if id=="self":
            state.flags.self_standby = true
        _report(id,outcome)
    Tally.stamp(self,id)
    _reevaluate()

func tick(delta: float) -> void:
    if delta <= 0.0 or ending != "":
        return
    var at_boundary := time == float(_second)
    var target := minf(time + delta, FINISH)
    if state.chapter == 1:
        super.tick(minf(target, TRANSITIONS[1]) - time)
        if time < TRANSITIONS[1]:
            return
        _transition(2)
    while time < target and ending == "":
        var next := target
        for moment in _schedule:
            if time < moment and moment < next:
                next = moment
                break
        if time < state.relay_eta and state.relay_eta < next:
            next = state.relay_eta
        if time < state.knock_eta and state.knock_eta < next:
            next = state.knock_eta
        for order in state.orders.values():
            if order.eta > time and order.eta < next:
                next = order.eta
        # Cal stops to load the road crew. The return uses the same route.
        var pickup: Dictionary = state.orders.get("rescue",{})
        if pickup.get("id")=="bus":
            for stop in [pickup.eta + BOARDING, _bus_return(pickup)]:
                if time < stop and stop < next:
                    next = stop
        for bell in Tally.moments(state.knells):
            if time < bell and bell < next:
                next = bell
        # A unit can clear a scene at a fraction of a second. Its status
        # display must agree with the command validation and with a reload.
        for duty in state.units.values():
            if time < duty.until and duty.until <= next:
                _second = -1
                break
        time = next
        _advance_schedule()
    # Departures exactly on a cutoff count. Retire the old objective
    # on the first frame after the cutoff, even inside the same second.
    if int(time) != _second or at_boundary:
        _refresh()
    elif time >= BUS_UNLOAD - DRIVE_BY:
        # Lamps and instruments use one-second updates. A rolling vehicle
        # needs a continuous position even within a single clock second.
        _traffic()

func _advance_schedule() -> void:
    _exchange_arrival()
    for id in state.active:
        var order: Dictionary = state.orders.get(id, {})
        if order.get("eta", -1) == time and _mark("arrived:" + id):
            _log(_label(id) + "   /   response arrived")
            _second = -1
    var pickup: Dictionary = state.orders.get("rescue",{})
    if pickup.get("id")=="bus":
        if time==pickup.eta+BOARDING:
            _log("Bus 7   /   three county workers aboard")
            _second = -1
        elif time==_bus_return(pickup):
            _log("Bus 7   /   back at the Grange")
            _second = -1
    if time == state.knock_eta:
        if time < _deadline("self") and _mark("knocked"):
            state.seen.erase("whisper_pending")
            effect.emit("knock")
            _log("CONTACT   /   FRONT DOOR")
            _second = -1
        elif time >= _deadline("self") and _seen("heard_self") and not _seen("knocked") and _mark("late_knock"):
            # Sound only. Do not re-open the decision or populate the hall.
            effect.emit("knock")
    if _due.has(time):
        _resolve(_due[time])
    if state.self_report_pending and time==_deadline("self")+SELF_REPORT_GAP:
        state.self_report_pending = false
        # A late pickup may have let the knock spill past the stamp. The
        # dispatcher can still retrieve the report on the CRT in this case.
        if time-state.knock_eta>=KNOCK_CLEARANCE and not _waiting and state.contact=="" and _incoming_line()=="":
            _clip(state.voice_log.self)
    if time == FINISH:
        _finish()
        return
    if time in TRANSITIONS and time > TRANSITIONS[1]:
        _transition(TRANSITIONS.find(time) + 1)
    if _at.has(time):
        _broadcast(_at[time])
    if _callbacks.has(time):
        _return_call(_callbacks[time])
    Tally.at_time(self)

func _next_incident() -> float:
    # The calls that come back belong to the first hours.
    return super._next_incident() if state.chapter == 1 else minf(_next_report(),Tally.next(self))

func _next_report() -> float:
    if state.chapter == 1:
        return minf(super._next_report(), TRANSITIONS[1])
    if "warning" in state.active and "last" in state.active:
        return _deadline("warning")
    if _grange_recording():
        return _deadline("ident")
    for instant in _schedule:
        if instant <= time:
            continue
        if instant in TRANSITIONS or _at.has(instant) or _due.has(instant):
            return instant
        if _callbacks.has(instant):
            var event: Dictionary = _callbacks[instant]
            if event.has("urgent") and _all(event.urgent,"") and _ready_to_wait():
                return instant
    return FINISH

func _mentions() -> Array:
    # The task line mentions a few things that nobody rings about. They come
    # and go by the clock.
    var hours: Array = []
    for prompt in _checkins.values():
        if _can_ask(prompt):
            hours.append_array(prompt.suggest)
    if state.get("coat",{}).get("stage","")=="blank":
        hours.append_array(Claim.FIRST+Claim.LATER)
    if state.lamp.stage=="ready":
        hours.append_array(LampTest.MENTIONED)
    if _delivery_available():
        hours.append_array([_word_asked()+120.0, book.gravel.at-210.0])
    return hours

func _word_asked() -> float:
    return state.seen.get("word_requested",state.messages.c2_baby.time)

func _soonest(moments: Array, next: float) -> float:
    for moment in moments:
        if moment > time and moment < next:
            next = moment
    return next

func next_moment() -> float:
    if state.chapter == 1:
        return _soonest(_mentions(), minf(super.next_moment(), TRANSITIONS[1]))
    var next := FINISH
    for moment in _schedule:
        if moment > time:
            next = moment
            break
    var arrivals: Array = [state.relay_eta, state.knock_eta, Tally.next(self), Tally.filed(self)]
    for order in state.orders.values():
        arrivals.append(order.eta)
    var pickup: Dictionary = state.orders.get("rescue",{})
    if pickup.get("id")=="bus":
        arrivals.append_array([pickup.eta + BOARDING, _bus_return(pickup)])
    # Mari climbs out of the west booth in front of the window, in the last
    # seconds before she is on the shoulder or right after the stamp. She
    # takes her own time over it.
    var way_out: Dictionary = state.orders.get("booth",{})
    var climb := INF
    if way_out.get("id")=="sleeve":
        climb = way_out.eta-CLIMB
    elif way_out.get("id")=="cut":
        climb = _deadline("booth")
    if climb <= time and time < climb+CLIMB and state.results.get("booth")!="lost":
        return time
    arrivals.append(climb)
    return _soonest(arrivals+_mentions(), next)

## Whoever has laid the receiver down to do what the desk said, or the other
## line at the Grange. In the first chapter it is Cal.
func open_line() -> String:
    if state.away == "":
        return super.open_line()
    if OpenLines.CALLS[state.away].number != state.contact or came_back(state.away) != "":
        return ""
    return state.away

func far_end(id: String) -> Dictionary:
    return OpenLines.CALLS.get(id,super.far_end(id))

func back_at(id: String) -> float:
    if not OpenLines.CALLS.has(id):
        return super.back_at(id)
    var order: Dictionary = state.orders.get(id.get_slice(":",0),{})
    return order.eta if order.get("id") == id.get_slice(":",1) else INF

## Maris keeps the other line up until the hour is over, and no longer.
func left_open() -> String:
    var id := super.left_open()
    return "" if id == "other" and chapter != 4 else id

## Nobody is in a room she has heard somebody run out of, until they are back.
func _off_hook(number: String) -> bool:
    return OpenLines.EMPTY.any(func(id):
        return OpenLines.CALLS[id].number == number and state.held.has(id) and came_back(id) == "")

func take_up(id: String) -> void:
    super.take_up(id)
    if OpenLines.CALLS.has(id):
        state.away = id

func next_for_listener() -> float:
    # Stamps, arrivals and messages only go on file while she holds a line.
    # The red bell and the change of the hour do not wait for her.
    if chapter == 1:
        return super.next_for_listener()
    for moment in _schedule:
        if moment > time and (_at.has(moment) or moment in TRANSITIONS):
            return moment
    return FINISH

func came_back(id: String) -> String:
    if not OpenLines.CALLS.has(id):
        return super.came_back(id)
    if id == "other":
        return ""
    var job := id.get_slice(":",0)
    if _seen("arrived:"+job):
        return "saved"
    # Too late, or the order was given to somebody else.
    if state.results.get(job) == "lost" or back_at(id) == INF:
        return "lost"
    return "saved" if time >= back_at(id) else ""

## Maris asks for it on the tape, or talks about it when she is asked. It is up
## until the hour is over.
func _other_line() -> bool:
    if chapter != 4 or state.results.get("ident") != "saved" or state.held.has("other"):
        return false
    return _seen("listened:ident:c4_ident_safe") or state.checkins.has("c4_check_maris")

func at_rest() -> bool:
    # A wait at the CRT may leave the recorder promised to a second call and
    # the siren to the last one. Here every call has to be covered, and the
    # last forecast is the dispatcher's own. It gets all of its nine minutes.
    return super.at_rest() and "last" not in state.active and state.active.all(_solved)

func _wait_label() -> String:
    if state.chapter == 1:
        return super._wait_label()
    var next := _next_report()
    if "last" in state.active:
        return Relief.wait_label(self)
    if _grange_recording():
        return "Leave GRANGE on tape • " + _clock(next,true)
    if _due.has(next):
        return "Wait for %s report • %s" % [_label(_due[next]),_clock(next,true)]
    return "Wait for the next incident"

func _ready_to_wait() -> bool:
    if state.get("chapter",1) == 1:
        return super._ready_to_wait()
    for id in state.active:
        if id == "last" and "warning" in state.active:
            continue
        if id=="register" and state.read.has(id) and _grange_recording():
            continue  # The recorder becomes free with 400 seconds left on the second call.
        if not _solved(id):
            return false
    return true

func _window_until() -> float:
    if state.chapter==1:
        return super._window_until()
    # After the exchange handover, require a working board, normal traffic,
    # and an observed rescue. Never trespass on a live lamp or booth puzzle.
    if state.chapter!=2 or state.lamp.stage!="idle" or 3 in state.patch:
        return -1.
    if not _flag("bus_saved") or _flag("train") or _flag("grange_waiting"):
        return -1.
    if time>=2750. and time<book.spur.at and _solved("grange"):
        return book.spur.at
    if time>=_deadline("grange")+30. and time<book.release.at and _flag("grange_safe") and _flag("spur_clear"):
        return book.release.at
    return -1.

func _head(t: float) -> float:
    var value := 7.74 + minf(t / 7200.0, 1.12)
    for crest in [3840.0, 9630.0, LAST_CREST]:
        var fraction := maxf(0.0, 1.0 - absf(t - crest) / 1150.0)
        value += 3.52 * fraction
    if state.panel.gate != 0:
        value -= 1.18 * clampf((t - state.panel.get("since", 0.0)) / 100.0, 0.0, 1.0)
    return clampf(value, 7.0, 12.0)

func _river(t: float) -> float:
    # The river and the reservoir staff measure different things. The valley
    # falls after the last crest, exposing the step heard on the last call.
    if t <= TRANSITIONS[1]:
        return 2.1 + t*0.0018
    if t <= LAST_CREST:
        return lerpf(6.474,7.86,inverse_lerp(TRANSITIONS[1],LAST_CREST,t))
    return lerpf(7.86,7.06,inverse_lerp(LAST_CREST,FINISH,t))

func _bus_return(order:Dictionary) -> float:
    return order.eta + BOARDING + (order.eta-order.at)

func _bus_position() -> String:
    if not _flag("bus_saved"):
        return "river"
    if time < BUS_UNLOAD:
        return "Ridge Cut"
    var pickup:Dictionary = state.orders.get("rescue",{})
    if pickup.get("id")=="bus":
        if time < pickup.eta:
            return "To packing"
        if time < pickup.eta+BOARDING:
            return "Packing road"
        if time < _bus_return(pickup):
            return "To Grange"
    var last:Dictionary = state.orders.get("roll",{})
    if last.get("id")=="bus":
        return "To highway" if time < last.eta else "Mountain Hwy"
    return "Mountain Hwy" if _flag("shelter_empty") else "Grange"

func _passage(site:String,arrival:float,departure:float) -> void:
    if time < arrival-DRIVE_BY or time > departure+DRIVE_BY:
        return
    if time < arrival:
        state.traffic[site] = (time-arrival)/DRIVE_BY
    elif time >= departure:
        # Distinguish departure on the exact dispatch frame from parking.
        state.traffic[site] = maxf(.000001,(time-departure)/DRIVE_BY)
    else:
        state.traffic[site] = 0.0

func _traffic() -> void:
    state.traffic.clear()
    if not _flag("bus_saved") or time < BUS_UNLOAD-DRIVE_BY:
        return
    var last:Dictionary = state.orders.get("roll",{})
    var leaves := _deadline("roll") if _flag("shelter_empty") else INF
    if last.get("id")=="bus":
        leaves = last.at
    var pickup:Dictionary = state.orders.get("rescue",{})
    if pickup.get("id")=="bus":
        _passage("grange",BUS_UNLOAD,pickup.at)
        _passage("spur",pickup.eta,pickup.eta+BOARDING)
        _passage("grange",_bus_return(pickup),leaves)
    else:
        _passage("grange",BUS_UNLOAD,leaves)

func _camera_bus(site:String) -> String:
    if not state.traffic.has(site):
        return ""
    var phase:float=state.traffic[site]
    if phase<0:
        return " Bus 7 arriving."
    return " Bus 7 leaving." if phase>0 else " Bus 7 outside."

func _children() -> String:
    # The nine were checked in hours before Cal went back out for the crew.
    if not _flag("bus_saved") or time < BUS_UNLOAD:
        return _bus_position()
    if not state.room_cost:
        return "Pine Rest"
    if _flag("grange_waiting"):
        return "Grange"
    return "Fairground"

func _mari() -> String:
    if _flag("booth_safe"):
        return "West Bench"
    var effort:Dictionary = state.orders.get("booth",{})
    if effort.get("id")=="sleeve" and time>=effort.eta:
        return "West shoulder"
    return "West lot"

func _sol_position() -> String:
    if _flag("word_delivered"):
        return "Packing office"
    if _seen("arrived:gravel"):
        return "Beyond the spur" if state.orders.get("gravel",{}).get("id")=="spur" else "Orchard steps"
    return "Packing shed"

func _instruments() -> void:
    var t := float(int(time))
    state.water = snappedf(_river(t), 0.01)
    state.rain = rain
    var head := _head(t)
    state.panel.head = snappedf(head, 0.01)
    state.panel.trend = snappedf(clampf((_head(t+15.0) - head)*4.0, -0.5, 0.5), 0.01)
    state.panel.battery = not state.power
    state.panel.fault = head >= 10.5
    var flags: Dictionary = state.flags
    if chapter == 1:
        flags.bus_saved = state.bus_result == "saved"
        flags.tower_live = state.power and not state.rolled_over
    LampTest.sync(self)
    flags.bus_at_grange = _bus_position()=="Grange"
    _traffic()
    var evacuation: Dictionary = state.orders.get("grange",{})
    var moved: bool = evacuation.get("id","") in ["yard","crew"] and evacuation.eta <= time
    flags.grange_waiting = not moved and not state.results.has("grange")
    # The recording can change minutes before the crew reaches the points.
    var response: Dictionary = state.orders.get("spur",{})
    var points: bool = response.get("id","") in ["drag","patrol"] and response.eta <= time
    var live: bool = "spur" in state.active
    flags.spur_clear = state.results.get("spur") == "saved" or (live and (state.patch[1] == 1 or points))
    flags.train = live and not flags.spur_clear
    var crest: bool = "release" in state.active or "slope" in state.active
    flags.spur_wet = _flag("mill_wet") or (crest and state.panel.gate == 2)
    flags.beacon_lower = state.power and not state.rolled_over
    # The relay shares the mains with this room until the tower case settles
    # its own supply. Keep the outcome in tower_live for Mena's callbacks.
    flags.beacon_upper = _flag("tower_live") and (state.power or state.results.has("tower"))
    if "tower" in state.active:
        flags.beacon_lower = not _flag("dark_pair")
        flags.beacon_upper = _solved("tower")
    elif "warning" in state.active:
        flags.beacon_lower = not _flag("final_dark")
        flags.beacon_upper = _solved("warning")
    elif state.results.has("warning"):
        flags.beacon_upper = _flag("warning_sent")

func camera_caption(feed: int) -> String:
    match feed:
        1:
            var wet := " Road flooded." if _flag("spur_wet") else ""
            var bus := _camera_bus("spur")
            if _flag("train"):
                return "Freight approaching. A truck is on the crossing." + wet
            if _flag("spur_clear"):
                var road := "Green signal. Cars stopped." if bus else "Green signal. Cars stopped before the crossing."
                return road + wet + bus
            return ("Cars across the low road." if time >= 3410 else "The packing spur is still.") + wet + bus
        2:
            return "Head %.2f m • %s • %s" % [state.panel.head, GATES[state.panel.gate],
                "spill" if state.panel.head >= 11.2 else ("caution" if state.panel.fault else "below warning")]
        3:
            var description := "Smoke at the upper window." if _flag("grange_burned") else "The hall windows are intact."
            if _flag("grange_waiting"):
                description += " Two figures downstairs."
            elif _flag("grange_burned"):
                description += " Empty chair downstairs."
            return description + _camera_bus("grange")
        4:
            return "Upper TX lamp %s • Lower AUX lamp %s" % [
                "lit" if _flag("beacon_upper") else "dark", "lit" if _flag("beacon_lower") else "dark"]
    return ""

func _refresh() -> void:
    if not state.has("campaign"):
        super._refresh()
        return
    chapter = state.chapter
    chapter_title = TITLES[chapter - 1]
    if chapter == 1:
        super._refresh()
        _instruments()
        return
    _second = int(time)
    power = state.power
    ending = state.ending
    ending_id = state.ending_id
    horror = 5 if _seen("knocked") else (4 if state.records.has("self") else 3)
    rain = clampf(0.79 + 0.17 * cos((_second - 2430.0) * 0.0023) + 0.09 * sin(_second * 0.0037), 0.43, 1.0)
    _instruments()
    _refresh_line()
    objective = _objective()
    screen = _screen()
    town = _town()

func _town() -> Dictionary:
    if state.get("chapter", 1) == 1:
        return super._town()
    var cal := _bus_position()
    var routes := {"Quarry":"closed", "Cider":"collapsed", "Ridge":"open", "catwalk":"foot only"}
    var crest: bool = "release" in state.active or "slope" in state.active
    if _flag("ridge_wet") or (crest and state.panel.gate == 1):
        routes.Ridge = "flooded"
    elif time < BUS_UNLOAD and _flag("bus_saved"):
        routes.Ridge = "blocked"
    var track_blocked: bool = _flag("train") or state.results.get("spur") == "lost"
    routes["Spur"] = "closed" if track_blocked else "open"
    if _flag("spur_wet"):
        routes.Spur = "flooded"
    routes["Ford"] = "flooded"
    routes["Fir Bend"] = "flooded" if _flag("camp_wet") or (crest and state.panel.gate == 3) else "open"
    var future := {}
    for id in state.active:
        future[id] = {"deadline": _deadline(id), "scene": state.records[id]}
    var avail := {}
    for unit in UNITS:
        avail[unit] = _free(unit)
    var casualties: Dictionary = state.people.duplicate()
    casualties.merge({"bus":state.bus_result, "Cal":state.bus_result, "children":state.bus_result,
        "Amos":state.medic_result, "Tess":state.relay_result})
    var wren := "Pine Rest" if _flag("wren_found") else "missing"
    if _flag("child_home"):
        wren = "Mountain Hwy" if _flag("shelter_empty") else "Grange"
    return {
        "weather": rain, "flood_m": state.water, "bridge_integrity": 0.0,
        "power": power, "tower": _flag("beacon_upper"), "local_line": true,
        "dispatch_board": "0009" if _flag("old_carrier") else state.original_board,
        "clinic": "Pine Rest", "motel_rooms_requisitioned": state.room_cost, "roads": routes,
        "vehicles": {"Bus 7": cal, "Medic 3":_field_location("medic"), "Sheriff":_field_location("police"), "Fire 2":_field_location("fire")},
        "responders": {"Vega":_field_location("police"), "Lenora":_field_location("medic"), "Fire 2":_field_location("fire")},
        "available":avail,
        "civilians": {"children":_children(),"Cal":cal,"Amos":"Pine Rest","Tess":"Fire 2" if _flag("tess_alive") else "Exchange",
            "Wren":wren, "Bea":"East Ridge", "June":"Dam", "Nita":"East Ridge" if _flag("camp_clear") else "Fir Bend",
            "Sol":_sol_position(),
            "Mari":_mari(),
            "Cecil":"Grange" if _flag("grange_waiting") or _flag("grange_burned") else "Fairground"},
        "survival":casualties, "timeline":future, "decisions":state.choices.duplicate(true), "trust":state.trust.duplicate()
    }

func _incoming_line() -> String:
    if state.get("chapter", 1) == 1:
        incoming_number = "6211"
        return super._incoming_line()
    if ending != "":
        return ""
    incoming_number = ""
    for id in state.active:
        if not state.read.has(id):
            pending_red = id
            return "waiting" if state.contact == "red" else "red"
    if not state.incoming.is_empty() and time < state.incoming.until and _ready_to_wait():
        incoming_number = state.incoming.number
        return "beige" if state.contact == "" else ""
    return _one_ring() if state.contact in ["", "red"] else ""

func _line_taken() -> bool:
    if state.chapter == 1:
        return super._line_taken()
    var waiting: bool = not state.incoming.is_empty() and time < state.incoming.until
    return waiting or state.active.any(func(id): return not state.read.has(id))

func _last_call() -> float:
    return book.last.at

func _spoken_for() -> Array:
    if state.chapter == 1:
        return super._spoken_for() + [[TRANSITIONS[1],TRANSITIONS[1]+Tally.AFTER]]
    var taken := [[pair_repeats,pair_repeats+Tally.PAIR], [_last_call(),INF],
        [book.self.at,_deadline("self")+SELF_REPORT_GAP+Tally.AFTER]]
    for moment in _schedule:
        if _callbacks.has(moment):
            taken.append([moment,_callbacks[moment].until+Tally.LULL])
        else:
            taken.append([moment,moment+Tally.AFTER])
    for id in state.active:
        if not _solved(id):
            taken.append([_deadline(id)-Tally.LAST,_deadline(id)])
    return taken

func _outcomes() -> Dictionary:
    return super._outcomes().merged(state.get("results",{}))

func _person(id: String) -> Dictionary:
    if not book.has(id):
        return super._person(id)
    var c: Dictionary = book[id]
    if c.victim == "":
        return {}
    return {"who":Tally.called(c.victim,int(c.count)), "number":c.get("line",""), "missing":int(c.count) == 0}

func _unanswered(id: String, number: String, at: float) -> void:
    super._unanswered(id,number,at)
    state.messages["open:"+id] = {"number":number, "scene":"line_dead", "time":at, "heard":false}

func _objective() -> String:
    if state.get("chapter", 1) == 1:
        var primary := super._objective()
        if state.has("coat") and primary.begins_with("On watch") and primary!=CABINET:
            var errand := Claim.hint(self)
            if errand != "":
                return errand
        return primary
    if ending != "":
        return ""
    if ringing == "red":
        return "Answer the red telephone."
    if line_notice=="waiting":
        return "Another call is waiting. Hang up the red line."
    if "self" in state.active and state.door_reply == "":
        # Both lines are live for 175 seconds. Pat cannot wait for a
        # decision about the visitor, and the door never requires a look.
        if "lights" in state.active and not _solved("lights"):
            return Guidance.next_step(self,"lights")
        if not _seen("knocked"):
            return "Listen."
        var choice: String = "Decide who takes relief at the door." if _seen("double") else book.self.goal
        if time>=_deadline("self")-90.:
            choice += " Reply by "+_clock(_deadline("self"),true)+"."
        return choice
    if ringing == "beige" and knell == "":
        return "Answer the beige line or check the call log."
    if _grange_recording():
        var hold := "Keep GRANGE on tape through " + _clock(_deadline("ident"),true) + ". "
        if _solved("register"):
            return hold + "Lyle has signed the register."
        if _test("order:witness","register"):
            return hold + "Dial the first time in the register."
        if not _seen("lead:register") and not _seen("order:register:file"):
            if state.contact=="red":
                return hold + "EXHIBIT C • stamped " + _clock(_deadline("register"),true) + "."
            return hold + "Replay EXHIBIT C at the CRT or dial 5036."
        if _flag("carbon_tape"):
            return hold + "Lyle can witness the earlier tape."
        if _seen("order:register:file"):
            return hold + "Then the recorder is free for Exhibit C."
        if state.contact=="5036":
            return hold + "Ask about Exhibit C."
        return hold + "Ask Lyle on 5036 about the next recording."
    var missed := ""
    for id in state.active:
        if id == "last" and "warning" in state.active:
            return Relief.warning_hint(self)
        if not _solved(id):
            var warning := Guidance.closed(self,id)
            if warning == "":
                return Guidance.next_step(self,id)
            if missed == "":
                missed = warning
    if missed != "":
        return missed
    var errand := Claim.hint(self)
    if errand != "" and state.contact == "":
        return errand
    if "last" in state.active:
        return Relief.dispatch_hint(self)
    if "warning" in state.active:
        return Relief.warning_hint(self)
    var lamp_hint := LampTest.hint(self)
    if lamp_hint != "" and state.contact == "":
        return lamp_hint
    if _delivery_available() and not _unfinished_request():
        # Give the player time to follow up, then make room for the tower,
        # register and other contacts. The obligation stays in the log.
        if time < _word_asked() + 120.0:
            return "Bea asked you to get a message to Ira at the packing shed."
        if book.gravel.at - 210.0 <= time and time < book.gravel.at:
            return "Optional • Bea is waiting to hear from Sol. Ira has the shed phone."
    var prompt := _quiet_contact()
    if not prompt.is_empty() and (state.follow_key==prompt.id or not prompt.get("crt_only",false)):
        var keep := "Keep settings. " if not state.active.is_empty() else ""
        return "%sOptional • %s • %s" % [keep, prompt.via, prompt.label]
    if not state.active.is_empty():
        return _watch_note(state.active.back())
    if chapter == 2 and not _seen("roster"):
        return "Check the night roster in the field binder."
    if chapter >= 3 and not _seen("archive"):
        return "Read the old register in the records cabinet."
    if chapter >= 4 and not _flag("code"):
        return "Check the relief test and the first entry in the 1965 register."
    return "On watch. Sit still and the night passes." if passes else "On watch. Review the tapes or wait at the CRT."

func _watch_note(id: String) -> String:
    # A forecast can already be safe on pickup. Reserve the comparison cue
    # for tapes with two takes and show the difference between ETA and stamp.
    var stamp := _clock(_deadline(id),true)
    if id=="masons" and state.results.has("carbon") and _seen("archive") and not _flag("dub_matched"):
        return "Optional • Compare both sides of Exhibit C–2 on the county cassette."
    if id=="self":
        var lock := "Door unbolted" if state.door_reply=="open" else "Bolt set"
        return lock+" • dispatch tape stamped "+stamp+"."
    var job: Dictionary = state.orders.get(id,{})
    var name := _label(id)
    if job.has("eta") and job.eta>job.at:
        if time<job.eta:
            return "%s • response due %s. Hold settings through %s." % [name,_clock(job.eta,true),stamp]
        return "%s • response logged. Report due at %s." % [name,stamp]
    if not is_revised(id):
        return "%s • already covered. Hold settings through %s." % [name,stamp]
    if _seen("compare:"+id):
        return "%s • hold settings through %s or wait at the CRT." % [name,stamp]
    return "%s • report due %s. Settings count until then." % [name,stamp]

func _screen() -> String:
    if state.get("chapter", 1) == 1:
        return super._screen()
    var rows := PackedStringArray()
    rows.append("BELLWETHER    %s" % _clock(time, true))
    rows.append("CH %d   %s  %.2f m" % [chapter, GATES[state.panel.gate], state.panel.head])
    rows.append("TOWER %s    RIVER %.1f m" % ["ON " if _flag("beacon_upper") else "OFF", state.water])
    rows.append(_watch_strip())
    for id in state.active:
        var mark := "*" if is_revised(id) else " "
        var status := ""
        if Guidance.closed(self,id) != "":
            status = "  OPEN" if id=="self" else "  LATE"
        rows.append("%s%s  %s%s" % [mark, _clock(_deadline(id), true), _label(id),status])
    if state.active.is_empty():
        rows.append("ON WATCH")
    var copies := 0
    for versions in state.originals.values():
        copies += versions.size()-1
    rows.append("RED / %02d   COPIES / %02d" % [state.records.size(), copies])
    rows.append("BOARD %s / %s" % [state.original_board.left(4).to_upper(), "AC" if power else "BATTERY"])
    var prompt := _quiet_contact()
    if "last" in state.active and state.read.has("last") and rows.size()<9:
        rows.append(Relief.wiring(self))
        if rows.size()<9 and state.results.has("warning") and state.coat.stage in ["kept","sent"]:
            rows.append("CLAIM 582   COAT OR DRAWER")
    elif _grange_recording() and state.read.has("register") and rows.size()<9:
        rows.append("GRANGE > TAPE THRU " + _clock(_deadline("ident"),true))
    elif not Evidence.reading(self).is_empty() and rows.size()<9:
        rows.append(Evidence.reading(self))
    elif not prompt.is_empty() and rows.size() < 9:
        rows.append("CHECK ON  %s  /  %s" % [prompt.bond.to_upper(), prompt.via])
    return "\n".join(rows)

func _crt_options() -> Dictionary:
    if state.get("chapter", 1) == 1:
        return super._crt_options()
    if state.skip:
        var choice := "Wait for the report" if Guidance.all_closed(self) else "Wait anyway • leave work unresolved"
        return {"skip_cancel":"Return to desk log","skip_accept":choice}
    var menu := {}
    if state.follow_open:
        menu["mail_back"] = "Return to call records"
        menu.merge(_followups())
        return menu
    if state.mail_open:
        menu["mail_back"] = "Return to call records"
        var inbox: Dictionary = state.messages.merged(state.checkins)
        # The glass CRT has room for eight recordings and a return key.
        # Once the first tape slips below those rows, offer a shorter view.
        if inbox.size()+chapter-1 > 8:
            if state.tapes_only:
                menu["mail_all"] = "Show all messages"
                inbox.clear()
            else:
                menu["mail_tapes"] = "Field handovers only"
        # Reconstruct the county tapes from the duty log on every visit.
        # This keeps old saves usable and inbox counts exclusive to calls.
        for index in range(1,chapter):
            var who: String = _clips[HANDOVER[index]][0].speaker
            inbox["transfer:%d" % (index+1)] = {"time":TRANSITIONS[index],"speaker":who}
        var callbacks: Array = inbox.keys()
        callbacks.sort_custom(func(a,b): return inbox[a].time > inbox[b].time)
        for key in callbacks:
            var item: Dictionary = inbox[key]
            if key.begins_with("transfer:"):
                var heading := "%s  %s  /  HANDOVER" % [_clock(item.time,true),item.speaker.to_upper()]
                menu[key] = "%-31s TAPE" % heading
                continue
            var status := "PART" if item.get("partial",false) else ("PLAY" if item.heard else "NEW")
            var summary: String
            if key in _checkins:
                # The same person can tell two stories in one conversation.
                # A minute stamp and the actual topic distinguish both takes.
                var q: Dictionary = _checkins[key]
                summary = "%s %s %s  %s" % [_clock(item.time),item.number,q.bond.to_upper(),q.topic]
            else:
                var who: String = "No message." if key.begins_with("open:") else CONTACTS.get(item.number,"LOCAL")
                summary = "%s  %s  %s" % [_clock(item.time,true),item.number,who]
            menu["mail:" + key] = "%-31s %4s" % [summary,status]
        return menu
    if Relief.can_read_back(self):
        menu["ruth_readback"] = "Read a name back to Ruth at 03:32"
    if Evidence.can_compare(self):
        menu.merge(Evidence.SAMPLES)
    if "return" in state.active and (_seen("order:return:dress") or _seen("order:return:slicker")):
        menu["june_handover"] = ("00:27:30  /  Replay June’s wedding detail" if _seen("heard:c2_transfer_3") else
            "00:27:30  /  June Han’s handover")
    if _ready_to_wait():
        menu["advance"] = _wait_label()
    else:
        menu["skip_request"] = "Wait for the report…" if Guidance.all_closed(self) else "Wait without intervening…"
    if state.messages.is_empty() and state.checkins.is_empty():
        menu["mailbox"] = "Messages • field handovers"
    else:
        var unread := 0
        var partial := 0
        for item in state.messages.values() + state.checkins.values():
            unread += int(not item.heard)
            partial += int(item.get("partial",false))
        menu["mailbox"] = ("Messages & handovers • %d new" if state.checkins.is_empty() else "Messages & personal calls • %d new") % unread
        if partial:
            menu["mailbox"] = "Messages • %d new • %d partial" % [unread,partial]
    if ringing=="" and menu.has("advance"):
        var unasked := 0
        for prompt in _checkins.values():
            if _on_file(prompt):
                unasked += 1
        if unasked>0:
            menu["followups"] = "Mark a personal call • %d on file" % unasked
    if _flag("dub_matched"):
        menu["dub:desk3"] = "00:46  /  Six names on one slip"
    var ordered: Array = state.records.keys()
    ordered.reverse()
    var pages := ceili(ordered.size()/4.0)
    var page := clampi(int(state.page), 0, maxi(0,pages-1))
    if page:
        menu["page:0"] = "Return to newest calls"
    for id in ordered.slice(page * 4, page * 4 + 4):
        var caption := "%s  %s" % [_clock(_deadline(id), true), _label(id)]
        var takes: Array = state.originals[id]
        menu["replay:" + id] = caption + (" • REVISED" if is_revised(id) else " • PLAY")
        for i in takes.size():
            if takes[i] != state.records[id]:
                menu["earlier:%s:%d" % [id,i]] = caption + " / COPY %d" % [i+1]
        if state.voice_log.has(id):
            menu["debrief:" + id] = caption + " / REPORT"
        if id=="bus":
            _access_tape(menu)
    if page + 1 < pages:
        menu["page:%d" % [page+1]] = "Older calls • %d of %d" % [page+2,pages]
    if page > 1:
        menu["page:%d" % [page-1]] = "Newer calls"
    if _clips.has(HANDOVER[chapter-1]):
        menu["brief"] = "Replay handover • copy in Messages"
    return menu

func _delivery_available() -> bool:
    return _flag("word_requested") and not _word_received() and time < _deadline("gravel")

func _word_received() -> bool:
    return _flag("word_delivered") or _flag("word_relayed")

func _pass_word() -> void:
    if state.contact!="6550" or not _delivery_available():
        return
    state.trust.Bea = state.trust.get("Bea",0) + 1
    # Once the crew has reached high ground we can give them good news.
    # We cannot put Sol back in the office or change his earlier time slip.
    if _seen("arrived:gravel"):
        state.flags.word_relayed = true
        _choice("deliver:sol", "Ira told Sol the baby was safe.")
        _clip("c4_gravel_word")
        return
    state.flags.word_delivered = true
    _choice("deliver:sol", "Ira kept Sol upstairs by the phone.")
    _clip("c2_deliver")
    _reevaluate()

func _unfinished_request() -> bool:
    return state.messages.get("c2_baby",{}).get("partial",false)

func _yard_blocked(id: String, route: Dictionary) -> bool:
    # Ira can still answer questions about a flooded yard. A conversation
    # about the obstruction must not put a vehicle in motion.
    return id=="gravel" and route.id=="spur" and (not _flag("spur_clear") or _flag("mill_wet"))

func _travel(route: Dictionary) -> float:
    var duration: float = route.get("eta",0.0)
    if route.has("wet_penalty") and _predicted("camp_wet"):
        duration += route.wet_penalty
    return duration

func _can_send_van() -> bool:
    for route in book.roll.choices:
        if route.id=="pikes":
            return _flag("west_safe") and _flag("latch_held") and time<=_deadline("roll")-_travel(route)
    return false

func _required_lead(id: String, route: Dictionary) -> float:
    # Two directions for the same crew have one decision window. An
    # objection on the phone does not send a vehicle or invent an ETA.
    if route.has("depart_with"):
        for other in book[id].choices:
            if other.id==route.depart_with:
                return _travel(other)
    return _travel(route)

func _update_camp_approach() -> void:
    # Fir Bend is dispatched before the first crest commits. SOUTH or a
    # missed release slows the engine, even when the driver has left already.
    if "camp" not in state.active or not state.orders.has("camp"):
        return
    var job: Dictionary = state.orders.camp
    for route in book.camp.choices:
        if route.id != job.id or not route.has("wet_penalty"):
            continue
        var arrival: float = job.at + _travel(route)
        if arrival != job.eta:
            job.eta = arrival
            state.units[job.unit].until = arrival + route.busy
            _log("Fire 2   /   revised Fir Bend ETA " + _clock(arrival,true))
        return

func _recall_engine() -> void:
    # The crest commits at most 105 s after Fir Bend calls. The engine is
    # still west of the crossing. Allow the same time for the drive back.
    var job: Dictionary = state.orders.get("camp", {})
    if job.get("id") != "engine" or "camp" not in state.active:
        return
    state.orders.erase("camp")
    var back: float = time + (time - job.at)
    state.units.fire = {"until":back, "place":BASES.fire, "case":"recall"}
    _log("Ridge closed. Engine back at Fire 2 by " + _clock(back,true))

func _grange_recording() -> bool:
    # Standby can hold the tape only after a valid handoff.
    return "ident" in state.active and "register" in state.active and (
        _test("order:voices","ident") and _solved("ident"))

func _lyle_hears_grange() -> bool:
    # Lyle hears the actual recorder, not the outcome. His advice must
    # neither give away the right door nor cut off an unfinished test.
    if "ident" not in state.active or "register" not in state.active or not _test("patch:3:5","ident"):
        return false
    if _test("order:ear","ident"): return false
    return _seen("order:ident:test") or _test("order:voices","ident") or _test("order:yard","ident")

func _holding_siren() -> bool:
    # DAM → TOWER leaves both relief cords free. DESK or OLD in the
    # same socket has to stay there until the earlier call is stamped.
    return "warning" in state.active and "last" in state.active and _solved("warning") and (
        state.patch[4] == 3 or state.patch[5] == 3)

func _offers(via: String) -> Dictionary:
    var menu := {}
    var comparing := via=="4170" and Evidence.can_compare(self)
    if comparing:
        menu.merge(Evidence.SAMPLES)
    for id in state.active:
        var prior: Dictionary = state.orders.get(id, {})
        var choices: Array = book[id].choices
        if id=="ident" and comparing:
            # The two returns and both decisions fit together on a handset.
            choices = choices.filter(func(c):return c.id in ["voices","yard"]) + choices.filter(func(c):return c.id not in ["voices","yard"])
        for route in choices:
            if route.via != via or not _all(route.get("needs", []),id):
                continue
            var ask: bool = route.get("ask", false)
            # Before the crest stamps the closure, a driver on the east
            # bank can still replace an engine cut off to the west.
            var recall: bool = id == "camp" and _predicted("ridge_wet")
            if not ask and (prior.get("id") == route.id or (prior.has("unit") and not recall) or _solved(id)):
                continue
            var label: String = route.label
            if id=="ident" and route.id=="test" and _test("patch:3:5",id):
                label = "Ask Maris to tap on both lines"
            elif id=="register" and route.id=="file" and _lyle_hears_grange():
                label = "Ask about the recorder after " + _clock(_deadline("ident"),true)
            elif id=="last" and route.id in ["live","sacrifice"] and _holding_siren():
                # The desk may request instructions without waiting. Preserve
                # their order even if the caller's greeting is skipped.
                var stamp := _clock(_deadline("warning"),true)
                label = ("Ask about filing after " if route.id=="live" else "Ask about reversing after ") + stamp
            elif _yard_blocked(id,route):
                label = "Check the freight yard • crossing closed"
            elif route.has("unit") and not _free(route.unit):
                label = "%s • busy until %s" % [UNITS[route.unit],_clock(state.units[route.unit].until,true)]
            elif _required_lead(id,route) > 0:
                var latest: float = _deadline(id) - _required_lead(id,route)
                if time > latest:
                    label += " • too late"
                else:
                    label += " • by " + _clock(latest,true)
            menu["order:" + id + ":" + route.id] = label
    return menu

func _radio_options(channel: String) -> Dictionary:
    if state.get("chapter", 1) == 1:
        return super._radio_options(channel)
    var menu := _offers(channel)
    match channel:
        "155.7": menu["status:police"] = "Check patrol availability"
        "154.3": menu["status:fire"] = "Check Fire 2 availability"
        "162.4": menu["weather"] = "Valley weather bulletin"
        "150.9":
            menu["dead_air"] = "Play the exchange test"
            menu["operator"] = "Listen to the return circuit"
    menu.merge(_checkin_menu(channel))
    return menu

func _call_options() -> Dictionary:
    var menu := {}
    if state.get("chapter", 1) == 1:
        menu = super._call_options()
    elif state.greeting == BUSY:
        return menu
    else:
        menu = _offers(state.contact)
        if state.contact == "0009":
            menu["operator"] = "Listen to the return circuit"
            if _seen("dead_air"):
                menu["dead_air"] = "Replay the exchange test"
        if state.contact == "6550" and _delivery_available():
            menu["deliver:sol"] = "Pass on Bea’s message" if _unfinished_request() else "Tell Sol his family made it out"
        if state.contact == "5036" and chapter >= 3 and not _line_busy("5036",["carbon","register","copy","last"]):
            menu["question:lyle"] = "Ask about the outside crew in 1965"
        if state.contact=="2174" and not _line_busy(state.contact):
            _passenger_check(menu)
        if state.contact=="0188" and "booth" not in state.active and (state.greeting=="0188" or state.voice=="booth"):
            _booth_replay(menu)
        if state.contact=="4170" and _other_line():
            menu["other_line"] = "Stay on the other line"
        menu.merge(_checkin_menu(state.contact))
    if state.contact=="0188" and "booth" in state.active:
        return menu  # The pole splice belongs to Mari throughout the rescue.
    if state.contact in GREETINGS and state.get("greeting","")==_greeting_key(state.contact):
        if not _line_busy(state.contact) and (state.contact!="3103" or not _medic_hold()):
            menu["repeat_answer"] = GREETINGS[state.contact]
    return menu

func options(context: String) -> Dictionary:
    if ending != "":
        return {}
    match context:
        "ticket":
            return Claim.choices(self)
        "manual":
            return BINDER.duplicate()
        "camera":
            var cameras := {}
            for i in FEEDS.size():
                cameras["camera:%d" % [i+1]] = "Camera %d  /  %s" % [i+1,FEEDS[i]]
            return cameras
        "telemetry":
            var gates := {}
            if chapter >= 2:
                for i in GATES.size():
                    gates["telemetry:%d" % i] = "%02d  /  %s" % [i+1,GATES[i]]
            return gates
        "patch":
            var choices := {}
            if chapter < 2:
                return choices
            var src := int(state.patch_source)
            if src == 0:
                for i in SOURCES.size():
                    choices["source:%d" % [i+1]] = "%02d  /  %s" % [i+1,SOURCES[i]]
            else:
                choices["test:%d" % src] = "Test " + SOURCES[src-1]
                for i in OUTPUTS.size():
                    choices["patch:%d:%d" % [src,i+1]] = "%s → %s" % [SOURCES[src-1],OUTPUTS[i]]
                choices["unplug:%d" % src] = "Pull the lead"
                choices["source:0"] = "Select another source"
            return choices
        "door":
            if chapter == 1:
                return {}
            if not "self" in state.active or not _seen("knocked") or state.door_reply != "":
                return {}
            var door := _door_choices()
            if _flag("code") or _has_evidence():
                door["readback"] = "Ask for the first entry • 1965"
            return door
    return super.options(context)

func _greeting_key(number: String) -> String:
    # After the fire, Bea is no longer asking customers for small bills.
    # A call held over the stamp cannot replay the stale counter answer.
    return "4419:crate" if number=="4419" and state.results.has("sign") else number

func _greeting_scene(number: String) -> String:
    return "c3_masons_now_4419" if _greeting_key(number)=="4419:crate" else "c2_idle_"+number

func _dial(number: String) -> void:
    # The binder can be opened before hydro hands over field control.
    if chapter == 1 and number not in ROSTER:
        super._dial(number)
        return
    Tally.cut(self)
    state.contact = number
    if chapter == 1 and number == "4820":
        _clip("c2_before_4820")
        return
    if time < MIDNIGHT and number == "0037":
        _clip("c2_before_0037")
        return
    if number == "3103" and _medic_hold():
        state.voice = ""
        if _mark("medic_hold"):
            _log("West Bench   /   holding calls for Lenora")
        alert.emit("Medic 3 • calls held at Lenora’s request.")
        effect.emit("click")
        return
    if _off_hook(number):
        state.voice = ""
        state.greeting = BUSY
        alert.emit("%s • line busy." % number)
        effect.emit("click")
        return
    var lamp_answer: bool = number=="0188" and state.lamp.stage=="booth"
    if number == "0188":
        LampTest.dial(self)
        if "booth" in state.active and _solved("booth"):
            state.voice = ""
            return
    if number == "2174" and not _flag("bus_saved"):
        _clip("wrong")
        return
    if number == "4419" and "roll" in state.active and not _solved("roll") and not _flag("store_safe"):
        _clip("c3_masons_now_4419")
        alert.emit("East Ridge has no convoy after the fire.")
        return
    if number == "2174" and "rescue" in state.active and not _solved("rescue") and _flag("ridge_wet"):
        _clip("c2_idle_2174")
        alert.emit("Ridge closed. Bus 7 is on the east bank.")
        return
    if number == "0037":
        if not _flag("code"):
            state.flags.code = true
            _log("Board 2 test   /   00:37 verified")
        _clip("c2_idle_0037")
        _reevaluate()
        return
    if number == "1406":
        _clip("c2_wrong_time")
        return
    if number=="5036" and _lyle_hears_grange() and not _solved("register"):
        _clip("c4_live_grange")
        return
    if number=="5036" and _holding_siren():
        _clip("c6_live_hold")
        return
    for id in state.active:
        if book[id].calls.has(number) and not _solved(id):
            _clip(book[id].calls[number])
            return
    if number == "4419" and _word_received() and _mark("word_thanked"):
        _clip("c2_followup")
        return
    if number == "0188" and _flag("bus_saved") and _mark("heard_booth"):
        _clip("booth")
        return
    if number == "0009" and not _seen("dead_air"):
        _dead_air()
        return
    # Repeat an idle greeting on request. Every case-specific answer still
    # plays on connection. Line noise continues while the receiver is held.
    if number in GREETINGS:
        state.greeting = _greeting_key(number)
        if not _mark("greeting:"+state.greeting) and not lamp_answer:
            state.voice = ""
            return
    var idle := _greeting_scene(number)
    _clip(idle if _clips.has(idle) else "wrong")

func _place_order(code: String) -> void:
    var parts := code.split(":")
    if parts.size() != 3 or not parts[1] in state.active:
        return
    var id := parts[1]
    var via: String = state.contact if state.contact != "" else state.channel
    if not _offers(via).has(code):
        return
    for route in book[id].choices:
        if route.id != parts[2]:
            continue
        if code=="order:ident:test" and not _test("patch:3:5",id):
            _mark("asked:recorder")
            _clip("c4_ident_voices")
            return
        if route.get("ask", false) or _yard_blocked(id,route):
            _mark(code)
            _clip("c4_wait_register" if code=="order:register:file" and _lyle_hears_grange() else route.voice)
            return
        if route.has("unit") and not _free(route.unit):
            alert.emit("%s busy until %s" % [UNITS[route.unit], _clock(state.units[route.unit].until,true)])
            _clip("c2_hold")
            return
        var eta: float = time + _travel(route)
        var arrival := time + _required_lead(id,route)
        if arrival > _deadline(id):
            alert.emit("Arrival %s • too late for %s" % [_clock(arrival,true), _label(id)])
            return
        if id == "camp" and _predicted("ridge_wet"):
            _recall_engine()
        var order := {"id":route.id, "at": time, "eta": eta}
        if route.has("unit"):
            order.unit = route.unit
            _assign(route.unit, id, eta + float(route.busy))
        state.orders[id] = order
        _choice(code, "%s • %s" % [_label(id),route.label])
        if eta > time:
            _log("ETA %s • %s" % [_clock(eta,true),_label(id)])
            var line := id+":"+str(route.id)
            if state.contact != "" and OpenLines.CALLS.has(line):
                state.away = line
        if code == "order:return:deny":
            if state.panel.gate != 0:
                alert.emit("Order rejected. Set the spillway to HOLD.")
            elif _mark("deny_confirmed"):
                _clip(route.voice)
        elif route.has("confirmed_voice") and _solved(id):
            # The other end can hear the test or recorder already. Don't
            # send the dispatcher back to equipment that is doing its job.
            _clip(route.confirmed_voice)
        elif route.has("voice"):
            _clip(route.voice)
        _reevaluate()
        return

func _equipment(id: String) -> bool:
    var fields := id.split(":")
    var verb := fields[0]
    if not verb in ["source","patch","unplug","test","telemetry","camera"]:
        return false
    if fields.size() == 1:
        return true
    if not fields[1].is_valid_int():
        return true
    var value := int(fields[1])
    if verb == "camera":
        if value >= 1 and value <= FEEDS.size():
            state.feed = value
            _mark(id)
        return true
    if chapter < 2:
        alert.emit("Field control transfers at 00:27:30.")
        return true
    if verb == "telemetry" and value >= 0 and value < GATES.size():
        if state.panel.gate != value:
            state.panel.gate = value
            state.panel.since = time
            _choice(id,"Gate selector • " + GATES[value])
        # Rejecting a false caller does not operate a physical selector.
        # June can only confirm the gate position once it actually changes.
        if value == 0 and "return" in state.active and _test("order:deny","return") and _mark("deny_confirmed"):
            _clip("c4_return_deny")
        effect.emit("click")
        _reevaluate()
        return true
    if verb == "source" and value >= 0 and value <= SOURCES.size():
        state.patch_source = value
        return true
    if value < 1 or value > SOURCES.size():
        return true
    var src := value - 1
    match verb:
        "patch":
            if fields.size() != 3 or not fields[2].is_valid_int():
                return true
            var dst := int(fields[2])
            if dst < 1 or dst > OUTPUTS.size():
                return true
            var previous: int = state.patch.find(dst)
            if previous >= 0:
                state.patch[previous] = 0
            state.patch[src] = dst
            state.patch_source = 0
            _choice(id, "Patch • %s → %s" % [SOURCES[src],OUTPUTS[dst-1]])
            effect.emit("click")
        "unplug":
            if state.patch[src] != 0:
                _choice(id, "Pull lead • " + SOURCES[src])
                state.patch[src] = 0
            state.patch_source = 0
            effect.emit("disconnect")
        "test":
            _mark(id)
            if LampTest.test(self,value):
                return true
            var dst: int = state.patch[src]
            var test: String = OUTPUTS[dst-1] if dst else "open"
            alert.emit("%02d %s → %s   /   local battery" % [value,SOURCES[src],test])
            effect.emit("static")
    _reevaluate()
    return true

func _review(code: String) -> void:
    if not _crt_options().has(code):
        return
    var parts := code.split(":")
    var id := parts[1]
    if id == "self" and id not in state.active:
        state.seen.erase("whisper_pending")
    match parts[0]:
        "page":
            state.page = int(id)
        "replay":
            if id in state.active:
                _answer(id)
            else:
                _clip(state.records[id])
            _mark("compare:" + id)
            if state.originals[id].size() > 1:
                _mark("compare")
        "earlier":
            _clip(state.originals[id][int(parts[2])])
            _mark("compare:" + id)
            _mark("compare")
        "debrief":
            if id=="self":
                state.self_report_pending = false
            _clip(state.voice_log[id])

func listens_for(clip:String) -> bool:
    return Evidence.NOTES.has(clip) or _mail_ends.has(clip) or _leads.has(clip) or super.listens_for(clip)

func act(id: String) -> void:
    if ending != "":
        return
    if id.begins_with("heard:"):
        var clip := id.trim_prefix("heard:")
        if Evidence.NOTES.has(clip):
            Evidence.heard(self,clip)
            return
        if _mail_ends.has(clip):
            _heard_message(clip)
            return
        if _leads.has(clip):
            var incident: String = _leads[clip]
            if incident in state.active and _mark("lead:"+incident):
                _refresh()
            return
        if super.listens_for(clip):
            super.act(id)
            return
    if id in ["heard:c5_lights_danger_2","heard:c5_lights_danger_3","heard:c5_lights_isolate_0"]:
        # A hang-up can drop half the warning. Keep only instructions
        # already delivered by Kit or confirmed by Lyle on the beige line.
        if "lights" in state.active:
            _mark("lights_main")
            if id != "heard:c5_lights_danger_2":
                _mark("lights_feeds")
            _refresh()
        return
    if id in [WINDOW_WARNING,"cal_aftermath","booth_replay","ridge_recording"]:
        super.act(id)
        return
    if id in ["hangup","red","beige"] or id.begins_with("dial:"):
        state.greeting = ""
        state.away = ""
        state.ticking = ""
        if id == "beige" or id.begins_with("dial:"):
            Stayed.give_up(state)
    if id=="repeat_answer":
        if id in _call_options():
            _clip(_greeting_scene(state.contact))
        return
    if chapter >= 2 and id in ["window:north","window:west"]:
        LampTest.look(self,id=="window:west")
        _refresh()
        return
    if id.begins_with("coat:"):
        Claim.act(self,id)
        _refresh()
        return
    if id in BINDER:
        _mark(id)
        if chapter >= 2:
            _reevaluate()
        _refresh()
        return
    if id.begins_with("radio:"):
        state.channel = id.trim_prefix("radio:")
    if _equipment(id):
        _refresh()
        return
    if chapter == 1:
        super.act(id)
        return
    if id == "skip_accept" and not state.skip:
        return
    if id != "skip_request":
        state.skip = false
    if id.begins_with("order:"):
        _place_order(id)
    elif id.begins_with("sample:"):
        Evidence.sample(self,id)
    elif id=="june_handover" and _crt_options().has(id):
        _mark("hydro:compare")
        _play_handover(2)
    elif id.begins_with("dub:"):
        _cassette(id.trim_prefix("dub:"))
    elif id.begins_with("personal:"):
        _ask_personal(id)
    elif id.begins_with("follow:"):
        _mark_followup(id)
    elif id.begins_with("mail:"):
        _message(id.trim_prefix("mail:"))
    elif id.begins_with("transfer:"):
        if state.mail_open and _crt_options().has(id):
            _play_handover(id.get_slice(":",1).to_int())
    elif id.begins_with("dial:"):
        _dial(id.trim_prefix("dial:"))
    elif id.begins_with("status:"):
        var unit := id.trim_prefix("status:")
        if UNITS.has(unit):
            if _free(unit):
                alert.emit("%s • available" % UNITS[unit])
                var take := "c2_idle_1557"
                if unit == "fire":
                    take = "c2_idle_1543" if _flag("tess_alive") else "c2_idle_1543_loss"
                _clip(take)
            else:
                alert.emit("%s • %s until %s" % [UNITS[unit],_field_location(unit),_clock(state.units[unit].until,true)])
    elif id.get_slice(":",0) in ["replay","earlier","debrief","page"]:
        _review(id)
    else:
        match id:
            "mailbox":
                state.follow_open = false
                state.mail_open = true
                state.tapes_only = false
            "mail_tapes", "mail_all":
                if id in _crt_options():
                    state.tapes_only = id=="mail_tapes"
            "followups":
                if id in _crt_options():
                    state.follow_open = true
            "mail_back", "skip_cancel":
                state.mail_open = false
                state.tapes_only = false
                state.follow_open = false
            "question:lyle":
                if id in _call_options():
                    _clip("c3_help")
            "deliver:sol":
                _pass_word()
            "other_line":
                if id in _call_options():
                    state.away = "other"
            "red":
                state.contact = "red"
                if ringing == "red":
                    for entry in state.active:
                        if not state.read.has(entry):
                            _answer(entry)
                            break
                else:
                    _idle_return()
            "beige":
                if ringing == "beige" and knell != "":
                    Tally.answer(self)
                elif ringing == "beige":
                    state.contact = state.incoming.number
                    state.seen.last_ring = time
                    _message(state.incoming.id)
            "brief":
                _play_handover(chapter)
            "weather":
                _clip("c2_weather" if _flag("beacon_upper") else "c2_silent")
            "breaker":
                state.power = not state.power
                _choice(id, "Station power restored." if state.power else "Local battery only.")
                effect.emit("switch")
                if not state.power:
                    effect.emit("silence")
                _reevaluate()
            "skip_request":
                state.skip = true
            "ruth_readback":
                if Relief.can_read_back(self) and _crt_options().has(id):
                    _mark("ruth:readback")
                    _choice(id,"Stay on the line with Ruth until the final stamp.")
                    _standby()
            "advance", "skip_accept":
                if id == "skip_accept" or _ready_to_wait():
                    _standby()
            "door":
                if options("door").is_empty():
                    alert.emit("Unbolted." if state.door_reply == "open" else "Bolted from inside.")
                    effect.emit("creak")
            "hold", "open", "readback":
                if options("door").has(id):
                    state.door_reply = id
                    _choice(id, "Door   /   " + id.to_upper())
                    Claim.deliver(self)
                    if id == "open":
                        _clip("operator_open")
                    elif id == "readback":
                        _clip("readback")
                    else:
                        effect.emit("locked")
                    _reevaluate()
            _:
                super.act(id)
                # Preserve the prior recording on the CRT without a beep
                # or dispatch notice over the two sides of the door.
                _reevaluate(id=="peephole")
    _refresh()

func _finish() -> void:
    var outcome := Relief.verdict(self)
    state.ending_id = outcome
    state.ending = _ending_text(outcome)
    remarks = Stayed.lines(self)
    ending = state.ending
    ending_id = outcome
    var take := "c6_end_" + outcome
    if _clips.has(take):
        _clip(take)
    if outcome=="long_book":
        match Relief.attendance(self):
            "readback": _clip("c6_readback")
            "unattended": _clip("c6_end_unattended")
    _refresh()

func _ending_text(id: String) -> String:
    match id:
        "long_book":
            var page := "THE LONG BOOK\n\nThe inquest acquires a new page. Six men from Fir Bend, each in his own hand.\n"
            if Relief.attendance(self)=="unattended":
                return page + "Ruth waits for a voice to confirm the spelling.\nOn the line for the second witness she writes the time."
            if _seen("ruth:readback"):
                page += "Tomás Ríos. The accent comes through on the carbon.\n"
            else:
                page += "One has written his name twice.\n"
            return page + ("Wren asks if she can borrow your pencil." if _flag("child_home") else
                "Maris has left both doors open.")
        "staffed":
            return "NIGHT RELIEF\n\nThe valley gets a dial tone. All the old calls are on tape.\nKit finds your shoes under the desk.\nWhen he calls to tell your family, you answer."
        "chorus":
            return "PARTY LINE\n\nAt daybreak every house has two numbers. One for the people inside.\nOne for the people who used to live there.\nThe first thing they ask each other is whether the rain has stopped."
        "county_line":
            return "COUNTY LINE\n\nAt daybreak a county man takes your book for the inquiry.\nNobody comes for the carbon copy.\nYou keep it in the glove box for the rest of your life."
        "relief":
            return "ON RELIEF\n\nThe relief log is in your handwriting.\nThe woman at the desk has your keys and your good ear.\nYou have to give her your name twice."
        "low_count":
            return "THE LOW COUNT\n\nAt dawn they count the lights still burning above the valley.\nThe number on the county report is lower.\nYou spend the next nine minutes trying to make it come out right."
    return "OFF THE MAP\n\nThe batteries last until sunrise. The last call comes from a road that washed away in 1965.\nA man is asking how to find the dispatch station.\nYou give him directions."
