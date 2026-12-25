extends Node
## Leaving the station and coming back. Loads one place at a time beside it, in
## the same world and with the same player, and keeps what a place remembers.
##
## The screen is black in between. shade says how black, and whoever owns the
## picture draws it (main.gd). Nothing in here needs the station, so that
## tools/town/walk.gd can walk through a place alone.

signal arrived(place_id: String)	# The player stands there. "" is the station.
signal parted(place_id: String)		# And has just left there.

const Place := preload("res://town/place.gd")
const Atmosphere := preload("res://world/atmosphere.gd")
const StandIn := preload("res://town/blank/stand_in.gd")
const Warm := preload("res://town/warm.gd")
const PLAIN := "res://town/blank/plain.gd"
const ARMS := 2048	# LAYER in held/held.gd.
## What a place lets be heard and nobody says, for whoever cannot hear it. Only what is
## there, never what it means.
const PRINT := {
	"yard/bottle_ring_1":"[ It rings. ]", "yard/bottle_ring_3":"[ It rings. ]",
	"yard/bottle_full":"[ It does not ring. ]",
	"motel/bottle_down":"[ A bottle is set down. ]", "motel/knock_soft":"[ A knock overhead. ]",
	"motel/chain_slide":"[ Overhead, a chain. ]", "motel/door_above":"[ Overhead, a door. ]",
	"motel/slipper":"[ Slippers. ]", "motel/slipper_iron":"[ Slippers on the iron stairs. ]",
	"motel/slipper_deck":"[ Slippers. ]", "motel/third_step":"[ One more step. ]",
	"motel/cup_down":"[ By the bed, a cup is set down. ]",
	"house/slipper":"[ Slippers on the stairs. ]", "house/stair":"[ A stair creaks. ]",
	"house/drawer":"[ Everything in it slides. ]", "house/creak_up":"[ Overhead, a chair. ]",
	"school/hum_back":"[ The hum is back. ]", "school/child_shift":"[ Something moves in a cupboard. ]",
	"cells/knock_pipe":"[ A knock on the pipe. ]", "cells/answer_pipe":"[ A knock from further along. ]",
	"cells/answer_one":"[ Knocks from further along. ]", "cells/answer_more":"[ One more than yours. ]",
	"cells/answer_here":"[ A knock on the pipe, beside you. ]"
}
const PAUSE := 8000	# Milliseconds of quiet after which the same thing is written again.
const SINGLE := ["motel/bottle_down","house/stair","cells/answer_more"]	# But these every time: the second one was not her.
const AGAIN := 5000	# And after which it is, when something else was written in between.
const LATE := 12000	# What was heard so long ago is not written any more.
const HOME := {"at":Vector3(0.,.005,7.2),"yaw":0.,"pitch":-.06}
const OUT := .34	# Seconds until it is black.
const UNDER := .55	# And stays so, at the least.
const IN := .7

var player
var night
var sound		# sound/out_there.gd, or null in a tool
var held		# held/held.gd: what she carries in her hands. null while nobody is to see it.
var place: Place
var wants_light := false	# What the player's own key has last done to the flashlight.
var where := ""		# Id of the place. "" is the station.
var way := ""		# How the player came here.
var shade := 0.
var travelling := false
var exposure := Atmosphere.EXPOSURE*1.05
var calm := false	# The player has chosen Reduce flashes: what blinks swells instead.
var mirrors := true	# Window reflections, as chosen. The water in a place is one, too.
var casts := true	# Dynamic shadows, as chosen. A place asks before it gives one to a lamp of its own.
var log_sounds := false
var plain_places := OS.get_environment("HWH_PLAIN_PLACES")!=""	# Gray rooms everywhere, for the test of the whole night.
var _parts: Array[Node3D] = []	# Of the station. Hidden while the player is away.
var _kept := {}		# What each place remembered when it was left.
var _turn := 0
var _heard := {}	# When something of PRINT was last heard.
var _written := ""	# What of it was written last.
var _late := ""		# Heard while somebody spoke. It is written after that,
var _since := 0		# unless that takes too long.
var _dark := 0.	# How long the sounds of the way have already been heard in the black.
var _handles := 0
var _missing := {}
var _next := ""		# The place that is fetched ahead,
var _wanted: Array[String] = []	# what of it is still on its way,
var _fetched: Array[Resource] = []	# and what is here.
var _lit := false
var _gas := false	# Pressed once, and it stays down until the next time.
var _pressed := false
var took := {}		# How long each place took to come up, in seconds. For tools.

