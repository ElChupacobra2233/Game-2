extends Node
## A receiver that somebody has laid down without hanging up. It lies on
## something hard and hears the room it is in, and all of it comes through the
## wire (sound.gd). Real seconds only. A night that hurries is not heard here.

const BANK := "res://sound/line/%s.ogg"
## What never stops in a place, and how loud it stands behind a voice.
const BEDS := {
	"bus":{"bus_cab":.42, "bus_road":.5},
	"hall":{"hall_roof":.6, "hall_tubes":.23, "hall_kettle":.46},
	"store":{"store_rain":.54, "store_cooler":.42},
	"motel":{"motel_room":.54},
	"mill":{"mill_roof":.47, "mill_line":.44},
	"sill":{"mill_roof":.66},
	"booth":{"booth_rain":.54, "booth_cord":.5},
	"other":{"other_wire":.34},
}
## Not there yet when the receiver is laid down.
const LATER := ["hall_kettle","booth_cord"]
## The first sounds of a room arrive slowly, however suddenly it is there.
const OPENS := 1.2
## A voice on the line, and either bell in the room, have the ear before this.
const VOICE := .33
const BELL := .42
## How far an engine leans on a slope, and how long a lower gear takes.
const LEANS := {"bus_cab":.052}
## What turns has no pitch of its own before it runs, nor when it runs down.
const TURNS := {"hall_kettle":.7, "mill_line":.42, "store_cooler":.5}
const GEAR := "bus_gear"
const CLUTCH := 1.25

var bus := &"Master"
var place := ""
## Seconds in which neither bell of this room strikes into what is heard here.
var alone := 0.
var _beds := {}
var _share := {}
var _under := 1.
var _age := 0.
var _clutch := INF
var _calls := 0
var _expected := ""
var _fetch := []
var _kept := {}

## Somebody is going to lay the receiver down and has not finished talking. The
## recordings of that call come in one a frame meanwhile, so that none of them
## holds up the frame in which it is needed.
func expect(id:String,call:Dictionary) -> void:
	if id==_expected: return
	_expected = id
	_kept = {}
	_fetch = BEDS.get(call.get("place",""),{}).keys()+call.get("air",[])
	_gather(call)

func _gather(part:Variant) -> void:
	if part is Dictionary:
		if part.has("sound"): _fetch.append(part.sound)
		for key in part: _gather(part[key])
	elif part is Array:
		for one in part: _gather(one)

## Everything a place has, from nothing. A second call changes nothing.
func open(where:String,seconds:=OPENS) -> void:
	if place==where or not BEDS.has(where): return
	close()
	place = where
	_age = 0.
	_under = 1.
	for name in BEDS[where]:
		var feed := _feed(name)
		if feed==null: continue
		feed.stream.loop = true
		feed.volume_linear = .0001
		# Long loops of different length. Every call comes in somewhere else.
		_calls += 1
		feed.play(fposmod(_calls*7.9,feed.stream.get_length()))
		_beds[name] = feed
		_share[name] = {"now":0., "goal":0. if name in LATER else 1., "rate":1./maxf(.05,seconds)}

## One part of the bed, or all of it, towards a share of what it usually is.
func fade_to(share:float,seconds:float,only:="") -> void:
	for name in _share:
		if only=="" or name==only:
			_share[name].goal = share
			_share[name].rate = maxf(.05,absf(share-_share[name].now))/maxf(.001,seconds)

## One thing that happens over there.
func say(name:String,gain:=1.) -> AudioStreamPlayer:
	var feed := _feed(name)
	if feed==null: return null
	if name==GEAR: _clutch = 0.
	return _once(feed,gain)

## A sound of this room, taken in by the wire as if it were over there.
func pick_up(stream:AudioStream,gain:float,pitch:=1.) -> void:
	if stream==null: return
	var feed := AudioStreamPlayer.new()
	feed.bus = bus
	feed.stream = stream
	feed.pitch_scale = pitch
	add_child(feed)
	_once(feed,gain)

## The receiver goes down, here or there. Nothing rings on after that.
func close() -> void:
	place = ""
	alone = 0.
	_beds.clear()
	_share.clear()
	_clutch = INF
	for feed in get_children():
		if not feed.is_queued_for_deletion():
			feed.stop()
			feed.queue_free()

func _once(feed:AudioStreamPlayer,gain:float) -> AudioStreamPlayer:
	feed.volume_linear = gain
	feed.finished.connect(feed.queue_free)
	feed.play()
	return feed

func _stream(name:String) -> AudioStream:
	if _kept.has(name): return _kept[name]
	var path := BANK % name
	if not ResourceLoader.exists(path):
		push_warning("Missing sound on the line %s" % name)
		return null
	return load(path) as AudioStream

func _feed(name:String) -> AudioStreamPlayer:
	var stream := _stream(name)
	if stream==null: return null
	var feed := AudioStreamPlayer.new()
	feed.bus = bus
	feed.stream = stream
	add_child(feed)
	return feed

## How loud the wire is just now. The mixer turns the bus.
func frame(dt:float,speaking:bool,ringing:bool) -> float:
	_age += dt
	_clutch += dt
	alone = maxf(0.,alone-dt)
	if not _fetch.is_empty():
		var next:String = _fetch.pop_front()
		_kept[next] = _stream(next)
	var want := VOICE if speaking else (BELL if ringing else 1.)
	_under = lerpf(_under,want,1.-exp(-dt/(.06 if want<_under else .7)))
	# The clutch takes the load off for a moment. The lower gear brings it back.
	var off := 1.-smoothstep(0.,.18,_clutch)*(1.-smoothstep(.62,CLUTCH,_clutch)) if _clutch<CLUTCH else 1.
	for name in _beds:
		var share:Dictionary = _share[name]
		share.now = move_toward(share.now,share.goal,dt*share.rate)
		var level:float = BEDS[place][name]*share.now
		if LEANS.has(name):
			var slope := .62*sin(_age*.219+.9)+.38*sin(_age*.093+4.1)
			_beds[name].pitch_scale = (1.+LEANS[name]*slope)*(.8+.2*off)
			level *= (1.+.2*slope)*(.42+.58*off)
		elif TURNS.has(name):
			_beds[name].pitch_scale = lerpf(TURNS[name],1.,sqrt(minf(1.,share.now)))
		_beds[name].volume_linear = maxf(.0001,level)
	return _under
