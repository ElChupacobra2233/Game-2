extends RefCounted
## The county board repeats a gesture, not a sound recording. Each row is
## only a known equipment ID and the shift clock at the moment it sounded.
## No key, number, document identity, player text or input device is stored.
const WEIGHT := {"lamp":10,"cassette":8,"rewind":8,"page_down":6,"sit":3,"rise":3,"pickup":1}
const SPAN := 4.8
const MIN_GAP := .16
const MAX_EVENTS := 4
const FIRST_RING := 960.0
const LAST_TICK := .5
var data: Dictionary = {}

func _seconds(t:float) -> float:
    # The introductory clock runs four times as fast as the actual gesture.
    return minf(t,FIRST_RING)*.25 + maxf(0.,t-FIRST_RING)

func _number(value) -> float:
    if (value is float or value is int) and is_finite(float(value)) and value>=0. and value<=13500.:
        return float(value)
    return -1.

func _clean(entries) -> Array:
    if not entries is Array or entries.size()>MAX_EVENTS:
        return []
    var result := []
    var last := -1.
    for e in entries:
        if not e is Dictionary or not e.get("id") is String or not WEIGHT.has(e.id):
            return []
        var at := _number(e.get("at"))
        if at<0. or _seconds(at)-last<MIN_GAP:
            return []
        last = _seconds(at)
        result.append({"id":e.id,"at":at})
    if not result.is_empty() and last-_seconds(result.front().at)>SPAN:
        return []
    return result

func setup(snapshot:Variant={}) -> Dictionary:
    # Restored directors keep a reference to this exact mutable dictionary.
    data = snapshot if snapshot is Dictionary and not snapshot.is_typed() and not snapshot.is_read_only() else {}
    var previous := _number(data.get("observed"))
    var complete: bool = data.get("done",false) is bool and data.get("done",false)
    var recent := _clean(data.get("recent"))
    var source := _clean(data.get("source"))
    data.clear()
    data.observed = previous
    data.done = complete
    data.recent = [] if complete else recent
    data.source = [] if complete or _score(source)==0 else source
    return data

func _score(events:Array) -> int:
    if events.size()<2:
        return 0
    var distinct := {}
    for e in events:
        distinct[e.id]=true
    # Repeated pickups alone would merely double the existing dial scare.
    if distinct.size()==1 and not distinct.has("lamp"):
        return 0
    var score := events.size()
    for id in distinct:
        score+=WEIGHT[id]
    return score

func record(shift,id:String) -> void:
    if not shift.state.get("campaign",false) or not WEIGHT.has(id):
        return
    if data.is_empty():
        setup()
    var t:float = shift.time
    if data.done or t>=shift.book["self"].at or _number(t)<0.:
        return
    var recent: Array = data.recent
    var now := _seconds(t)
    if not recent.is_empty() and now-_seconds(recent.back().at)<MIN_GAP:
        return
    while not recent.is_empty() and (recent.size()>=MAX_EVENTS or now-_seconds(recent.front().at)>SPAN):
        recent.pop_front()
    recent.append({"id":id,"at":t})
    # Prefer physical switches and paper. On a tie, the most recent gesture
    # wins. Keep the original event times, including the player's hesitation.
    var score := _score(recent)
    if score>0 and score>=_score(data.source):
        data.source = recent.duplicate(true)

func frame(shift,free:bool) -> Array:
    if not shift.state.get("campaign",false):
        return []
    if data.is_empty():
        setup()
    if data.done:
        return []
    var t:float = shift.time
    var transmission:float = shift.book["self"].at
    var stamp:float = transmission + shift.LEAD
    var previous:float = data.observed
    data.observed = t
    if t<stamp:
        return []
    # A missed stamp is consumed. Standby, a stale restore and an occupied
    # line cannot defer a scare to the middle of the next emergency.
    data.done = true
    var source:Array = data.source
    data.source = []
    data.recent = []
    if previous<0. or previous>=stamp or t-previous>LAST_TICK or not free:
        return []
    # Keep the door clear for a completed whisper right at the cutoff.
    if shift.state.get("knock_eta",-1.) >= stamp and shift.state.seen.has("heard_self"):
        return []
    if shift.state.flags.get("self_standby",false) or not shift.state.results.has("self"):
        return []
    if shift.ringing!="" or shift.state.contact!="" or not shift._ready_to_wait():
        return []
    if source.size()<2 or source.back().at>=transmission:
        return []
    var sequence := []
    var first := _seconds(source.front().at)
    for e in source:
        sequence.append({"id":e.id,"at":_seconds(e.at)-first})
    return sequence