func _init() -> void:
	name = "Town"
	# After the player has moved, before the lamp in her hand and the sound.
	process_priority = 700
	process_physics_priority = 10

func bind(operator, parts: Array[Node3D] = [], ear = null) -> void:
	player = operator
	_parts = parts
	sound = ear

func away() -> bool: return where!=""

## A place can be left without a door, too: go("street>station").
func go(new_way: String) -> void:
	if travelling: return
	travelling = true
	_turn += 1
	var turn := _turn
	player.cinematic = true
	player.velocity = Vector3.ZERO
	expect(new_way.get_slice(Place.WAY,1).get_slice(":",0))
	if not await _darken(turn,OUT): return
	var under := UNDER
	# What is heard of the way takes its time, and the picture waits for it.
	if sound: under = maxf(under,_heard_of(new_way))
	_dark = 0.
	_late = ""
	# One black picture first, or the work is seen as a frozen one.
	if not await _tick(turn): return
	_move(new_way)
	player.cinematic = true
	if place and Warm.wanted(get_tree()): await Warm.run(place,player)
	if turn!=_turn: return
	if not await _stay_dark(turn,maxf(under-_dark,UNDER)): return
	travelling = false
	player.cinematic = false
	arrived.emit(where)
	await _brighten(turn)

## It goes black for a moment, for something that nobody sees happen.
func blink(seconds: float, then := Callable()) -> void:
	if travelling: return
	travelling = true
	_turn += 1
	var turn := _turn
	player.cinematic = true
	player.velocity = Vector3.ZERO
	if not await _darken(turn,.12): return
	if then.is_valid(): then.call()
	if not await _stay_dark(turn,seconds): return
	travelling = false
	player.cinematic = false
	await _brighten(turn)

## One frame further. False when something else has happened meanwhile.
func _tick(turn: int) -> bool:
	await get_tree().process_frame
	while turn==_turn and get_tree().paused: await get_tree().process_frame
	return turn==_turn

func _darken(turn: int, seconds: float) -> bool:
	while shade<1.:
		if not await _tick(turn): return false
		shade = minf(1.,shade+get_process_delta_time()/seconds)
	return true

func _stay_dark(turn: int, seconds: float) -> bool:
	var dark := 0.
	while dark<seconds:
		if not await _tick(turn): return false
		# Loading is one long frame. It does not count as waiting.
		dark += minf(get_process_delta_time(),.1)
	return true

func _brighten(turn: int) -> void:
	while shade>0.:
		if not await _tick(turn): return
		shade = maxf(0.,shade-minf(get_process_delta_time(),.1)/IN)

func _heard_of(new_way: String) -> float:
	for each in [sound,sound.ear]:
		if each and each.has_method("travel"): return each.travel(new_way)
	return 0.

# Loading ahead. --------------------------------------------------------------

## Fetch what lies in the folder of a place while the player is still on the way.
func expect(to: String) -> void:
	if to in ["","station",where,_next] or not ResourceLoader.exists("res://town/%s/place.gd" % to): return
	_drop_ahead()
	_next = to
	for folder in ["res://town/%s/" % to,"res://sound/town/%s/" % to]: _list(folder)
	# A shader that includes another one leaves something behind when a thread loads it.
	for path in _wanted:
		if not path.ends_with(".gdshader"): ResourceLoader.load_threaded_request(path)

func _list(folder: String) -> void:
	for entry in ResourceLoader.list_directory(folder):
		if entry.ends_with("/"): _list(folder+entry)
		elif entry.get_extension() in ["glb","webp","png","exr","res","tres","tscn","ogg","gdshader"]: _wanted.append(folder+entry)

func _fetch() -> void:
	# One of them a frame, or their way to the graphics card is seen.
	for path in _wanted:
		if path.ends_with(".gdshader"): _fetched.append(load(path))
		else: match ResourceLoader.load_threaded_get_status(path):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
			ResourceLoader.THREAD_LOAD_LOADED: _fetched.append(ResourceLoader.load_threaded_get(path))
		_wanted.erase(path)
		return

func ready_ahead() -> bool: return _next!="" and _wanted.is_empty()

