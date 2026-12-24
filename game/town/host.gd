extends RefCounted
## What main.gd does differently in the night that leaves the station. The
## station is the hub, town.gd holds the place the player is in, and the story
## (story.gd, night.gd) decides what happens. This stands between the three.
##
## main.gd asks all this, and only while main.open_town is true.

const NIGHT := "res://town/night.gd"
const SAMPLE := "res://town/sample_night.gd"
const LINES := "res://town/lines.json"
const HUB := "res://town/hub/hub.gd"
const HELD := "res://town/held/held.gd"
const Plain := preload("res://town/hub_plain.gd")
const Keys := preload("res://controls.gd")
const REACH_SPEED := preload("res://desk/desk.gd").REACH_SPEED
const PAST := "town_past"	# What outlasts a night.
const CHAIR := {"at":Vector3(0.,.005,1.24),"yaw":0.,"pitch":-.12,"torch":false,"seated":true}
const LOOKED := .6		# Seconds until the eyes have rested on a thing.
const STARES := 3.		# So long with her light on the pane, and he sees her.
const WALKED := 2.
const TURNED := 2.2		# Radians away from where she looked when the step began.
const PICKED := 5.		# Seconds a lit answer stays lit.
const LATE := 500		# Milliseconds after a dead line in which nobody means the menu.
const LAST := 3.		# Black after the end, before the title.
## In the room, and of no use tonight. No name appears over them.
const STILL := ["crt","watch","timecard","strike","patch","manual","telemetry","ticket","dub","breaker",
	"cabinet","archive","radio","utility","fan","drawer","names"]
const REMIND: Array[float] = [20.,50.,90.]	# Seconds without a word, without a hand on anything and without having got anything done.
const SAYS_IT := 5.		# Seconds a new goal waits at the most for the end of the words that say it.
const WORDS := {"speaker":"SPEAKER","chair":"Sit down","door":"Front door","coat":"Yellow coat","atlas":"Map on the desk",
	"map":"Wall map","notes":"Pad","tape":"Tape deck","directory":"Green book","clock":"Clock","sheet":"Sheet under the lamp",
	"flashlight":"Flashlight and radio","handset":"Flashlight and radio","cord":"Cord marked 0009","bolt":"Bolt","switch":"Ceiling lights"}
## The figure behind the glass, on the clock of threshold.gd: the hand is on the
## pane, and lets go.
const GUESTS: Array[String] = ["owen","alice","ora","sol","dell","lyle"]
## The door of the line room, how far it is closed (90 leaves a hand's width), and
## where the voices next door and at the front door come from.
const WING := Vector3(1.05,1.1,5.65)
const LEAN := {"knock":90.,"opened":90.,"shut":90.,"still":90.,"dawn":90.,"kit":0.,"open":0.}
const HALF := 31.5
const SHUT := 97.
const GAP := Vector3(1.05,1.25,5.25)
const STEP := Vector3(0.,1.5,8.2)
const PALM := 5.
## The yellow coat: how long the light has to rest on it and from how near, and how
## near she passes it on her way to the bolt.
const COAT := .5
const BEAM := Vector2(2.,.25)
const PASSED := 1.
const LETS_GO := 10.4
const FADED := 31.
## Seconds until it is black behind the south door, and how long the rain is alone there, in
## the version that ends at that door.
const OUT := .7
const RAIN := 4.
const WIND := -1
## She has died out there: so long it is black before she hears herself on the red phone, and so
## long it takes until she sees the desk again. The ninth minute is dark at least for so long.
const GONE := 3.6
const WAKES := 2.4
const NINTH := 3.2
## For whoever reads what is to be heard.
const DIES := {"shock":"[It hums, and then it cracks.]","fall":"[A board gives way. The river.]","water":"[Water, up to the ceiling.]","river":"[The river.]",
	"kit":"[A chair is pushed back, right behind you.]","valley":"[The dam.]"}

var main
var town
var hub: Node3D
var plain: Plain	# Boxes for what the hub does not bring yet.
var first_part := false	# This version ends at the south door. tools/package.py --first-part writes it.
var _leaves := 0.		# How long ago she has opened that door in it.
var picked := -1	# Which answer is lit.
var asked := 0.		# How long the goal still stands in front.
var _leads := false
var _picked_for := 0.
var _offered := {}
var _eye_on := ""
var _eye_for := 0.
var _walked := 0.
var _yaw := 0.
var _told := {}
var _step := ""
var _state := 0
var _on_speaker := false
var _aimless := 0.
var _lean := HALF
var _heard_at := "?"
var _view := Vector2.ZERO
var _trod := 0.
var _swept := 0.
var _swell := 0.
var _rest := 0.		# How long nothing has been done.
var _aims := "?"	# The goal that stands or is to come,
var _words := []	# the lines that say it just now, all that anybody says,
var _lines := []
var _holds := 0.	# and how long it still waits for them.
var _asks := false	# Whether the last sentence stands there with the answers to it.
var _coat := 0.		# How long her light rests on the yellow coat. INF once she has noticed it.
var _coat_hangs: CollisionShape3D
var _asked := ""
var _said := {}
var _glass := -1.
var _bolt := 0.
var _bolt_to := 0.
var _deepest := 0.	# How near the south door she has been since the knock.
var _over := 0.
var _channels := {}
var _gone := 0.		# Seconds since she has died,
var _hears := false	# she hears herself, and it is still black,
var _wakes := 0.	# and how black it still is afterwards.
var _ninth := 0.	# Seconds until the ninth minute is over.
var _dead := -LATE	# When the line went dead,
var _passed := -LATE	# and when she last skipped a line over the map or the keypad.

## The night can only be played when its story is there. A test may bring one.
func script_path() -> String:
	var other := OS.get_environment("HWH_NIGHT")
	if other!="": return other
	return NIGHT if ResourceLoader.exists(NIGHT) else SAMPLE

## The title offers this night and no longer the two old ones. Their tests ask
## for them by name.
func leads() -> bool: return _leads

func bind(owner) -> void:
	main = owner
	town = main.town
	_leads = ResourceLoader.exists(script_path()) and OS.get_environment("HWH_OLD_NIGHTS")==""
	first_part = ProjectSettings.get_setting("hotline/first_part",false) or \
		OS.is_debug_build() and OS.get_environment("HWH_FIRST_PART")!=""
	var rooms: Array[Node3D] = [main.station,main.desk,main.papers,main.video,main.storm]
	if ResourceLoader.exists(HUB):
		hub = load(HUB).new()
		hub.name = "Hub"
		main.world.add_child(hub)
		for each: String in ["player","host"]:
			if each in hub: hub.set(each,main.player if each=="player" else self)
		hub.build(main.station)
		rooms.append(hub)
	plain = Plain.new()
	main.world.add_child(plain)
	plain.build(hub,first_part)
	plain.follow(main.station.operator_chair,false)
	rooms.append(plain)
	town.bind(main.player,rooms,main.sound.there)
	town.arrived.connect(_arrived)
	main.player.chair_moved.connect(_chair)
	_give_hands()
	show(false)

