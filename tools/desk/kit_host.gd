extends "../qa/player/play.gd"
## Production keyboard, pointer, controller and save path. The only accelerated
## time is the wait for the first incoming call at the end of the test.
func default_controls() -> bool: return true

func exercise_scene() -> void:
	if pad: await press(JOY_BUTTON_A)
	else: await choose("new")
	await frames(380)
	if not check(game.in_game and game.player.seated,"Start a seated handover"): return
	var deck = game.desk._kit
	if not await interact("tape"): return
	await frames(10)
	if not check(deck._running and deck._line==0 and game.hud.handover_playing,"Handover on control input"): return
	check("Stop" in game.hud.prompt.text,"Stop control advertised while playing")
	await capture("kit-play")
	await tap(KEY_SPACE)
	await frames(15)
	check(deck._line==1 and game.dialogue.current.get("id","")=="handover_1","Skip one line without stopping")
	await quicksave()
	await use()
	check(deck._rewind>.0 and game.dialogue.current.is_empty() and game.dialogue.gap>.0,"Motor precedes the returning voice")
	check(game.dialogue.queue.size()==7 and game.dialogue.queue.front().id=="handover_0","Rewind queues one copy of the first line")
	await frames(4)
	await capture("kit-rewind")
	await load_manual()
	await frames(12)
	check(deck._rewind==.0 and deck._line==1 and deck._position>=deck.mark(1),"Load cancels rewind and restores sentence")
	check(game.dialogue.current.get("id","")=="handover_1","Matching restored caption")
	check(game.dialogue.queue.size()==5,"No duplicate dialogue after restore")
	if not await look_at_object("tape"): return
	await tap(KEY_BACKSPACE)
	check(not deck._running and deck._travel[deck.STOP]>.2,"Explicit stop by keyboard")
	await capture("kit-stop")
	check(not game.dialogue.busy() and not game.hud.handover_playing,"Speech ends immediately")
	await quicksave()
	await press(JOY_BUTTON_A)
	check(deck._running and "RB" in game.hud.prompt.text,"Controller starts the handover")
	await press(JOY_BUTTON_A)
	check(deck._rewind>.0 and game.dialogue.gap>.0,"Controller rewind waits for the leader")
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	check(not deck._running and not game.dialogue.busy() and game.dialogue.gap==.0,"Controller interrupts the rewind")
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	await tap(KEY_BACKSPACE)
	await frames(32)
	check(not game.dialogue.busy() and deck._rewind==.0 and not game.hud.handover_playing,"Repeated stops cannot restart the tape")
	check(deck._velocity==.0 and deck._travel[deck.STOP]==.0,"Brake and stop key settle after repeated input")
	await load_manual()
	await frames(6)
	check(not deck._running and not game.hud.handover_playing,"Stopped save stays stopped")
	if not await interact("tape"): return
	await frames(10)
	await use()
	await frames(9)
	check(deck._rewind>.0 and game.dialogue.current.is_empty(),"No speech during the rewind")
	await frames(23)
	check(deck._rewind==.0 and game.dialogue.current.get("id","")=="handover_0" and game.dialogue.queue.size()==6,"Playback follows the returning leader")
	await use()
	game.shift.tick(960.-game.shift.time)
	await frames(5)
	check(game.shift.ringing=="red","The first incoming line is still available")
	if not await interact("red"): return
	await frames(6)
	check(game.items.receiver=="red" and not deck._running,"Picking up stops Kit")
	check(game.dialogue.current.get("id","")=="bus_river_0","First call is heard")
