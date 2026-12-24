extends Node
## What is heard where the station is not: loops and single sounds of a place,
## the ground under her boots, voices that come from a point out there. And what
## a voice comes out of: the loudspeaker of the desk telephone, the radio on her
## shoulder, a horn at the end of a corridor.
##
## sound.gd owns the one voice that the captions follow. town.gd passes on what a
## place asks for. The buses are made when they are first needed: the two old
## nights never hear of them.

const STEP := "res://sound/town/common/step/%s%d.ogg"
const TAKES := 4
const FADE := .4	# Seconds a loop takes to come and to go.
const LOOP_NEAR := .22	# Share of its reach in which a loop is as loud as it was recorded.
const TREAD := {"gravel":.30,"asphalt":.27,"concrete":.27,"wood":.36,"stairs":.34,"boards":.33,"planks":.34,"iron":.31,
	"grating":.28,"tile":.29,"carpet":.26,"mud":.31,"lino":.28,"water":.34,"deep":.38}
const ANKLE := .04	# Metres of water from which on it is no longer the ground that sounds,
const KNEE := .30	# and from which on nothing splashes any more.
## What a voice goes through at her ear and from a point, how far it carries from
## there and how loud, and which recording of the pipe lies on the same line.
##
## The recordings already sound like the thing they come out of. Only a voice that
## was recorded for something else is put through a filter here.
const WAYS := {
	"phone":["speech","set",1.3,.8,"phone"], "red":["speech","set",1.3,.8,"phone"],
	"headset":["cans","set",1.2,.8,"phone"], "radio":["shoulder","set",2.2,.9,"radio"],
	"speaker":["set","set",4.2,1.,"speaker"], "intercom":["set","set",2.6,1.,"speaker"],
	"loudspeaker":["horn","horn",10.,.85,"loudspeaker"], "local":["there","there",3.2,1.,"phone"], "door":["wall","wall",3.4,1.2,"phone"],
}
## A room that answers lifts them. With the rain on top nothing reaches above -3 dB.
const AT_EAR := {"radio":.86,"local":.78,"loudspeaker":.85}
const SMALL := ["phone","red","headset","radio","speaker","intercom"]	# All of them narrow already.
## "I'm right here." It comes out of a receiver and out of her radio in one instant.
const BOTH := ["house_both"]
## On the red line every word is there before it is said, very softly. Nine minutes
## are a long way for a wire.
const AHEAD := .34
const AHEAD_GAIN := .09
const DESK := Vector3(-.66,.80,.02)	# Where the telephone has its loudspeaker.
const ASKS := ["phone_ring"]	# No weather: it hangs on the slider for telephones and things she touches.
## Every clock hangs on the wire of the old exchange and jumps when the others do:
## the one at the desk, the one that stamps the cards, and one next door.
const CLOCKS := [Vector3(1.528,1.703,-1.60),Vector3(.786,1.46,6.88),Vector3(4.3,2.1,7.4)]
## The rain of a place under the open sky and in its rooms, until it says otherwise.
## The truck has a roof and an engine of its own.
const RAIN := {"yard":["rain_open","rain_in_kitchen"],"poles":["rain_forest","rain_in_kitchen"],"school":["rain_open","rain_in_school"],
	"house":["rain_open","rain_in_kitchen"],"motel":["rain_gallery","rain_in_kitchen"],"cells":["rain_porch","rain_in_cells"],
	"kit":["rain_porch","rain_in_kitchen"],"exchange":["rain_open","rain_in_school"],"ride":["",""]}