## What she carries is seen in her hands. The first version has come without them.
func _give_hands() -> void:
	if not ResourceLoader.exists(HELD) or not load(HELD).wanted(): return
	town.held = load(HELD).new()
	town.held.setup(main)
	if hub: hub.hang(town.held.thing("flashlight"))

## The station has its hub only in this night.
func show(on: bool) -> void:
	if main.storm.has_method("empty_lot"): main.storm.empty_lot(on)
	# The map of the two old nights takes a pin at any time.
	if not on and main.documents: main.documents.pins_wanted = true
	for each: Node3D in [hub,plain]:
		if not each: continue
		each.visible = on
		each.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

func story() -> RefCounted:
	var night = load(script_path()).new()
	main.dialogue.channel_of = channel
	main.dialogue.made = made
	if "host" in night: night.host = self
	if "first_part" in night: night.first_part = first_part
	if "carries" in night and town.held: night.carries = town.held.THINGS.filter(town.held.knows)
	town.night = night
	if hub and "night" in hub: hub.night = night
	if night.has_signal("dropped"): night.dropped.connect(_dropped)
	if night.has_signal("hush"): night.hush.connect(_hush)
	if night.has_signal("travel"): night.travel.connect(go)
	return night

# What the story asks. ---------------------------------------------------------

func speaking() -> bool: return main.dialogue.busy()

func where() -> String: return town.where

## A line of this scene is being spoken, or waits to be.
func queued(scene: String) -> bool:
	var takes: Array = main.shift.takes(scene) if main.shift.has_method("takes") else []
	for row in [main.dialogue.current]+main.dialogue.queue:
		if row and (row.id in takes or str(row.id).trim_prefix("t_").left(-2).trim_suffix("_")==scene): return true
	return false

func heard(scene: String) -> void: town.heard(scene)

## Nobody says these scenes any more, whoever is in the middle of one.
func _hush(scenes: Array) -> void:
	var takes := []
	for scene: String in scenes: takes += main.shift.takes(scene)
	main.dialogue.drop(takes)

## What a line is heard through where she is now. He is on the loudspeaker of the
## desk or in the receiver, and out there on the radio, whatever the script says.
func channel(id: String) -> String:
	var out := ""
	if main.shift.has_method("channel_of"): out = main.shift.channel_of(id)
	else:
		if _channels.is_empty(): _read_channels()
		out = _channels.get(id,"")
	if town.away(): return "radio" if out=="speaker" else out
	if out=="": return "red" if main.items.receiver=="red" else "phone"
	if out in ["phone","speaker"]: return "speaker" if main.shift.hands_free and main.items.receiver!="beige" else "phone"
	return out

func _read_channels() -> void:
	_channels = {"":""}
	if not FileAccess.file_exists(LINES): return
	var script: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LINES))
	for scene: String in script:
		for i in script[scene].size():
			var row: Dictionary = script[scene][i]
			_channels[row.get("id","t_%s_%d" % [scene,i])] = row.get("channel","phone")

## A sound in brackets is due.
func made(id: String) -> bool:
	if not town.away() or not main.shift.has_method("cue_of"): return false
	var name: String = main.shift.cue_of(id)
	return name!="" and town.cue(name)

## The name over what somebody says. Nobody has told her yet who shouts into the red phone.
func who(name_: String, id := "") -> String:
	if name_=="Cal" and (id if id!="" else str(main.dialogue.current.get("id",""))).begins_with("bus_river"): return "Driver"
	return main.shift.speaker_label(name_)

func mouth(channel: String, at: Vector3) -> void: main.sound.there.mouth(channel,at)

func voice(scene: String, at: Vector3, channel: String) -> void: main.sound.there.aside(main.shift.takes(scene),at,channel)

func remember(key: String, value: Variant) -> void:
	var past: Dictionary = main.record.read(PAST)
	past[key] = value
	main.record.write(PAST,past)

func recall(key: String, otherwise: Variant = null) -> Variant:
	return main.record.read(PAST).get(key,otherwise)

# Beginning and loading. -------------------------------------------------------

func _reset() -> void:
	main.player.pad_stops = recall("touchpad",false)==true
	picked = -1
	asked = 0.
	_leaves = 0.
	_lean = _ajar()
	_heard_at = "?"
	_rest = 0.
	_aims = "?"
	_words = []
	_lines = []
	_asks = false
	_coat = 0.
	_aimless = 0.
	_asked = ""
	_trod = 0.
	_swept = 0.
	_offered = {}
	_eye_on = ""
	_walked = 0.
	_told.clear()
	_step = ""
	_state = 0
	_on_speaker = false
	_bolt = 0.
	_bolt_to = 0.
	_deepest = 0.
	_over = 0.
	_glass = -1.
	_gone = 0.
	_hears = false
	_wakes = 0.
	_ninth = 0.
	_yaw = main.player.rotation.y

## The first moment: inside the south door, with the lit room at the end of the
## hall, and the prints of wet boots that lead there.
func open() -> void:
	main.player.restore(town.HOME.merged({"torch":false}))
	main.director.memory.tracks = true
	main.shift.state.seated = false
	_reset()
	main.hud.opening_night(recall("ended")==null)
	# Rain and the first ring come before the picture.
	town.shade = 1.
	town.blink(2.6)
	tell("begin")

func resume(queue: Array) -> void:
	_reset()
	var night = main.shift
	night.state.seated = main.player.seated
	_on_speaker = night.hands_free
	match str(night.state.get("finale","")):
		"knock": _glass = PALM
		"opened": _bolt_to = 1.
	_bolt = _bolt_to
	main.dialogue.queue = night.restored_speech(queue,main.items.log) if night.has_method("restored_speech") else []
	tell("begin")

func valid(data: Dictionary) -> bool:
	if not data.get("open_town") is bool or not data.open_town: return false
	if not data.get("shift") is Dictionary or not data.get("items") is Dictionary or not data.get("player") is Dictionary: return false
	var snapshot: Dictionary = data.shift
	if not snapshot.get("state") is Dictionary or not main._finite_number(snapshot.get("time")): return false
	if not snapshot.get("history",[]) is Array or not snapshot.state.get("flags",{}) is Dictionary: return false
	if not snapshot.state.get("held",{}) is Dictionary: return false
	var pose: Dictionary = data.player
	if not pose.get("at") is Vector3 or not pose.at.is_finite() or not pose.get("torch") is bool: return false
	if not main._finite_number(pose.get("pitch")) or not main._finite_number(pose.get("yaw")): return false
	for field: String in ["log","markers"]:
		if data.items.has(field) and not data.items[field] is Array: return false
	if not data.get("queue",[]) is Array: return false
	for row in data.get("queue",[]):
		if not row is Dictionary or not row.get("id") is String or not row.get("speaker") is String or not row.get("text") is String: return false
	return town.valid(data.get("place"))

