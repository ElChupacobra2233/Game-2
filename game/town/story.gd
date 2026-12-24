extends RefCounted
## The engine of the new night. It knows no story: night.gd extends it and says
## in on(event) what happens. To the host it looks like sim/shift.gd.
##
## state is what is true, for everybody to read. works is what is going on: who is
## speaking, which phone rings, how far the clocks still have to jump. Both are
## saved, so a save may fall on any moment, and after a load everything goes on
## where it was. The night has nothing to ask for again.
##
## What on(event) hears:
##	begin                the night starts, or a beat after go(). After a load only when the
##	                     save was made while on() was at work, by checkpoint.emit()
##	heard:<scene>        once for every say(): spoken to its end, skipped or cut off. Only
##	                     hanging up on whoever speaks brings "hangup" and nothing else.
##	                     After a call on the red phone it comes when the silence is over
##	use:<thing>          red and beige when they are lifted, speaker, map, sheet, door ...
##	hangup               a receiver has gone down, whoever wanted it
##	dial:<number>   pin:<area>   say:<answer>   look:<thing>   did:<deed>   help
##	there:<place>   home   place:<word>
##	clacked              the last minute that was asked for has jumped
##	clock:dawn           the hands have run round to the morning, see run_clock()
##	still:<seconds>      1 2 3 4 5 10 12 20 40 60 120 seconds in which nobody spoke, no clock jumped
##	                     and nothing in state has changed
##
## When something the player does brings the night on to its next step, whoever was
## still asking for it breaks off.

signal line(id: String, speaker: String, caption: String)
signal alert(message: String)
signal effect(id: String)
signal trace(id: String)
signal checkpoint
signal chapter_changed(index: int, title: String)
signal dropped	# The other end has hung up. The host lays the receiver down and says so.
signal hush(scenes: Array)	# Nobody says these any more. They leave the queue without a report.
signal travel(way: String)	# The player goes there without having used a door.

const LINES := "res://town/lines.json"
const TAPES := "res://sim/lines.json"	# Recordings of the old night, by their old names.
const EVENING := 13	# Minutes from the first second of the night to midnight.
const JUMP := .55	# Seconds from one minute to the next in a clack.
const LONGEST := 4.	# Many minutes rattle by faster, so that no jump takes longer.
const WAITS := 50.	# The second hand gets this far without a clack.
const HIGH_WATER := 11880.	# 03:05. The river comes up with the clocks until then.
const MORNING := 25380.	# 06:50. At the end the hands run round to there
const SWEEP := 12.	# in so many seconds,
const QUIET := 3.	# and for so long nothing is heard but the clock.
const STILL: Array[int] = [1,2,3,4,5,10,12,20,40,60,120]
const UNASKED: Array[int] = [30,75]	# Seconds of silence after which he helps without being asked.
const SILENT: Array[String] = ["door","opened","shut","open","out","ninth","dying","dead","lost"]	# But not in the last scene.
const BREATH := .9	# From the end of one call to the next bell.
const HOLD := 3.5	# After the last word on the red phone nobody speaks for so long,
const PENCIL := 1.4	# and after this much of it she writes down what she has heard.
const CALL_BACK := 2.4	# Until somebody she hung up on tries again.
const LOST := .5	# So long nobody speaks until a line is thought to be lost.
const LINES_ON_SHEET := 6
const NUMBERS := {"Voice":"0009","Cal":"2174","Ora":"6211"}
const DEEDS: Array[String] = ["use","did","pin","look","dial","place","there","home"]
## These voices stay where they are when the player goes somewhere else.
const FIXED: Array[String] = ["door","loudspeaker","intercom","headset","phone"]
const DEFAULTS := {
	# The host and the old rooms read these without asking first.
	"seen":{}, "records":{}, "originals":{}, "read":{}, "voice_log":{}, "rings":{}, "knells":{},
	"struck":{}, "held":{}, "choices":[], "penned":0, "ticking":"", "contact":"", "pin":"none",
	"changed":0, "skip":false, "filing":false, "warmup":false, "bus_readback":"", "medic_route":"",
	"bus_result":"", "medic_result":"", "relay_result":"", "knock_eta":-1., "door_reply":"",
	"power":true, "voice":"", "ending":"", "ending_id":"", "water":2.1,
	# The night, for places and hub to read. The host writes place and seated.
	"beat":"", "flags":{}, "place":"", "way":"", "seated":false, "pins":[], "aboard":[], "guests":[],
	"sheet":[], "pad":[], "last_red":"", "voice_name":"", "hands_free":false, "mains":true,
	"level":-1., "stood":0., "rain":-1., "first_part":false
}
const WORKS := {
	"due":["begin"], "midway":false, "saying":[], "offer":{}, "here":"", "stuck":0,
	"bells":[], "rung":0, "pause":0., "talk":{}, "leaves":false, "number":"", "hold":{},
	"jumps":0, "gap":JUMP, "wait":0., "running":false, "swept":0., "from":0.,
	"still":0., "goal":"", "helped":0, "nudged":0
}