const BED := {"rain_in_kitchen":.75,"rain_in_school":.68,"rain_in_cells":.62}
const ACROSS := Vector3(-7.,2.2,-9.)	# From the desk the river lies behind the window.
const COMMON := "res://sound/town/common/%s.ogg"
const RATTLE := .3	# Closer together than this, minutes are no longer single ones.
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
var _second: AudioStreamPlayer
var _ahead := 0.
var BOTH_FOR_TEST := []
var _reverb := AudioEffectReverb.new()
var _roof := AudioEffectLowPassFilter.new()
var _wet := 0.
var _shelter := 0.
var _cab := 0.	# The cab of the truck is no roof between her and its noises.
var place := ""
var _beds := {}		# id: player
var _sky := []		# What this place wants to have above it, [] for the usual.
var _last := {}
var _depth := 0.
var _due := []		# [seconds, what]
var _clocks: Array = []
var _on_the_way := []	# [seconds, recording, loudness, bus, pitch]
var _hold := 0.		# So long the old place is still heard, although she has gone.
var _kept: Variant = ""
var _still := 0.	# 1 when only that is left,
var _fall := 0.		# and how fast it gets there.
var _minute := 9.	# Seconds since the clocks jumped.
var _answers := 0

func setup(owner_) -> void:
	ear = owner_
	name = "OutThere"
	pipe.ear = ear
	_placed.name = "PlacedVoice"
	add_child(_placed)

func _make() -> void:
	if _made or not ear._buses.has("speech"): return
	_made = true
	for row in [["sky","weather"],["there","speech"],["set","there"],["wall","there"],["horn","there"],["shoulder","there"],["cans","speech"],["held","speech"],["seat","there"],["dash","there"]]:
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
	for each in [["shoulder",-.24],["cans",-.30],["held",.36],["seat",.46],["dash",.21]]:
		var side := AudioEffectPanner.new()
		side.pan = each[1]
		_put(each[0],side)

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
	var player := _source(at,reach,"sky" if at==Vector3.INF else "room" if path.get_file().get_basename() in ASKS else "weather")
	player.stream = stream
	player.volume_db = -60.
	if player is AudioStreamPlayer3D: player.max_db = gain
	# Two loops of the same thing must not run in step.
	player.play(fposmod(handle*3.7,maxf(.1,stream.get_length())))
	_loops[handle] = {"player":player,"now":0.,"goal":db_to_linear(gain),"ends":false}

func stop(handle: int) -> void:
	if not _loops.has(handle): return
	_loops[handle].goal = 0.
	_loops[handle].ends = true

func level(handle: int, gain: float) -> void:
	if not _loops.has(handle) or _loops[handle].ends: return
	_loops[handle].goal = db_to_linear(gain)
	var player = _loops[handle].player
	if player is AudioStreamPlayer3D: player.max_db = maxf(gain,linear_to_db(maxf(_loops[handle].now,.00001)))

func carry(handle: int, at: Vector3) -> void:
	if _loops.has(handle) and _loops[handle].player is AudioStreamPlayer3D: _loops[handle].player.position = at

func shot(path: String, at: Vector3, gain: float, reach := 34.) -> Node:
	var stream: AudioStream = load(path)
	if not stream: return null
	if path.get_file().begins_with("wiper"): beat()
	if "loop" in stream and stream.loop:
		stream = stream.duplicate()	# The same recording may go round somewhere else.
		stream.loop = false
	var player := _source(at,reach,"room")
	if player is AudioStreamPlayer3D:
		player.unit_size = 3.
		player.max_db = gain	# Nearer than that it is as loud as the place has said, not more.
	player.set_meta("once",true)
	player.stream = stream
	player.volume_db = gain
	player.finished.connect(player.queue_free)
	player.play()
	return player

## A sound of the shared kind at a point, by its loudness.
func strike(stream: AudioStream, at: Vector3, gain: float, reach := 3., pitch := 1.) -> Node:
	if not stream: return null
	var player := _source(at,34.,"room")
	if player is AudioStreamPlayer3D:
		player.unit_size = reach
		player.max_db = minf(0.,linear_to_db(gain*1.6))	# With her nose on it, 4 dB more.
	player.set_meta("once",true)
	player.stream = stream
	player.volume_linear = gain
	player.pitch_scale = pitch
	player.finished.connect(player.queue_free)
	player.play()
	return player

func _some(id: String, count: int) -> AudioStream:
	var take := (int(_last.get(id,0))+randi_range(1,count-1))%count
	_last[id] = take
	return load(COMMON % (id+str(take)))