# Leaving and coming home. -----------------------------------------------------

func go(way: String) -> void:
	if town.travelling or main.mode!="play": return
	if main.modal!="": main._close()
	if main.items.receiver!="": main._hang_up()
	if main.player.seated: main.player.get_up()
	main._mouse()
	main._sync()
	town.go(way)

func _arrived(place: String) -> void:
	if not main.open_town or not main.in_game: return
	_yaw = main.player.rotation.y
	_eye_on = ""
	if place=="":
		# Somebody has been in the room. The cup stands elsewhere and steams again, and
		# after one of the trips there are prints of boots up to her chair.
		main.director.memory.tracks = "alice" in main.shift.state.get("aboard",[])
		if main.shift.state.has("seen") and not main.shift.state.seen.has("double"): main.shift.state.seen.double = main.shift.time
	else: main.items.lamp = true	# They can see it for miles.
	tell("there:"+place if place!="" else "home")
	if place=="yard" and main.shift.state.get("finale","")=="opened": tell("did:step_out")
	if main.shift.ending!="": return
	main._save("auto")
	main.autosave = 0.

func _chair(down: bool) -> void:
	if not main.open_town or not main.in_game: return
	main.shift.state.seated = down
	_rest_light(down)
	if not down: _count("rise")
	tell("did:sit" if down else "did:stand")

## At the lit desk her flashlight would only wash out the screen and the phones. It goes out
## by itself while she sits there and comes on again when she gets up, unless she has used
## the key for it meanwhile.
func _rest_light(down: bool) -> void:
	var torch = main.player.torch
	if down and torch.visible and main.shift.power: main.items.light_rests = true
	elif not down and main.items.get("light_rests",false) and not torch.visible: main.items.erase("light_rests")
	else: return
	torch.visible = not down
	main.sound.fx("switch")

# Every frame. -----------------------------------------------------------------

func frame(dt: float) -> void:
	if _leaves>0. or _gone>0.:
		if _leaves>0.: _alone_with_the_rain(dt)
		else: _lies_there(dt)
		if town.held: town.held.follow(dt)
		return
	var night = main.shift
	night.tick(dt)
	if _last_words():
		town.shade = 1.
		main.player.cinematic = true
	if _hears or _wakes>0.: _wakes_up(dt)
	if _ninth>0.:
		_ninth -= dt
		if _ninth<=0.:
			# Whoever is speaking by then has words of his own there.
			if not main.dialogue.busy(): main.hud.caption("","",21)
			tell("did:ninth")
	if night.ringing!="" and night.ringing==main.items.receiver and not town.away(): _through()
	main.dialogue.tick(dt)
	town.frame(dt)
	if town.held: town.held.follow(dt)
	var now: int = night.state.hash()
	if now!=_state:
		_state = now
		if hub: hub.sync(night.state)	# Who sits behind her window while she is outside is the yard's business.
		plain.sync(night.state)
	if not town.away():
		plain.follow(main.station.operator_chair,main.player.seat_blend>.05)
		_speaker_lamp(dt)
	if hub and (not town.away() or town.place.grounds()): hub.frame(dt)
	# The lamps on the far bank stay out, also after a load.
	if main.storm.has_method("tonight"): main.storm.tonight(night.state.get("flags",{}))
	_speaker_line()
	_door(dt)
	_next_door()
	_watch(dt)
	_pass_coat(dt)
	_answers(dt)
	_question()
	asked = maxf(0.,asked-dt)
	_new_goal(dt)
	_remind(dt)
	_practise(dt)
	if town.away() and OS.is_debug_build(): _mind(dt)

## For whoever builds a place. The goal of the story stands on the screen as long as
## the place has none of its own. The log says it when both have none, and when the
## story waits for a word that is nowhere in the scripts of the place.
func _mind(dt: float) -> void:
	var night = main.shift
	var event: String = night.waits_for() if night.has_method("waits_for") else ""
	var idle: bool = main.modal=="" and not town.travelling and not main.dialogue.busy() and goal()==""
	_aimless = _aimless+dt if idle and (event!="" or night.state.get("list","")=="") else 0.
	if _aimless>12.: _complain("Nothing tells her what to do in '%s' at %s:%s." % [town.where,night.state.get("list",""),night.state.get("step","")])
	if event=="" or _asked==event+town.where: return
	_asked = event+town.where
	if not town.place.get_script().resource_path.begins_with("res://town/%s/" % town.where): return
	var words := []
	for each: String in event.split("|"):
		if each.begins_with("place:"): words.append(each.trim_prefix("place:"))
	if words and not words.any(_says): _complain("'%s' never says '%s', and the story waits for it." % [town.where,"' or '".join(words)])

## Whether a script in the folder of the place she is in has this word at all.
func _says(word_: String) -> bool:
	var folder := "res://town/%s/" % town.where
	if not FileAccess.file_exists(folder+"place.gd"): return true
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd") and '"%s"' % word_ in FileAccess.get_file_as_string(folder+file): return true
	return false

func _complain(what: String) -> void:
	if _said.has(what): return
	_said[what] = true
	push_error(what)

## What the room is told besides what main.gd tells it.
func state(out: Dictionary) -> void:
	out.place = town.where
	if _leaves>0.: out.merge({"place":"yard","grounds":true},true)	# What is heard behind that door.
	if town.away():
		var room: Dictionary = town.place.inside(town.place.here())
		out.grounds = town.place.grounds()
		out.echo = .12 if town.place.drives() else room.get("echo",-1.)
	if main.shift.has_method("second_hand"): out.second_hand = main.shift.second_hand()
	if "dawn" in main.shift: out.dawn = main.shift.dawn
	# No clock in this night runs by itself. The terminal shows the minute.
	var page := str(out.get("screen",""))
	var top := page.get_slice("\n",0)
	if top.right(3).begins_with(":"): out.screen = top.left(-3)+page.substr(top.length())
	var night = main.shift
	if not town.away():
		# The pad in front of her: what he has given her to write down, then her own words.
		var lines := PackedStringArray()
		for row in night.state.get("pad",[]):
			if not row.done: lines.append(row.text)
		if lines: out.notes = "\n".join(lines)+("\n"+out.notes if out.get("notes","")!="" else "")
		# The board next door counts with the sheet.
		var names: int = night.state.get("sheet",[]).size()
		out.patch = range(6).map(func(i): return i+1 if i<names else 0)
		out.wing_lean = _lean
		# It hangs on the battery with the terminal. When the mains go it is the one lamp left.
		out.lamp_held = true
		out.wing_tubes = 0.
		# The dead radio on the desk does not move when he speaks from the phone, and
		# only the cup has moved while she was out.
		out.kit_playing = main.shift.replaying!=""	# The reels turn and the lamp burns.
		out.radio_playing = main.dialogue.busy() and channel(str(main.dialogue.current.get("id","")))=="radio"
		out.afterimage = false
	out.threshold_age = _glass
	out.bolt_turn = -.5*PI*smoothstep(0.,1.,_bolt)

