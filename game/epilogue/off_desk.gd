extends RefCounted
## The last page of the log. It signs the operator off, and then the red line
## does what it has done all night: it rings now and is stamped nine minutes
## ahead. The first time somebody picks it up. Every time after that the window
## goes in the middle of the bell, until the operator has let somebody in.

# The recorded bell strikes for a second and then only rings out. Whatever cuts
# it off has to come inside that second.
const BELL := 1.75
# The clapper has some way to go. The row is printed as it hits the gong.
const STRIKE := .16
const PICKUP := 2.8
# The line is open before anybody speaks on it.
const SPEAKS := 3.7
# The click that chose Quit is not a wish to skip.
const DEAF := .4
const STRANGER := "operator_air_0"
const LET_IN := "c5_self_opened_1"
const SCRIPTS := {STRANGER:"res://sim/lines.json", LET_IN:"res://campaign/lines.json"}
# Seconds into each take at which the last word is over.
const LAST_WORD := {STRANGER:3.1, LET_IN:3.66}
# How far the mixer may fall behind the page. Then the page decides.
const GRACE := .5
# No fault in here may keep the program open.
const LIMIT := 12.
const WHEEL := [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_LEFT,MOUSE_BUTTON_WHEEL_RIGHT]
# Somebody who turns the sound up or takes a picture of the page wants to stay.
const MACHINE := [KEY_SHIFT,KEY_CTRL,KEY_ALT,KEY_META,KEY_CAPSLOCK,KEY_NUMLOCK,KEY_SCROLLLOCK,KEY_PRINT,KEY_UNKNOWN,
	KEY_VOLUMEDOWN,KEY_VOLUMEMUTE,KEY_VOLUMEUP,KEY_MEDIAPLAY,KEY_MEDIASTOP,KEY_MEDIAPREVIOUS,KEY_MEDIANEXT]

# entry, bell, open, voice
var stage := ""
var age := 0.
## Who picks up. Empty for nobody.
var take := ""
var words := ""
var _last := 0.
var _since := 0.
## Tests replace the wall clock. Seconds.
var clock := func() -> float: return Time.get_ticks_usec()/1000000.

func begin(game) -> void:
	stage = "entry"
	age = 0.
	_since = clock.call()
	take = _answer(game)
	words = line(take)
	# It rings where it stands and is heard from the chair, wherever the
	# operator was standing last.
	game.player.reset()
	game.player.take_seat(true)
	# The night stays paused behind the page. Only the telephone still works,
	# in a room that knows nothing about the shift.
	game.dialogue.clear()
	game.sound.reset_timeline()
	game.sound.sync({})
	game.get_tree().paused = true
	game.sound.process_mode = Node.PROCESS_MODE_ALWAYS
	game.sound.levels(game.prefs.master,0.,game.prefs.speech,game.prefs.effects)
	game.get_viewport().disable_3d = true
	var after = game.after
	var left: String = after.entry(after.book.left)
	# Whoever stays on duty is not logged off.
	var signed_off: bool = after.book.facts.get("ending","")!="staffed"
	game.menu.off_desk(left+"   OFF THE DESK" if signed_off else "",
		left+"   RED   /   DISPATCH   /   stamped "+after.entry(after.book.due))

## True once there is nothing left to wait for.
func frame(dt: float, game) -> bool:
	if clock.call()-_since>=LIMIT: return true
	# A stall holds the page up. It must not swallow the bell.
	age += minf(dt,.1)
	if stage=="entry" and age>=BELL:
		stage = "bell"
		game.sound.ring_red()
	if stage=="bell" and age>=BELL+STRIKE: game.menu.second_line.modulate.a = 1.
	if stage=="bell" and age>=PICKUP:
		if take=="": return true
		stage = "open"
		game.sound.lift_red()
		game.after.taken(take==LET_IN)
	if stage=="open" and age>=SPEAKS:
		stage = "voice"
		if game.prefs.subtitles: game.menu.off_desk_words(words,int(game.prefs.caption_size))
		if _recorded(game,take):
			_last = LAST_WORD[take]
			game.sound.voice(take)
		else: _last = clampf(words.length()/15.,1.5,8.)
	return stage=="voice" and _said(game)

## Any key or button ends it. A turning wheel or a leaning stick does not, nor
## do the keys that belong to the machine.
func ends(event: InputEvent) -> bool:
	if age<=DEAF or not event.is_pressed() or event.is_echo(): return false
	if event is InputEventMouseButton: return event.button_index not in WHEEL
	if event is InputEventKey: return event.keycode not in MACHINE
	return event is InputEventJoypadButton

## There are two who can pick up. Neither of them does it twice.
func _answer(game) -> String:
	var book: Dictionary = game.after.book
	var id := "" if book.rung else STRANGER
	if book.facts.get("let_in",false) and not book.relieved and _recorded(game,LET_IN): id = LET_IN
	if id=="" or game.prefs.subtitles: return id
	# Nobody picks up where it could be neither heard nor read.
	return id if game.prefs.master>0. and game.prefs.speech>0. and _recorded(game,id) else ""

func _recorded(game, id: String) -> bool:
	return ResourceLoader.exists(game.sound.take_path(id))

## The title has no shift loaded, so the sentence comes from the script itself.
static func line(id: String) -> String:
	if not SCRIPTS.has(id): return ""
	var scenes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCRIPTS[id]))
	var row := id.rfind("_")
	return scenes[id.left(row)][int(id.substr(row+1))].text

func _said(game) -> bool:
	var heard: float = game.sound.voice_elapsed()
	var late := age-SPEAKS
	# With no mixer to follow the page keeps the time itself.
	return heard>=_last or late>=_last+(GRACE if heard>=0. else 0.)
