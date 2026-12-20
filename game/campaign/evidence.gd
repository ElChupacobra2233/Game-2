extends RefCounted
## Only the person on duty can make the comparison. Keep measurements
## separate from orders, and use the existing journal for saved evidence.

const NOTES := {
    "c2_transfer_3":"June Han   /   blue dress. Came straight from a wedding.",
    "c4_return_slicker_0":"Hydro   /   caller A • yellow slicker. Hood up.",
    "c4_return_dress_0":"Hydro   /   caller B • blue dress. Hem coming down.",
    "c4_ident_kitchen_0":"Kitchen   /   breath 0.25 s after second tap.",
    "c4_ident_stockyard_0":"Stockyard   /   breath 1.15 s after second tap."
}
const QUESTIONS := {
    "c4_return_slicker_0":"order:return:slicker",
    "c4_return_dress_0":"order:return:dress",
    "c4_ident_kitchen_0":"sample:kitchen",
    "c4_ident_stockyard_0":"sample:stockyard"
}
const SAMPLES := {
    "sample:kitchen":"Play kitchen return",
    "sample:stockyard":"Play stockyard return"
}

static func heard(s, cue:String) -> void:
    if cue=="c2_transfer_3":
        if s.chapter<2: return
        # Listening to an archived handover never files a second report.
        # Only a specific request to compare it against the gate order
        # puts the credential beside the two later replies in traffic.
        s._mark("heard:"+cue)
        if "return" in s.state.active and s._seen("hydro:compare") and s._mark("hydro:verified"):
            s._log(NOTES[cue])
        s._refresh()
        return
    elif not s._seen(QUESTIONS[cue]):
        return
    if s._mark("heard:"+cue):
        s._log(NOTES[cue])
        s._refresh()

static func can_compare(s) -> bool:
    return "ident" in s.state.active and s._test("patch:3:5","ident") and s._seen("order:ident:test")

static func sample(s, id:String) -> void:
    # The phone and the terminal read the same two returns. Both lose
    # their source the moment the recorder is moved to Exhibit C.
    if not can_compare(s) or s.state.contact not in ["","4170"] or not SAMPLES.has(id):
        return
    s._mark(id)
    s._clip("c4_ident_"+id.get_slice(":",1))

static func reading(s) -> String:
    if "ident" in s.state.active and s._seen("order:ident:test"):
        var kitchen := "0.25" if s._seen("heard:c4_ident_kitchen_0") else "  --"
        var yard := "1.15" if s._seen("heard:c4_ident_stockyard_0") else "  --"
        return "KITCHEN %s   YARD %s s" % [kitchen,yard]
    if "return" in s.state.active and (s._seen("order:return:slicker") or s._seen("order:return:dress")):
        var a := "SLICKER" if s._seen("heard:c4_return_slicker_0") else "--"
        var b := "BLUE DRESS" if s._seen("heard:c4_return_dress_0") else "--"
        return "A  %-8s B  %s" % [a,b]
    return ""
