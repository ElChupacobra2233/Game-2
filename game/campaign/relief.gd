extends RefCounted
## One ruling for the desk recording and the ending. At 03:23 the siren is
## still live, so listen to the current carrier and project its pending loss.
## At 03:32 that result is already counted. No prediction writes to the shift.

const OUTCOMES := ["low_count","relief","staffed","chorus","long_book","county_line","lost_station"]

static func _valley(s) -> bool:
    return s._flag("lower_safe") and s._flag("shelter_empty")

static func _reverse(s) -> bool:
    return s.state.patch[5]==5 and s.state.patch[4]==6

static func _county(s) -> bool:
    return s.state.patch[4]==5 and s.state.patch[5]==6

static func verdict(s) -> String:
    var losses: int = s.state.casualties
    var warning: bool = s._flag("warning_sent")
    if "warning" in s.state.active:
        warning = s._solved("warning")
        if not warning:
            losses += int(s.book.warning.count)
    if losses >= 15 or (not s._flag("lower_safe") and not s._flag("shelter_empty")):
        return "low_count"
    if s.state.door_reply=="open" and not s._flag("dispatch_proof"):
        return "relief"
    if _valley(s) and _reverse(s) and s._evidence() >= 2:
        return "staffed"
    if s._predicted("old_carrier") and s._flag("names_saved"):
        return "chorus"
    if _valley(s) and warning and _county(s) and s.state.power:
        if s._evidence()>=4 and s._flag("names_saved") and s._flag("dispatch_proof") and s._flag("wren_found") and losses<=2 and s._flag("door_held"):
            return "long_book"
        return "county_line"
    if s._flag("shelter_empty") or warning:
        return "county_line" if s._flag("dispatch_proof") else "relief"
    return "lost_station"

# This choice concerns the person on the other end. The casualty and
# circuit ruling is exactly the same if a prepared operator walks away.
static func can_read_back(s) -> bool:
    return "last" in s.state.active and s.state.results.has("warning") and (
        s._seen("listened:last:c6_last_safe") and verdict(s)=="long_book")

static func attendance(s) -> String:
    if s._seen("ruth:readback"):
        return "readback"
    for take in s.state.originals.get("last",[]):
        if s._seen("listened:last:"+take):
            return "listened"
    return "unattended"

static func wiring(s) -> String:
    var lines := PackedStringArray()
    for idx in [4,5]:
        var output: int = s.state.patch[idx]
        lines.append(s.SOURCES[idx] + "/" + (s.OUTPUTS[output-1] if output else "OPEN"))
    return "   ".join(lines)

static func warning_hint(s) -> String:
    if s._predicted("old_carrier"):
        return "At 03:25:45 the line stays with OLD. See Camera 4 for another carrier."
    if s.time>=s._deadline("warning")-30.0:
        return "Hold the warning through 03:25:45. Then the last pair is yours."
    return "Keep the siren live through 03:25:45. Ask 0009 about the other carrier."

static func wait_label(s) -> String:
    if "warning" in s.state.active:
        if s._predicted("old_carrier"):
            return "Leave OLD on the line • 03:25:45"
        return "Hold tower through 03:25:45"
    if not s.state.read.has("last"):
        return "Hold through final stamp"
    match verdict(s):
        "staffed": return "Stay on duty • hold until 03:32"
        "chorus": return "Leave the line open • 03:32"
    if _county(s) and s.state.power:
        return "File your desk tape • 03:32"
    return "Keep this circuit until 03:32"

static func dispatch_hint(s) -> String:
    var late: bool = s.time>=s.FINISH-30.0
    if not s._solved("last"):
        if _county(s) and not s.state.power:
            return "The county pair is connected. Restore power at the hall breaker."
        if late:
            return "Last stamp at 03:32. Check the circuit instructions on Relief."
        if _reverse(s) and s._evidence()<2:
            return "Two records needed. Check the old register and relief test, or call 5036."
        return "Choose which voice to record. Read Relief or call Lyle on 5036 before 03:32."
    var projected := verdict(s)
    if can_read_back(s):
        return "The county copy is ready. Stay on the CRT to read a name back, or file it as it stands."
    if projected=="low_count":
        return "The valley roll is still short. You can choose which voice goes on tape at 03:32."
    if s.state.door_reply=="open" and not s._flag("dispatch_proof"):
        return "Relief already signed your sheet. The tape can still show who was here."
    if late:
        if projected=="staffed":
            return "OLD on tape. You stay on duty at 03:32."
        if projected=="chorus":
            return "The old line is still open. Hold through 03:32 to let the valley answer."
        if _county(s) and s.state.power:
            return "Your desk tape goes on file at 03:32. Hold or switch the cords."
        return "Last stamp at 03:32. No relief crew can take the handover."
    if projected=="staffed":
        return "OLD on tape. You stay on duty. Ask Lyle on 5036 how to leave before 03:32."
    if projected=="chorus":
        return "The old line stayed open after the siren. Ask 0009 who else can answer."
    if _reverse(s) and not _valley(s):
        var place := "Grange" if not s._flag("shelter_empty") else "lower bank"
        return "No relief from the %s. Ask Lyle on 5036 about the county copy." % place
    if not s._flag("warning_sent"):
        return "The siren never carried. Hold this circuit or ask Lyle on 5036 about staying."
    if not _valley(s):
        return "The county can keep the tape. A road is still cut off. Check with Lyle on 5036."
    return "Your voice goes to the county at 03:32. Ask 5036 what reversing the cords costs."