func _drop_ahead() -> void:
	# What has been asked for has to be taken, or the loader keeps it for good.
	for path in _wanted:
		if ResourceLoader.load_threaded_get_status(path) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS,ResourceLoader.THREAD_LOAD_LOADED]:
			_fetched.append(ResourceLoader.load_threaded_get(path))
	_wanted.clear()
	_fetched.clear()
	_next = ""

## Stand at the other end of a way at once, without a black screen. For saves
## and tools. Data is what the place gave out in dump().
func land(new_way: String, data: Variant = null) -> bool:
	_halt()
	if not _move(new_way,data): return false
	if place and Warm.wanted(get_tree()): _draw_unseen()
	return true

## A save brings her straight into a place, and there too everything is drawn once
## before she sees it.
func _draw_unseen() -> void:
	var turn := _turn
	shade = 1.
	travelling = true
	await Warm.run(place,player)
	if turn!=_turn: return
	travelling = false
	await _brighten(turn)

func _halt() -> void:
	_turn += 1
	travelling = false
	shade = 0.

## Whatever was going on between two pictures breaks off.
func halt() -> void: _halt()

func _move(new_way: String, data: Variant = null) -> bool:
	var began := Time.get_ticks_msec()
	var to := new_way.get_slice(Place.WAY,1).get_slice(":",0)
	if to=="station": to = ""
	_part()
	if to!="" and not ResourceLoader.exists("res://town/%s/place.gd" % to):
		push_error("There is no place called "+to)
		to = ""
	where = to
	way = new_way
	if night: night.state.place = where
	if to=="":
		_show_station(true)
		player.roam(false)
		player.restore(HOME.merged({"torch":player.torch.visible}))
		player.camera.environment = null
		_drop_ahead()
		return true
	place = _script(to).new()
	place.id = to
	place.name = "Place "+to
	place.night = night
	place.player = player
	place.town = self
	var air := Environment.new()
	Atmosphere.fill(air)
	air.background_color = Color.BLACK
	air.fog_enabled = false
	place.environment = air
	_show_station(place.grounds())
	get_parent().add_child(place)
	place.position = Vector3.ZERO if place.grounds() else Place.ORIGIN
	place._open()
	# held/held.gd works out for itself how light her arms are. A real lamp that reached them
	# would change nothing in the picture and still ask the graphics card for a program more.
	for lamp in place.find_children("*","Light3D",true,false): lamp.light_cull_mask &= ~ARMS
	# Physics hears of a new position at the next frame only. Until then every
	# box would stand in the middle of the place and push the player aside.
	for body in place.find_children("*","CollisionObject3D",true,false): body.force_update_transform()
	place.environment.tonemap_exposure = exposure
	if not place.grounds(): player.camera.environment = place.environment
	var known: Variant = data if data!=null else _kept.get(to)
	if known is Dictionary: place.restore(known.duplicate(true))
	var stand: Dictionary = place.enter(new_way)
	# At the wheel it is out, and with a load in her arms. Whoever had it on has it on again
	# when she gets out somewhere in the dark. The yard has lamps, and mostly a load.
	if wants_light and not place.drives() and to!="yard" and new_way.begins_with("ride"+Place.WAY): stand = {"torch":true}.merged(stand,true)
	player.roam(true)
	player.restore({"at":place.to_global(stand.at),"yaw":float(stand.get("yaw",0.)),
		"pitch":float(stand.get("pitch",0.)),"torch":bool(stand.get("torch",player.torch.visible))})
	player.driven = place.drives()
	_gas = false
	if place.drives(): _drive(0.)
	_tell()
	_drop_ahead()
	took[to] = .001*(Time.get_ticks_msec()-began)
	return true

## A place that nobody has built yet is a gray room.
func _script(to: String) -> GDScript:
	var real: GDScript = null if plain_places else load("res://town/%s/place.gd" % to)
	return load(PLAIN) if not real or real.get_base_script()==StandIn else real

## Leave whatever place this is. What it knows is kept for the next visit.
func _part() -> void:
	_late = ""
	if not place: return
	var left := where
	_kept[where] = place.dump()
	place._close()
	if sound: sound.hush()
	place.get_parent().remove_child(place)
	place.free()
	place = null
	where = ""
	player.driven = false
	player.torch.elsewhere = null
	_lit = false
	player.camera.environment = null
	parted.emit(left)

