extends RefCounted
## The loose downspout outside the window of the station, and the one behind him.
##
## It is one pipe. At the desk and in the yard it knocks, and a tenth of a second
## later it knocks again through his line. Out there only his is left: every few
## seconds while he speaks, and once half a second after his last word. He does not
## hang up then. For six seconds it goes on as if he were speaking, and leaves with two
## more knocks. When she has pushed it back into its clip the real one is still. His
## goes on.

## Which one it was: "real", "his", "beside" (in the call box) or "wall".
signal struck(which: String, at: Vector3)

const REAL := "downspout"
const HIS := "res://sound/town/common/pipe_%s.ogg"	# Each begins a tenth of a second late.
const RUN := "res://sound/town/common/pipe_run%d.ogg"
const LATE := .1
const AFTER := .5
const CALM := Vector2(5.4,11.7)	# Seconds from knock to knock while nobody speaks,
const SPEAKS := Vector2(3.3,6.8)	# and while he does, or is still on the line.
const SOON := Vector2(.6,3.)	# At the desk the next one follows his last word, when it can be heard.
const STAYS := 6.		# So long he is still there after his last word, or after he was cut short.
const FADES: Array[float] = [.5,.22]	# The last two.
## He thanks her for the silence. A second of it, and then it goes on knocking behind him: nobody
## speaks, nothing else knocks, and it is 6 dB louder than behind his voice.
const THANKS := {"yard_pipe":[1.,2.8,4.6]}
const CLEARLY := 2.
## "Don't mind the knocking." So there has to be some, and she has to know it again when he
## thanks her: the same beat, and as loud as there. One in his sentence before, one in the
## breath between the two, and on under what he says about it.
const MINDS := "intro_room"
const BEAT := 1.8
const PLAINLY := 2.65
## "There you are." Then nobody speaks for three seconds, and the line is open. It knocks
## once alone, and once under the telephone that rings outside.
const CALLED: Array[float] = [.5,1.85]	# Seconds to the first, and to the next.
const BEFORE := "intro_there"	# While he says that, and right after it, nothing knocks or rings.
const OPENLY := 1.9
## For somebody who cannot hear it. First it is outside, and then it is not.
const PRINT := {"outside":"[ A pipe knocks outside. ]","line":"[ On the line, a pipe knocks. ]","behind":"[ Behind him, a pipe knocks. ]"}
const EAR: Array[String] = ["phone","red","headset"]	# One receiver at one ear.
const CLIP := Vector3(1.2,1.4,8.3)	# Beside the south steps, where she has to find it. The yard may know better.
const CLIPS := "res://sound/town/common/pipe_clip.ogg"
const CLIPS_GAIN := .5
const OPEN := 1.5	# Under the open sky the rain would drown him: 3.5 dB more out of the radio.
const REAL_GAIN := .17
const HIS_GAIN := .085
const BESIDE_GAIN := .10
const RUN_GAIN := .16
const CLEAR := .21		# So far from a stroke of the wipers he knocks, or a little later.
const RUN_STEP := .62	# Metres from one knock on the wall to the next,
const RUN_BEAT := .27	# and seconds.
const RUN_AGAIN := Vector2(21.,38.)
## From the clock over the desk up to the pipe, down the hall, and to the cord that hangs
## out of the line room. Only until the station says where it really runs.
const WALL := [Vector3(1.53,1.86,-1.6),Vector3(1.53,2.25,-1.6),Vector3(1.53,2.25,3.6),Vector3(.88,2.25,3.8),Vector3(.88,2.2,5.2),Vector3(.88,1.4,5.2)]

var ear			# sound.gd
var on := false		# Only in the night that leaves the station.
var fixed := false	# The real one is back in its clip.
var box := false	# She holds the receiver of the call box.
var still := false	# "All right." Nothing else answers any more.
var _he := false	# He speaks,
var _there := false	# or he is still on the line.
var _since := 0.	# Seconds since his last word,
var _going := 0		# and how many of the last two are over.
var _waits := false	# The line is open, and he has not said anything yet.
var _loud := 1.
var _told := false	# In print, for somebody who cannot hear it.
var _where := ""	# The place in which he was heard.
var _pauses := []	# What the wind does next, instead of chance.
var _way := {}
var _scene := ""
var _left := INF	# Seconds to his last word, where the recording tells.
var _tail := []
var _strokes := []		# How long ago the wipers turned, the last three times.
var _gust := 3.
var _beside := Vector3.INF
var _path := PackedVector3Array()
var _run := []
var _again := INF
var _step := 0

## Out of earshot of the real one, or it is quiet at last.
func alone() -> bool: return fixed or (ear.there.away and not ear.there.yard)

func speaking() -> bool: return _he

