extends RefCounted
## A private test of the station's inside intercom plate. Only the dry contact
## records the two intervals. The outside can repeat them even when isolated.
## Every time is station time. Pausing, closing a menu and restoring a save
## cannot shift a tap or create a second message from Lyle.
signal strike(number:int)
signal reply(number:int)
signal text_arrived
signal matched
const INITIAL := {
	"stage":"idle","scheduled":-1.0,"asked":false,"armed":-1.0,"taps":[],
	"auto":false,"route":"","echo":-1.0,"heard":0,"quiet":0.0
}
const INVITE := 2040.0 # 00:21:00
const QUIET := 7.5
const CABINET := preload("res://sim/shift.gd").CABINET
const END := 2418.0 # leave room for the exchange report
const MIN_GAP := .25
const MAX_GAP := 2.0
const ASSIST := [0.,.39,1.66]
var data:Dictionary

func setup(snapshot:Dictionary) -> void:
	data=snapshot
	for key in INITIAL:
		if not data.has(key): data[key]=[] if key=="taps" else INITIAL[key]

func available() -> bool:
	return data.stage not in ["idle","expired"]

func brief() -> String:
	match data.stage:
		"invited": return "New text   /   L. Fitch, line service"
		"armed": return "Door plate   /   Test instructions"
		"local": return "Door plate   /   Test report"
		"matched": return "Door plate   /   Outside contact"
	return "Door plate   /   Service log"

func task(primary:String) -> String:
	# Unread records in the cabinet stay ahead of an optional test.
	if not primary.begins_with("On watch.") or primary==CABINET: return primary
	match data.stage:
		"invited": return "Optional • Read Fitch’s service message on the CRT."
		"armed": return "Tap the metal plate three times by the front door."
		"local": return "Check the door test on the CRT. Fitch is waiting."
	return primary

func _gaps() -> String:
	return "%d / %d ms" % [roundi(1000*(data.taps[1]-data.taps[0])),roundi(1000*(data.taps[2]-data.taps[1]))]

func page(s) -> String:
	var rows:=PackedStringArray(["WEST BENCH 14     /   SERVICE","-----------------------------"])
	match data.stage:
		"invited":
			if data.asked:
				rows.append_array(["L FITCH  /  "+s._clock(data.scheduled,true),"","A WOMAN GIVING AN ADDRESS.","SHE GETS AS FAR AS FOURTEEN","THEN SHE STARTS AGAIN.","","CAN YOU TEST THE DOOR BOX?"])
			else:
				rows.append_array(["L FITCH  /  "+s._clock(data.scheduled,true),"","YOUR DOOR MIKE IS OPEN ON","MY TEST PAIR. WATER IN IT","I THINK. CAN WE CHECK THE","INSIDE CONTACT?"])
		"armed":
			rows.append_array(["L FITCH  /  TEST IN PROGRESS","","TAP THREE TIMES ON THE","PLATE BY THE HINGES.","PUT A GAP IN SOMEWHERE SO","I KNOW IT'S YOU.","","CHECK BACK HERE AFTER."])
		"local":
			rows.append_array(["INSIDE  3    "+s._clock(data.taps[0],true),"GAPS    "+_gaps(),"REMOTE  0","","L FITCH / NOTHING AT MY END.","KEEP YOUR TIMING PRIVATE.","I CAN PULL BOTH LEADS."])
		"filed","matched":
			rows.append_array(["INSIDE   "+s._clock(data.taps[0],true),"GAPS     "+_gaps(),"","LEADS   "+("BOTH DISCONNECTED" if data.route=="cut" else "MONITOR ONLY")])
			if data.stage=="matched":
				rows.append_array(["OUTSIDE  "+s._clock(data.echo,true),"GAPS     "+_gaps(),"NO TRANSMISSION" if data.route=="cut" else "L FITCH / I GOT THOSE."])
			else: rows.append_array(["OUTSIDE  NO CONTACT","","LOCAL COPY RETAINED"])
	return "\n".join(rows)

func options() -> Dictionary:
	var result:={}
	match data.stage:
		"invited":
			if not data.asked: result["entry:ask"]="What can you hear?"
			result["entry:arm"]="Start the local test"
		"armed":
			result["entry:go"]="Step away from the CRT"
		"local":
			result["entry:cut"]="Disconnect both leads"
			result["entry:monitor"]="Leave the monitor connected"
	result["back_log"]="[ Return to call records ]"
	return result