## The SPEAKER key is small and lies in the dark. The little red lamp beside it swells once a
## second while he waits for it, and burns as long as he is on the loudspeaker.
func _speaker_lamp(dt: float) -> void:
	var night = main.shift
	var burns := 0.
	if night.state.get("speaker_gone",false): pass
	elif night.hands_free: burns = 1.
	elif night.has_method("waits_for") and "use:speaker" in night.waits_for():
		_swell += dt*(.35 if town.calm else 1.)
		burns = .06+.94*smoothstep(.1,.9,.5-.5*cos(_swell*TAU))
	else: _swell = 0.
	plain.lamp(burns)

## His line goes over to the loudspeaker: the receiver lies down by itself.
func _speaker_line() -> void:
	var on: bool = main.shift.hands_free
	if on==_on_speaker: return
	_on_speaker = on
	if on and main.items.receiver=="beige":
		main.items.receiver = ""
		main.items.number = ""
		main.sound.fx("hangup")

## Whoever stands behind the glass of the south door. When it stands open she
## leaves by walking on.
func _door(dt: float) -> void:
	_bolt = move_toward(_bolt,_bolt_to,dt/.6)
	var player = main.player
	if main.shift.state.get("finale","")=="opened" and not town.away() and not town.travelling and player.walking \
			and player.position.z>7.4 and absf(player.position.x)<.6 and player.velocity.z>.4: go("station>yard")
	match str(main.shift.state.get("finale","")):
		"knock": _glass = minf(maxf(_glass,0.)+dt,LETS_GO-.6)
		"shut":
			if _glass>=0.:
				_glass = maxf(_glass,LETS_GO)+dt
				if _glass>FADED: _glass = -1.
		_: _glass = -1.

## The line room is half open and dark all night, open a hand's width when somebody
## knocks, and wide open in the morning. Nobody sees the door move or is shut in.
func _next_door() -> void:
	var finale := str(main.shift.state.get("finale",""))
	var to := _ajar()
	if _lean!=to:
		var eye: Camera3D = main.player.camera
		var sees: bool = not town.away() and maxf(town.shade,main.curtain)<.95 and (-eye.global_basis.z).dot((WING-eye.global_position).normalized())>.35
		if not sees and (town.away() or main.player.position.x<.7): _lean = to
	# Whoever speaks there is behind that gap, and who comes in the morning at the front door.
	var now: String = finale+"/"+town.where
	if now==_heard_at: return
	_heard_at = now
	if town.where!="": return
	mouth("local",STEP if finale=="kit" else GAP if finale in ["inside","knock","opened","shut","still","open"] else Vector3.INF)

## Nobody has been brought home in the first part, so nobody looks in there either.
func _ajar() -> float: return SHUT if first_part else LEAN.get(str(main.shift.state.get("finale","")),HALF)

## Whoever has been brought home and sits next door says one sentence when she asks,
## once. After that there is only wool, or a cup. In the end the story speaks for them.
func _ask(who: String) -> void:
	var night = main.shift
	if night.state.get("finale","")!="" or not who in night.state.get("guests",[]): return
	var at := _head(who)
	var scene := "room_"+who
	if not night.has(scene) and night.knows(scene) and not night.mute(who) and not night.busy():
		mouth("local",at)
		night.flag(scene)
		night.say(scene)
	else: main.sound.there.strike(load(main.sound.there.COMMON % ("cup_down" if who=="ora" else "blanket_unfold")),at,.3)

func _head(id: String) -> Vector3:
	var shape := _shape(id)
	return shape.global_position+Vector3.UP*.3 if shape else GAP

## What the eyes meet of a thing that only this night has, from the hub before anything else.
func _shape(id: String) -> CollisionShape3D:
	for root: Node in [hub,plain]:
		if not root: continue
		for body: CollisionObject3D in root.find_children("*","CollisionObject3D",true,false):
			if body.get_meta("action","")!=id: continue
			for shape: CollisionShape3D in body.find_children("*","CollisionShape3D",true,false):
				if not shape.disabled: return shape
	return null

## What the eyes and feet do, for a story that waits for it.
func _watch(dt: float) -> void:
	var night = main.shift
	var player = main.player
	var step := "%s:%s:%s" % [night.state.get("list",""),night.state.get("step",""),night.state.get("beat","")]
	if step!=_step:
		_step = step
		_anew()
	if main.modal!="" or player.cinematic or town.travelling:
		_eye_on = ""
		return
	if not player.seated:
		_walked += Vector2(player.velocity.x,player.velocity.z).length()*dt
		if _walked>=WALKED: _once("did:walk")
	if absf(wrapf(player.rotation.y-_yaw,-PI,PI))>TURNED: _once("did:turn")
	if not town.away() and night.state.get("finale","") in ["knock","opened"]:
		_deepest = maxf(_deepest,player.position.z)
		if _deepest>4.6 and player.position.z<_deepest-3. and cos(player.rotation.y)>.2: _once("did:turn_away")
	else: _deepest = 0.
	var on: String = "" if player.turning else player.seen()
	if on!=_eye_on:
		_eye_on = on
		_eye_for = 0.
	elif on!="":
		var before := _eye_for
		_eye_for += dt
		if before<LOOKED and _eye_for>=LOOKED:
			town.looked(on)
			if on=="coat": _coat = INF
			else: tell("look:"+on.replace("peephole","glass"))
		_lights_the_pane(night)

## Whatever she has done and seen so far was no answer to this. A look that goes on is one, as
## soon as it has rested there once more.
func _anew() -> void:
	_told.clear()
	_walked = 0.
	_yaw = main.player.rotation.y
	_eye_for = 0.
	_deepest = 0.

## The last door. Whoever stares at the pane and lights it up has looked there long ago. So the
## look counts anew every few seconds, until he has said what he has to say about it.
func _lights_the_pane(night) -> void:
	if _eye_for<STARES or not light() or _eye_on not in ["door","peephole","glass","palm"]: return
	if str(night.state.get("finale",""))!="knock" or not night.has("knocked") or night.has("door_seen"): return
	night.flag("door_light")
	_eye_for = 0.

func light() -> bool: return main.player.torch.visible

## The yellow coat by the south door. He has something to say about it, once, when she has
## noticed it: her eyes or her light have rested on it, or she walks past it to the bolt.
## Whoever notices it in the middle of his words hears it after them.
func _pass_coat(dt: float) -> void:
	var night = main.shift
	if town.away() or not _replies("look:coat"):
		_coat = 0.
		return
	if night.state.seen.has("coat"): return
	if not is_instance_valid(_coat_hangs): _coat_hangs = _shape("coat")
	if not _coat_hangs: return
	var player = main.player
	var to: Vector3 = _coat_hangs.global_position-player.camera.global_position
	var far := Vector2(to.x,to.z).length()
	if _coat!=INF:
		var lit: bool = player.torch.visible and far<BEAM.x and (-player.torch.global_basis.z).angle_to(to)<BEAM.y
		_coat = _coat+dt if lit else 0.
		if _coat>=COAT or (far<PASSED and player.velocity.z>.2): _coat = INF
	if _coat==INF and not night.busy():
		night.state.seen.coat = night.time
		tell("look:coat")

