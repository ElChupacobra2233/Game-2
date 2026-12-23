extends RefCounted
## The desk may have two live recordings. A deadline that cannot be met
## stays on the CRT, but does not hide the next emergency on the handset.
## All travel windows are drawn from the same choices as actual dispatch.

static func timely(s, id: String, action: String) -> bool:
    if s._test("order:"+action,id):
        return true
    for route in s.book[id].choices:
        if route.id == action:
            return not s._yard_blocked(id,route) and s._all(route.get("needs",[]),id) and s.time <= s._deadline(id)-s._required_lead(id,route)
    push_error("Unknown dispatch route: "+id+"/"+action)
    return false

static func _can_move_crew(s) -> bool:
    if timely(s,"gravel","high"):
        return true
    return timely(s,"gravel","spur")

static func _can_call_ira(s) -> bool:
    # Even a missed call can still be retrieved from the beige mailbox.
    return s._delivery_available() or (s._flag("camp_clear") and s.state.messages.has("c2_baby") and not s.state.messages.c2_baby.heard)

static func _needs_clearance(s) -> bool:
    return s._flag("ridge_wet") and not s._flag("spur_clear") and not s._flag("camp_clear")

static func closed(s,id: String) -> String:
    if id=="self" and s.state.door_reply=="open":
        return "The door is open. Dispatch tape stamped "+s._clock(s._deadline(id),true)+"."
    if id not in ["grange","camp","wren","gravel","slope"] or s._solved(id):
        return ""
    match id:
        "grange":
            if not timely(s,id,"yard"):
                return "No time to clear the Grange. Stand by for the report."
        "camp":
            if not timely(s,id,"trail"):
                return "No one can reach Fir Bend by "+s._clock(s._deadline(id),true)+"."
        "wren":
            if not timely(s,id,"ice"):
                return "No time to finish the search. Keep Maris’s number."
        "gravel":
            if not _can_move_crew(s) and not _can_call_ira(s):
                return "No route out for the packing crew before "+s._clock(s._deadline(id),true)+"."
        "slope":
            if _needs_clearance(s) and not timely(s,id,"empty"):
                return "No clear channel. The yard can’t empty before the last crest."
    return ""

static func all_closed(s) -> bool:
    var any := false
    for id in s.state.active:
        if s._solved(id):
            continue
        if closed(s,id)=="":
            return false
        any = true
    return any

static func _comparison_replies(s,id: String) -> int:
    # A delivered reply can move the investigation forward even when the
    # forecast cut out. A question cut short keeps the replay reminder.
    match id:
        "ident":
            return int(s._seen("heard:c4_ident_kitchen_0")) + int(s._seen("heard:c4_ident_stockyard_0"))
        "return":
            return int(s._seen("heard:c4_return_dress_0")) + int(s._seen("heard:c4_return_slicker_0"))
    return 0