# Read by the host. ------------------------------------------------------------
var time := 0.	# Seconds since 23:47. It never goes back.
var power := true
var horror := 0
var rain := .45
var ringing := ""
var line_notice := ""
var pending_red := ""
var incoming_number := ""
var called_back := ""
var knell := ""
var unwritten := false
var standby_ready := false
var ending := ""
var ending_id := ""
var remarks := PackedStringArray()
var objective := ""
var screen := ""
var history: Array = []
var town: Dictionary = {}	# A new object whenever something in state has changed.
var chapter := 1
var chapter_title := ""
var state: Dictionary = {}
var works: Dictionary = {}
var replaying := ""	# The scene that runs on the pocket recorder.
## The answers on the screen, {} for none. The host may empty it.
var offered: Dictionary:
	get: return works.offer.answers if works.offer and works.offer.place==state.place else {}
	set(value): offer(value)
## The line on the beige phone is on its loudspeaker and the receiver lies down.
var hands_free: bool:
	get: return state.hands_free
	set(value): _on_loudspeaker(value)
## 0 to 1, how far the river has come up. It follows the clocks unless the night
## sets it. What is seen of it changes only with a clack or behind her back.
var water: float:
	get: return state.level if state.level>=0. else clampf(time/HIGH_WATER,0.,1.)
	set(value): state.level = clampf(value,0.,1.)
## 0 to 1 while the hands run round to the morning.
var dawn: float:
	get: return smoothstep(0.,SWEEP,works.swept)

# Written by the host. ---------------------------------------------------------
var passes := true
var listening := false
var pair_repeats := INF
var host = null	# town/host.gd: speaking() heard(scene) remember() recall() town
var carries := []	# What she can have in her right hand in this game, "knife" and "axe". The host says it.

var _clips: Dictionary
var _rows := {}	# Every line by its name.
var _fresh: Dictionary	# What a new night begins with.
var _memory := {}	# For a night without a host.
var _live := false	# Events only gather until the host is ready to hear.
var _event := ""	# What on() is busy with.
var _handed := []	# Scenes that restored_speech() has given back to the host.
var _retry := false
var _silent := 0.
var _tries := 0
var _shiver := 0.
var _second := -1
var _known := 0

func _init() -> void:
	_clips = _book(TAPES)
	for book in [_book(LINES),lines()]: _clips.merge(book,true)
	for scene in _clips:
		for i in _clips[scene].size():
			var row: Dictionary = _clips[scene][i]
			if not row.has("id"): row.id = "%s_%d" % [scene,i]
			if not _rows.has(row.id): _rows[row.id] = row
	state = DEFAULTS.duplicate(true)
	works = WORKS.duplicate(true)
	_log("NIGHT DESK   /   15 NOV 1997")
	opening()
	_fresh = state.duplicate(true)
	_refresh()

