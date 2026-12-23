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
	"IDLE_PAIR":["Off the hook","Compare both sets of tones in a line exception."],
	"PARTY_LINE":["Collect call","Hear someone who shouldn’t be at the payphone."],
	"SEEN":["No reflection","See the visitor at the flooded motor pool."],
	"ARCHIVIST":["File copy","Trace the old register to its test pair."],
	"MONITOR":["Nine minutes of tape","See the other desk on camera."],
	"RELIEF":["Taking relief","Look back into the building from the wrong side."],
	"ALL_CLEAR":["All accounted for","Save the passengers, the patient and Tess."],
	"READBACK":["First entry","Finish the incident with a readback and no losses."],
	"DUPLICATE":["Two originals","Compare both copies of a record in Personal Effects."],
	"CONTACT":["No transmission","Hear the outside plate answer a private test."],
	"PAYROLL":["Double time","Compare two different punches on your time card."],
	"OVERCOAT":["Claim 582","Hold the wet and dry copies up to the light."],
	"C2":["Same counter","Match a Fir Bend question to the reply on tape."],
	"EXHIBITS":["County property","Read all six sheets in the flood duty binder."],
	"CROSSBAR":["Second board","Bridge a line to the tower."],
	"FIELDWORK":["Watch commander","See the spur, the grange, the dam and the tower."],
	"NAMES":["Return postage","Restore the erased names to the inquest."],
	"IDENT":["Inside the collar","Find Wren Snow."],
	"TRANSMIT":["Six minutes for the chairs","Send the warning while the shelter is emptying."],
	"DAYBREAK":["Last relief","Work the desk through 3:32 AM."],
	"NO_LOSS":["In their own hand","Finish the extended shift without a casualty."],
	"TWO_VOICES":["Both lines open","File three distinct extended shift reports."],
}
const EXTENDED_ONLY:=["DUPLICATE","OVERCOAT","C2","EXHIBITS","CROSSBAR","FIELDWORK","NAMES","IDENT","TRANSMIT","DAYBREAK","NO_LOSS","TWO_VOICES"]

func available_badges(full:bool)->Array:
	var ids:=BADGES.keys()
	if not full:
		for id in EXTENDED_ONLY: ids.erase(id)
	return ids

func file_count(full:bool)->int:
	var count:=0
	for id in available_badges(full):
		if earned.has(id): count+=1
	return count

func report_ids(night:bool)->Array:
	var result:=[]
	for key in reports:
		if key is String and key.begins_with("night/")==night and reports[key] is String: result.append(key)
	return result

func has_file(full:bool)->bool:
	return file_count(full)>0 or not report_ids(false).is_empty() or (full and not report_ids(true).is_empty())

var store
var earned:Dictionary
var reports:Dictionary
var dirty := false
var refused := false	# She has been told. The clock tries again every second.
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
	# Older saves use "compare" for opening one tape on the CRT. Keep
	# that navigation history independent of the two-take discovery.
	if not earned.has("OVERDUB"):
		for id in state.originals:
			if state.seen.has("compared:"+id):
				unlock("OVERDUB")
				break
	if state.seen.has("intercepted"): unlock("PINPOINT")
	if state.medic_route=="catwalk" and state.seen.has("oxygen"): unlock("CATWALK")
	if state.medic_route=="clinic" and state.seen.has("oxygen"): unlock("NO_VACANCY")
	if state.seen.has("archive") and state.seen.has("dead_air"): unlock("ARCHIVIST")
	if state.seen.has("double"): unlock("RELIEF")
	if items.get("witnessed",false): unlock("SEEN")
	if state.bus_result=="saved" and state.medic_result=="saved" and state.relay_result=="saved": unlock("ALL_CLEAR")
	if shift.ending_id=="first_entry": unlock("READBACK")
	var extended:bool = state.get("campaign",false)
	if extended:
		if state.seen.has_all(["roster","routes","gates","pairs","inquest","relief"]): unlock("EXHIBITS")
		if state.get("coat",{}).get("stage","blank") in ["matched","kept","sent","kit","other","filed"]: unlock("OVERCOAT")
		if state.flags.get("dub_matched",false): unlock("C2")
		if 3 in state.patch: unlock("CROSSBAR")
		if state.seen.has_all(["camera:1","camera:2","camera:3","camera:4"]): unlock("FIELDWORK")
		if state.flags.get("names_saved",false): unlock("NAMES")
		if state.flags.get("wren_found",false): unlock("IDENT")
		if state.flags.get("warning_sent",false) and state.flags.get("shelter_empty",false): unlock("TRANSMIT")
		if shift.ending_id!="":
			unlock("DAYBREAK")
			if state.casualties==0: unlock("NO_LOSS")
	if shift.ending_id!="":
		var key:String = ("night/" if extended else "")+shift.ending_id
		if not reports.has(key):
			reports[key] = shift.ending
			dirty = true
			var nights:=0
			for entry in reports:
				if entry.begins_with("night/"): nights+=1
			if nights>=3: unlock("TWO_VOICES")
	flush()

func flush() -> void:
	if dirty and opened:
		dirty = not store.write("casebook",{"earned":earned,"reports":reports})
		if dirty and not refused: write_failed.emit()
		refused = dirty