## He begins a line. Said is the end of his last word, where that is known, and
## last means that no other line of his follows. Whoever is still on the line goes on
## in the same beat.
func begins(id: String, way: Dictionary, last := true, said := 0.) -> void:
	if not _he and not _there: _gust = minf(_gust,randf_range(1.,4.))
	var before := _scene
	var told := _told
	_scene = id.trim_prefix("t_").left(id.trim_prefix("t_").rfind("_"))
	_stay(way)
	_he = true
	_left = said if last and said>0. else INF
	if _scene==BEFORE: _gust = maxf(_gust,3.)
	if _scene!=MINDS: return
	_loud = PLAINLY
	_told = told and before==_scene
	if id.ends_with("_0"):
		# Counted back from his last word, so that one falls behind it.
		var words: float = said if said>0. else ear.length(id)
		_gust = fposmod((words if words>0. else 3.)+.03,BEAT)
		if _gust<.35: _gust += BEAT
		_pauses = [BEAT,BEAT,BEAT,BEAT]
	elif _gust>BEAT or _pauses.is_empty():
		_gust = .35
		_pauses = [BEAT,BEAT]

## The line is over or cut short. He is still there.
func ends() -> void:
	if _he: _stops()

func _stops() -> void:
	_he = false
	_left = INF
	_since = 0.
	if _pauses or _scene==BEFORE: pass	# It is on its beat, or holds its breath.
	elif not alone(): _gust = minf(_gust,randf_range(SOON.x,SOON.y))
	elif THANKS.has(_scene):
		_tail = THANKS[_scene].duplicate()
		_loud = CLEARLY
	else: _tail = [AFTER]

func _stay(way: Dictionary) -> void:
	_way = way
	_there = true
	_where = ear.there.place
	_since = 0.
	_going = 0
	_waits = false
	_loud = 1.
	_told = false
	_tail.clear()

## The line is open, and nobody says a word.
func opens(way: Dictionary) -> void:
	_scene = ""
	_stay(way)
	_waits = true
	_loud = OPENLY
	_gust = CALLED[0]
	_pauses = [CALLED[1]]

## Nobody is on that line any more.
func closes() -> void:
	_he = false
	_there = false
	_waits = false
	_left = INF
	_loud = 1.
	_tail.clear()
	_pauses.clear()

## A receiver goes down. The loudspeaker and the radio have none.
func hangs_up() -> void:
	if _way.get("channel","") in EAR: closes()

## Somebody else speaks. Out of the same thing only one of them can come.
func answered(channel: String) -> void:
	var his: String = _way.get("channel","")
	if channel==his or (channel in EAR and his in EAR): closes()

## How far the room steps back for somebody who listens into an open line. 1 is not at all.
func listens() -> float:
	if not on or _he or not _there or _since>=STAYS: return 1.
	return .55 if _waits else (.42 if THANKS.has(_scene) else .7)

## She pushes it back, and the spring of the clip takes it.
func clips() -> void:
	var given: Vector3 = ear.there.spot("pipe")
	ear.there.strike(load(CLIPS),given if given!=Vector3.INF else CLIP,CLIPS_GAIN,2.2)
	struck.emit("clip",given if given!=Vector3.INF else CLIP)

## The knock alone, without a word. That is all key T still brings in the end.
func once(way: Dictionary) -> void:
	_way = way
	_tail.clear()
	if not alone(): _real()
	if _on_a_stroke(): _tail = [LATE]
	else: _his()
	_gust = maxf(_gust,3.)
	if still: run(.7)

## The wipers turn. Two beats at once are only one, and his must be heard as his own.
func beat() -> void:
	_strokes.push_front(0.)
	if _strokes.size()>3: _strokes.pop_back()

## Whether a knock that begins now would be heard together with a stroke. Out and
## back take a different time, so the last stroke but one tells about the next.
func _on_a_stroke() -> bool:
	if _strokes.is_empty(): return false
	var since: float = _strokes[0]+LATE
	if _strokes.size()<2: return since<CLEAR
	var turn: float = _strokes[-1]-_strokes[-2]
	var clear := minf(CLEAR,.3*turn)
	return since<clear or absf(turn-since)<clear

## Along the pipe on the wall: the points it runs through, in the world.
func along(points: PackedVector3Array) -> void: _path = points

func run(wait := 0.) -> void:
	_run.clear()
	if _path.size()<2: _path = PackedVector3Array(WALL)
	var length := 0.
	for i in _path.size()-1: length += _path[i].distance_to(_path[i+1])
	var count := maxi(2,roundi(length/RUN_STEP)+1)
	for i in count:
		var share := float(i)/(count-1)
		# It hurries a little on its way, and is never quite even.
		_run.append({"in":wait+RUN_BEAT*(i-.09*i*share)+randf_range(-.02,.02),"at":_point(share*length),"share":share})
	_again = _run[-1]["in"]+randf_range(RUN_AGAIN.x,RUN_AGAIN.y)