func select(id:String,s) -> void:
	if not options().has(id): return
	match id:
		"entry:ask": data.asked=true
		"entry:arm":
			data.stage="armed"
			data.armed=s.time
			s._log("Door test   /   3 taps on the inside plate")
		"entry:cut","entry:monitor":
			data.route=id.get_slice(":",1)
			data.stage="filed"
			s._log("Entry pickup   /   "+("BOTH LEADS OUT" if data.route=="cut" else "MONITOR ONLY"))

func tap(s,assist:bool=false) -> void:
	if data.stage!="armed" or data.auto or s.time>=END: return
	if assist:
		data.taps=[]
		data.auto=true
	_push(s,s.time)

func _push(s,at:float) -> void:
	if not data.taps.is_empty():
		var gap:float=at-data.taps.back()
		if gap<MIN_GAP-.00001: return
		if gap>MAX_GAP+.00001: data.taps.clear()
	data.taps.append(at)
	strike.emit(data.taps.size())
	if data.taps.size()==3:
		data.auto=false
		data.stage="local"
		s._log("Door plate   /   3 taps   /   "+_gaps())

func leave_plate() -> void:
	if data.stage=="armed":
		data.auto=false
		data.taps.clear()

func listening(s,free:bool,on_plate:bool) -> void:
	if data.echo>=0:
		if data.heard>=3: return
		if s.time>=data.echo+data.taps[data.heard]-data.taps.front():
			_respond(s)
		return
	if data.stage in ["expired","filed"]: return
	if s.time>=END:
		if data.stage=="local":
			data.stage="filed"
			data.route="monitor"
			s._log("Entry pickup   /   Left on monitor")
		else:
			leave_plate()
			data.stage="expired"
		return
	if data.stage=="armed" and on_plate and not data.taps.is_empty():
		if data.auto:
			var due:float=data.taps[0]+ASSIST[data.taps.size()]
			if s.time>=due: _push(s,due)
		elif s.time-data.taps.back()>MAX_GAP+.00001:
			data.taps.clear()
		return
	if data.stage!="idle" or s.time<INVITE or s.time>END-75.: return
	var ready:bool=free and s.state.read.has("relay") and s._relay_safe()
	data.quiet=data.quiet+maxf(0.,s.time-maxf(INVITE,data.scheduled)) if ready and data.scheduled>=INVITE else 0.
	data.scheduled=s.time
	if data.quiet>=QUIET:
		data.stage="invited"
		s._log("L. Fitch   /   Door box fault. Message on the CRT.")
		text_arrived.emit()

## When Fitch will write if nobody keeps him, and when his offer lapses. For
## whoever hurries the clock.
func due(s) -> float:
	if data.stage=="invited" and s.time<END: return END
	if data.stage!="idle" or not s.state.read.has("relay") or not s._relay_safe(): return INF
	var at:float = maxf(INVITE,s.time)+QUIET-data.quiet
	return at if at<=END-75. else INF

## A test she has started runs out by the clock, and the outside repeats the
## pattern in seconds of the shift. Both keep their time.
func running() -> bool:
	return data.stage in ["armed","local"] or data.echo>=0 and data.heard<3

func return_signal(s) -> bool:
	if data.echo>=0: return true
	if data.taps.size()!=3: return false
	if data.route=="": data.route="monitor"
	data.echo=s.time
	_respond(s)
	return true

func _respond(s) -> void:
	data.heard+=1
	reply.emit(data.heard)
	if data.heard==3:
		data.stage="matched"
		s._log("Outside plate   /   3 taps   /   "+_gaps())
		matched.emit()

func status() -> String:
	match data.stage:
		"armed":
			if data.auto: return "Playing test pattern"
			return "Tap three times. Leave 0.25 to 2 seconds between taps."
		"local": return "Three contacts recorded. Check the CRT for Fitch’s reply."
		"filed": return "Both leads disconnected." if data.route=="cut" else "Monitor connected. Test complete."
		"invited": return "Incoming service message. Arm the test at the CRT."
		"matched": return "Three contacts registered outside. The gaps match."
	return "Inside contact. Test circuit idle."
