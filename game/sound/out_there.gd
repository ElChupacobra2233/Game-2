extends Node
## What is heard where the station is not: loops and single sounds of a place,
## the ground under her boots, voices that come from a point out there. And what
## a voice comes out of: the loudspeaker of the desk telephone, the radio on her
## shoulder, a horn at the end of a corridor.
##
## sound.gd owns the one voice that the captions follow. town.gd passes on what a
## place asks for. The buses are made when they are first needed: the two old
## nights never hear of them.

const STEP := "res://sound/town/step/%s%d.ogg"
const TAKES := 4
const FADE := .4	# Seconds a loop takes to come and to go.
const LOOP_NEAR := .22	# Share of its reach in which a loop is as loud as it was recorded.
const TREAD := {"gravel":.30,"asphalt":.27,"wood":.36,"iron":.31,"tile":.29,"carpet":.26,"mud":.31,"water":.45,"lino":.28}
## What a voice goes through at her ear and from a point, how far it carries from
## there and how loud, and which recording of the pipe lies on the same line.
const WAYS := {
	"phone":["speech","set",1.3,.8,"phone"], "red":["speech","set",1.3,.8,"phone"],
	"headset":["speech","set",1.2,.8,"phone"], "radio":["shoulder","set",2.2,.9,"radio"],
	"speaker":["set","set",3.1,1.,"speaker"], "intercom":["set","set",2.6,1.,"speaker"],
	"loudspeaker":["horn","horn",10.,1.,"loudspeaker"], "local":["there","there",3.2,1.,"phone"], "door":["wall","wall",3.4,1.,"phone"],
}
const DESK := Vector3(-.66,.80,.02)	# Where the telephone has its loudspeaker.
const Pipe := preload("res://sound/town/common/pipe.gd")

var ear			# sound.gd
var away := false
var yard := false	# Outside, but the station stands in front of her.
var echo := -1.		# Of the room she is in. Out of doors it is below zero.
var pipe := Pipe.new()	# The one behind him.
var _made := false
var _loops := {}
var _mouths := {}
var _asides := []
var _placed := AudioStreamPlayer3D.new()
var _reverb := AudioEffectReverb.new()
var _roof := AudioEffectLowPassFilter.new()
var _wet := 0.
var _shelter := 0.
var _last := {}

func setup(owner_) -> void:
	ear = owner_
	name = "OutThere"
	pipe.ear = ear
	_placed.name = "PlacedVoice"
	add_child(_placed)

func _make() -> void:
	if _made or not ear._buses.has("speech"): return
	_made = true
	for row in [["sky","weather"],["there","speech"],["set","there"],["wall","there"],["horn","there"],["shoulder","there"]]:
		ear._add_bus(row[0],row[1])
	_roof.cutoff_hz = 20000.
	_put("sky",_roof)
	_reverb.predelay_msec = 14.
	_reverb.damping = .6
	_reverb.wet = 0.
	_put("there",_reverb)
	_band("set",380.,3500.)
	_band("wall",70.,1150.)
	_band("horn",480.,3100.)
	var slap := AudioEffectDelay.new()
	# The far wall, and the one behind it.
	slap.dry = 1.
	slap.tap1_delay_ms = 92.
	slap.tap1_level_db = -13.
	slap.tap1_pan = -.3
	slap.tap2_delay_ms = 171.
	slap.tap2_level_db = -19.
	slap.tap2_pan = .4
	_put("horn",slap)
	_band("shoulder",300.,3400.)
	var side := AudioEffectPanner.new()
	side.pan = -.24
	_put("shoulder",side)

## The name of a bus. The first one who asks gets them all made.
func bus(id: String) -> StringName:
	_make()
	return ear._buses[id]

func _put(to: String, effect: AudioEffect) -> void: AudioServer.add_bus_effect(ear._index(to),effect)