## Back at the desk with nothing remembered: a new night, or the title.
func clear() -> void:
	_halt()
	_part()
	_drop_ahead()
	_kept.clear()
	wants_light = false
	where = ""
	way = ""
	if night: night.state.place = ""
	_show_station(true)
	if player:
		player.roam(false)
		player.camera.environment = null

func _show_station(on: bool) -> void:
	for part in _parts: part.visible = on

func expose(value: float) -> void:
	exposure = value
	if place: place.environment.tonemap_exposure = value

# Every frame. ----------------------------------------------------------------

## Main calls this while the game runs, so that a pause holds a place as well.
func frame(dt: float) -> void:
	if not _wanted.is_empty(): _fetch()
	if travelling: _dark += minf(dt,.1)
	if not place or travelling: return
	if place.drives(): _drive(dt)
	place.frame(dt)
	_hold_light()
	_write()

## The lamp in somebody else's hand burns until she has it back.
func _hold_light() -> void:
	if not place: return
	var held: bool = place.light_at is Transform3D
	player.torch.elsewhere = place.global_transform*place.light_at if held else null
	if held and not _lit: player.torch.visible = true
	_lit = held

func _drive(dt: float) -> void:
	if dt>0.:
		var wish := _latched(player.wish())
		place.steer(-wish.y,wish.x,dt)
	player.ride(place.global_transform*place.seat())

## Whoever has switched "Hold buttons down" off presses the gas once to drive and once
## more to stop. The brake ends it, too.
func _latched(wish: Vector2) -> Vector2:
	if player.holds or not player.walking or player.cinematic: _gas = false
	else:
		var on := wish.y<(-.3 if _pressed else -.6)
		if on and not _pressed: _gas = not _gas
		_pressed = on
		if wish.y>.3: _gas = false
		elif _gas: wish.y = -1.
		elif on: wish.y = 0.
	return wish

func _tell() -> void:
	var room: Dictionary = place.inside(place.here())
	player.outdoors = room.is_empty() and not place.drives()

func _physics_process(_dt: float) -> void:
	if not place or travelling: return
	_tell()
	if not player.walking or player.cinematic: return
	var wish: Vector2 = player.wish()
	var crossed := place._crossed(player.global_position,player.basis*Vector3(wish.x,0.,wish.y).normalized())
	if crossed: use(crossed)

## The place is asked first. A way that it does not keep shut is taken.
func use(what: String) -> bool:
	if not place or travelling: return false
	if place.use(what): return true
	if Place.WAY in what and what.get_slice(Place.WAY,1).get_slice(":",0)=="station" and night and night.state.get("barred",false):
		# The bolt is drawn on the other side.
		if sound: sound.ear.fx("locked")
		return true
	if Place.WAY in what and night and night.has_method("refuses") and night.refuses(what):
		# At her hands. The other one is fixed to the south door of the station.
		if sound: sound.strike(sound.ear._field("locked"),Vector3.INF,.5)
		return true
	if place and Place.WAY in what and not travelling:
		go(what)
		return true
	return false

func goal() -> String: return place.goal() if place else ""

func hints() -> Array: return place.hints() if place else []

func heard(scene: String) -> void:
	if place: place.heard(scene)

func looked(what: String) -> void:
	if place: place.looked(what)

## A sound in a scene is due. True when the place makes it itself.
func cue(sound_id: String) -> bool: return place.cue(sound_id) if place else false

## The name of a thing for the prompt.
func word(what: String) -> String:
	if not place: return ""
	if place.words.has(what): return place.words[what]
	if Place.WAY in what:
		var to: String = what.get_slice(Place.WAY,1).get_slice(":",0)
		return "Back to the station" if to=="station" else "To the "+to.replace("_"," ")
	return what.get_slice(":",0).replace("_"," ").capitalize() if what else ""

# Saves. ----------------------------------------------------------------------

func dump() -> Dictionary:
	var out := {"id":where,"way":way,"kept":_kept.duplicate(true),"wants_light":wants_light}
	if place:
		out.data = place.dump()
		out.at = place.here()
		out.yaw = player.store().yaw
		out.pitch = player.pitch
		out.torch = player.torch.visible
	return out

