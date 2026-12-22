extends RefCounted
## The last thing the operator does is let go of a line. Where a caller is still
## on it the report waits, for as long as that takes. There is no time limit and
## no second hint. Only an empty line offers the way out of the shift.
const WORDS := {"phone":["[ Open line ]","Hang up"],
	"radio":["[ Rain on an open radio. ]","Sign off"]}
# A key that was already on its way when the words came up is not an answer.
const DEAF := .5
const CUE := 1.1
# The way out is not held out to somebody who is still reading. Seconds, and
# seconds a word.
const SETTLE := 1.5
const PACE := .22
# The click has rung out after .7 s. Then eight tenths with nothing in them.
const STILL := 1.5
var line := ""
# report, asked, closed, free
var stage := ""
var age := 0.
var away := false
var _read := 0.

func begin(game) -> void:
	line = game.closing.open_line
	_read = SETTLE+PACE*game.shift.ending.replace("\n"," ").split(" ",false).size()
	_turn("report")
	_draw(game)
	for node in [game.menu.page,game.menu.open_cue]: node.modulate.a = 0.
	game.sound.hold_line(line,true)
	# The room is black behind the page, and the page can stay up all night.
	game.get_viewport().disable_3d = true

## Coming back from Case files does not put anybody back on the line.
func resume(game) -> void:
	_draw(game)
	_offer(game)
	age = DEAF
	game.menu.choices.modulate.a = 1.

func frame(dt:float,game) -> void:
	var menu = game.menu
	if menu.active!="ending": return
	age += dt
	_rise(menu.page,dt)
	match stage:
		"report":
			if age>=CUE: _rise(menu.open_cue,dt)
			if age>=_read: _next(game)
		"asked":
			_rise(menu.open_cue,dt)
			_rise(menu.open_prompt,dt)
			menu.open_prompt.text = _prompt(game)
		"closed":
			if age>=STILL: _offer(game)
		"free": _rise(menu.choices,dt)

## The page can wait behind another window. A click that fetches it back is
## meant for the window, not for the receiver.
func attention(here:bool) -> void:
	away = not here
	age = 0.

## True while the page keeps every press to itself.
func takes(game,deliberate:bool) -> bool:
	if game.menu.active!="ending" or (stage=="free" and age>=DEAF and not away): return false
	# Some desktops deliver that click before they report the window is back.
	if away: attention(true)
	elif deliberate and age>=DEAF:
		# A press can cut the reading short. It never answers something the
		# page has not asked yet.
		if stage=="report": _next(game)
		elif stage=="asked": _hang_up(game)
	return true

func _turn(id:String) -> void:
	stage = id
	age = 0.

func _draw(game) -> void:
	away = false
	game.menu.end_card(game.shift.ending,game.shift.chapter_title if game.full_shift else "THE WRONG TIME",
		WORDS[line][0] if line!="" else "",game.shift)
	if game.menu.report: game.menu.report.look_down(game)

# The same button has put the receiver down all night.
func _prompt(game) -> String:
	return ("B    " if game.gamepad else game.hud.keys.use+"    ")+WORDS[line][1]

func _next(game) -> void:
	if line=="":
		_offer(game)
		return
	_turn("asked")
	game.menu.open_prompt.text = _prompt(game)
	game.menu.open_prompt.modulate.a = 0.

func _hang_up(game) -> void:
	_turn("closed")
	game.menu.open_cue.hide()
	game.menu.open_prompt.hide()
	game.sound.let_go()

func _offer(game) -> void:
	_turn("free")
	# The room comes back with the way out, line or no line.
	game.sound.let_go()
	game.menu.end_buttons(game._has("checkpoint"))
	game.menu.choices.modulate.a = 0.
	game._mouse()

static func _rise(node:Control,dt:float) -> void:
	node.modulate.a = minf(1.,node.modulate.a+dt/.45)