func _band(to: String, low_hz: float, high_hz: float) -> void:
	var low := AudioEffectHighPassFilter.new()
	low.cutoff_hz = low_hz
	low.resonance = .5
	var high := AudioEffectLowPassFilter.new()
	high.cutoff_hz = high_hz
	high.resonance = .5
	high.db = AudioEffectFilter.FILTER_12DB
	_put(to,low)
	_put(to,high)

# Loops and single sounds. ----------------------------------------------------

func _source(at: Vector3, reach: float, through_: String) -> Node:
	var player
	if at==Vector3.INF: player = AudioStreamPlayer.new()
	else:
		player = AudioStreamPlayer3D.new()
		player.position = at
		player.max_db = 0.
		player.unit_size = maxf(.4,reach*LOOP_NEAR)
		player.max_distance = reach
		player.panning_strength = .8
		player.attenuation_filter_cutoff_hz = 5400.
		player.attenuation_filter_db = -9.
	player.bus = bus(through_)
	add_child(player)
	return player

func loop(handle: int, path: String, at: Vector3, reach: float, gain: float) -> void:
	var stream: AudioStream = load(path)
	if not stream: return
	if "loop" in stream: stream.loop = true
	var player := _source(at,reach,"sky" if at==Vector3.INF else "weather")
	player.stream = stream
	player.volume_db = -60.
	# Two loops of the same thing must not run in step.
	player.play(fposmod(handle*3.7,maxf(.1,stream.get_length())))
	_loops[handle] = {"player":player,"now":0.,"goal":db_to_linear(gain),"ends":false}

func stop(handle: int) -> void:
	if not _loops.has(handle): return
	_loops[handle].goal = 0.
	_loops[handle].ends = true

func level(handle: int, gain: float) -> void:
	if _loops.has(handle) and not _loops[handle].ends: _loops[handle].goal = db_to_linear(gain)

func carry(handle: int, at: Vector3) -> void:
	if _loops.has(handle) and _loops[handle].player is AudioStreamPlayer3D: _loops[handle].player.position = at

func shot(path: String, at: Vector3, gain: float, reach := 34.) -> Node:
	var stream: AudioStream = load(path)
	if not stream: return null
	if "loop" in stream and stream.loop: stream.loop = false
	var player := _source(at,reach,"room")
	if player is AudioStreamPlayer3D: player.unit_size = 3.
	player.stream = stream
	player.volume_db = gain
	player.finished.connect(player.queue_free)
	player.play()
	return player

## A sound of the shared kind at a point, by its loudness.
func strike(stream: AudioStream, at: Vector3, gain: float, reach := 3., pitch := 1.) -> Node:
	if not stream: return null
	var player := _source(at,34.,"room")
	if player is AudioStreamPlayer3D: player.unit_size = reach
	player.stream = stream
	player.volume_linear = gain
	player.pitch_scale = pitch
	player.finished.connect(player.queue_free)
	player.play()
	return player

func tread(kind: String, hurried: bool) -> void:
	var on := kind if TREAD.has(kind) else ("tile" if echo>=0. else "asphalt")
	var take := randi_range(0,TAKES-1)
	if take==_last.get(on,-1): take = (take+1)%TAKES
	_last[on] = take
	var path: String = ear.FIELD % ("lino%d" % take) if on=="lino" else STEP % [on,take]
	var player: Node = shot(path,Vector3.INF,linear_to_db(TREAD[on]*(1.4 if hurried else 1.)))
	if player: player.pitch_scale = randf_range(.95,1.05)

# Voices. ---------------------------------------------------------------------

## What is said through this channel comes from this point, until she leaves.
func mouth(channel: String, at: Vector3) -> void: _mouths[channel] = at

func hush() -> void:
	_mouths.clear()
	for each in _asides: _free(each.player)
	_asides.clear()

## Where the voice of a line is, or INF for one that is at her ear.
func spot(channel: String) -> Vector3:
	if _mouths.has(channel): return _mouths[channel]
	if not away:
		if channel=="speaker": return DESK
		if channel=="door": return ear.BEYOND
	return Vector3.INF