func later(seconds: float, what: Callable) -> void: _due.append([seconds,what])

# Rain. -----------------------------------------------------------------------

## One bed under the open sky and one for the rooms. Say it again when she stands
## under something else, it fades over. "" is no rain at all. It follows the storm.
func rain(outside := "rain_open", inside := "rain_in_kitchen") -> void: _sky = [outside,inside]

func _weather(dt: float) -> void:
	var goal := {}
	if away:
		var pair: Array = _sky if _sky else RAIN.get(place,["rain_open","rain_in_kitchen"])
		var much: float = smoothstep(0.,.25,ear._rain)*lerpf(.55,1.,ear._rain)*left("rain")
		for i in 2:
			if pair[i]!="": goal[pair[i]] = maxf(goal.get(pair[i],0.),BED.get(pair[i],1.)*much*sqrt(_shelter if i==1 else 1.-_shelter))
	for id: String in goal:
		if _beds.has(id) or goal[id]<.01: continue
		var player := AudioStreamPlayer.new()
		player.stream = load(COMMON % id)
		if not player.stream: continue
		player.stream.loop = true
		player.bus = bus("weather")
		player.volume_db = -60.
		add_child(player)
		player.play(randf()*player.stream.get_length())
		_beds[id] = player
	for id: String in _beds.keys():
		var player: AudioStreamPlayer = _beds[id]
		var to: float = maxf(goal.get(id,0.),.00001)
		# Each new value is a new list for the mixer, and most of the night nothing changes.
		if absf(player.volume_linear-to)>.0005: player.volume_linear = lerpf(player.volume_linear,to,1.-exp(-dt*3.))
		if goal.get(id,0.)<.01 and player.volume_linear<.003:
			_free(player)
			_beds.erase(id)

## Under a roof 1, under the open sky 0.
func shelter() -> float: return _shelter

# Clocks. ---------------------------------------------------------------------

## Where the clocks of this place hang, in the world. Forgotten when she leaves.
func clocks(points: Array) -> void: _clocks = points

## A minute falls. The nearest clock is hard and close, and every other one in the
## building answers through the walls. Many minutes in a row are a rattle.
func clack() -> void:
	var fast := _minute<RATTLE
	_minute = 0.
	var all := (_clocks if away or not _clocks.is_empty() else CLOCKS).duplicate()
	if all.is_empty():
		# No clock far and wide. It still comes across the water.
		if not fast: strike(_some("clack_town",3),Vector3.INF,.13)
		return
	var ears: Vector3 = ear._listener()
	all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return ears.distance_squared_to(a)<ears.distance_squared_to(b))
	strike(_some("clack",3),all[0],.27 if fast else .42,2.6,randf_range(.985,1.015))
	_answers += 1
	if fast and _answers%2==1: return
	for i in range(1,mini(all.size(),4)):
		var at: Vector3 = all[i]
		later(.05+.055*i+randf_range(0.,.02),func() -> void: strike(_some("clack_far",3),at,.17,4.2))

## The second hand of the clock at the desk wants on and cannot.
func twitch() -> void:
	if left("clock")>.05: strike(_some("twitch",3),CLOCKS[0],.075*left("clock"),.9)

## So deep she stands in water, in metres. A place may say this in every frame.
func wade(depth: float) -> void: _depth = depth

func tread(kind: String, hurried: bool) -> void:
	var on := kind if TREAD.has(kind) else ("tile" if echo>=0. else "asphalt")
	if _depth>ANKLE: on = "deep" if _depth>KNEE else "water"
	var take := randi_range(0,TAKES-1)
	if take==_last.get(on,-1): take = (take+1)%TAKES
	_last[on] = take
	var path: String = ear.FIELD % ("lino%d" % take) if on=="lino" else STEP % [on,take]
	var player: Node = shot(path,Vector3.INF,linear_to_db(TREAD[on]*(1.4 if hurried else 1.)))
	if player: player.pitch_scale = randf_range(.95,1.05)

# Voices. ---------------------------------------------------------------------

