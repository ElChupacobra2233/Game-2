extends SceneTree
## The small things between the player and the night: keys, the wheel, a stick that hangs,
## the title after an end, the pin on the map, and what the places are told.
##
##     godot --headless --fixed-fps 60 --path game -s ../tools/town/qa/engine.gd
const Keys := preload("res://controls.gd")
var total := 0
var wrong := 0

func _init() -> void: run.call_deferred()

func check(ok: bool, what: String) -> void:
	total += 1
	if ok: return
	wrong += 1
	print("  WRONG  ",what)

func wheel(game, factor: float, way := MOUSE_BUTTON_WHEEL_UP) -> bool:
	var event := InputEventMouseButton.new()
	event.button_index = way
	event.pressed = true
	event.factor = factor
	return game._part_of_notch(event)

func digit(physical: Key, code: Key) -> Key:
	var event := InputEventKey.new()
	event.physical_keycode = physical
	event.keycode = code
	event.pressed = true
	return Keys.digit(event)

func motion(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	return event

## A click on the paper during which the hand still moves.
func pins() -> void:
	var paper = load("res://ui/documents.gd").new()
	root.add_child(paper)
	var at := []
	paper.pin_at.connect(func(uv): at.append(uv))
	paper.sheet = TextureRect.new()
	paper.aperture = Control.new()
	for each in [paper.sheet,paper.aperture]:
		paper.add_child(each)
		each.size = Vector2(1000.,600.)
	paper.rest = Rect2(0.,0.,1000.,600.)
	paper.active = "map"
	for moved: float in [0.,6.,20.]:
		for down in [true,false]:
			if not down: paper.cursor = Vector2(500.+moved,300.)
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			event.position = Vector2(500.+(0. if down else moved),300.)-paper.sheet.position
			paper.paper_input(event)
	check(at.size()==3 and at.all(func(uv): return uv.distance_to(Vector2(.5,.5))<.01),"The pin goes in where she pressed: %s" % str(at))
	paper.queue_free()

## Somebody who speaks as long as it is wanted.
class Talking:
	var speaks := true
	func busy() -> bool: return speaks

## Whether the left trigger, pulled all the way, bends her down.
func bends(player) -> bool:
	var was := [player.walking,player.holds,player.zoom]
	Input.parse_input_event(motion(JOY_AXIS_TRIGGER_LEFT,1.))
	Input.flush_buffered_events()
	player.walking = true
	player.holds = true
	player._bend()
	var bent: bool = player.zoom
	Input.parse_input_event(motion(JOY_AXIS_TRIGGER_LEFT,0.))
	Input.flush_buffered_events()
	player.walking = was[0]
	player.holds = was[1]
	player.zoom = was[2]
	return bent

func words(menu) -> Array: return menu.actions.map(func(each): return each.text)

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 400:
		if game.ui_ready: break
		await process_frame
	check(game.ui_ready,"The title is there")
	check(not game.windowed and not game.player.smooth,"A tool gets the eyes where the feet are")
	# The wheel.
	var through := 0
	for i in 40: through += int(not wheel(game,.1))
	check(through==4,"Forty tenths of a notch are four: %d" % through)
	check(not wheel(game,1.),"A whole notch goes through")
	check(wheel(game,.9) and wheel(game,.9,MOUSE_BUTTON_WHEEL_DOWN),"The other way begins again")
	# The number pad.
	check(digit(KEY_KP_3,KEY_KP_3)==KEY_3,"The number pad gives a number")
	check(digit(KEY_KP_3,KEY_PAGEDOWN)!=KEY_3,"And none without Num Lock")
	check(digit(KEY_3,KEY_3)==KEY_3,"The row still does")
	# A pedal that reports all the time.
	var player = game.player
	player.wary = true
	game.gamepad = false
	game._input(motion(JOY_AXIS_LEFT_Y,-1.))
	check(not game.gamepad and not player.trusts(0),"A device without a pressed button moves nothing")
	check(not bends(player),"Nor does it bend her down")
	var button := InputEventJoypadButton.new()
	button.device = 0
	button.button_index = JOY_BUTTON_LEFT_STICK
	button.pressed = true
	game._input(button)
	game.gamepad = false
	game._input(motion(JOY_AXIS_LEFT_Y,-1.))
	check(game.gamepad and player.trusts(0),"A controller counts from its first button")
	check(bends(player),"And then its trigger bends her down")
	player.wary = false
	game.gamepad = false
	# What the places are told.
	for on in [false,true]:
		game.prefs.reflections = on
		game._apply()
		check(game.town.mirrors==on,"The town knows the settings")
	# The black between two places is not a slow card.
	var way = game.resolution
	game.town.travelling = true
	var scale: float = way.scale
	for i in 300: way._process(.2)
	check(way.scale==scale,"The black costs no pixels: %.2f" % way.scale)
	game.town.travelling = false
	# What is only heard is written, too.
	var read := []
	game.sound.sound_caption.connect(func(text): read.append(text))
	for each in ["yard/bottle_ring_1","yard/bottle_ring_3","yard/bottle_full","motel/slipper","motel/slipper","motel/spark"]: game.town._print(each)
	check(read==["[ It rings. ]","[ It rings. ]","[ It does not ring. ]","[ Slippers. ]"],"The sounds are written: %s" % str(read))
	# What falls into somebody's words is written after them, once, and not when it is long past.
	var town = game.town
	var night = town.night
	var talking := Talking.new()
	town.night = talking
	for since in [0,town.LATE+1]:
		read.clear()
		town._heard.clear()
		talking.speaks = true
		town._print("motel/third_step")
		town._write()
		check(read.is_empty(),"Nobody is written over: %s" % str(read))
		town._since -= since
		talking.speaks = false
		for i in 2: town._write()
		check(read==(["[ One more step. ]"] if since==0 else []),"The step is written after the words: %s, %d ms later" % [str(read),since])
	town.night = night
	# The same words come again sooner when something else was written in between.
	read.clear()
	town._heard.clear()
	for each in ["motel/slipper","motel/slipper_iron"]: town._print(each)
	town._heard["[ Slippers. ]"] -= town.AGAIN+100
	for i in 2: town._print("motel/slipper")
	check(read==["[ Slippers. ]","[ Slippers on the iron stairs. ]","[ Slippers. ]"],"Slippers, stairs, slippers: %s" % str(read))
	# Her own foot on the stair must not use up the line for the one that nobody did.
	for each: String in town.SINGLE:
		read.clear()
		town._heard.clear()
		for i in 2: town._print(each)
		check(read.size()==2,"%s is written both times: %s" % [each,str(read)])
	for each: String in town.PRINT:
		check(ResourceLoader.exists(town.sound_path(each.get_slice("/",0),each.get_slice("/",1))),"There is no sound "+each)
	# {gas}
	game.hud.use_pad = false
	check(game.hud.with_keys("Hold {gas}.")=="Hold %s." % game.hud.keys.forward,"The gas is a key")
	game.hud.use_pad = true
	check(game.hud.with_keys("Hold {gas}.")=="Hold the left stick forward.","Or the stick")
	game.hud.use_pad = false
	pins()
	game.hud.prompt.text = "E   Square stub: EMERGENCY RELEASE, ALL CELLS"
	game.hud._place_prompt("stub")
	check(game.hud.prompt_bg.size.x>=game.hud.prompt.get_combined_minimum_size().x+20.,"A long name fits into its box")
	# A saved night outlives the end.
	game.begin_night()
	for i in 5: await process_frame
	check(game._save("manual"),"She saves by hand")
	check(not game._kept_night(),"With an open night there is only Continue" if game._open_night() else "No open night, though one is running")
	var ended: Dictionary = game._snapshot(true)
	ended.over = true
	ended.ended = "shut"
	ended.write_order = game.save_sequence+5
	check(game.record.write(game._slot("auto","town"),ended),"The end is written")
	game.menu.open_town = true
	game.menu.night(game._open_night(),game._lost_night(),game._kept_night())
	print("  title: ",words(game.menu))
	check(game._kept_night() and "Load the saved night" in words(game.menu),"The title offers it")
	var low := 0.
	for each in game.menu.actions: low = maxf(low,each.position.y+each.size.y)
	check(low<656.,"And everything finds room: %.0f" % low)
	game.mode = "title"
	game._command("night")
	check(game.menu.active=="confirm","Beginning again asks first")
	print("ENGINE  ","ok" if wrong==0 else "NOT OK","  ",total)
	game.queue_free()
	# The mixer lets go of its streams on its own thread, in real time.
	for i in 12:
		await process_frame
		OS.delay_msec(10)
	quit(mini(wrong,1))