## Whether the story has an answer to this just now.
func _replies(event: String) -> bool: return main.shift.has_method("replies") and main.shift.replies(event)

func _once(event: String) -> void:
	if _told.has(event): return
	_told[event] = true
	tell(event)

func tell(event: String) -> void:
	if main.open_town and main.in_game and main.shift.ending=="": main.shift.act(event)

## What he says at the very end comes out of the dark.
func _last_words() -> bool: return main.shift.state.get("finale","")=="black"

## The ninth minute. What ended the call on the red phone is heard once more, in the dark, and
## now it happens. Then whoever waited in this place is not there any more. At the desk
## there is only the red phone to hear it from.
func _ninth_minute() -> void:
	var path: String = main.sound.there.on_the_wire(main.shift.last_heard())
	var stream: AudioStream = load(path) if ResourceLoader.exists(path) else null
	var long := maxf(NINTH,stream.get_length()+.5 if stream else 0.)
	main.hud.caption("",main.shift.words_of(main.shift.last_heard()),main.prefs.caption_size)
	if not town.away():
		main.sound.there.strike(stream,main.sound.RED,.5)
		_ninth = long
		return
	main.sound.there.strike(stream,Vector3.INF,1.)
	town.blink(long,town.place.ninth)
	_ninth = long+1.

## She has died. From one moment to the next it is black and nothing is heard but that.
func _dies(how: String) -> void:
	_gone = .001
	main.dialogue.clear()
	if main.modal!="": main._close()
	main.player.cinematic = true
	main.player.velocity = Vector3.ZERO
	town.halt()
	town.travelling = true
	town.shade = 1.
	main.sound.only("",.2)
	main.hud.caption("",DIES.get(how,""),main.prefs.caption_size)
	var path := "res://sound/town/common/died_%s.ogg" % how
	# It rings out, although she is back at her desk before it is over.
	if ResourceLoader.exists(path): main.sound.there.strike(load(path),Vector3.INF,1.).remove_meta("once")

func _lies_there(dt: float) -> void:
	_gone += dt
	main.autosave = 0.
	town.shade = 1.
	if _gone<GONE: return
	_gone = 0.
	main.hud.caption("","",21)
	town.travelling = false
	if main.shift.state.deaths>=main.shift.THRICE: tell("did:died")
	else: _nine_minutes_before()

## The night as it was saved when she got into the truck. She has not left yet, she sits at
## the desk, and the red receiver is at her ear before she sees anything.
func _nine_minutes_before() -> void:
	# A damaged save can have come without that moment. Then what she has done stays done.
	var data: Dictionary = (main._snapshot(true) if main.checkpoint_data.is_empty() else main.checkpoint_data).duplicate(true)
	data.shift = main.shift.back_from(data.shift)
	data.place = {"id":"","way":"","kept":data.get("place",{}).get("kept",{})}
	data.player = CHAIR.duplicate()
	data.queue = []
	data.erase("checkpoint")
	# Nor does going back to that moment by herself give her another life.
	if not main.checkpoint_data.is_empty(): main.checkpoint_data.shift.state.deaths = main.shift.state.deaths
	data.retry = main.checkpoint_data
	main.begin_night(data)
	main.items.receiver = "red"
	main.items.number = ""
	main.shift.act("red")
	main.dialogue.gap = 1./REACH_SPEED+.35
	_hears = true
	_wakes = 1.
	town.shade = 1.

func _wakes_up(dt: float) -> void:
	var night = main.shift
	# When she lays the receiver down herself there is nothing left to hear, and it rings again.
	if _hears: _hears = night.state.list=="dead" and night.state.step==0 and night.works.hold.is_empty() and main.items.receiver=="red"
	else: _wakes = maxf(0.,_wakes-dt/WAKES)
	town.shade = smoothstep(0.,1.,_wakes)
	main.player.cinematic = _hears

## Black and quiet, and after a while the title. Nobody adds up what was done, but the
## title knows from then on.
func fade_out(dt: float) -> void:
	if _over==0.:
		remember("ended",main.shift.ending_id)
		main.dialogue.clear()
		main._close_night()
		if main.modal!="":
			main._leave_device()
			main.modal = ""
		main.documents.close()
		main.console.exit()
		main.items.receiver = ""
		main.curtain = 1.
		main.hud.visible = false
		main.sound.levels(0.,0.,0.,0.)
	_over += dt
	if _over<LAST: return
	var lost: bool = main.shift.ending_id=="lost"
	main._title()
	main._apply()
	if lost: main.menu.somebody_hung_up()

## The first part ends when she opens the south door. "Continue" brings her back in front
## of it.
func _step_out() -> void:
	if main.modal!="": main._close()
	if main.items.receiver!="": main._hang_up()
	main._save("auto")
	main.dialogue.clear()
	main.player.cinematic = true
	main.player.velocity = Vector3.ZERO
	town.travelling = true
	main.sound.travel("station>yard")
	main.sound.there.loop(WIND,"res://sound/field/wind.ogg",Vector3.INF,0.,-11.)
	_leaves = .001

## Black, the rain and the wind, nobody speaks. Then a page says what comes next.
func _alone_with_the_rain(dt: float) -> void:
	_leaves += dt
	main.autosave = 0.
	town.shade = minf(1.,_leaves/OUT)
	if _leaves<OUT+RAIN: return
	_leaves = 0.
	main.sound.there.stop(WIND)
	town.travelling = false
	main._title()
	main._apply()
	main.menu.part_over()

# Hands. -----------------------------------------------------------------------

## A thing was used. True when that is all there is to it.
func use(id: String) -> bool:
	if town.travelling: return true
	if id=="peephole": id = "door"	# Its glass is where the eyes are.
	main.player.oriented = true
	if word(id)!="" and _offers(id): _learn(id)
	if id=="coat" and _replies("use:coat") and not main.shift.busy(): main.shift.state.seen.coat = main.shift.time
	if town.away():
		if not town.use(id) and not town.travelling: tell("use:"+id)
		return true
	if hub and hub.use(id): return true
	var night = main.shift
	match id:
		"door","bolt":
			var way := str(night.state.get("way",""))
			if first_part and way!="": _step_out()
			elif night.state.get("finale","")=="opened": go("station>yard")
			elif way!="" and ResourceLoader.exists("res://town/%s/place.gd" % way.get_slice(">",1).get_slice(":",0)): go(way)
			else: night.act(id)
		"speaker":
			if night.ringing=="beige": _lift("beige")
			else: night.act("speaker")
			_speaker_line()
		"red","beige": _lift(id)
		"chair": _sit()
		"lamp":
			# He has asked her to leave it on.
			main.items.lamp = not main.items.lamp
			main.sound.fx("lamp")
			if not main.items.lamp and night.hands_free and not night.busy() and night.state.get("truck_key",false): _once_more("yard_seen",1)
		"tape":
			# The deck beside the phones has the red line on it, like the recorder in her pocket.
			main.sound.fx("cassette")
			night.replay()
		_:
			if id in GUESTS: _ask(id)
			elif id in STILL: night.act(id)
			else: return false
	main._mouse()
	main._sync()
	return true

