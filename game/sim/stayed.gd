extends RefCounted
## Who she stayed on the line with after the last word, and who put it down.
##
## state.held has one entry for each call. "from" is the second since which she
## has been listening, or -1. "for" counts the seconds of the shift behind her,
## "by" says how it ended and "at" when. "told" keeps what has happened at the
## other end, so that none of it happens twice.

const THEM := "them"
const YOU := "you"
## Put down to answer the other phone.
const RED := "red"
## The other end never hung up. She did.
const NOBODY := "nobody"
const WAYS := ["",THEM,YOU,RED,NOBODY]
## Less than this is only a slow hand.
const WORTH := 8.0
## A register notes a minute on an open line, and not much less.
const NOTED := 60.0
const LINES := 4

## Bus 7 has a radio telephone clipped to the dash, and the Ridge takes both
## hands. "wait" and "lasts" are real seconds. "says" has the second in which a
## caption comes, the caption, and how long it stays if that is not as usual.
## His ring taps the wheel once for every head in the mirror. "spare" counts what
## a call may tell besides its beginning and its end. One that the red phone is
## going to cut short has no end, and "early" is what it may tell. "found" is
## for somebody who lifts the receiver after the red phone and has him there.
const CAL := {
    "who":"Cal", "bond":"Cal", "them":"him", "came":"you were on the line at 00:12:00.", "mark":"bell",
    "number":"2174", "place":"bus", "spare":1, "early":3,
    "laid":{"sound":"bus_laid", "says":[[1.0,"[ He lays the telephone on the dash. Wipers. Nobody talks. ]"]], "lasts":2.2},
    "found":[0.7,"[ No dial tone. Wipers. ]"],
    "again":{"sound":"bus_laid", "says":[[1.0,"[ The telephone goes back on the dash. ]"]], "lasts":2.2},
    "events":[
        {"id":"gear", "wait":5.0, "sound":"bus_gear", "lasts":1.6},
        {"id":"nine", "wait":5.5, "sound":"bus_nine", "lasts":5.4, "says":[[3.8,"[ A ring taps the wheel. Nine. ]"]]},
        {"id":"halt", "wait":7.0, "sound":"bus_halt", "lasts":13.8,
            "says":[[3.9,"[ The bus stops. The door opens. ]",6.6],[10.3,"[ The bus stops. The door opens. Nobody gets on. ]"]],
            "moves":[[0.0,"bus_cab",0.0,0.5],[0.4,"bus_road",0.0,2.0],[11.5,"bus_road",1.0,4.0],[13.2,"bus_cab",1.0,0.6]]},
        {"id":"nine_again", "wait":3.6, "sound":"bus_nine_again", "lasts":5.4, "says":[[3.8,"[ A ring taps the wheel. Nine again. ]"]]},
    ],
    "later":[
        {"id":"thermos", "wait":7.0, "sound":"bus_thermos", "lasts":5.0, "says":[[3.4,"[ A thermos rolls the length of the bus. ]"]]},
    ],
    "air":["bus_puddle","bus_seat","bus_gear"],
}
const CALLS := {"cal":CAL}

static func entry(state: Dictionary, id: String) -> Dictionary:
    return state.get("held",{}).get(id,{})

## The call she is still on, if any.
static func live(state: Dictionary) -> String:
    for id in state.get("held",{}):
        if state.held[id].from >= 0.0:
            return id
    return ""

static func begin(state: Dictionary, id: String, now: float) -> void:
    if not state.held.has(id):
        state.held[id] = {"from":-1.0, "for":0.0, "by":"", "at":-1.0, "told":[]}
    var kept: Dictionary = state.held[id]
    if kept.from < 0.0:
        kept.from = now
        kept.by = ""
        kept.at = -1.0
        kept.told = kept.told.filter(func(what): return what not in ["found","gone"])

static func told(state: Dictionary, id: String, what: String) -> bool:
    return what in entry(state,id).get("told",[])

static func tell(state: Dictionary, id: String, what: String) -> void:
    if state.held.has(id) and not told(state,id,what):
        state.held[id].told.append(what)

## One of the two receivers is down. Somebody who came back to it has reason to
## think well of her. Nobody loses anything by it.
static func end(state: Dictionary, id: String, by: String, now: float, bond := "") -> void:
    var kept := entry(state,id)
    if kept.is_empty() or kept.from < 0.0:
        return
    kept["for"] += maxf(0.0,now-kept.from)
    kept.from = -1.0
    kept.by = by
    kept.at = now
    if by == THEM and bond != "":
        state.trust[bond] = state.trust.get(bond,0)+1

## The red phone took her off it, and she has not used the other one since.
static func left(state: Dictionary, id: String) -> bool:
    return entry(state,id).get("by","") == RED and not told(state,id,"gone")

## Somebody else is on the beige phone now.
static func give_up(state: Dictionary) -> void:
    for id in state.held:
        if left(state,id):
            tell(state,id,"gone")

static func valid(held: Variant) -> bool:
    if not held is Dictionary:
        return false
    for id in held:
        var kept: Variant = held[id]
        if not id is String or not kept is Dictionary:
            return false
        if not kept.get("told") is Array or not kept.get("by") is String or kept.by not in WAYS:
            return false
        for field in ["from","for","at"]:
            var at: Variant = kept.get(field)
            if not (at is float or at is int) or not is_finite(at):
                return false
        for what in kept.told:
            if not what is String:
                return false
    return true

## What the register says about it. A receiver that was put down for no reason
## has its minutes counted and nothing else.
static func lines(s) -> PackedStringArray:
    var rows := []
    for id in s.state.held:
        var kept: Dictionary = s.state.held[id]
        var call: Dictionary = s.far_end(id)
        var open: bool = kept.from >= 0.0
        var heard: float = kept["for"]+(s.time-kept.from if open else 0.0)
        if call.is_empty() or heard < WORTH:
            continue
        var stamp: String = s._clock(kept.at,true)
        var words := ""
        var weight := 1
        if open:
            words = "the line is still open."
        elif call.has("still"):
            words = call.still % stamp
        else:
            match kept.by:
                THEM:
                    words = call.came % stamp if "%s" in call.came else call.came
                RED:
                    words = "you put %s down at %s for the red phone." % [call.them,stamp]
                NOBODY:
                    words = "the line stayed open. You hung up at %s." % stamp
                YOU:
                    if call.get("mark","") in kept.told:
                        words = call.came
                    elif "found" in kept.told:
                        words = "you hung up on %s at %s." % [call.them,stamp]
                    elif heard >= NOTED:
                        var minutes := int(heard/60.0)
                        words = "%d minute%s on an open line." % [minutes,"" if minutes == 1 else "s"]
                        weight = 0
        if words != "":
            rows.append([weight,s.time if open else float(kept.at),"%s / %s" % [call.who,words]])
    # Minutes go first when the page is short, then whatever is longest ago.
    rows.sort_custom(func(a,b): return a[1] < b[1])
    while rows.size() > LINES:
        var least := 0
        for i in rows.size():
            if rows[i][0] < rows[least][0]:
                least = i
        rows.remove_at(least)
    var written := PackedStringArray()
    for row in rows:
        written.append(row[2])
    return written
