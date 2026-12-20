extends "play.gd"
## Keep the VHF readout and physical controls visible before opening the radio.
## These boxes cover the display strip, tuning wheel and four preset keys.
const FACE := [
	AABB(Vector3(-.132,.825,-.154),Vector3(.174,.038,.009)),
	AABB(Vector3(-.225,.782,-.157),Vector3(.088,.086,.045)),
	AABB(Vector3(-.132,.780,-.165),Vector3(.243,.032,.040))
]

func default_controls() -> bool:
	return true

func readable(tag:String) -> void:
	var hud = game.hud
	if not check(game.player.target=="radio" and hud.prompt_bg.visible,"See the radio prompt on "+tag): return
	var prompt:Rect2 = hud.prompt_bg.get_global_rect()
	var eye:Camera3D = game.player.camera
	for part in FACE:
		var box := Rect2(eye.unproject_position(part.position),Vector2.ZERO)
		for i in 8: box=box.expand(eye.unproject_position(part.get_endpoint(i)))
		check(not box.grow(5.).intersects(prompt),"VHF face %s clear of %s on %s"%[box,prompt,tag])
	for surface in [hud.objective,hud.alert,hud.hint,hud.caption_bg,hud.bell,hud.hook,hud.dot]:
		if surface.is_visible_in_tree():
			check(not surface.get_global_rect().intersects(prompt),"Prompt clears "+surface.name+" on "+tag)
	check(hud.prompt.text.ends_with("VHF radio") and hud.prompt.text.begins_with("A" if pad else "E"),"Correct key on "+tag)

func centre() -> void:
	await glance(Vector3(0.,-sin(.061),-cos(.061)))
	await frames(5)

func exercise_scene() -> void:
	if pad: await press(JOY_BUTTON_A)
	else: await choose("new")
	await frames(430)
	if not check(game.in_game and game.player.seated,"Open at the chair"): return
	if not await look_at_object("radio"):return
	readable("dial")
	await centre()
	readable("level")
	await capture("level")
	if not await interact("tape"):return
	await frames(29)
	if not await look_at_object("radio"):return
	check(game.hud.caption_bg.visible,"Handover audible at the receiver")
	readable("speech")
	await capture("speech")
	await skip_speech()
	if pad: await press(JOY_BUTTON_DPAD_DOWN)
	else: await tap(KEY_C)
	await frames(37)
	if not await look_at_object("radio"):return
	readable("standing")
	if not await walk(2.07,1.29) or not await interact("breaker"):return
	if not check(not game.shift.power,"Cut power at the hall panel"):return
	if not await walk(.0,1.12):return
	if pad: await press(JOY_BUTTON_DPAD_DOWN)
	else: await tap(KEY_C)
	await frames(42)
	if not check(game.player.seated,"Return to chair on battery"):return
	if not await look_at_object("radio"):return
	await centre()
	readable("battery")
	await capture("battery")
	if pad: axis(JOY_AXIS_TRIGGER_LEFT,.98)
	else: mouse(root.get_visible_rect().get_center(),MOUSE_BUTTON_RIGHT,true)
	await frames(33)
	if not await look_at_object("radio"):return
	if not check(game.player.zoom,"Inspect by leaning in"):return
	readable("zoom")
	await capture("zoom")
	if pad: axis(JOY_AXIS_TRIGGER_LEFT,0.)
	else: mouse(root.get_visible_rect().get_center(),MOUSE_BUTTON_RIGHT,false)
	await frames(25)
	if not await look_at_object("tape"):return
	check(game.hud.prompt_bg.position.y==396,"Restore the usual prompt below other items")
