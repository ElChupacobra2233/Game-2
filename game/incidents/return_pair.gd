extends RefCounted
## The recorder only sees the four keys of an in-world local call. An on-hook
## repeat is evidence, never a second order to the town. Replays can't dial.
signal tone(id:String)
signal noise(label:String)
signal filed(number:String,at:float)
signal compared
const LEAD := 540.
const SUBSCRIBERS := ["2174","3103","6211","0188","0009","5036","6550","4419","4170","4820","0037","1406"]
var reel := {}
var shown:bool:
	get: return reel.get("filed",false)
var playing := false
var digits := ""
var key := -1
var _at := 0.
var _age := 0.
var _pressed := 0.
var _index := 0
var _repeat := false
var _manual := false
var _tail := false

func setup(data:Dictionary) -> void:
	stop()
	reel=data
	if not reel.has("draft"): reel.draft=[]

func key_time(index:int,at:float) -> void:
	if reel.has("stamp"): return
	# The digit at this index may be replacing a correction, even after loading
	# an earlier build whose save omitted the first key timings.
	var draft:Array=reel.draft
	while draft.size()>index: draft.pop_back()
	while draft.size()<index: draft.append(at)
	draft.append(at)

func submit(number:String,at:float) -> void:
	if reel.has("stamp") or at<960.0 or not number in SUBSCRIBERS: return
	var draft:Array=reel.draft
	if draft.size()!=4 or at-draft[0]>LEAD: return
	reel.stamp=draft[0]
	reel.number=number
	reel.ticks=[]
	for t in draft: reel.ticks.append(t-reel.stamp)
	reel.draft=[]

func stop() -> void:
	playing=false
	digits=""
	key=-1
	_pressed=0.
	_index=0
	_age=0.
	_tail=false

func _start(at:float,other:bool,manual:bool) -> void:
	stop()
	_at=at
	_manual=manual
	_repeat=other
	playing=true

func audition(at:float,other:bool) -> void:
	if shown: _start(at+.18,other,true)

## When the idle pair dials the number back, if it still has to.
func repeats_at() -> float:
	return reel.stamp+LEAD if reel.has("stamp") and not shown else INF

func frame(dt:float,shift,free:bool,studying:bool,voice:bool) -> void:
	if not reel.has("stamp"): return
	var due:float=reel.stamp+LEAD
	var available:bool=shift.ringing=="" and not voice and shift.ending==""
	if not shown and shift.time>=due:
		# The log captures a repeat during standby or other work, but the
		# audible anomaly never covers an incoming call or steals its controls.
		if shift.state.changed<=0:
			reel.erase("stamp")
			return
		reel.filed=true
		filed.emit(reel.number,due)
		if free and available and shift.time-due<.4 and shift.horror<4:
			_start(due,true,false)
	if not playing: return
	if not available or not (studying if _manual else free):
		stop()
		return
	_age=shift.time-_at
	_pressed-=dt
	if _pressed<=0: key=-1
	if _age<0: return
	# Extremely fast or overlapping keypresses still sound in order.
	if _index<4:
		if _age<reel.ticks[_index] or (_pressed>-.028 and _index>0): return
		var value:String=reel.number[_index]
		digits+=value
		key=int(value)
		_pressed=.11
		_index+=1
		if _index==1 and not _manual: noise.emit("[ Dial tones from the beige phone. ]")
		tone.emit(("echo_" if _repeat else "dial_")+value)
		return
	if _pressed>-.49: return
	if not _tail:
		_tail=true
		if _repeat:
			tone.emit("line_breath")
			noise.emit("[ A breath against the mouthpiece. ]")
		if _manual:
			reel.heard=int(reel.get("heard",0))|(2 if _repeat else 1)
			if reel.heard==3: compared.emit()
	if _pressed < -2.55: stop()

func page(shift) -> String:
	var rows:=PackedStringArray()
	rows.append("LINE EXCEPTION   /   EXT 01")
	rows.append("SET    "+shift._clock(reel.stamp,true)+"   OFF HOOK")
	rows.append("PAIR   "+shift._clock(reel.stamp+LEAD,true)+"    ON HOOK")
	rows.append("----------------------------")
	var slow:bool=reel.ticks[-1]>=10.0
	rows.append("      DIGITS      GAPS (s)" if slow else "      DIGITS      GAPS (ms)")
	var gaps:=PackedStringArray()
	for i in range(1,4):
		var gap:float=reel.ticks[i]-reel.ticks[i-1]
		gaps.append(("%.2f"%gap) if slow else str(roundi(1000*gap)))
	var figures:String="  "+reel.number+"   "+" ".join(gaps)
	rows.append("SET "+figures)
	rows.append("PAIR"+figures)
	rows.append("")
	rows.append(("PAIR > " if _repeat else "SET  > ")+digits if playing else "NO CONNECTION ON PAIR")
	return "\n".join(rows)
