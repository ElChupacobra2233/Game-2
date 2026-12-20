extends SceneTree
## Check the station clock from the actual resting chair at every supported
## FOV. Dynamic calls and reloading the receiver live in campaign_afterimage_host.
## godot --headless --fixed-fps 60 --path game -s ../tools/qa/call_waiting.gd
const HUD = preload("res://ui/hud.gd")
const Keys = preload("res://controls.gd")
const Dispatcher = preload("res://dispatcher.gd")
const Station = preload("res://world/station.gd")
const SIZES := [Vector2i(1024,768),Vector2i(1280,720),Vector2i(1280,800),Vector2i(3440,1440)]
var hud:=HUD.new()
var operator_seat:=Dispatcher.new()
var checks:=0
var errors:=0

func _init() -> void:
	run.call_deferred()

func check(ok:bool,what:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		if errors<10: printerr("FAIL ",root.size," ",what)

func widest_caption() -> Dictionary:
	var widest:Dictionary={}
	var length:=0.
	for filename in ["res://sim/lines.json","res://campaign/lines.json"]:
		if filename.begins_with("res://campaign") and not FileAccess.file_exists(filename): continue
		var scenes:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(filename))
		for scene in scenes.values():
			for line in scene:
				var width:=HUD.BOLD.get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,34).x
				if width>length:
					widest=line
					length=width
	return widest

func visible_line(label:Label) -> bool:
	var width:=label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,
		label.get_theme_font_size("font_size")).x
	return label.is_visible_in_tree() and width<=label.size.x and root.get_visible_rect().encloses(label.get_global_rect())

func clear_clock() -> bool:
	# Include the raised bezel and leave space for the text shadow.
	var avoid:=hud.bell.get_global_rect().grow(10.)
	var camera:=operator_seat.camera
	for i in 96:
		var angle:=TAU*i/96.
		var rim:=Station.CLOCK_CENTER+Vector3(.2*cos(angle),.2*sin(angle),0.)
		if avoid.has_point(camera.unproject_position(rim)): return false
	return not avoid.has_point(camera.unproject_position(Station.CLOCK_CENTER))

func run() -> void:
	root.add_child(operator_seat)
	operator_seat.set_physics_process(false)
	operator_seat.take_seat(true)
	root.add_child(hud)
	var keys:Dictionary=Keys.STANDARD.duplicate()
	Keys.assign(keys,"use",KEY_INSERT)
	Keys.assign(keys,"log",KEY_SHIFT)
	Keys.assign(keys,"skip",KEY_RIGHT)
	Keys.assign(keys,"forward",KEY_PAGEUP)
	Keys.assign(keys,"left",KEY_LEFT)
	Keys.assign(keys,"backward",KEY_PAGEDOWN)
	Keys.assign(keys,"right",KEY_HOME)
	hud.controls(Keys.names(keys),true,true)
	var longest:=widest_caption()
	for size in SIZES:
		root.size=size
		await process_frame
		for pad in [true,false]:
			hud.use_pad=pad
			hud.caption(longest.speaker,longest.text,34)
			for target in ["red","atlas"]:
				hud.message("[ Open line ]")
				hud.frame(.1,target,"red","waiting","",false,true,true)
				await process_frame
				await process_frame
				check(visible_line(hud.bell) and "CALL WAITING" in hud.bell.text,"waiting after the open line")
				check(not hud.alert.visible and not hud.objective.visible,"no conflicting notice")
				var caption:=hud.caption_bg.get_global_rect()
				check(root.get_visible_rect().encloses(caption) and not hud.bell.get_global_rect().intersects(caption),
					"full 34 px caption clear of the bell")
				check(visible_line(hud.hook) and not hud.hook.get_global_rect().intersects(caption),"hang-up keys")
			hud.caption("","",34)
			hud.help_timer=10.
			hud.frame(.1,"","","beige","Answer the beige line or check the call log.",true,true)
			check(visible_line(hud.hint) and not hud.bell.get_global_rect().intersects(hud.hint.get_global_rect()),
				"long movement keys and first shift hint")
			hud.frame(.1,"","","red","Optional • Bea is waiting to hear from Sol. Ira has the shed phone.",true,true)
			check(hud.objective.visible and not hud.bell.get_global_rect().intersects(hud.objective.get_global_rect()),
				"full optional instruction beside incoming notice")
		for lens in range(50,89):
			operator_seat.field=lens
			operator_seat.camera.fov=operator_seat.resting_fov()
			check(clear_clock(),"clock free at "+str(lens))
		for phone in ["beige","red"]:
			hud.frame(.1,"","",phone,"Answer the "+phone+" telephone.",true,true)
			check(visible_line(hud.bell) and hud.objective.visible and
				not hud.bell.get_global_rect().intersects(hud.solid_back.get_global_rect()),"high contrast objective")
			hud.frame(.1,"","",phone,"",true,false)
			check(is_equal_approx(hud.bell.get_rect().end.x,1237.),"document margin")
	print("Call alerts at the chair • ",checks," checks • ",errors," failures")
	hud.queue_free()
	operator_seat.queue_free()
	await process_frame
	quit(int(errors>0))
