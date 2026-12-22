extends RefCounted
## The names on the clipboard. Whoever a stamped case was about goes on the
## leaf in the dispatcher's own hand, with the time. Those who lived get a tick.
## The others stay open, and an open row takes the red pencil.
##
## Nine minutes after the stamp the number of an open name rings the desk, once.
## Nobody says so, neither before nor after.
##
## state.struck   how much of each name the red line covers, 0 to 1
## state.penned   how many rows have found their way onto the leaf
## state.knells   the second in which a number rings, or how that came out
## state.ticking  whose dead line she has at her ear

const ROWS := 8
const FIRST := {
    "bus": {"who":"Cal Mercer + 9", "number":"2174"},
    "medic": {"who":"Amos Bell", "number":"6211"},
    "relay": {"who":"Tess", "number":"0009"}
}
## One ring and the pause in which the second one should have come.
const RING := 8.0
## Longer than this it does not look for a free moment.
const WAIT := 180.0
const STEP := 6.0
const CLICK := 4.0
## The room to itself, before and after.
const BEFORE := 20.0
const AFTER := 30.0
const LULL := 60.0
const CAR := 45.0
## The last minute anybody on the board has is theirs.
const LAST := 60.0
const PAIR := 10.0
## Three rings in a night, and three that never got through. More of them
## would be a nuisance and nothing else.
const MOST := 3
## How it came out. A second in the night is never negative.
const RANG := -1.0
const FILED := -2.0
const NEVER := -3.0

## Rows in the order of their stamps: id, at, who, fate and share of the line.
static func rows(s) -> Array:
    var all := []
    var outcomes: Dictionary = s._outcomes()
    for id in outcomes:
        var person: Dictionary = s._person(id)
        if person.is_empty() or outcomes[id] == "":
            continue
        # A missing child is not a lost one. Her row takes no line.
        var fate: String = "missing" if outcomes[id] == "lost" and person.get("missing",false) else outcomes[id]
        all.append({"id":id, "at":s._deadline(id), "who":person.who, "fate":fate,
            "share":float(s.state.struck.get(id,0.0)) if fate == "lost" else 0.0})
    all.sort_custom(func(a,b): return a.at < b.at)
    return all

## "Nita Park and four campers" is a sentence. On a page it is a sum.
static func called(victim: String, count: int) -> String:
    var words := victim.split(" and ")
    return "%s + %d" % [words[0],count-1] if words.size() == 2 and count > 2 else victim

static func open(s, id: String) -> bool:
    return s._outcomes().get(id,"") == "lost" and not s._person(id).get("missing",false) and s.state.struck.get(id,0.0) < 1.0

## The pencil only ever goes on from where it was lifted.
static func strike(s, id: String, share: float) -> void:
    if not is_finite(share) or not open(s,id):
        return
    var reached: float = clampf(share,s.state.struck.get(id,0.0),1.0)
    if reached <= 0.0:
        return
    s.state.struck[id] = reached
    if reached == 1.0:
        s._mark("struck:"+id)

## Whoever the pencil went through last. Without one, the last open name.
static func last_name(s) -> Dictionary:
    var last := {}
    var when := -1.0
    for row in rows(s):
        var at: Variant = s.state.seen.get("struck:"+row.id)
        if row.share >= 1.0 and (at is float or at is int) and at >= when:
            last = {"name":row.who, "struck":true}
            when = at
    if last.is_empty():
        for row in rows(s):
            if row.fate == "lost":
                last = {"name":row.who, "struck":false}
    return last

static func _due(s, id: String) -> float:
    return s._deadline(id)+s.LEAD

## A case has just been stamped. The last call is hers, and nobody rings then.
static func stamp(s, id: String) -> void:
    if open(s,id) and _calls(s,id):
        s.state.knells[id] = _due(s,id)

static func _calls(s, id: String) -> bool:
    return s._person(id).get("number","") != "" and _due(s,id) < s._last_call()

## An older save has its rows on the leaf already, and nobody rings about
## what is long past. Anything damaged reads as if it had never happened.
static func recall(s, saved: Dictionary) -> void:
    s._leaf_at = []
    var written := rows(s).size()
    var known := saved.has("penned")
    s.state.penned = clampi(int(s.state.penned),0,written) if known else written
    for id in s.state.struck.keys():
        s.state.struck[id] = clampf(float(s.state.struck[id]),0.0,1.0)
    if not saved.has("knells"):
        for row in rows(s):
            if row.fate == "lost" and _calls(s,row.id):
                s.state.knells[row.id] = _due(s,row.id) if _due(s,row.id) > s.time else NEVER
    for id in s.state.knells.keys():
        if s._outcomes().get(id,"") != "lost":
            s.state.knells.erase(id)
        elif s.state.knells[id] >= 0.0 and s.state.knells[id]+RING <= s.time:
            s.state.knells[id] = NEVER
    if s.state.contact in ["","red"] or not s._outcomes().has(s.state.ticking):
        s.state.ticking = ""