## Called before the player is put down. True when that is done already.
func restore(data: Dictionary) -> bool:
	clear()
	if sound: sound.cut()
	_kept = data.get("kept",{}).duplicate(true)
	wants_light = str(data.get("wants_light",data.get("torch",false)))=="true"
	# What she holds belongs to a house, which gives it back to her itself in what follows. The first
	# edition knows nothing of it and carries the word on in its saves long after she has let go.
	if held: held.restore({})
	if data.get("id","")=="": return false
	# A guest next door may have been the last to speak. Out there his place is half a mile away.
	if sound: sound.hush()
	if not land(data.way,data.get("data",{})): return false
	if where!=data.id: return false
	if not place.drives():
		player.restore({"at":place.to_global(data.at),"yaw":data.yaw,"pitch":data.pitch,"torch":data.torch})
	else:
		player.face(data.yaw,data.pitch)
		player.torch.visible = data.torch
	_tell()
	return true

## Whether a saved place can be stood in. Main asks this before it takes a save.
static func valid(data: Variant) -> bool:
	if not data is Dictionary or not data.get("id") is String or not data.get("kept",{}) is Dictionary: return false
	if data.id=="": return true
	if not ResourceLoader.exists("res://town/%s/place.gd" % data.id): return false
	return data.get("way") is String and Place.WAY in data.way and data.get("data") is Dictionary \
		and data.get("at") is Vector3 and data.at.is_finite() and data.get("yaw") is float and is_finite(data.yaw) \
		and data.get("pitch") is float and is_finite(data.pitch) and data.get("torch") is bool

# Sounds of a place. ----------------------------------------------------------

## The place's own, or the one that every place may use.
static func sound_path(from: String, sound_id: String) -> String:
	var own := "res://sound/town/%s/%s.ogg" % [from,sound_id]
	var shared := "res://sound/town/common/%s.ogg" % sound_id
	return shared if not ResourceLoader.exists(own) and ResourceLoader.exists(shared) else own

func _known(from: String, sound_id: String) -> bool:
	var path := sound_path(from,sound_id)
	if ResourceLoader.exists(path): return true
	if not _missing.has(path):
		_missing[path] = true
		print("TOWN  sound not made yet: ",path.trim_prefix("res://"))
	return false

func shot(from: String, sound_id: String, at: Vector3, gain: float) -> void:
	if log_sounds: print("TOWN  sound ",sound_id,"" if at==Vector3.INF else " at %s" % (at-(place.position if place else Vector3.ZERO)))
	if _known(from,sound_id) and sound: sound.shot(sound_path(from,sound_id),at,gain)
	_print(from+"/"+sound_id)

## Steps are written once, not one by one. A bottle answers every time.
func _print(what: String) -> void:
	if not PRINT.has(what) or not sound or not sound.ear: return
	var text: String = PRINT[what]
	var now := Time.get_ticks_msec()
	var quiet := PAUSE if text==_written else AGAIN
	var fresh: bool = what.begins_with("yard/") or what in SINGLE or now-int(_heard.get(text,-PAUSE))>=quiet
	_heard[text] = now
	if not fresh: return
	_written = text
	_late = text
	_since = now
	_write()

## Main shows nothing of this while somebody speaks.
func _write() -> void:
	if _late=="" or night and night.busy(): return
	if Time.get_ticks_msec()-_since<LATE: sound.ear.sound_caption.emit(_late)
	_late = ""

func loop(from: String, sound_id: String, at: Vector3, reach: float, gain: float) -> int:
	_handles += 1
	if log_sounds: print("TOWN  loop  ",sound_id," handle ",_handles)
	if _known(from,sound_id) and sound: sound.loop(_handles,sound_path(from,sound_id),at,reach,gain)
	return _handles

func stop(handle: int) -> void:
	if sound: sound.stop(handle)

func level(handle: int, gain: float) -> void:
	if sound: sound.level(handle,gain)

func carry(handle: int, at: Vector3) -> void:
	if sound: sound.carry(handle,at)

func voice(scene: String, at: Vector3, channel: String) -> void:
	if log_sounds: print("TOWN  voice ",scene," through the ",channel," at %s" % (at-(place.position if place else Vector3.ZERO)))
	if sound: sound.aside(night.takes(scene) if night.has_method("takes") else [],at,channel)

func mouth(channel: String, at: Vector3) -> void:
	if log_sounds: print("TOWN  the ",channel," speaks from %s" % (at-(place.position if place else Vector3.ZERO)))
	if sound: sound.mouth(channel,at)