static func next_step(s,id: String) -> String:
    var order: String = s.state.orders.get(id,{}).get("id","")
    var replies := _comparison_replies(s,id)
    # On pickup the dispatch board has a source and stamp. An actual
    # dispatch always gets its live ETA, even if the red line was dropped.
    # Replays can supply the missing words without blocking any equipment.
    var row: Dictionary = s.book[id]
    if order=="" and replies==0 and row.has("lead") and not s._seen("lead:"+id):
        var deadline: String = s._clock(s._deadline(id),true)
        if s.state.contact=="red":
            return "%s   /   recording stamped %s" % [row.label,deadline]
        var number: String = row.lead.via
        var contact := "radio "+number if "." in number else "dial "+number
        return "Replay %s at the CRT or %s • %s" % [row.label,contact,deadline]
    match id:
        "grange":
            if not timely(s,id,"crew"):
                return "Fire 2 can’t get there. Call the Grange about the exits."
        "spur":
            if not timely(s,id,"drag"):
                return "No time for the levers. Connect the spur to the sheriff."
        "camp":
            if s._predicted("ridge_wet"):
                return "Fire 2 can’t cross the Ridge. Call Bea at East Ridge Market."
            if not timely(s,id,"engine"):
                return "Fire 2 is too far away. Ask Bea about the cemetery trail."
        "ward":
            if not timely(s,id,"stairs"):
                if s.state.panel.gate==0:
                    return "Drain set. Restore mains power at the hall breaker."
                return "No time for the stairs. Ask June about the hospital drain."
        "masons":
            if order=="hold":
                return "Alice’s driver is waiting. Set the spillway to HOLD by "+s._clock(s._deadline(id),true)+"."
        "badge":
            if order=="read":
                return "Vega needs the relief test. Dial the first time in the old register."
            if order=="tape":
                return "Vega is waiting for the recording tone. Route the desk to tape."
        "gravel":
            if s._delivery_available() and not s._unfinished_request():
                return "Sol is at the loading bay. Remember Bea’s call about her brother."
            if not _can_move_crew(s):
                return "No route out. Check Bea’s earlier message in the CRT mailbox."
        "booth":
            if order=="cut":
                return "Lyle has the splice. Isolate the old pair at the patch board."
            if not timely(s,id,"sleeve"):
                return "No time to talk Mari out. Call Lyle about the old pair."
            if s._flag("lamp_trace"):
                return "Mari’s in the booth you traced. Reach 0188 or call Lyle."
        "ident":
            if not s._test("patch:3:5",id) and (replies>0 or order in ["voices","yard"] or s._seen("asked:recorder")):
                return "Maris is listening. Send the Grange line to the recorder."
            if s.Evidence.can_compare(s):
                if replies==2:
                    return "One voice waits for the other. Call Maris on 4170 to choose a door."
                return "Play both returns on 4170 or the CRT. Compare the pause after the taps."
            if not s._flag("wren_found"):
                return "Ora didn’t find Wren. Ask Maris how to compare the two voices."
        "register":
            if order=="witness" and s._flag("carbon_tape"):
                return "Lyle can vouch for the tape. Dial the first time in the register."
            if s._seen("inquest") and s._flag("code"):
                return "Keep the old pair on tape to preserve all six names."
        "return":
            if order=="deny":
                return "Order rejected. Set the spillway to HOLD by "+s._clock(s._deadline(id),true)+"."
            if order=="brake":
                return "June needs mains power for the brake. Reset the hall breaker."
            if replies==1:
                return "Ask the other caller on 4820 or compare June’s handover at the CRT."
            if s._seen("order:return:dress") or s._seen("order:return:slicker"):
                return "Compare the two callers with June’s handover at the CRT."
        "lights":
            if not s._seen("lights_main") or (not s.state.power and not s._seen("lights_feeds")):
                return s.book.lights.goal
            if not s.state.power:
                return "A second feed is live. Ask Lyle how to isolate the desk."
            if s.state.door_reply=="":
                return "Pat needs the mains off. The door is still bolted."
            if s.state.door_reply=="open" and s._seen("lights_feeds") and s.state.patch[4]!=6:
                return "Cut the mains. Ask Lyle how to isolate the second feed."
            return "Cut the mains before Pat touches the junction."
        "rescue":
            if not timely(s,id,"bus"):
                return "The crew is above the packing yard. Ask Ira about a working line."
        "slope":
            if _needs_clearance(s):
                if order=="empty":
                    return "Ira is clearing the yard. Select MILL before the crest."
                return "Every channel is at risk. Ask Ira to clear the packing yard."
        "roll":
            if timely(s,id,"pikes") and s._free("medic"):
                return "Lenora mentioned a chair lift on 3103. Maris has the rest of the list on 4170."
            if not timely(s,id,"bus") and not timely(s,id,"convoy"):
                if timely(s,id,"walk"):
                    return "No cars available. Ask the Grange about the high sidewalk."
                return "No time by road. Ask the Grange about help at the pens."
        "last":
            return s.Relief.dispatch_hint(s)
    return s.book[id].goal