func _point(far: float) -> Vector3:
	for i in _path.size()-1:
		var piece := _path[i].distance_to(_path[i+1])
		if far<=piece: return _path[i].lerp(_path[i+1],far/maxf(.001,piece))
		far -= piece
	return _path[-1]

func reset() -> void:
	closes()
	_way = {}
	_strokes.clear()
	_run.clear()
	_beside = Vector3.INF
	_gust = 3.
	_again = INF

func frame(dt: float) -> void:
	if not on: return
	if not box: _beside = Vector3.INF
	_walls(dt)
	for i in _strokes.size(): _strokes[i] += dt
	if not _strokes.is_empty() and _strokes[0]>4.: _strokes.clear()	# Switched off.
	if _there and _where!=ear.there.place: _moves()
	_gust -= dt
	if _he:
		_left -= dt
		if _left<=0.: _stops()
	elif _there: _since += dt
	for i in _tail.size(): _tail[i] -= dt
	if not _tail.is_empty():
		# It is quiet on the line, and then there it is.
		if _tail[0]<=LATE and not _on_a_stroke():
			_tail.pop_front()
			_his(_loud)
			_gust = maxf(_gust,_pause())
		return
	if _gust>0. or _on_a_stroke(): return
	_gust = _pauses.pop_front() if _pauses else _pause()
	if not alone(): _real()
	if _he:
		# So close to the end the last one speaks for itself.
		if not alone() or _left>=1.1: _his(_loud)
	elif _there and _since<STAYS: _his(_loud)
	elif _there:
		_his(FADES[_going])
		_going += 1
		_there = _going<FADES.size()

func _pause() -> float:
	var span := SPEAKS if _he or _there else CALM
	return randf_range(span.x,span.y)

## She has gone somewhere else. The radio comes along, the telephone does not.
func _moves() -> void:
	_where = ear.there.place
	if _way.get("channel","")=="radio": _way = ear.there.route("radio")
	elif not _he: closes()

func _walls(dt: float) -> void:
	if not still:
		_again = INF
		_run.clear()
		return
	# Nobody tells her what to do. After a while it runs by itself.
	if is_inf(_again): _again = randf_range(RUN_AGAIN.x,RUN_AGAIN.y)
	_again -= dt
	if _again<=0.:
		_again = INF
		run()
	for row in _run: row["in"] -= dt
	while not _run.is_empty() and _run[0]["in"]<=0.:
		var row: Dictionary = _run.pop_front()
		_step = (_step+randi_range(1,3))%4
		ear.there.strike(load(RUN % _step),row.at,RUN_GAIN*lerpf(1.,.8,row.share),3.4,lerpf(.95,1.07,row.share))
		struck.emit("wall",row.at)

func _real() -> void:
	if ear._rain<=.36 or ear._muted or ear._silence>0. or ear._brief_quiet: return
	var much: float = ear.there.left("pipe")
	if much<.05: return
	var given: Vector3 = ear.there.spot("pipe")
	var where: Vector3 = given if given!=Vector3.INF else (CLIP if ear.there.yard else ear.GUTTER)
	# From the yard it is not behind a pane of glass. When he talks about it, it is this one.
	ear._shot(REAL,much*REAL_GAIN*(2.4 if ear.there.yard else 1.5 if _loud==PLAINLY else 1.)*randf_range(.82,1.1),where,2.5,1.,"weather")
	struck.emit("real",where)

func _his(level := 1.) -> void:
	level *= ear.there.left("pipe")
	if level<.02 or not _he and (ear._muted or ear._silence>0. or ear._brief_quiet): return
	if _loud>1. and not _told:
		_told = true
		ear.sound_caption.emit(PRINT.line if _waits else PRINT.outside if _scene==MINDS else PRINT.behind)
	if box and ear.there.yard and _way.get("channel","")=="phone":
		if _beside==Vector3.INF: _beside = _next_to_her()
		ear.there.strike(ear._field(REAL),_beside,BESIDE_GAIN*level,1.,1.)
		struck.emit("beside",_beside)
		return
	if ear.there.away and _way.get("channel","")=="radio": level *= lerpf(OPEN,1.,ear.there.shelter())
	ear.there.through(_way,load(HIS % _way.get("pipe","phone")),HIS_GAIN*level)
	struck.emit("his",_way.get("at",Vector3.INF))

## Within reach of her left hand, where there is only fogged glass.
func _next_to_her() -> Vector3:
	var given: Vector3 = ear.there.spot("beside")
	if given!=Vector3.INF: return given
	var camera: Camera3D = ear.get_viewport().get_camera_3d()
	var side := camera.global_basis.x if camera else Vector3.RIGHT
	return ear._listener()-Vector3(side.x,.35,side.z).normalized()*.72
