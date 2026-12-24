extends Node
## Rides along in the finished program. start_pack.sh names it in an override.cfg beside
## the program, because the program itself takes no scripts. It waits for the title, begins
## the night, answers the first call and closes the game. The last line is STEP  ok or
## STEP  NOT OK.

const PATIENCE := 120.	# seconds, for each of the two ways

var game
var _since := Time.get_ticks_msec()

func _ready() -> void: _run.call_deferred()

func _seconds() -> float: return (Time.get_ticks_msec()-_since)/1000.

func _end(why := "") -> void:
	print("STEP  %s" % (why if why=="" or why.begins_with("ok") else "NOT OK  "+why))
	if game and game.has_method("_shut"): game._shut()
	else: get_tree().quit(1)

func _run() -> void:
	while _seconds()<PATIENCE and (get_tree().current_scene==null or not get_tree().current_scene.get("ui_ready")): await get_tree().process_frame
	game = get_tree().current_scene
	if game==null or not game.get("ui_ready"): return _end("no title after %d seconds" % PATIENCE)
	if game.mode!="title" or not game.host.leads(): return _end("the title does not offer the new night")
	var title := _seconds()
	game._command("night")
	_since = Time.get_ticks_msec()
	var night = game.shift
	var lifted := ""
	var tried := -9.
	while _seconds()<PATIENCE and int(night.state.get("step",0))<1 and night.state.get("list","")!="":
		if game.dialogue.busy(): game.dialogue.skip()
		elif night.ringing!="" and _seconds()-tried>.5:
			# It rings before there is a picture, and until then nothing can be used.
			tried = _seconds()
			lifted = night.ringing
			game.use(lifted)
		await get_tree().process_frame
	if lifted=="" or int(night.state.get("step",0))<1: return _end("the first call was not answered: %s step %s" % [night.state.get("list",""),night.state.get("step","")])
	_end("ok  version %s, title after %.1f s, first call answered %.1f s later, the clock says %s" % [ProjectSettings.get_setting("application/config/version","unknown"),title,_seconds(),game.clock_text()])
