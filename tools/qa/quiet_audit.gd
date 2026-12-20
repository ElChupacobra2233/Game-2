extends RefCounted
## Passive sampling during the continuous campaign route. A rainstorm, ordinary
## building noise and already changed props can persist. Count new disturbances,
## active performances and dispatch work conservatively, even out of sight.
## All durations use play seconds. The first sixteen clock minutes take four.

const MINIMUM := 90.
const TAIL := 3.
const CHANGES := ["tracks","stencil","visitor","pursuit","answered","filed","tuning","returned","punched"]

class Intervals:
	var began := -1.
	var last := 0.
	var resume := 0.
	var longest := 0.
	var total := 0.
	var long_spans := 0
	var rows := []

	func close() -> void:
		if began<0.: return
		var length := last-began
		longest=maxf(longest,length)
		if length>MINIMUM:
			rows.append([began,last])
			total+=length
			if length>180.: long_spans+=1
		began=-1.

	func sample(now:float,busy:bool) -> void:
		# Stop at the previous observed frame. Never credit a jump or
		# the frame that first contains a word, movement or light.
		if busy or now-last>1. or now<last:
			close()
			resume=now+TAIL
		elif began<0. and now>=resume:
			began=now
		last=now

var ordinary:=Intervals.new()
var unscored:=Intervals.new()
var events:Dictionary={}
var ended:=false
var revisions:=0
var interruptions:=0
var _previous:Dictionary={}
var _pulse:=false
var _fast:=false
var _chapter:=1

func _event(key:String) -> void:
	_pulse=true
	events[key]=events.get(key,0)+1

func _change(key:String,value:Variant) -> void:
	if _previous.has(key) and _previous[key]!=value:
		_event(key)
	_previous[key]=value

func _watch(signal_ref:Signal,key:String,arguments:int=0) -> void:
	var action:=_event.bind(key)
	signal_ref.connect(action.unbind(arguments) if arguments else action)

func begin(game,fast:bool) -> void:
	_fast=fast
	_watch(game.shift.trace,"trace",1)
	_watch(game.shift.alert,"alert",1)
	_watch(game.shift.effect,"desk_fx",1)
	_watch(game.dialogue.started,"utterance",3)
	_watch(game.director.sound,"director",1)
	_watch(game.director.entry.strike,"inside",1)
	_watch(game.director.entry.reply,"outside",1)
	_watch(game.director.entry.text_arrived,"service")
	_watch(game.station.visitor_turned,"chair")
	_watch(game.station.punch_impact,"punch")
	_watch(game.sound.signature_used,"touch",1)
	# A skipped or suppressed alert can still correspond to a change in
	# the room. Read the actual props each frame in addition to the pulses.
	sample(game,0.)

func sample(game,now:float) -> void:
	if ended: return
	var director=game.director
	var shift=game.shift
	var state:Dictionary=shift.state
	var sound=game.sound
	_change("ring",shift.ringing)
	_change("plate",director.entry.data.stage)
	_change("claim",state.coat.stage)
	_change("test",state.lamp.stage)
	_change("photograph",shift.horror>=2)
	_change("cup",state.seen.has("double"))
	_change("headlights",director.window.data.stage)
	_change("memory",sound.memory_playing())
	_change("lot",game.storm._figure.visible)
	_change("camera3",game.video.live)
	for flag in CHANGES:
		_change(flag,director.memory.get(flag,false))
	if revisions!=state.changed:
		revisions=state.changed
		_event("revision")
	if now<ordinary.last or now-ordinary.last>1.:
		interruptions+=1
	var work:bool=(game.mode!="play" or game.standing_by or game.modal!="" or game.items.receiver!=""
		or game.dialogue.busy() or shift.ringing!="" or game.silence>0. or sound._brief_quiet
		or state.lamp.stage in ["ridge","seen","lot","booth"])
	var performance:bool=(director.window.active() or director.pair.playing or director.routine.showing()
		or sound.memory_playing() or game.video.live or game.storm._figure.visible
		or game.station.replacement.visible or game.station.threshold.contact!=Vector4.ZERO)
	var busy:bool=_pulse or work or performance
	ordinary.sample(now,busy)
	if not _fast:
		# Stream players run on the audio device clock. Their occupied
		# durations are meaningful only on a real-time route.
		var music=sound._score
		unscored.sample(now,busy or sound._speaking() or music._score.playing or music._accent.playing)
	_pulse=false
	if shift.chapter!=_chapter:
		_chapter=shift.chapter
		print("QUIET AUDIT  chapter ",_chapter,"  completed ordinary gaps >90s ",ordinary.rows.size())

func _clock(play:float) -> String:
	var shift_seconds:=play*4. if play<240. else play+720.
	var t:=(85620+floori(shift_seconds))%86400
	return "%02d:%02d:%02d"%[t/3600,t/60%60,t%60]

func _report(key:String,periods:Intervals) -> void:
	periods.close()
	print("QUIET AUDIT  %s  >90s=%d  >180s=%d  longest=%.1fs  total over 90s=%.1fs"%[
		key,periods.rows.size(),periods.long_spans,periods.longest,periods.total])
	var block:=PackedStringArray()
	for span in periods.rows:
		block.append("%s–%s (%.1fs)"%[_clock(span[0]),_clock(span[1]),span[1]-span[0]])
		if block.size()==5:
			print("QUIET AUDIT  ",key,"  ","  ".join(block))
			block.clear()
	if not block.is_empty():
		print("QUIET AUDIT  ",key,"  ","  ".join(block))

func finish() -> void:
	if ended: return
	ended=true
	var run:="rehearsal" if _fast else "real time"
	print("QUIET AUDIT  %s  measured=%.1fs  unsampled jumps=%d  tape revisions=%d"%[
		run,ordinary.last,interruptions,revisions])
	print("QUIET AUDIT  Excludes dispatch, voices, rings, menus, new changes and live anomalies +3s. Ordinary weather, building noise and static evidence remain.")
	_report("ORDINARY",ordinary)
	if not _fast:
		_report("UNSCORED",unscored)
	else:
		print("QUIET AUDIT  UNSCORED requires --realtime")
	print("QUIET AUDIT  event edges and cues ",events)