## What is said through this channel comes from this point, until she leaves.
func mouth(channel: String, at: Vector3) -> void: _mouths[channel] = at

## The wipers turn. The truck calls this at every stroke, or plays a sound whose
## name begins with "wiper", which does the same.
func beat() -> void: pipe.beat()

func hush() -> void:
	_asked = ""
	if _fall>0.: back(1.5)	# Silence belongs to a place.
	_mouths.clear()
	_ours = true
	_clocks = []
	_sky = []
	_depth = 0.
	_due.clear()
	for each in _asides: _free(each.player)
	_asides.clear()

## A save is loaded, maybe of the same place: the door that has just come down stands there again, and
## nobody hears it fall any more. What is at her ear rings out.
func cut() -> void:
	for player in get_children():
		if player is AudioStreamPlayer3D and player.has_meta("once"): _free(player)

## Where the voice of a line is, or INF for one that is at her ear.
func spot(channel: String) -> Vector3:
	if _mouths.get(channel,Vector3.INF)!=Vector3.INF: return _mouths[channel]
	if not away:
		if channel=="speaker": return DESK
		if channel=="door": return ear.BEYOND
	return Vector3.INF

## What this channel means where she is now. Made is what the voice was recorded for.
func route(channel: String, made := "") -> Dictionary:
	var way: Array = WAYS.get(channel,WAYS.local)
	var at := spot(channel)
	var near := at==Vector3.INF
	var out := {"channel":channel,"bus":way[0] if near else way[1],"at":at,"reach":way[2],"gain":AT_EAR.get(channel,1.) if near else way[3],"pipe":way[4]}
	# In the truck the radio is a loudspeaker in the dash, on her right.
	if near and channel=="radio" and place=="ride": out.bus = "dash"
	if out.bus in ["set","wall","horn"] and (made==channel or channel in SMALL and made in SMALL): out.bus = "there"
	return out

func out_of_both(scene: String) -> bool: return scene in BOTH or scene in BOTH_FOR_TEST

## The same recording a second time, in the same instant: the radio on her shoulder
## in the kitchen, or the word that is there before it is said.
func beside(way: Dictionary, stream: AudioStream, scene: String) -> bool:
	var both := out_of_both(scene)
	if not both and (way.get("channel","")!="red" or way.at!=Vector3.INF): return false
	if not is_instance_valid(_second):
		_second = AudioStreamPlayer.new()
		_second.name = "SecondVoice"
		add_child(_second)
	_second.bus = bus("shoulder" if both else "speech")
	_second.volume_linear = .55 if both else AHEAD_GAIN
	_second.stream = stream
	_ahead = 0. if both else AHEAD
	return true

func beside_starts() -> void: _second.play(_ahead)

func alone_again() -> void:
	if is_instance_valid(_second): _second.stop()

## Get the player ready through which this line is heard.
func speaker(way: Dictionary) -> AudioStreamPlayer3D:
	_set_up(_placed,way)
	return _placed

func _set_up(player: AudioStreamPlayer3D, way: Dictionary) -> void:
	player.position = way.at
	player.bus = bus(way.bus)
	player.unit_size = way.reach
	player.volume_linear = way.gain
	player.max_db = linear_to_db(way.gain)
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
		player.max_db = linear_to_db(way.gain*gain)	# The same law as for the voice, or it is louder close by.
	add_child(player)
	player.volume_linear = way.gain*gain
	player.stream = stream
	player.finished.connect(player.queue_free)
	player.play()
	return player

## The lines of a scene from a point of the place, beside whatever is being said.
func aside(takes: Array, at: Vector3, channel: String) -> void:
	var paths := []
	var made := ""
	for id in takes:
		if ResourceLoader.exists(ear.take_path(id)): paths.append(ear.take_path(id))
		made = ear.recorded_for(id)
	if paths.is_empty(): return
	var player := AudioStreamPlayer3D.new()
	add_child(player)
	var before: Vector3 = _mouths.get(channel,Vector3.INF)
	_mouths[channel] = at
	_set_up(player,route(channel,made))
	_mouths[channel] = before
	_asides.append({"player":player,"paths":paths,"rest":0.})

