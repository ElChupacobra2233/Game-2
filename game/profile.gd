extends RefCounted
## Optional platform boundary. Local discoveries and ending reports outlive a shift or retry.
## A future Steamworks bridge can subscribe to achievement_unlocked and replay keys() at sign-in.
signal achievement_unlocked(id:String)
signal write_failed
const BADGES := {
	"ON_DUTY":["Three dry rooms","Complete Kit’s overnight handover."],
	"OVERDUB":["Second pressing","Compare a changed tape with an earlier version."],
	"PINPOINT":["One bell, two sirens","Mark the crossing and complete an interception."],
	"CATWALK":["Six minutes on foot","Get oxygen across the pipe catwalk."],
	"NO_VACANCY":["No vacancy","Turn over all three dry rooms to a field clinic."],
	"PARTY_LINE":["Collect call","Hear someone who shouldn’t be at the payphone."],
	"SEEN":["No reflection","See the visitor at the flooded motor pool."],
	"ARCHIVIST":["File copy","Trace the old register to its test pair."],
	"MONITOR":["Nine minutes of tape","See the other desk on camera."],
	"RELIEF":["Taking relief","Look back into the building from the wrong side."],
	"ALL_CLEAR":["All accounted for","Bring the passengers, the patient and the volunteer through."],
	"READBACK":["First entry","Finish the incident with a readback and no losses."],
}
var store
var earned:Dictionary
var reports:Dictionary
var dirty := false
var opened := false

func setup(record) -> void:
	store = record
	var data:Dictionary = store.read("casebook")
	earned = data.get("earned",{})
	reports = data.get("reports",{})
	opened = true

func unlock(id:String) -> void:
	if not opened or not BADGES.has(id) or earned.has(id): return
	earned[id] = true
	dirty = true
	achievement_unlocked.emit(id)

func observe(shift,items:Dictionary) -> void:
	var state:Dictionary = shift.state
	if state.warmup: unlock("ON_DUTY")
	if state.changed>0 and state.seen.has("compare"): unlock("OVERDUB")
	if state.seen.has("intercepted"): unlock("PINPOINT")
	if state.medic_route=="catwalk" and state.seen.has("oxygen"): unlock("CATWALK")
	if state.medic_route=="clinic" and state.seen.has("oxygen"): unlock("NO_VACANCY")
	if state.seen.has("archive") and state.seen.has("dead_air"): unlock("ARCHIVIST")
	if state.seen.has("double"): unlock("RELIEF")
	if items.get("witnessed",false): unlock("SEEN")
	if state.bus_result=="saved" and state.medic_result=="saved" and state.relay_result=="saved": unlock("ALL_CLEAR")
	if shift.ending_id=="first_entry": unlock("READBACK")
	if shift.ending_id!="" and not reports.has(shift.ending_id):
		reports[shift.ending_id] = shift.ending
		dirty = true
	flush()

func flush() -> void:
	if dirty and opened:
		dirty = not store.write("casebook",{"earned":earned,"reports":reports})
		if dirty: write_failed.emit()
