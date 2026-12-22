extends RefCounted
## People she got out of trouble ring the desk back. Nobody asked for what they
## have to say, so nothing tells her to answer. Whoever gets no answer is in
## the log, and his words stay on the tape or behind his number.
##
## state.rings holds the second at which each bell starts. Once nobody rings any
## more it holds the second of that below zero. Both ends of a ring are moments
## of the night. A wait at the CRT stops there, and a clock that runs away is
## back in its beat before.

## Seven bursts of either bell. The caller gives up in the pause after them.
const RING := 39.5
const RED := ["medic","relay"]
const CALLERS := ["medic","relay","2174","0188","0009"]
## The first and the last second in which the beige phone may start.
const BEIGE := {"2174":[1575.0,1700.0], "0188":[1690.0,1785.0], "0009":[1600.0,1785.0]}
## From the rescue to the bell. Once the mains are off the storm holds its
## breath for seven seconds, and the bell falls into that.
const SOON := 11.0
const DARK := 5.0
## Cal takes a while to call. The other booth calls a while after him.
const REST := 40.0
const SINCE_CAL := 100.0
## A handset off its hook or a voice in the room puts the bell off this far.
const STEP := 6.0
## Nobody rings on the click of a receiver.
const CLICK := 4.0
## From the end of one ring to the next. A bell that comes often means nothing.
const LULL := 60.0
## Clear of whatever speaks by itself, before and after it.
const BEFORE := 20.0
const AFTER := 30.0
const CAR := 45.0
const PAIR := 10.0

## Whether this call has come right and she has not asked for it herself.
static func owed(s, id: String) -> bool:
    match id:
        "medic": return s._active(id) and s.state.read.has(id) and s._medic_safe()
        "relay": return s._active(id) and s.state.read.has(id) and s._relay_safe()
        "2174": return s.state.bus_result=="saved" and s._medic_safe() and not s._seen("cal_aftermath")
        "0188": return s._booth_evidence()
        "0009": return s.state.bus_result=="lost" and s._medic_safe() and not s._seen("exchange_grief")
    return false

static func _latest(s, id: String) -> float:
    return BEIGE[id][1] if BEIGE.has(id) else s._deadline(id)-BEFORE-RING

static func _ringing(s, id: String) -> bool:
    var at: float = s.state.rings.get(id,-1.0)
    return at >= 0.0 and at <= s.time and s.time < at+RING

## Whose bell is going just now.
static func calling(s) -> String:
    for id in CALLERS:
        if _ringing(s,id):
            return id
    return ""

## Whether a bell is still to come or on, so the tape can speak for itself.
static func expected(s, id: String) -> bool:
    var at: float = s.state.rings.get(id,-1.0)
    return at >= 0.0 and s.time < at+RING

static func _since(s, key: String) -> float:
    var at: Variant = s.state.seen.get(key)
    return float(at) if (at is float or at is int) and is_finite(at) else -INF

## The first moment from here on that a bell would have to itself.
static func _opening(s, id: String, at: float) -> float:
    at = maxf(at,_since(s,"last_ring")+LULL)
    at = maxf(at,_since(s,s.WINDOW_WARNING)+CAR)
    for other in CALLERS:
        if other != id and _ringing(s,other):
            at = maxf(at,s.state.rings[other]+RING+LULL)
    var voices := [[s.BUS+s.LEAD,AFTER], [s.state.medic_eta,AFTER], [s.state.relay_eta,AFTER], [s.pair_repeats,PAIR]]
    voices.sort()
    for voice in voices:
        if at < voice[0]+voice[1] and voice[0] < at+RING+BEFORE:
            at = voice[0]+voice[1]
    return at

## When this bell will really go, as things stand. INF if it will not.
static func start(s, id: String) -> float:
    var at: float = s.state.rings.get(id,-1.0)
    if at <= s.time or not owed(s,id):
        return INF
    at = _opening(s,id,at)
    return at if at <= _latest(s,id) else INF

## Never into an open call or under another bell, and never while somebody on
## the board still needs her.
static func _line_free(s) -> bool:
    return s.state.contact == "" and s._ready_to_wait() and s._unheard() == "" and s.knell == ""

## The next second in which a bell starts or stops by itself.
static func next(s) -> float:
    var id := calling(s)
    if id != "":
        return s.state.rings[id]+RING
    var soonest := INF
    if _line_free(s):
        for caller in CALLERS:
            soonest = minf(soonest,start(s,caller))
    return soonest

## Every second the clock has to land on, whatever the size of its steps.
static func moments(rings: Dictionary) -> Array:
    var all := []
    for at in rings.values():
        if at >= 0.0:
            all.append_array([at,at+RING])
    return all

static func at_time(s) -> void:
    for id in CALLERS:
        var at: float = s.state.rings.get(id,-1.0)
        if at < 0.0:
            continue
        if s.time == at:
            _begin(s,id)
        elif s.time == at+RING:
            _over(s,id)
            s._second = -1
            s._log(("RED   /   %s   /   no answer" % s.NAMES[id]) if id in RED else ("LINE 1   /   %s   /   no answer" % id))

static func _begin(s, id: String) -> void:
    if not owed(s,id):
        s.state.rings.erase(id)
        return
    var at := _opening(s,id,s.time if _line_free(s) and not s.listening else s.time+STEP)
    s.state.rings[id] = at if at <= _latest(s,id) else -s.time
    if at == s.time:
        s._second = -1

static func _over(s, id: String) -> void:
    s.state.rings[id] = -s.time
    s.state.seen.last_ring = s.time

## Lifted, or played at the CRT in the meantime.
static func heard(s, id: String) -> void:
    if _ringing(s,id):
        _over(s,id)
    elif expected(s,id):
        s.state.rings[id] = -s.time

## A tape on the red line has just come right. A call that nobody has picked up
## yet is still ringing, and brings the news itself.
static func rescued(s, id: String) -> void:
    if s.state.read.has(id) and not s.state.rings.has(id):
        var at: float = s.time+(DARK if s.state.records[id]=="relay_dark" else SOON)
        s.state.rings[id] = at if at <= _latest(s,id) else -s.time

## It has gone wrong again. The next rescue may ring once more.
static func undone(s, id: String) -> void:
    if _ringing(s,id):
        _over(s,id)
    s.state.rings.erase(id)

static func hung_up(s) -> void:
    for id in s.state.rings:
        var at: float = s.state.rings[id]
        if at > s.time and at < s.time+CLICK:
            s.state.rings[id] = s.time+CLICK

## Who may still call on the beige phone, as soon as he has a reason to.
static func plan(s) -> void:
    if s.time < s.BUS+s.LEAD or s.time >= s.MEDIC+s.LEAD:
        return
    for number in BEIGE:
        if s.state.rings.has(number) or not owed(s,number):
            continue
        var at: float = maxf(BEIGE[number][0],s.time+REST)
        if number == "0188":
            at = maxf(maxf(BEIGE[number][0],s.time+SOON),_since(s,"heard:cal_aftermath_1")+SINCE_CAL)
        if _opening(s,number,at) <= _latest(s,number):
            s.state.rings[number] = at