# The sounds in square brackets. ----------------------------------------------

## What is heard over the wire lies in common/line, by its cue. These three are in
## the building, and only heard when the school does not make them itself.
const ABOUT := {"chair_far":[Vector3(1.4,-.9,-15.),.62],"chair_right":[Vector3(7.,-.9,-2.),.42],"chair_up":[Vector3(.6,2.7,-2.4),.55]}

## And what is not said by a thing that stands where it stands: the beige telephone.
const THINGS := {"keys":[Vector3(-.697,.90,-.055),.8]}

func on_the_wire(id: String) -> String: return COMMON % ("line/"+id)

## Something that nobody says, somewhere round her. How long it takes.
func about(id: String) -> float:
	if THINGS.has(id):
		var made: AudioStream = load(COMMON % id)
		strike(made,THINGS[id][0],THINGS[id][1])
		return made.get_length()
	if not ABOUT.has(id): return 0.
	var stream: AudioStream = load(COMMON % id)
	var camera := get_viewport().get_camera_3d()
	var turned := camera.global_basis.get_euler().y if camera else 0.
	strike(stream,ear._listener()+Vector3(ABOUT[id][0]).rotated(Vector3.UP,turned),ABOUT[id][1],8.)
	return stream.get_length()

# The telephone in the yard. --------------------------------------------------

const BOOTH := Vector3(-8.05,1.35,1.22)	# Beside the station, if the yard does not say it: mouth("booth",at).
const SOUTH := Vector3(0.,1.25,7.95)	# The door between her and the yard.
const PEAL := 6.	# Two seconds of bell, four of rain.
## File, gain, metres, at the most, and what the way takes of its brightness.
const BELLS := [["booth_ring",1.,11.,1.,5000.,-8.],["booth_ring_door",.30,2.9,.30,1600.,-15.]]
const SOON := 1.05	# It rings into the open line as soon as he has knocked once,
const APART := 3.2	# but never so soon after the last time that two peals become one.
const LATER := 2.1	# After the lights have gone out the rain is there again by then.
var ringing := false	# The story says so,
var _ours := true	# and the yard does not do it itself.
var _peal := 0.
var _open := 0.		# 1 outside, 0 behind the door.
var _bells := []
var _in_print := 0
var _was_out := false

## Nobody speaks for three seconds, but the line is open: the pipe behind him, then the
## telephone in the yard, and then he says which telephone that is.
func opens() -> void:
	pipe.opens(route("radio"))
	_peal = maxf(SOON,_peal-PEAL+APART)

## booth(false): this yard rings its telephone itself, until she leaves.
func booth(ours := true) -> void: _ours = ours

## Twice the same bell at the same moment, in the lot and on her side of the door. She
## opens it, and the one becomes the other.
func _booth(dt: float) -> void:
	_peal -= dt
	_open = move_toward(_open,1. if away and _hold<=0. else 0.,dt/.3)
	var on := ringing and (place=="yard" and _ours or place=="")
	if pipe._scene==pipe.BEFORE and pipe._there and pipe._since<2.5: _peal = maxf(_peal,.1)
	if away!=_was_out:
		_was_out = away
		_in_print = 0
	if on and _peal<=0. and not ear._muted and ear._silence<=0.:
		_peal = PEAL
		var at := spot("booth")
		if at==Vector3.INF and (yard or not away): at = BOOTH
		_bells.clear()
		for i in 2:
			var row: Array = BELLS[i]
			var bell := strike(load(COMMON % row[0]),SOUTH if i==1 else at,row[1],row[2])
			_bells.append(bell)
			bell.volume_linear = maxf(.00001,_ring(i))
			if not bell is AudioStreamPlayer3D: continue
			bell.max_db = linear_to_db(row[3])
			bell.attenuation_filter_cutoff_hz = row[4]
			bell.attenuation_filter_db = row[5]
		# Whoever cannot hear it reads it, as soon as nobody speaks. On the open line the pipe
		# is in print, and one would take the place of the other.
		if _in_print<3 and not ear._speaking() and not ear._waiting:
			_in_print += 1
			ear.sound_caption.emit("[ A telephone rings outside. ]" if not away else "[ The telephone in the booth rings. ]")
	if not on:
		_peal = 0.
		_in_print = 0
	for i in _bells.size():
		if not is_instance_valid(_bells[i]): continue
		# Lifted in the middle of a stroke. Nobody can cut a bell off without a click.
		var goal := _ring(i) if on else 0.
		_bells[i].volume_linear = maxf(.00001,lerpf(_bells[i].volume_linear,goal,1.-exp(-dt/(.10 if on else .03))))
		if not on and _bells[i].volume_linear<.0005: _free(_bells[i])