func _sit() -> void:
	if not main.player.go_and_sit(): main.hud.message("The chair is behind the desk.",2.3)

## One line of a scene by itself.
func _once_more(scene: String, at: int) -> void:
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(LINES)).get(scene,[])
	if at<rows.size(): main.shift.line.emit(rows[at].id,rows[at].speaker,rows[at].text)

func _lift(line: String) -> void:
	var night = main.shift
	var rings: bool = night.ringing==line
	main.items.receiver = line
	main.items.number = ""
	main.sound.fx("pickup",line)
	# The first call of all is taken sitting down, and nobody has to know a key for it.
	if rings and line=="beige" and not main.player.seated and night.state.get("list","")=="handover": main.player.go_and_sit()
	if rings or line=="red":
		night.act(line)
		# The receiver has to be at her ear before anybody speaks.
		if main.dialogue.busy(): main.dialogue.gap = 1./REACH_SPEED+.35
		elif not rings: main.hud.message("[ Open line ]",1.9)
	else:
		main._open_dial("")
		main.sound.fx("dial")

## Somebody calls while she already holds this receiver, with a dial tone or half a
## number: he is through at once. The phone cannot ring in her hand.
func _through() -> void:
	if main.modal=="dial":
		main._leave_device()
		main.console.exit()
		main.modal = ""
		main._mouse()
	main.items.number = ""
	main.sound.fx("click")
	main.shift.act(main.items.receiver)

## She puts the receiver down. What came out of it ends there, the story sees to
## that. A loudspeaker or the radio goes on speaking.
func put_down() -> void:
	main.items.receiver = ""
	main.items.number = ""
	main.sound.fx("hangup")
	main.shift.act("hangup")

func _dropped() -> void:
	if main.items.receiver=="": return
	_dead = Time.get_ticks_msec()
	main.line_dead()

## Esc and B with nothing in her hand and nothing open. Out there it may be a receiver
## all the same, and just after a line has gone dead the press was meant for that one.
## Otherwise it is the menu.
func lets_go() -> bool:
	return Time.get_ticks_msec()-_dead<LATE or (town.away() and town.use("hangup"))

## The area under every pin that stands in the map now, "other" for one that stands
## nowhere.
func pins() -> Array:
	var out := []
	for point in main.items.markers:
		var area := "other"
		for site: String in main.documents.areas:
			if main.documents.areas[site].has_point(Vector2(point[0],point[1])):
				area = site
				break
		out.append(area)
	return out

## The wrong one goes out and stands where it belongs. Nobody is at the map.
func _his_pin(area: String) -> void:
	var spot: Vector2 = main.documents.TOWN_SPOTS[area]
	if not main.items.markers.is_empty(): main.items.markers.pop_back()
	main.items.markers.append([spot.x,spot.y])
	main.documents.draw_marks()
	main.sound.fx("click")
	main.hud.message("[ A pin goes into the map. ]")

## The key stands beside the name for the first two times.
func _learn(id: String) -> void:
	_count(_kind(id))
	_count("use")

func _kind(id: String) -> String: return "way" if ">" in id else id.get_slice(":",0)

func fresh(id: String) -> bool: return int(main.items.get("known",{}).get(_kind(id),0))<2 and _offers(id)

## Taking hold of the coat means something only while he has a word for it. Until then it has its
## name and no key.
func _offers(id: String) -> bool: return id!="coat" or _replies("use:coat")

func word(id: String) -> String:
	if id=="": return ""
	if id=="peephole": id = "door"
	if town.away(): return "" if _had(id) else town.word(id)
	if id in GUESTS and main.shift.state.get("finale","")!="": return ""
	if id=="tape" and not main.shift.has("bus_heard"): return ""	# Nothing on it yet.
	if id=="sheet" and not main.shift.state.get("sheet_date",true): return "Write the date"
	# One hand takes both, when he has asked for them. Before that they only hang there.
	if id in ["flashlight","handset"]: return WORDS[id] if "use:flashlight" in main.shift.waits_for() else ""
	if hub and "words" in hub and hub.words.has(id): return hub.words[id]
	if id in STILL: return ""
	if id in ["red","beige"]:
		if main.items.receiver==id: return "Hang up"
		return "Answer the %s phone" % id if main.shift.ringing==id else "%s phone" % id.capitalize()
	return WORDS.get(id,main.hud.VERBS.get(id,id.capitalize()))

## In the booth nobody speaks for a while and nothing is asked. The receiver that she holds
## and the window that she has seen have no names in it.
func _had(id: String) -> bool:
	var night = main.shift
	return id=="box_lift" and night.state.get("box","")=="lifted" or \
		id=="window_seen" and night.has_method("waits_for") and not "window_seen" in night.waits_for()

# Sounds. ----------------------------------------------------------------------

## True when it has been dealt with here. A place may make the sound itself: it
## has its own clocks.
func effect(id: String) -> bool:
	if town.away() and town.cue(id): return true
	match id:
		"silence": main.silence = 7.
		"knock":
			main.hud.message("[ Three knocks at the front door. ]")
			main.sound.fx("knock")
			_anew()	# Turning away counts from now on.
		"bolt":
			# Nobody sees the door move. The bolt is heard, then it stands open.
			_bolt_to = 1.
			main.sound.fx("bolt")
			town.blink(1.3)
		"bridge":
			if main.storm.has_method("bridge_goes"): main.storm.bridge_goes(9.)
			main.sound.bridge_goes(9.)
		"ninth": _ninth_minute()
		"died": _dies(str(main.shift.state.died))
		"pin": _his_pin(main.shift.taken)
		_: main.sound.fx(id)
	return true

func step() -> void: main.sound.tread(main.player.ground,main.player.hurrying)

# Answers on the screen. -------------------------------------------------------

func answers() -> Dictionary:
	return main.shift.offered if main.modal in ["","atlas"] and not town.travelling else {}

func _answers(dt: float) -> void:
	var now: Dictionary = main.shift.offered
	if now!=_offered:
		_offered = now.duplicate()
		picked = -1
	if picked>=0:
		_picked_for += dt
		# With a controller it is the only way to answer, and nothing else is marked A meanwhile.
		if _picked_for>PICKED and not main.hud.use_pad: picked = -1

