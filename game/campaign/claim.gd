extends RefCounted
## Claim number 582. Only the desk half ever gets the player's corner cuts.
## The return is dated by the same offset as a recording. No case requires it.
const EntryContact = preload("res://incidents/entry_contact.gd")
const INITIAL := {
    "stage":"blank", "cuts":0, "issued":-1.0, "returned":-1.0,
    "out":-1.0, "offset":[97,-74], "wet":"", "dry":""
}
# When the ticket on the peg is mentioned. Between the exchange and Fitch's
# plate test, and once more between the spur report and Ira's call.
const FIRST := [1980.0, EntryContact.INVITE]
const LATER := [3435.0, 3560.0]
const CORNERS := ["Upper left", "Upper right", "Lower right", "Lower left"]
const BACK := {
    "filed": {
        "kept":"Under COUNTY PROPERTY the carbon reads “One raincoat. Two night dispatchers.”",
        "sent":"A second signature pushes through the envelope from inside. It is on the carbon side."
    },
    "kit": {
        "kept":"You pin the dry ticket to Kit’s pocket. From the desk, the sound of a brass snap dropping into the drawer.",
        "sent":"You put your copy in Kit’s pocket. Two corners of dry paper press back against your fingers."
    },
    "other": {
        "kept":"Letters sink into the wet paper through your dry copy. “Can I have my coat now?”",
        "sent":"Two brass snaps roll out from behind the pencil tray. One clicks into the other."
    }
}

static func corners(cuts: int) -> String:
    var words := PackedStringArray()
    for i in 4:
        if cuts & (1 << i):
            words.append(CORNERS[i].to_lower())
    return ", ".join(words) if not words.is_empty() else "none"

static func deliver(s) -> void:
    var c: Dictionary = s.state.coat
    if c.stage != "cut":
        return
    c.returned = s.time
    c.out = s.time + s.LEAD
    c.stage = "floor"

static func hint(s) -> String:
    var c: Dictionary = s.state.coat
    if "last" in s.state.active:
        # The final cords can change who stays at work. Keep their cost
        # visible after a patch and leave the last minute to the handover.
        var last: float = s._deadline("warning")
        if not s.state.choices.is_empty():
            last = maxf(last,s.state.choices.back().time)
        var quiet := int(s.time) - ceili(last)
        if quiet<30 or quiet>=100 or s.time>=s.FINISH-60:
            return ""
    match c.stage:
        "blank":
            # Make room for Fitch's plate test. The ticket stays on the peg.
            var first: bool = FIRST[0]<=s.time and s.time<FIRST[1] and s._relay_safe()
            # Leave 125 seconds for an unhurried first look down the hall.
            var later: bool = LATER[0]<=s.time and s.time<LATER[1] and "release" in s.state.active and s._solved("release")
            if first or later:
                return "Optional • Kit left a claim ticket on his coat in the hall."
        "taken":
            return "Optional • Fetch the dry copy from the desk drawer."
        "paired":
            return "Optional • Hold both tickets to the window or a lit desk lamp."
        "matched":
            if "copy" in s.state.records:
                return "Optional • Decide who keeps the wet ticket in the desk drawer."
        "kept","sent":
            if s.state.results.has("warning"):
                return "Optional • Pin the ticket to Kit’s coat or file it at the drawer."
    return ""

static func choices(s) -> Dictionary:
    var c: Dictionary = s.state.coat
    var menu := {}
    match c.stage:
        "blank":
            if not s.state.records.has("self"):
                for i in 4:
                    if not int(c.cuts) & (1 << i):
                        menu["coat:notch:%d" % i] = CORNERS[i]
                if c.cuts > 0:
                    menu["coat:cut"] = "Tear off the desk copy"
        "floor":
            menu["coat:take"] = "Pick up the wet ticket"
        "taken":
            menu["coat:pair"] = "Take the dry copy too"
        "paired":
            menu["coat:align:0:0"] = "Line up the cut corners"
        "matched":
            if s.state.records.has("copy"):
                menu["coat:kept"] = "Keep the wet copy"
                menu["coat:sent"] = "Leave it for night relief"
        "kept","sent":
            if s.state.results.has("warning"):
                menu["coat:filed"] = "File it with the county"
                menu["coat:kit"] = "Pin it to Kit’s pocket"
                menu["coat:other"] = "Leave it for the other desk"
    return menu

static func act(s,code:String) -> void:
    var c: Dictionary = s.state.coat
    if code.begins_with("coat:align:"):
        if c.stage != "paired":
            return
        var fields := code.split(":")
        if fields.size()!=4 or not fields[2].is_valid_int() or not fields[3].is_valid_int():
            return
        var x := clampi(int(fields[2]),-134,134)
        var y := clampi(int(fields[3]),-90,90)
        if abs(x)>12 or abs(y)>12:
            c.offset = [x,y]
            return
        c.offset = [0,0]
        c.stage = "matched"
        s._choice("coat:matched", "No. 582   /   two desk copies, same cuts. OUT " + s._clock(c.out,true))
        return
    if not choices(s).has(code):
        return
    var action := code.get_slice(":",1)
    match action:
        "notch":
            c.cuts |= 1 << int(code.get_slice(":",2))
        "cut":
            c.stage = "cut"
            c.issued = s.time
            s._choice(code, "Coat 582   /   desk copy in drawer. Cuts at "+corners(c.cuts)+".")
        "take":
            c.stage = "taken"
            s._log("Front door   /   wet ticket No. 582")
        "pair":
            c.stage = "paired"
            s._log("Two copies   /   check against light")
        "kept","sent":
            c.wet = action
            c.stage = action
            s._choice(code, "Wet copy kept in the drawer." if action=="kept" else "Wet copy left for night relief.")
        "filed","kit","other":
            c.dry = action
            c.stage = action
            # The old ledger was visible before the dispatcher pinned the
            # receipt. Reading it later cannot add a mark to a closed claim.
            if action=="kit" and s._seen("archive"):
                c.ink = "inside" if s.state.door_reply=="open" else "outside"
            s._choice(code, BACK[action][c.wet])