func _ring(i: int) -> float:
	var much: float = BELLS[i][1]*left("booth")*(_open if i==0 else 1.-_open)
	return much*(.45 if ear._speaking() and i==0 else 1.)

# The mains fail. -------------------------------------------------------------

## A hand of iron falls back on its stop, and everything that hummed is gone. The rain comes
## back first, and then the telephone in the yard. It does not ring into the silence.
func lights_out(at: Vector3) -> void:
	var clunk := strike(load(COMMON % "mains_out"),at,1.,5.5)
	if clunk is AudioStreamPlayer3D: clunk.max_db = 4.	# For once as loud as somebody who speaks.
	_peal = maxf(LATER,_peal-PEAL+APART)

# In the dark between two places. ---------------------------------------------

const STEPS := {"wet":["water",.52],"deep":["deep",.60],"floor":["tile",.50],"hard":["concrete",.50]}

## What is heard of a way while the picture is black: how long that takes, in
## seconds. The sounds go on over the arrival, so nobody waits for the last of them.
func travel(way: String) -> float:
	var from := way.get_slice(">",0)
	var to := way.get_slice(">",1).get_slice(":",0)
	_on_the_way.clear()
	_hold = .9 if from=="station" else (1.25 if from=="ride" else .5)
	var t := 0.
	if from=="station":
		_then(t,"bolt",.5)
		t = _boots(1.05,"wet",2)
	elif from=="ride":
		_then(0.,"ride/engine_off",.5)
		_truck_door(.95)
		t = _boots(1.85,"wet",1 if to=="station" else 2)
	elif from=="yard" and to=="station": t = _boots(.05,"wet",2)
	else: t = _boots(.05,"hard",2)
	if to=="station":
		_hold = t
		t = _boots(t,"floor",2)
		_then(t,"bolt",.42)
		t += .5
	elif to=="ride":
		_hold = t+.72	# Until the door of the truck has shut.
		t = _truck_door(t)
		_then(t,"ride/engine_start",.5)
		t += .6
	return t

## Hers on the left, and whoever sits beside her pulls the other one shut.
func _truck_door(t: float) -> float:
	_then(t,"ride/door",.55,"shoulder")
	if ear.aboard>0: _then(t+.55,"ride/door",.40,"seat",.965)
	return t+(1.7 if ear.aboard>0 else 1.15)

func _boots(from: float, on: String, count: int) -> float:
	for i in count: _then(from+i*STEPS[on][1]*randf_range(.96,1.05),"step/%s%d" % [STEPS[on][0],randi_range(0,TAKES-1)],.30)
	return from+count*STEPS[on][1]

## The truck's own sounds come first, if its builder has made them.
func _then(seconds: float, id: String, gain: float, on := "", pitch := 1.) -> void:
	var path := "res://sound/town/%s.ogg" % id
	if not id.begins_with("ride/") or not ResourceLoader.exists(path): path = COMMON % id.trim_prefix("ride/")
	_on_the_way.append([seconds,path,gain,on,pitch])