static func _since(s, key: String) -> float:
    var at: Variant = s.state.seen.get(key)
    return float(at) if at is float or at is int else -INF

static func _ringing(s, id: String) -> bool:
    var at: float = s.state.knells[id]
    return at >= 0.0 and at <= s.time and s.time < at+RING

## Whose number is ringing just now.
static func ringing(s) -> String:
    for id in s.state.knells:
        if _ringing(s,id):
            return id
    return ""

static func _count(s, outcome: float) -> int:
    return s.state.knells.values().count(outcome)

## The first moment from here on that one ring would have to itself.
static func _opening(s, id: String, at: float) -> float:
    at = maxf(at,_since(s,"last_ring")+LULL)
    at = maxf(at,_since(s,s.WINDOW_WARNING)+CAR)
    for other in s.state.knells:
        if other != id and _ringing(s,other):
            at = maxf(at,s.state.knells[other]+RING+LULL)
    var taken: Array = s._spoken_for()
    taken.sort()
    for span in taken:
        if at < span[1] and span[0] < at+RING+BEFORE:
            at = span[1]
    return at

## Never into an open call or under another bell. Somebody on the board who
## still needs her does not keep it away.
static func _line_free(s) -> bool:
    return s.state.contact == "" and not s._line_taken()

static func _last(s, id: String) -> float:
    return minf(_due(s,id)+WAIT,s._last_call())

static func _silent(s, id: String) -> bool:
    return _count(s,RANG) >= MOST or not open(s,id)

## The next second in which the bell starts or falls silent. INF without one.
static func next(s) -> float:
    var id := ringing(s)
    if id != "":
        return s.state.knells[id]+RING
    var soonest := INF
    if not _line_free(s):
        return soonest
    for other in s.state.knells:
        var at: float = s.state.knells[other]
        if at > s.time and at < soonest and not _silent(s,other):
            at = _opening(s,other,at)
            if at <= _last(s,other):
                soonest = minf(soonest,at)
    return soonest

## The next second in which a row turns up in the log without a sound.
static func filed(s) -> float:
    var soonest := INF
    var free := _line_free(s)
    for id in s.state.knells:
        var at: float = s.state.knells[id]
        if at > s.time and not _silent(s,id) and not (free and _opening(s,id,at) <= _last(s,id)):
            soonest = minf(soonest,_last(s,id))
    return soonest

## Every second the clock has to land on, whatever the size of its steps.
static func moments(knells: Dictionary) -> Array:
    var all := []
    for at in knells.values():
        if at >= 0.0:
            all.append_array([at,at+RING])
    return all

static func at_time(s) -> void:
    for id in s.state.knells.keys():
        var at: float = s.state.knells[id]
        if at < 0.0:
            continue
        if s.time == at:
            _begin(s,id)
        elif s.time == at+RING:
            _over(s,id)

static func _begin(s, id: String) -> void:
    if _silent(s,id):
        s.state.knells[id] = NEVER
        return
    var last := _last(s,id)
    var at := _opening(s,id,s.time if _line_free(s) and not s.listening else s.time+STEP)
    if at > last and s.time >= last:
        # Nine minutes to the second all the same, for whoever looks it up.
        s.state.knells[id] = FILED if _count(s,FILED) < MOST else NEVER
        if s.state.knells[id] == FILED:
            s._unanswered(id,s._person(id).number,_due(s,id))
        return
    # A caller who is answered at once leaves room sooner than it looked.
    s.state.knells[id] = at if at <= last else minf(s.time+STEP,last)
    if at == s.time:
        s._second = -1

static func _over(s, id: String) -> void:
    var at: float = s.state.knells[id]
    _heard(s,id)
    s._unanswered(id,s._person(id).number,at)
    s._second = -1

static func _heard(s, id: String) -> void:
    s.state.knells[id] = RANG
    s.state.seen.last_ring = s.time

## Lifted in time. Nobody speaks, and nobody hangs up.
static func answer(s) -> void:
    var id := ringing(s)
    if id == "":
        return
    _heard(s,id)
    s.state.contact = s._person(id).number
    s.state.ticking = id
    s._clip("line_dead")

## She has dialled out over it, and whoever it was has lost the line.
static func cut(s) -> void:
    var id := ringing(s)
    if id != "":
        _over(s,id)

## Nobody rings on the click of a receiver. Whoever had made room for a long
## call looks again as soon as it is over.
static func hung_up(s) -> void:
    s.state.ticking = ""
    for id in s.state.knells:
        if s.state.knells[id] > s.time and _due(s,id) < s.time+CLICK:
            s.state.knells[id] = minf(s.time+CLICK,_last(s,id))
