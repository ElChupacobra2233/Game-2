extends "play.gd"
## Keep the VHF readout, photograph and duty log legible in the room.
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
	control_clearance("radio",tag,prompt)

func check_paper(id:String,tag:String) -> void:
	var hud = game.hud
	if not check(game.player.target==id and hud.prompt_bg.visible,"See the "+id+" prompt on "+tag):return
	var prompt:Rect2=hud.prompt_bg.get_global_rect()
	var camera:Camera3D=game.player.camera
	var prop:Rect2
	# Project the true corners rather than checking a fixed design rectangle.
	var clip:Node3D=game.papers.clipboard
	var frame:=Basis(Vector3.UP,-.46)*Basis(Vector3.RIGHT,-.243)
	for i in 4:
		var x:float=1. if i%2 else -1.
		var y:float=1. if i>=2 else -1.
		var world:=clip.to_global(Vector3(.00255+x*.085,.01168,.110 if y>0. else -.124))
		if id=="photo": world=POINTS.photo+frame*Vector3(x*.1245,y*.084,.0117)
		var point:=camera.unproject_position(world)
		if not i: prop=Rect2(point,Vector2.ZERO)
		else: prop=prop.expand(point)
	check(not prop.grow(6.).intersects(prompt),"Read the "+id+" unobscured on "+tag)
	# The motel's number sits below the photograph. The radio dial is
	# immediately above the notebook when the operator is in the chair.
	if game.player.seated:
		var clue:AABB=FACE[0] if id=="notes" else AABB(Vector3(.88,.761,-.05),Vector3(.14,.003,.122))
		var paper:=Rect2(camera.unproject_position(clue.position),Vector2.ZERO)
		for i in 8: paper=paper.expand(camera.unproject_position(clue.get_endpoint(i)))
		check(not paper.intersects(prompt),"Nearby clues remain visible on "+tag)
	control_clearance(id,tag,prompt)

func control_clearance(id:String,tag:String,prompt:Rect2) -> void:
	var hud=game.hud
	check(root.get_visible_rect().encloses(prompt),"Prompt on screen for "+id+" on "+tag)
	for surface in [hud.objective,hud.solid_back,hud.alert,hud.hint,hud.caption_bg,hud.bell,hud.hook,hud.dot]:
		if surface.is_visible_in_tree():
			check(not surface.get_global_rect().grow(4.).intersects(prompt),"Prompt clears "+surface.name+" on "+tag)
	var label:Label=hud.prompt
	var text_size:=label.get_theme_font_size("font_size")
	check(text_size==(21 if game.prefs.contrast else 18) and label.get_minimum_size().x+20.<=prompt.size.x,"Room for the prompt on "+tag)
	check(label.text.ends_with(hud.VERBS[id]) and label.text.begins_with("A" if pad else "E"),"Correct prompt for "+id+" on "+tag)

func view_papers(tag:String) -> void:
	for id in ["photo","notes"]:
		if not await look_at_object(id):return
		if tag=="speech":
			check(game.hud.caption_bg.visible and game.hud.speech.get_theme_font_size("font_size")==game.prefs.caption_size,"Hear Kit while looking at "+id)
		check_paper(id,tag)
		if tag=="zoom":
			var detail:Vector3=POINTS.photo+Vector3(.046,-.052,.02) if id=="photo" else game.papers.clipboard.to_global(Vector3(.016,.012,.087))
			await glance(detail-game.player.camera.global_position)
			check_paper(id,"lower edge")
		if tag in ["speech","zoom"]: await capture(id+"-"+tag)

func large_prompts() -> bool:
	if not await select_action("settings"): return false
	if pad: await navigate(JOY_BUTTON_RIGHT_SHOULDER,3)
	elif not await select_action("tab|3"): return false
	for id in ["stay","contrast"]:
		if not await select_action("toggle|"+id):return false
	var slider:HSlider=game.menu.widgets.caption_size
	if pad:
		await navigate(JOY_BUTTON_DPAD_DOWN,2)
		if not check(slider.has_focus(),"Reach caption size"): return false
		await navigate(JOY_BUTTON_DPAD_RIGHT,12)
	else:
		var bounds:=slider.get_global_rect()
		await click(Vector2(bounds.end.x-2,bounds.get_center().y))
	if not check(game.prefs.caption_size==34 and game.prefs.contrast and game.prefs.stay,"Use largest cues and contrast"):return false
	if pad:
		await press(JOY_BUTTON_LEFT_SHOULDER)
		await navigate(JOY_BUTTON_DPAD_DOWN,3)
		if not check(game.menu.widgets.field.has_focus(),"Reach the lens setting"): return false
		await navigate(JOY_BUTTON_DPAD_LEFT,14)
	else:
		if not await select_action("tab|2"):return false
		var bounds:Rect2=game.menu.widgets.field.get_global_rect()
		await click(Vector2(bounds.position.x+2,bounds.get_center().y))
	if not check(game.prefs.field==50,"Narrow field of view for the close reading pass"):return false
	if not await select_action("back"):return false
	return await select_action("new")

func zoom_lens(active:bool) -> void:
	if pad: axis(JOY_AXIS_TRIGGER_LEFT,.98 if active else 0.)
	else: mouse(root.get_visible_rect().get_center(),MOUSE_BUTTON_RIGHT,active)
	await frames(33 if active else 25)

func centre() -> void:
	await glance(Vector3(0.,-sin(.061),-cos(.061)))
	await frames(5)

func exercise_scene() -> void:
	if "--contrast" in OS.get_cmdline_user_args():
		if not await large_prompts():return
	elif pad: await press(JOY_BUTTON_A)
	else: await choose("new")
	await frames(430)
	if not check(game.in_game and game.player.seated,"Open at the chair"): return
	if not await look_at_object("radio"):return
	readable("dial")
	await centre()
	readable("level")
	await capture("level")
	await view_papers("level")
	# Supply a known off-screen sound to the normal acoustic caption path.
	game._acoustic_caption("[ A metallic clack down the hall. ]")
	await frames(3)
	check(game.hud.alert.visible and "metallic clack" in game.hud.alert.text,"A sound cue appears while aiming")
	check_paper("notes","clack")
	if not await interact("tape"):return
	await frames(29)
	if not await look_at_object("radio"):return
	check(game.hud.caption_bg.visible,"Handover audible at the receiver")
	readable("speech")
	await capture("speech")
	await view_papers("speech")
	await skip_speech()
	if pad: await press(JOY_BUTTON_DPAD_DOWN)
	else: await tap(KEY_C)
	await frames(37)
	if not await look_at_object("radio"):return
	readable("standing")
	await view_papers("standing")
	if game.prefs.contrast:
		await zoom_lens(true)
		await view_papers("standing-zoom")
		if not await walk(.12,.74):return
		if not await look_at_object("notes"):return
		check_paper("notes","near")
		await capture("notes-near")
		if not await walk(.95,.74):return
		if not await look_at_object("photo"):return
		check_paper("photo","near")
		await capture("photo-near")
		await zoom_lens(false)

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
	await zoom_lens(true)
	if not await look_at_object("radio"):return
	if not check(game.player.zoom,"Inspect by leaning in"):return
	readable("zoom")
	await capture("zoom")
	await view_papers("zoom")
	await zoom_lens(false)
	if not await look_at_object("tape"):return
	check(game.hud.prompt_bg.position.y==396,"Restore the usual prompt below other items")
