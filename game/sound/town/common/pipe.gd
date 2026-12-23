extends RefCounted
## The loose downspout outside the window of the station, and the one behind him.
##
## It is one pipe. At the desk and in the yard it knocks, and a tenth of a second
## later it knocks again through his line. Out there only his is left: every few
## seconds while he speaks, and once half a second after his last word. When she has
## pushed it back into its clip the real one is still. His goes on.

## Which one it was: "real", "his", "beside" (in the call box) or "wall".
signal struck(which: String, at: Vector3)

const REAL := "downspout"
const HIS := "res://sound/town/common/pipe_%s.ogg"	# Each begins a tenth of a second late.
const RUN := "res://sound/town/common/pipe_run%d.ogg"
const LATE := .1
const AFTER := .5
const CALM := Vector2(5.4,11.7)	# Seconds from knock to knock while nobody speaks,
const SPEAKS := Vector2(3.3,6.8)	# and while he does.
## He thanks her for the silence and stays on the line. Nobody speaks.
const STAYS := {"yard_pipe":[.5,2.3,4.1]}
const REAL_GAIN := .17
const HIS_GAIN := .085
const BESIDE_GAIN := .10
const RUN_GAIN := .16
const CLEAR := .21		# So far from a stroke of the wipers he knocks, or a little later.
const RUN_STEP := .62	# Metres from one knock on the wall to the next,
const RUN_BEAT := .27	# and seconds.
const RUN_AGAIN := Vector2(21.,38.)

var ear			# sound.gd
var on := false		# Only in the night that leaves the station.
var fixed := false	# The real one is back in its clip.
var box := false	# She holds the receiver of the call box.
var still := false	# "All right." Nothing else answers any more.
var _he := false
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
## last means that no other line of his follows.
func begins(id: String, way: Dictionary, last := true, said := 0.) -> void:
	_scene = id.trim_prefix("t_").left(id.trim_prefix("t_").rfind("_"))
	_way = way
	_he = true
	_left = said if last and said>0. else INF
	_tail.clear()
	_gust = minf(_gust,randf_range(1.,4.))

## The line is over, cut short, or somebody else speaks.
func ends() -> void:
	if _he: _stops()

func _stops() -> void:
	_he = false
	_left = INF
	if alone(): _tail = STAYS.get(_scene,[AFTER]).duplicate()

## The knock alone, without a word. That is all key T still brings in the end.
func once(way: Dictionary) -> void:
	_way = way
	_tail.clear()
	if not alone(): _real()
	if _on_a_stroke(): _tail = [LATE]
	else: _his()
	_gust = maxf(_gust,3.)
	if still: run(.7)

## Along the pipe on the wall: the points it runs through, in the world.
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

func along(points: PackedVector3Array) -> void: _path = points

func run(wait := 0.) -> void:
	_run.clear()
	if _path.size()<2: return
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
	_he = false
	_left = INF
	_tail.clear()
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
	_gust -= dt
	if _he:
		_left -= dt
		if _left<=0.: _stops()
	for i in _tail.size(): _tail[i] -= dt
	if not _tail.is_empty():
		# It is quiet on the line, and then there it is.
		if _tail[0]<=LATE and not _on_a_stroke():
			_tail.pop_front()
			_his()
			_gust = maxf(_gust,randf_range(CALM.x,CALM.y))
		return
	if _gust>0. or _on_a_stroke(): return
	var pause := SPEAKS if _he else CALM
	_gust = randf_range(pause.x,pause.y)
	if not alone(): _real()
	# So close to the end the last one speaks for itself.
	if _he and not (alone() and _left<1.1): _his()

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
	var where: Vector3 = given if given!=Vector3.INF else ear.GUTTER
	# From the yard it is not behind a pane of glass.
	ear._shot(REAL,much*REAL_GAIN*(2.4 if ear.there.yard else 1.)*randf_range(.82,1.1),where,2.5,1.,"weather")
	struck.emit("real",where)

func _his() -> void:
	if box and ear.there.yard and _way.get("channel","")=="phone":
		if _beside==Vector3.INF: _beside = _next_to_her()
		ear.there.strike(ear._field(REAL),_beside,BESIDE_GAIN,1.,1.)
		struck.emit("beside",_beside)
		return
	ear.there.through(_way,load(HIS % _way.get("pipe","phone")),HIS_GAIN)
	struck.emit("his",_way.get("at",Vector3.INF))

## Within reach of her left hand, where there is only fogged glass.
func _next_to_her() -> Vector3:
	var given: Vector3 = ear.there.spot("beside")
	if given!=Vector3.INF: return given
	var camera: Camera3D = ear.get_viewport().get_camera_3d()
	var side := camera.global_basis.x if camera else Vector3.RIGHT
	return ear._listener()-Vector3(side.x,.35,side.z).normalized()*.72