## The last sentence before a question stays there as long as the answers to it. It is in
## the transcript, also after a load.
func _question() -> void:
	var stays: bool = main.prefs.subtitles and not main.dialogue.busy() and not answers().is_empty()
	if stays==_asks: return
	_asks = stays
	if main.dialogue.current: return	# Somebody speaks, and his own words stand there.
	var last := {}
	if stays:
		for row in main.items.log:
			# At the other end of the red line nobody has said anything yet. She has heard it.
			if row.get("who","Sound")!="Sound" or main.shift.state.list=="lost": last = row
	main.hud.caption("" if last.get("who","")=="Sound" else last.get("who",""),last.get("words",""),main.prefs.caption_size)

func _choose(index: int) -> bool:
	var ids: Array = answers().keys()
	if index<0 or index>=ids.size(): return false
	picked = -1
	main.sound.fx("click")
	var id := "say:"+str(ids[index])
	# The place asked, or the story did.
	if town.away() and town.use(id):
		if main.shift.offered==_offered: main.shift.offered = {}
	else: tell(id)
	return true

func _move(by: int) -> void:
	picked = posmod(picked+by,answers().size()) if picked>=0 else (0 if by>0 else answers().size()-1)
	_picked_for = 0.

# Keys. ------------------------------------------------------------------------

## Whoever gets nothing done for a while is told once more what is to do, whether she stands
## or walks about: the goal comes forward, and he helps without being asked (story.gd
## UNASKED). While he speaks, over a page and on the way that time stands still.
func _remind(dt: float) -> void:
	if main.modal!="" or town.travelling or main.dialogue.busy(): return
	var before := _rest
	_rest += dt
	for after: float in REMIND:
		if before<after and _rest>=after: asked = 4.

## The map on the desk and the keypad take the keys before anybody else. What passes
## over his words, and the buttons that stand beside the goal, come before them.
func over(event: InputEvent) -> bool:
	if main.modal not in ["atlas","dial"] or not event.is_pressed() or event.is_echo(): return false
	var pad: int = event.button_index if event is InputEventJoypadButton else -1
	var action: Variant = main.prefs.keys_map.find_key(Keys.physical(event)) if event is InputEventKey else null
	if action=="skip" or pad==JOY_BUTTON_X:
		var talks: bool = main.dialogue.busy()
		if talks:
			_passed = Time.get_ticks_msec()
			main.dialogue.skip()
		# A second tap was meant for his words as well, and not for a key of the phone.
		return talks or main.modal=="atlas" or Time.get_ticks_msec()-_passed<LATE
	if main.modal=="dial": return false
	if pad==JOY_BUTTON_DPAD_LEFT: main.shift.replay()
	elif pad==JOY_BUTTON_DPAD_DOWN and not answers().is_empty(): _move(1)
	elif pad==JOY_BUTTON_A and picked>=0: _choose(picked)
	else: return false
	return true

## True when the press has done its work.
func input(action: Variant, key: Key, number: Key, pad: int, mouse: int) -> bool:
	if town.travelling: return true
	var asks: bool = action=="help" or pad==JOY_BUTTON_DPAD_UP or (action==null and key==KEY_T and not main.prefs.keys_map.has("help"))
	if _last_words() and answers().is_empty(): return action!="skip" and pad!=JOY_BUTTON_X
	if main.modal!="":
		# He can be asked and heard over an open map, a book and the keypad, too. An
		# answer is given with the number keys while she bends over the map.
		if main.modal not in ["map","directory","atlas","dial"]: return false
		if number>=KEY_1 and number<=KEY_9 and _choose(number-KEY_1): return true
		if action=="log" or pad==JOY_BUTTON_BACK:
			asked = 4.
			return true
		if pad>=0 and _by_hand(): return false
		if asks: _call_him()
		elif action=="turn" or pad==JOY_BUTTON_DPAD_LEFT: main.shift.replay()
		else: return false
		return true
	if not answers().is_empty():
		if number>=KEY_1 and number<=KEY_9 and _choose(number-KEY_1): return true
		if mouse==MOUSE_BUTTON_WHEEL_DOWN or pad==JOY_BUTTON_DPAD_DOWN or (action==null and key==KEY_DOWN):
			_move(1)
			return true
		if mouse==MOUSE_BUTTON_WHEEL_UP or (action==null and key==KEY_UP):
			_move(-1)
			return true
		if picked>=0 and (action=="use" or mouse==MOUSE_BUTTON_LEFT or pad==JOY_BUTTON_A): return _choose(picked)
		if pad==JOY_BUTTON_A and _under_eyes()=="":
			# Nothing else is marked with this button now.
			if answers().size()==1: return _choose(0)
			_move(1)
			return true
	if _last_words(): return action!="skip" and pad!=JOY_BUTTON_X
	if asks:
		_call_him()
		return true
	if action=="turn" or pad==JOY_BUTTON_DPAD_LEFT:
		main.shift.replay()
		return true
	if action=="log" or pad==JOY_BUTTON_BACK:
		asked = 4.
		return true
	var player = main.player
	# At the wheel half a turn would end at the back of the cab.
	if pad==JOY_BUTTON_RIGHT_STICK and town.away() and town.place.drives(): return true
	if action=="light" or pad==JOY_BUTTON_Y:
		if not main.shift.state.get("torch",false): return true
		# Somebody else holds it.
		if town.away() and town.place.light_at is Transform3D: return true
		player.torch.visible = not player.torch.visible
		town.wants_light = player.torch.visible
		main.items.erase("light_rests")
		main.sound.fx("switch")
		tell("did:torch" if player.torch.visible else "did:torch_off")
		return true
	if action=="seat" or pad==JOY_BUTTON_DPAD_DOWN:
		if town.away(): return true
		if player.seated: player.get_up()
		else: _sit()
		return true
	var blow: bool = pad==JOY_BUTTON_RIGHT_SHOULDER and town.away()
	if action=="use" or pad==JOY_BUTTON_A or mouse==MOUSE_BUTTON_LEFT or blow:
		if town.away():
			# A click on nothing that is of use is a blow with what she holds. What else iron
			# strikes instead of using it, the place knows. Without hands on the screen
			# nothing strikes, and a click is a use as ever. On a controller A does what stands
			# under the cross, as E does, and RB strikes: with one button for both nobody could
			# knock at Owen's door with the axe in her hand.
			var knocks: bool = action=="use" or pad==JOY_BUTTON_A and _under_eyes()!=""
			if not knocks and town.held and town.held.holds()!="" and main.prefs.hands and town.place.strikes(player.target):
				town.held.swing()
				if town.held.swings(): _count("swing")
			elif not blow: main.use(player.target)
			return true
		if main.items.receiver!="":
			# This key never hangs up by accident, there is another one for that.
			var at := _with_receiver(player.target)
			if at=="speaker": main.use("speaker")
			elif at!="": main._close()
			return true
	return false

## The thing that E or A would use now, "" when there is none.
func _under_eyes() -> String:
	var at: String = main.player.target if not main.player.turning else ""
	if main.items.receiver!="": at = _with_receiver(at)
	return at if word(at)!="" else ""