## What this channel means where she is now.
func route(channel: String) -> Dictionary:
	var way: Array = WAYS.get(channel,WAYS.local)
	var at := spot(channel)
	var near := at==Vector3.INF
	return {"channel":channel,"bus":way[0] if near else way[1],"at":at,"reach":way[2],"gain":1. if near else way[3],"pipe":way[4]}

## Get the player ready through which this line is heard.
func speaker(way: Dictionary) -> AudioStreamPlayer3D:
	_set_up(_placed,way)
	return _placed

func _set_up(player: AudioStreamPlayer3D, way: Dictionary) -> void:
	player.position = way.at
	player.bus = bus(way.bus)
	player.unit_size = way.reach
	player.volume_linear = way.gain
	player.max_db = 0.
	player.panning_strength = .85
	player.attenuation_filter_cutoff_hz = 5000.
	player.attenuation_filter_db = -10.

## A sound on the line of a voice: out of the same thing, from the same place.
func through(way: Dictionary, stream: AudioStream, gain: float) -> Node:
	if not stream or way.is_empty(): return null
	var player
	if way.at==Vector3.INF:
		player = AudioStreamPlayer.new()
		player.bus = bus(way.bus)
	else:
		player = AudioStreamPlayer3D.new()
		_set_up(player,way)
	add_child(player)
	player.volume_linear = way.gain*gain
	player.stream = stream
	player.finished.connect(player.queue_free)
	player.play()
	return player

## The lines of a scene from a point of the place, beside whatever is being said.
func aside(takes: Array, at: Vector3, channel: String) -> void:
	var paths := []
	for id in takes:
		if ResourceLoader.exists(ear.take_path(id)): paths.append(ear.take_path(id))
	if paths.is_empty(): return
	var player := AudioStreamPlayer3D.new()
	add_child(player)
	var way := route(channel)
	way.merge({"at":at,"bus":WAYS.get(channel,WAYS.local)[1],"gain":WAYS.get(channel,WAYS.local)[3]},true)
	_set_up(player,way)
	_asides.append({"player":player,"paths":paths,"rest":0.})

# Every frame. ----------------------------------------------------------------

func frame(dt: float) -> void:
	for handle in _loops.keys():
		var row: Dictionary = _loops[handle]
		row.now = lerpf(row.now,row.goal,1.-exp(-dt*3./FADE))
		row.player.volume_linear = maxf(row.now,.00001)
		if row.ends and row.now<.002:
			_free(row.player)
			_loops.erase(handle)
	for each in _asides.duplicate():
		if each.player.playing: continue
		each.rest -= dt
		if each.rest>0.: continue
		if each.paths.is_empty():
			_free(each.player)
			_asides.erase(each)
			continue
		each.player.stream = load(each.paths.pop_front())
		each.player.play()
		each.rest = .16
	pipe.frame(dt)
	if not _made: return
	# A roof shuts the rain out. What is left of it is low.
	_shelter = lerpf(_shelter,1. if away and echo>=0. else 0.,1.-exp(-dt*5.))
	_roof.cutoff_hz = lerpf(20000.,900.,pow(_shelter,.35))
	ear._level("sky",lerpf(1.,.34,_shelter))
	_wet = lerpf(_wet,reverb(),1.-exp(-dt*5.))
	_reverb.wet = _wet
	_reverb.room_size = lerpf(.25,.82,clampf(echo,0.,1.))

## How much of a room answers. At home that is what sound.gd takes for it.
func reverb() -> float:
	if not away: return .07+.12*ear._hall
	return .012 if echo<0. else .05+.27*echo

func _free(player: Node) -> void:
	if is_instance_valid(player) and not player.is_queued_for_deletion():
		player.stop()
		player.queue_free()

func close() -> void:
	hush()
	for row in _loops.values(): _free(row.player)
	_loops.clear()
	for player in get_children():
		if player is AudioStreamPlayer or player is AudioStreamPlayer3D:
			player.stop()
			player.stream = null
	pipe.reset()