## Far off, for somebody at the window: the bell of the crossing, the siren twice,
## and then the bridge goes. Nine seconds, or whatever the story gives it. She has just
## solved a riddle by these sounds, so each has to be known again through the rain.
func bridge(seconds: float) -> void:
	var beat := seconds/9.
	# It breaks loudest two seconds after it has begun. The siren has called twice by then, and
	# the lamps over there have their nine seconds.
	for row in [[0.,"bridge_bell",.75],[.7,"siren_twice",.8],[5.4,"bridge_crash",1.4]]:
		later(row[0]*beat,func() -> void:
			var player := strike(load(COMMON % row[1]),ACROSS if not away else Vector3.INF,row[2],9.)
			if player: player.bus = bus("weather"))

## The six sirens of the valley, 0 to 5, each farther off. From the high windows, if
## the exchange says where they are.
func siren(number: int, at := Vector3.INF) -> void:
	var player := strike(load(COMMON % ("valley_siren%d" % clampi(number,0,5))),at,.8,9.)
	player.bus = bus("weather")

# Silence. --------------------------------------------------------------------

## After these words only that is left, until somebody else speaks.
const LEAVES := {"line_seven":"rain"}
var _asked := ""

func _after(scene: String) -> void:
	if LEAVES.has(scene):
		_asked = scene
		only(LEAVES[scene],5.)
	elif _asked!="" and not scene.begins_with(_asked):
		_asked = ""
		back(7.)

## Everything goes down but one thing: "rain", "clock", "pipe", a bed of the room
## ("hum"), or the number that loop() gave a place. "" leaves nothing at all.
## What she does herself, and what is said, is heard as always.
func only(what: Variant = "", seconds := 4.) -> void:
	_kept = what
	_fall = 1./maxf(.05,seconds)

## And back.
func back(seconds := 6.) -> void: _fall = -1./maxf(.05,seconds)

## How much of a thing is left, 0 to 1.
func left(what: Variant) -> float:
	if _still<=0. or (typeof(what)==typeof(_kept) and what==_kept): return 1.
	return (1.-_still)*(1.-_still)

# Every frame. ----------------------------------------------------------------

func frame(dt: float) -> void:
	_still = clampf(_still+_fall*dt,0.,1.)
	_minute += dt
	for row in _on_the_way.duplicate():
		# Loading is one long frame. The picture does not count it either.
		row[0] -= minf(dt,.1)
		if row[0]<=0.:
			_on_the_way.erase(row)
			var player := strike(load(row[1]),Vector3.INF,row[2],3.,row[4])
			if player and row[3]!="": player.bus = bus(row[3])
	for row in _due.duplicate():
		row[0] -= dt
		if row[0]<=0.:
			_due.erase(row)
			row[1].call()
	for handle in _loops.keys():
		var row: Dictionary = _loops[handle]
		row.now = lerpf(row.now,row.goal*left(handle),1.-exp(-dt*3./FADE))
		if absf(row.player.volume_linear-row.now)>.0005: row.player.volume_linear = maxf(row.now,.00001)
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
	if not _made and not away and not ringing: return
	_make()
	_booth(dt)
	_hold = maxf(0.,_hold-minf(dt,.1))	# As the noises of the way are counted.
	if _hold>0.: return
	_weather(dt)
	# A roof shuts the rain out. What is left of it is low.
	# In the truck the loops without a point are the truck itself. They keep below his voice and
	# below the knock behind it.
	_shelter = lerpf(_shelter,1. if away and echo>=0. and place!="ride" else 0.,1.-exp(-dt*5.))
	_cab = lerpf(_cab,1. if place=="ride" else 0.,1.-exp(-dt*5.))
	_roof.cutoff_hz = lerpf(20000.,900.,pow(_shelter,.35))
	ear._level("sky",lerpf(lerpf(1.,.45,_cab),.34,_shelter))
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
	for each in _beds.values(): _free(each)
	_beds.clear()
	for player in get_children():
		if player is AudioStreamPlayer or player is AudioStreamPlayer3D:
			player.stop()
			player.stream = null
	pipe.reset()
	alone_again()
	_on_the_way.clear()
	_due.clear()
	_hold = 0.
	_still = 0.
	_fall = 0.