static func _book(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var found: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return found if found is Dictionary else {}

# What a night fills in. -------------------------------------------------------

## Lines that a night brings along beside those of the script.
func lines() -> Dictionary: return {}

## Once for a new night, before anything else. There is no host yet.
func opening() -> void: pass

func on(_happened: String) -> void: pass

## One short sentence: what to do now. The place she is in is asked first.
func goal() -> String: return ""

## The event the story waits for now, "did:torch" or "pin:School|there:ride".
func waits_for() -> String: return ""

## Is this way shut now, although it is there? "exchange>poles" before the lines are clear.
func refuses(_way: String) -> bool: return false

## Has the story an answer to this just now? A pin in the wrong place has one.
func replies(_event: String) -> bool: return false

## How long nobody speaks after this call on the red phone, and what she writes meanwhile.
func silence(_scene: String) -> float: return HOLD
func jotted(_scene: String) -> String: return ""

## Does somebody wait for a pin in the map?
func wants_pin() -> bool: return "pin:" in waits_for()

## Up to three scenes: he asks back, names the spot, says it outright. "" is silence.
func hints() -> Array: return []

## The place she is in has nothing more to ask of her, whatever its goal says.
func over_here() -> bool: return false

# A night in which something can go wrong says so with these. ------------------

## So often she can die in one night. After the last time nobody picks up.
const THRICE := 3
## What stands under the goal after a mistake.
func warning() -> String: return ""
## The cue of the sound that is heard while it is black in the ninth minute.
func last_heard() -> String: return ""

## Whether this one does not say another word tonight.
func mute(_who: String) -> bool: return false
## The area in which somebody else has put her last pin. The host moves it with "pin".
var taken := ""
## What stands in brackets for the sound of a cue.
func words_of(cue: String) -> String:
	for row in _rows.values():
		if cue!="" and row.get("cue","")==cue: return row.text
	return ""
## A saved night as it was before she died.
func back_from(saved: Dictionary) -> Dictionary: return saved

## The keys that stand small under the goal while they are new: "help", "replay".
func keys() -> Array: return []

## This version of the game ends at the south door. The host says so before the night begins,
## and the night remembers it: such a save goes on in the whole game as well.
var first_part: bool:
	get: return state.first_part
	set(value): state.first_part = value

## The one that she has to learn just now, "" for none.
func teaches() -> String: return ""
var teach: String:
	get: return teaches()

## The scene that key R plays.
func tape() -> String: return state.last_red

# The story. -------------------------------------------------------------------

## For nights made of beats: leaves this one, enters that one with "begin" and
## makes a retry point.
func go(beat: String) -> void:
	state.beat = beat
	works.offer = {}
	works.due = works.due.filter(func(event: String) -> bool: return not event.begins_with("still:"))
	works.due.push_front("begin")
	_retry = true
	_run()

func flag(id: String, up := true) -> void:
	if up: state.flags[id] = true
	else: state.flags.erase(id)

func has(id: String) -> bool: return state.flags.has(id)

## The same as flag("motel_done").
func job(place: String, stage: String) -> void: flag(place+"_"+stage)

## A place reports something. The night hears "place:<word>".
func tell(word: String) -> void: _send("place:"+word)

## Somebody comes along in the truck. The night takes them out of there at home.
func board(who: String) -> void:
	if who not in state.aboard and who not in state.guests: state.aboard.append(who)

## Outlasts the night.
func remember(key: String, value: Variant) -> void:
	_memory[key] = value
	if host!=null and host.has_method("remember"): host.remember(key,value)

func recall(key: String) -> Variant:
	return host.recall(key) if host!=null and host.has_method("recall") else _memory.get(key)

func finish(id: String, words := "") -> void:
	state.ending = words if words else id
	state.ending_id = id
	_refresh()

func _spot() -> String: return "%s/%s/%s" % [state.beat,state.get("list",""),state.get("step","")]

func _send(event: String) -> void:
	works.due.append(event)
	_run()

## One event after the other. What on() causes goes to the end of the row.
func _run() -> void:
	if _event or not _live: return
	var rounds := 0
	while works.due and state.ending_id=="":
		rounds += 1
		if rounds>300:
			push_error("The night goes round in circles at %s with %s" % [_spot(),works.due[0]])
			break
		_hand_out(works.due.pop_front())
	_notice()

func _hand_out(event: String) -> void:
	_event = event
	var kind := event.get_slice(":",0)
	var spot := _spot()
	var before: Array = works.saying.duplicate(true)
	var stood := state.hash()
	if kind=="heard" and host!=null and host.has_method("heard"): host.heard(event.trim_prefix("heard:"))
	on(event)
	if kind=="dial" and works.talk and not works.saying and state.hash()==stood and knows("line_dead"): say("line_dead")
	if kind in DEEDS and _spot()!=spot:
		# The player was quicker than the words that asked for it. On a journey
		# that is what was said before it.
		var here: String = state.place if kind in ["there","home"] else "?"
		_cut(func(entry: Dictionary) -> bool: return entry.place!=here and _speaks(before,entry.scene))
	_event = ""

# Voices. ----------------------------------------------------------------------

func knows(scene: String) -> bool: return not _clips.get(scene,[]).is_empty()

## Whoever is speaking already is heard out first.
func say(scene: String) -> void:
	if scene=="" or _speaks(works.saying,scene): return
	if not knows(scene):
		push_error("There is no scene called "+scene)
		_send("heard:"+scene)
		return
	if replaying: _stop_recorder()
	var channel := _channel(scene)
	var phone := _receiver(channel)
	if phone=="" and _needs_line(channel): push_error("Nobody can hear %s, the line is not open" % scene)
	if phone=="red": state.last_red = scene
	var entry := {"scene":scene,"at":0,"phone":phone,"place":state.place}
	works.saying.append(entry)
	state.voice = scene
	if _live: _give(entry)

## True while somebody speaks, and in the silence after a red call. The pocket recorder
## does not count.
func busy() -> bool:
	return works.hold or not works.saying.is_empty() or replaying=="" and host!=null and host.speaking()

## Whoever speaks breaks off, and so does the pocket recorder.
func quiet() -> void:
	if replaying: _stop_recorder()
	_cut(_anyone)
	_run()

## The names of the lines of a scene, as they are recorded and reported.
func takes(scene: String) -> Array: return _clips.get(scene,[]).map(func(row: Dictionary) -> String: return row.id)

## The word behind the | of a sound in brackets, "" for spoken lines.
func cue_of(id: String) -> String: return _rows.get(id,{}).get("cue","")

## What a line is heard through, "" for old recordings.
func channel_of(id: String) -> String:
	for entry in works.saying:
		for row in _clips.get(entry.scene,[]):
			if row.id==id: return row.get("channel",_channel(entry.scene))
	return _rows.get(id,{}).get("channel","")

func _channel(scene: String) -> String: return _clips[scene][0].get("channel","") if knows(scene) else ""

## The receiver that a voice comes out of. Old recordings come over the line that
## is open. In a place it is the business of the place.
func _receiver(channel: String) -> String:
	var open: String = works.talk.get("phone","")
	if state.place: return ""
	if channel=="": return open
	return open if open==("beige" if channel=="phone" else channel) else ""

func _needs_line(channel: String) -> bool:
	return state.place=="" and (channel=="red" or channel=="phone" and not state.hands_free)

func _speaks(entries: Array, scene: String) -> bool:
	return entries.any(func(entry: Dictionary) -> bool: return entry.scene==scene)

func _give(entry: Dictionary) -> void:
	for row in _clips[entry.scene].slice(entry.at): line.emit(row.id,row.speaker,row.text)

## The host reports each line that was spoken to its end or skipped.
func finish_take(id: String) -> void:
	_tries = 0
	for entry in works.saying:
		var ids := takes(entry.scene)
		var at := ids.find(id,entry.at)
		if at<0: continue
		entry.at = at+1
		if entry.at==ids.size():
			works.saying.erase(entry)
			if entry.phone=="red" and works.saying.is_empty(): works.hold = {"scene":entry.scene,"past":0.}
			else: _send("heard:"+entry.scene)
		return
	if replaying and id==takes(replaying).back(): replaying = ""

## The red phone has said its last word. Nobody speaks, nothing rings, the clocks stand,
## the receiver stays at her ear, and after a moment there is only the pencil. Whoever
## plays the call again hears the silence again, from the beginning.
func _keep_silence(dt: float) -> void:
	if not works.hold or replaying: return
	var before: float = works.hold.past
	works.hold.past += dt
	if before<PENCIL and works.hold.past>=PENCIL and jotted(works.hold.scene): note(jotted(works.hold.scene))
	if works.hold.past>=silence(works.hold.scene): _break_silence()

## The night goes on from here, also when she hangs up.
func _break_silence() -> void:
	if not works.hold: return
	works.due.append("heard:"+works.hold.scene)
	works.hold = {}

func _anyone(_entry: Dictionary) -> bool: return true

func _cut(which: Callable) -> void:
	var gone := []
	for entry in works.saying.duplicate():
		if not which.call(entry): continue
		works.saying.erase(entry)
		works.due.append("heard:"+entry.scene)
		gone.append(entry.scene)
	if gone and _live: hush.emit(gone)

## The host may have emptied its queue for a reason of its own. Say again what was
## lost, from the line that broke off: the night waits for its end.
func _mind_voices(dt: float) -> void:
	if host==null or host.speaking() or works.saying.is_empty() and replaying=="":
		_silent = 0.
		return
	_silent += minf(dt,.1)
	if _silent<LOST: return
	_silent = 0.
	replaying = ""
	_tries += 1
	if _tries<4:
		for entry in works.saying: _give(entry)
	else:
		_tries = 0
		_cut(_anyone)

## What the host puts into its queue after a load. The first line may stand in the
## transcript already.
func restored_speech(saved: Array, transcript: Array) -> Array:
	var rows := []
	_handed = []
	for entry in works.saying:
		_handed.append(entry.scene)
		for row in _clips[entry.scene].slice(entry.at): rows.append({"id":row.id,"speaker":row.speaker,"text":row.text})
	if saved.is_empty() or not saved[0].get("logged",false): return rows
	for row in rows:
		if row.id!=saved[0].id: continue
		row.logged = true
		# The script may have changed since. The transcript follows it.
		for i in range(transcript.size()-1,-1,-1):
			if not transcript[i] is Dictionary or transcript[i].get("cue")!=row.id: continue
			if transcript[i].get("words")==saved[0].text: transcript[i].words = row.text
			break
		break
	return rows

func speaker_label(name: String) -> String: return state.voice_name if name=="Voice" else name

## Key R, the pocket recorder. The night does not hear of it, and it stops when
## somebody speaks, or with the same key. Right after a red call it is that one.
func replay() -> bool:
	if replaying:
		_stop_recorder()
		return false
	if ending or not works.hold and (busy() or works.talk.get("phone","")=="red"): return false
	var scene: String = works.hold.scene if works.hold else tape()
	if not knows(scene): return false
	replaying = scene
	if works.hold: works.hold.past = 0.
	_give({"scene":scene,"at":0})
	return true

func _stop_recorder() -> void:
	var scene := replaying
	replaying = ""
	hush.emit([scene])

# Help. ------------------------------------------------------------------------

## Key T. The night hears it first. Whoever has nothing to say is silent, and then
## there is only the pipe that knocks behind him.
func help() -> bool:
	if ending or busy(): return false
	var before := state.hash()
	_send("help")
	return busy() or state.hash()!=before or _hint(true)

## The place is asked first. An empty answer lets the night's own stand.
func _hint(asked: bool) -> bool:
	_for_this_goal()
	var there = host.get("town") if host!=null and state.place and not over_here() else null
	var scenes: Array = there.hints() if there else []
	if scenes.is_empty(): scenes = hints()
	if scenes.is_empty() and _goal()!="": return false
	var scene: String = scenes[mini(works.helped,scenes.size()-1)] if scenes else ""
	if scene=="":
		if asked: effect.emit("pipe")
		return false
	# She has hung up on him. He cannot be heard before she answers.
	if _needs_line(_channel(scene)) and _receiver(_channel(scene))=="": return false
	works.helped += 1
	say(scene)
	return true

func _goal() -> String:
	var there = host.get("town") if host!=null and state.place and not over_here() else null
	var here: String = there.goal() if there else ""
	return here if here else goal()

## He begins again with the first of the three for every new goal.
func _for_this_goal() -> void:
	var now := "%s/%s/%s" % [_spot(),state.place,_goal()]
	if works.goal==now: return
	works.goal = now
	works.helped = 0
	works.nudged = 0

# Telephones. ------------------------------------------------------------------

## Red or beige, until it is lifted. Who is the scene of the call, or "again" when
## somebody tries once more.
func ring(phone: String, who := "") -> void:
	if phone not in ["red","beige"]:
		push_error("There is no phone called "+phone)
		return
	if works.talk.get("phone","")==phone and not works.leaves:
		# She has this receiver in her hand already.
		_send("use:"+phone)
		return
	for bell in works.bells:
		if bell.phone==phone and bell.who==who: return
	if who=="again": works.pause = CALL_BACK
	elif phone=="beige": works.number = _number_of(who)
	works.rung += 1
	works.bells.append({"phone":phone,"who":who,"n":works.rung})
	_show_bells()

func _number_of(who: String) -> String:
	for row in _clips.get(who,[]):
		if NUMBERS.has(row.speaker): return NUMBERS[row.speaker]
	return ""

func _bell(phone: String) -> Dictionary:
	for bell in works.bells:
		if bell.phone==phone: return bell
	return {}

## The other end hangs up, after what is still being said on that line. Nothing
## happens when no receiver is up.
func hang_up() -> void:
	works.leaves = not works.talk.is_empty()
	_leave_line()

func _leave_line() -> void:
	if not works.leaves or works.hold or works.saying.any(func(entry: Dictionary) -> bool: return entry.phone!=""): return
	dropped.emit()
	# Unless the host has done it.
	_lay_down()

func _open_line(phone: String, number: String) -> void:
	works.talk = {"phone":phone}
	works.leaves = false
	state.contact = "red" if phone=="red" else number if number else "beige"

func _lift(phone: String) -> void:
	if works.talk.get("phone","")==phone: return
	_lay_down()
	var bell := _bell(phone)
	if bell:
		# Whoever is speaking in the room leaves her to the call.
		if replaying: _stop_recorder()
		_cut(_anyone)
		_run()
		works.bells.erase(bell)
	# A silent beige one is lifted to dial. That line opens with the number.
	if bell or phone=="red": _open_line(phone,works.number)
	if bell and bell.who!="again": _log("Red line   /   answered" if phone=="red" else "Beige line   /   answered   "+works.number)
	_send("use:"+phone)

func _dial(number: String) -> void:
	if _bell("beige"):
		# Somebody was quicker.
		_lift("beige")
		return
	_lay_down()
	if replaying: _stop_recorder()
	works.number = number
	_open_line("beige",number)
	_log("%s   /   dialled" % number)
	_send("dial:"+number)

## A receiver goes down. What was being said into her ear is over, what comes out
## of a loudspeaker or the radio goes on.
func _lay_down() -> void:
	if works.talk.is_empty(): return
	works.talk = {}
	works.leaves = false
	works.pause = maxf(works.pause,BREATH)
	state.contact = ""
	var gone := []
	for entry in works.saying.duplicate():
		if entry.phone=="": continue
		works.saying.erase(entry)
		gone.append(entry.scene)
	if gone and _live: hush.emit(gone)
	_break_silence()
	_send("hangup")

## The SPEAKER key. It does something only when the night has an answer to it.
func _press_speaker() -> void:
	if ringing=="beige": _lift("beige")
	var before := state.hash()
	_send("use:speaker")
	if state.hash()!=before and works.talk.get("phone","")=="beige": _on_loudspeaker(true)

func _on_loudspeaker(loud: bool) -> void:
	state.hands_free = loud
	if not loud or works.talk.get("phone","")!="beige": return
	works.talk = {}
	works.leaves = false
	state.contact = ""
	for entry in works.saying: entry.phone = ""

## Answers on the screen: {"open":"Open.","go":"Walk away."}, {} takes them away.
## The choice comes as "say:open", in a place to the place first.
func offer(answers: Dictionary) -> void:
	works.offer = {"answers":answers.duplicate(),"place":state.place} if answers else {}

func _answer(id: String) -> void:
	if not offered.has(id): return
	_log("“%s”" % offered[id])
	state.choices.append({"id":id,"time":time})
	works.offer = {}
	# Whoever was still asking has his answer.
	_cut(_anyone)
	_send("say:"+id)

func options(context: String) -> Dictionary:
	var out := {}
	if context=="say":
		for id in offered: out["say:"+id] = offered[id]
	return out

func _mind_phones(dt: float) -> void:
	_leave_line()
	works.pause = maxf(0.,works.pause-dt)
	_show_bells()

## The red phone goes first. In the yard they can still be heard, further out there
## is nobody to answer.
func _show_bells() -> void:
	var quiet_yet: bool = works.pause>0. or works.hold or state.place not in ["","yard"]
	var red := {} if quiet_yet else _bell("red")
	var beige := {} if quiet_yet else _bell("beige")
	ringing = "red" if red else "beige" if beige else ""
	line_notice = ringing
	pending_red = "%s/%d" % [red.who,red.n] if red else ""
	incoming_number = works.number

# Where everybody is. ----------------------------------------------------------

func _arrive(place: String) -> void:
	state.place = place
	state.stood = water
	_lay_down()
	works.here = place
	_cut(func(entry: Dictionary) -> bool: return entry.place!=place and _stays(entry.scene))
	_send("there:"+place if place else "home")

## Does this voice belong to a place? Out of a room only that of somebody in the truck
## comes along.
func _stays(scene: String) -> bool:
	var channel := _channel(scene)
	if channel!="local": return channel in FIXED
	return not _clips[scene].any(func(row: Dictionary) -> bool: return row.speaker.to_lower() in state.aboard)

# Paper. -----------------------------------------------------------------------

## The pencil writes a line on the pad.
func note(text: String) -> void:
	for row in state.pad:
		if row.text==text and not row.done: return
	state.pad.append({"text":text,"at":_clock(time),"done":false})
	_log(text)
	effect.emit("graphite")

func cross(text: String) -> void:
	for row in state.pad:
		if row.text!=text or row.done: continue
		row.done = true
		effect.emit("graphite")
		return
	push_error("The pad has no such line to cross out: "+text)

## The next line of the sheet, with the time of the clocks. Whoever stands there
## stays in the station, unless it was too late for them.
func enter(id: String, name: String, from: String, late := false) -> void:
	if id not in state.guests and not late: state.guests.append(id)
	if sheet_full() or state.sheet.any(func(row: Dictionary) -> bool: return row.id==id): return
	state.sheet.append({"id":id,"name":name,"from":from,"time":_clock(time)})
	if late: state.sheet.back().lost = true
	_log("%s   /   %s" % [name,from])
	effect.emit("graphite")

func sheet_full() -> bool: return state.sheet.size()>=LINES_ON_SHEET

# Clocks, river, mains. --------------------------------------------------------

## The only way that time passes. The first minute jumps at once. "clacked" comes
## when the last of all has, and not at all when there is nothing to do.
func clack(minutes := 1) -> void:
	if minutes<=0: return
	if works.jumps==0: works.wait = 0.
	works.jumps += minutes
	works.gap = minf(JUMP,LONGEST/works.jumps)

## Until the clocks show this minute, counted from midnight. 23:47 is -13.
func until(minute: int) -> void: clack(minute+EVENING-int(time/60.)-works.jumps)

## The clocks still have minutes to make.
func jumping() -> bool: return works.jumps>0 or works.running and works.swept<SWEEP

## The hands run round to ten to seven by themselves, and then the clock goes like
## any other. dawn goes from 0 to 1 meanwhile, and the rain stops.
func run_clock(on_its_own := true) -> void:
	works.running = on_its_own
	works.swept = 0.
	works.from = time

func _pass_time(dt: float) -> void:
	if works.hold: return
	_shiver = fmod(_shiver+dt,1.)
	var before := time
	if works.jumps>0:
		works.wait -= dt
		while works.jumps>0 and works.wait<=0.:
			works.jumps -= 1
			works.wait += works.gap
			time = (floorf(time/60.)+1.)*60.
			state.stood += (water-state.stood)/(works.jumps+1.)
			effect.emit("clack")
		if works.jumps==0: works.due.append("clacked")
	elif not works.running: time = maxf(time,minf(time+dt,floorf(time/60.)*60.+WAITS))
	elif works.swept<SWEEP:
		works.swept += dt
		time = maxf(time,lerpf(works.from,MORNING,dawn))
		if floorf(time/900.)>floorf(before/900.): effect.emit("clack")
		_weather()
	else:
		time += dt
		works.swept += dt
		if works.swept>=SWEEP+QUIET and works.swept-dt<SWEEP+QUIET: works.due.append("clock:dawn")

## Where the second hand points. Without a clack it stands at 50 and trembles.
## Never with time itself: sound and storm start over when that goes back.
func second_hand() -> float:
	if works.running and works.swept<SWEEP: return fmod(works.swept*25.,60.)
	var second := fmod(time,60.)
	if works.running or works.jumps>0 or second<WAITS: return floorf(second)
	return WAITS+.6*exp(-9.*_shiver)*cos(41.*_shiver)

func _weather() -> void: rain = (state.rain if state.rain>=0. else lerpf(.45,1.,state.stood))*(1.-dawn)

## The storm reads the river in metres, and from 03:12:15 on it lets the flood
## drain. Look for the reading that shows the height the night wants.
func _gauge(share: float) -> float:
	if time<12315.: return lerpf(2.10,7.86,share)
	var low := 7.06
	var high := 7.86
	for i in 14:
		var stage := (low+high)*.5
		var lot := lerpf(lerpf(-.446,-.019,inverse_lerp(2.10,7.86,stage)),-.432,smoothstep(0.,.80,7.86-stage))
		if lot<lerpf(-.446,-.019,share): low = stage
		else: high = stage
	return high

## Mains of the whole town.
func lights(burning: bool) -> void: state.mains = burning

# Host. ------------------------------------------------------------------------

## Real seconds, also while the player is away. Not in the pause menu.
func tick(dt: float) -> void:
	if ending: return
	_wake()
	_pass_time(dt)
	_mind_voices(dt)
	_keep_silence(dt)
	_mind_phones(dt)
	_count_silence(dt)
	_run()
	if int(time)!=_second: _refresh()
	if _retry and ending=="":
		_retry = false
		checkpoint.emit()

func _wake() -> void:
	if _live: return
	_live = true
	for entry in works.saying:
		if entry.scene not in _handed: _give(entry)
	_handed = []
	# Saved while it was black: she stands there already, and nobody has said so.
	if works.here!=state.place: _arrive(state.place)

func _count_silence(dt: float) -> void:
	if busy() or replaying or jumping() or works.due: works.still = 0.
	else:
		var before: float = works.still
		works.still += dt
		for seconds in STILL:
			if before<seconds and works.still>=seconds: works.due.append("still:%d" % seconds)
		for i in UNASKED.size():
			if before>=UNASKED[i] or works.still<UNASKED[i]: continue
			_for_this_goal()
			if works.nudged!=i or state.get("list","") in SILENT: continue
			works.nudged += 1
			_hint(false)

## Whenever something in state is different from before.
func _notice() -> void:
	if state.hash()==_known: return
	works.still = 0.
	_for_this_goal()
	_refresh()

func act(id: String) -> void:
	if ending or id=="": return
	var what := id.get_slice(":",1)
	match id.get_slice(":",0):
		"begin":
			_wake()
			_run()
		"red","beige": _lift(id)
		"speaker": _press_speaker()
		"hangup": _lay_down()
		"dial": _dial(what)
		"say": _answer(what)
		"there": _arrive(what)
		"home": _arrive("")
		"help": help()
		"pin": _stick(what)
		"did":
			if what in ["sit","stand"]: state.seated = what=="sit"
			_send(id)
		"heard","skip_cancel","skip_request","skip_accept","advance": return	# Of the old nights.
		_:
			if id in ["map","directory"]: _mark(id)
			_send(id if ":" in id else "use:"+id)

## A pin was set or lifted, and this is where the last one stands now, "none" when there
## is no other. Lifting one is no answer, and nobody says anything about it.
func _stick(area: String) -> void:
	state.pin = area
	var lifted: bool = area=="none"
	if host!=null and host.has_method("pins"):
		var all: Array = host.pins()
		lifted = all.size()<works.stuck
		works.stuck = all.size()
		state.pins = []
		for each in all:
			if each not in state.pins: state.pins.append(each)
	elif not lifted:
		state.pins.erase(area)
		state.pins.append(area)
	if lifted: _run()
	else: _send("pin:"+area)

## Does a pin stand in one of these areas, "Pine|Fire2"?
func pinned(areas: String) -> bool:
	return Array(areas.split("|")).any(func(area: String) -> bool: return area in state.pins)

func dump() -> Dictionary:
	var out := {"version":2,"time":time,"state":state.duplicate(true),"works":works.duplicate(true),"history":history.duplicate()}
	# Somebody saves while on() is at work. What it has not come to yet is not in
	# here, so this step has to begin again.
	out.works.midway = _event!=""
	return out

## The host has both receivers down after a load. That is like hanging up.
func restore(data: Dictionary) -> void:
	if not (data.get("state") is Dictionary and data.get("history") is Array): return
	state = _fresh.duplicate(true)
	state.merge(data.state.duplicate(true),true)
	works = WORKS.duplicate(true)
	if data.get("works") is Dictionary: works.merge(data.works.duplicate(true),true)
	history = data.history.duplicate()
	time = maxf(0.,float(data.get("time",0.)))
	_live = false
	_retry = false
	_handed = []
	_event = ""
	replaying = ""
	if works.midway and works.due.find("begin")!=0: works.due.push_front("begin")
	works.midway = false
	# Scenes that the script no longer has count as heard.
	for entry in works.saying.duplicate():
		if knows(entry.scene) and entry.at<_clips[entry.scene].size(): continue
		works.saying.erase(entry)
		works.due.append("heard:"+entry.scene)
	_lay_down()
	_refresh()

func _refresh() -> void:
	_second = int(time)
	ending = state.ending
	ending_id = state.ending_id
	power = state.mains
	state.power = power
	state.water = _gauge(state.stood)
	state.door_reply = "open" if state.way else ""
	_weather()
	_show_bells()
	objective = goal()
	screen = _page()
	var now := state.hash()
	if now==_known and not town.is_empty(): return
	_known = now
	town = {"flood_m":lerpf(2.10,7.86,state.stood),"vehicles":{},"available":{}}

## Nine rows of 26 characters.
func _page() -> String:
	var rows := PackedStringArray(["BELLWETHER     "+_clock(time,true),"NIGHT DISPATCH","--------------------------",
		"MAINS %s  /  RIVER %.1f m" % ["ON " if power else "OFF",lerpf(2.10,7.86,state.stood)],"",
		"%d OF %d LINES" % [state.sheet.size(),LINES_ON_SHEET]])
	for row in state.sheet.slice(-3): rows.append(("%s  %s" % [row.time,row.name.to_upper()]).left(26))
	return "\n".join(rows)

func _clock(t: float, seconds := false) -> String:
	var sec := int(t)+23*3600+47*60
	var stamp := "%02d:%02d" % [(sec/3600)%24,(sec/60)%60]
	return stamp+(":%02d" % [sec%60] if seconds else "")

func _log(message: String) -> void: history.append("%s   %s" % [_clock(time,true),message])

func _seen(id: String) -> bool: return state.seen.has(id)

func _mark(id: String) -> bool:
	if _seen(id): return false
	state.seen[id] = time
	return true

# What the host asks about the old nights. There is none of it in this one. ----

func at_rest() -> bool: return false
func back_at(_id: String) -> float: return INF
func camera_caption(_id: String) -> String: return ""
func came_back(_id: String) -> String: return ""
func checkpoint_briefing() -> Array: return []
func far_end(_id: String) -> Dictionary: return {}
func latest_forecast() -> Dictionary: return {}
func left_open() -> String: return ""
func listens_for(_id: String) -> bool: return false
func names() -> Array: return []
func next_for_listener() -> float: return INF
func next_moment() -> float: return INF
func open_line() -> String: return ""
func pen() -> void: pass
func resume_whisper(_queue: Array) -> void: pass
func revised_end(_id: String) -> String: return ""
func strike(_id: String, _share: float) -> void: pass
func take_up(_id: String) -> void: pass
func window_open() -> bool: return false
func window_present() -> bool: return false
func _outcomes() -> Dictionary: return {}
func _ready_to_wait() -> bool: return false
func _relay_safe() -> bool: return true
func _waiting() -> Array: return []