## What she can use while she holds a receiver: the SPEAKER key, and the phone it
## came from as soon as nobody speaks out of it.
func _with_receiver(at: String) -> String:
	if not answers().is_empty(): return ""	# He waits for an answer. Nothing else is of use now.
	if at=="speaker" or (at==main.items.receiver and not main.dialogue.busy() and not main.shift.busy()): return at
	return ""

## At the desk he hears her anyway. Out there it takes the radio.
func _call_him() -> void:
	if town.away():
		if not main.shift.state.get("radio",false): return
		main.sound.fx("radio_key")
	_count("help")
	# Where he has nothing to add the goal says it once more, and where a key is
	# wanted of her she sees that again as well.
	if not main.shift.help() or _wanted()!="": asked = 4.

# The picture. -----------------------------------------------------------------

func goal() -> String:
	var night = main.shift
	var here: String = town.goal() if town.away() and not night.over_here() else ""
	var words: String = here if here!="" else night.goal()
	# How many more mistakes this one can bear.
	var warns: String = night.warning() if words!="" else ""
	return words+"\n"+warns if warns!="" else words

## An order never stands there twice at the same moment. The old goal leaves at once. The new
## one comes when the words that say it have ended, or after five seconds, and at once where
## nobody says it or when she asks for it. "Listen." belongs to what is said. Beside an open
## map or book it stands all the time.
func _new_goal(dt: float) -> void:
	var lines := []
	for row in [main.dialogue.current]+main.dialogue.queue:
		if row and row.speaker!="": lines.append(row.id)
	var now := goal()
	if now!=_aims:
		_aims = now
		_rest = 0.
		asked = 0.	# That was for the one before.
		_holds = SAYS_IT
		_words = [] if now in ["","Listen."] else lines.filter(func(id): return id not in _lines)
	elif _words:
		_holds -= dt
		_words = _words.filter(func(id): return id in lines)
		if _holds<=0. or asked>0.: _words = []
	_lines = lines

## The new keys under the goal.
func _keys() -> Array:
	var night = main.shift
	var ids: Array = night.keys() if night.has_method("keys") else []
	if main.modal!="": return [] if _by_hand() else ids
	var first := _wanted()
	if _teaches_help() and "help" not in ids: ids = ids+["help"]
	return ids if first=="" else [first]+ids

## Nobody tells her any more that she can ask him. As long as she has not done it, the key
## for it stands under the goal in the dark hall.
func _teaches_help() -> bool:
	return "teach" in main.shift and main.shift.teach=="help" and goal()!="" and not town.away() and answers().is_empty()

## The key that the goal cannot do without. When he waits for the light it is the key
## of that, when the next call comes to the chair it is how to sit down, and when she
## sits and has to be on her feet it is how to stand up.
func _wanted() -> String:
	var night = main.shift
	var event: String = night.waits_for() if night.has_method("waits_for") else ""
	if event=="did:torch": return "" if main.player.torch.visible else "light"
	if main.player.seated: return "rise" if _times("rise")<2 and _on_foot(event) else ""
	return "seat" if not town.away() and goal().begins_with("Sit down") else ""

## The keypad and a list of places have work of their own for the cross of a controller.
func _by_hand() -> bool: return main.hud.use_pad and (main.modal=="dial" or main.documents.reading)

func _on_foot(event: String) -> bool:
	var words := goal()
	return words.begins_with("Get up") or words.begins_with("Go ") or event.begins_with("there:") or event in ["use:flashlight","use:handset"]

## The very first keys stand there until each has been used once. On the road nobody walks,
## and at the wheel the place says itself which key is the first. With the first iron or axe
## in her hand she is told that a click swings it. Not with the knife: a blow at Alice's
## door is a mistake, and nobody is lured into one.
func _first() -> Array:
	if town.travelling or goal()=="": return []
	var ids := ["look"] if town.away() and town.place.drives() else ["walk","look","use"]
	if town.away() and town.held and main.prefs.hands and town.held.holds() in ["iron","axe"]: ids.append("swing")
	return ids.filter(func(id): return _times(id)==0)

func _times(id: String) -> int: return int(main.items.get("known",{}).get(id,0))

func _count(id: String) -> void:
	var known: Dictionary = main.items.get("known",{}).duplicate()
	known[id] = int(known.get(id,0))+1
	main.items.known = known

## Her own steps and her own eyes, not what the chair or a turn does with them.
func _practise(dt: float) -> void:
	var player = main.player
	var view := Vector2(player.rotation.y,player.pitch)
	var by := absf(wrapf(view.x-_view.x,-PI,PI))+absf(view.y-_view.y)
	_view = view
	if main.modal!="" or player.cinematic or town.travelling or player.turning or fmod(player.seat_blend,1.)!=0.: return
	_touchpad(player)
	if _times("walk")==0 and player.velocity.length_squared()>.2:
		_trod += dt
		if _trod>.5: _count("walk")
	if _times("look")==0 and by<.5:
		_swept += by
		if _swept>.7: _count("look")

## Windows stops the touchpad of many a laptop as long as a key is held down. She is told once
## what helps, and the game keeps in mind which kind of laptop this is.
func _touchpad(player) -> void:
	if player.pad_stops and player.mouse_follows() or not player.pad_stops and player.touchpad_stops():
		player.pad_stops = not player.pad_stops
		remember("touchpad",player.pad_stops)
	main.menu.pad_stops = player.pad_stops
	if player.pad_stops and _times("touchpad")==0:
		_count("touchpad")
		main.hud.message("If your touchpad stops while you walk: press %s twice and you keep walking. The arrow keys look around, too." % main.hud.keys.forward,9.)

## The story waits for a pin, or a place that has called has none yet.
func _pin_wanted() -> bool: return main.shift.has_method("wants_pin") and main.shift.wants_pin()

func picture(dt: float) -> void:
	var player = main.player
	var hud = main.hud
	var free: bool = main.modal=="" and not town.travelling and not player.cinematic
	# While an answer is lit the same key takes it, and no thing shows it.
	var at := _under_eyes() if free and picked<0 else ""
	var down: bool = main.items.receiver!=""
	var ringing: String = main.shift.ringing if not town.away() and main.items.receiver!=main.shift.ringing else ""
	main.documents.pins_wanted = _pin_wanted()
	player.list_open = not answers().is_empty()
	hud.night_frame(dt,{"id":at,"word":word(at),"fresh":fresh(at) or (down and at!=""),"receiver":main.items.receiver,"ringing":ringing,
		"goal":goal() if _words.is_empty() or main.modal in ["map","directory"] else "","keys":_keys(),"first":_first(),"listed":main.documents.reading,"guide":main.prefs.guide,"stay":main.prefs.stay,"asked":asked,"free":free,"modal":main.modal,"pins":main.documents.pins_wanted,"panel":main.console.visible,
		"answers":answers(),"picked":picked,"direct":at=="" and main.modal=="","speaking":main.dialogue.busy(),"shape":player.target_shape,"dark":0. if _last_words() and not answers().is_empty() else town.shade})
