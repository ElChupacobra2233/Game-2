extends SceneTree
## Offline camera edit in the real scene. The game generates props, dialogue state, clocks and weather.
## See tools/trailer/README.md. At 24 fps, events below align to tools/audio/trailer.py.
const FPS := 24
const LEAD := 6	# Frames drawn ahead of each still of a proof.
const PROOF := [1.,3.8,5.,8.9,10.1,11.54,11.8,12.6,14.5,16.9,18.6,19.65,20.3,21.42,23.5,25.1,26.65,28.99,31.34,32.6,34.32,35.6,37.34,38.5,40.18,41.4,42.45,44.5,46.12,47.4,49.18,50.5,51.7,52.12,52.8,53.6,56.3,58.73]
var game
var cam:Camera3D
var options := OS.get_cmdline_user_args()
var proof := "--proof" in options
var dest := ProjectSettings.globalize_path("res://../build/trailer/").path_join("proof" if proof else "raw")
var slate
var title
var logo
var county
var sub
var prior := -1.0
var view := -1
var yard: RID	# The blurred yard behind the glass, if it is to be drawn cheaply.

func _init() -> void:
	call_deferred("shoot")

func cross(t:float,value:float) -> bool:
	return prior<value and t>=value

func move(t:float,a:float,b:float,p1:Vector3,p2:Vector3,c1:Vector3,c2:Vector3,angle:float,end_angle:float) -> void:
	var f := clampf((t-a)/(b-a),0,1)
	var v := lerpf(f,smoothstep(0,1,f),0.35)
	cam.global_position = p1.lerp(p2,v)
	cam.look_at(c1.lerp(c2,v))
	cam.fov = lerpf(angle,end_angle,v)

func dissolve(t:float,start:float,end:float,fade:float=.38) -> float:
	return smoothstep(0,1,minf((t-start)/fade,(end-t)/fade))

func setup() -> void:
	DirAccess.make_dir_recursive_absolute(dest)
	game = preload("res://main.tscn").instantiate()
	game.record.directory="user://camera-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.player.cinematic = true
	game.player.walking = false
	game.set_process(false)
	game.console.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	game.hud.visible = false
	game.sound.levels(0,0,0)
	game.storm._next = 1000.
	cam = game.player.camera
	slate = preload("res://ui/skin.gd").new()
	game.menu.get_parent().add_child(slate)
	county = slate.label(slate,"B E L L W E T H E R     /     W A S H I N G T O N\n15  NOV  1997      23:47",Rect2(86,558,750,89),17,slate.CREAM,slate.MONO)
	slate.shadow(county)
	title = Control.new()
	slate.add_child(title)
	slate.fill(title,Rect2(-2000,-2000,5200,4600),Color("070c10ed"))
	logo = slate.picture(title,preload("res://ui/title.png"),Rect2(346,157,588,325))
	logo.pivot_offset = logo.size/2
	sub = slate.label(title,"T H E   W R O N G   T I M E     /     P L A Y A B L E   P R E V I E W",Rect2(90,510,1100,50),22,slate.CREAM,slate.MONO,HORIZONTAL_ALIGNMENT_CENTER)
	slate.visible = true
	root.gui_disable_input = true	# No pointer rests on a row of the terminal.
	# The yard is out of focus from the desk, so a slow machine may draw it smaller.
	for option in options:
		if option.begins_with("--yard="):
			for view: SubViewport in root.find_children("Yard","SubViewport",true,false):
				view.scaling_3d_scale = option.trim_prefix("--yard=").to_float()
				yard = view.get_viewport_rid()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func stamp(t:float) -> void:
	var shift = game.shift
	if prior>=0:
		shift.tick(t-prior)
	if cross(t,0.0):
		shift.act("tape")
	if cross(t,2.91): game.storm.strike()
	if cross(t,9.49):
		game.dialogue.clear()
		shift.tick(960.0-shift.time)
	if cross(t,11.48):
		game.use("red")
	if cross(t,19.5): game._close()
	# One receiver goes down and the other comes up before the cut to the keys.
	if cross(t,19.75):
		game.use("beige")
		game.player.camera.make_current()
	if cross(t,20.1): game.desk._dialer._camera.make_current()
	for j in 4:
		if cross(t,20.18+j*.377): press("2174"[j])
	if cross(t,21.69): game.desk._dialer._strike(11)
	if cross(t,21.96): game._digit("CALL")
	if cross(t,22.65): game._panel_command("act|bus_hazard")
	if cross(t,23.55): game._panel_command("act|crossing:Cider")
	if cross(t,24.0):
		for b in game.console.actions:
			if b.get_meta("command")=="act|bus_warn": b.grab_focus()
	if cross(t,25.62):
		game._panel_command("act|bus_warn")
		game._close()
		game.use("crt")
	if cross(t,26.9):
		game._panel_command("act|replay:bus")
		for b in game.console.actions:
			if b.get_meta("command")=="act|replay:bus": b.grab_focus()
	if cross(t,28.68): game._close()
	if cross(t,31.8):
		shift.tick(1320.0-shift.time)
		shift.act("red")
		shift.act("hangup")
		game._pin(Vector2(.608,.249))
	if cross(t,35.1):
		game.items.frequency="154.3"
		shift.act("fire_run")
	if cross(t,37.58):
		shift.tick(1890.0-shift.time)
		shift.act("red")
		shift.act("hangup")
		shift.act("photo")
		shift.act("approach:orchard")
		shift.act("relay_police")
		game._feed(2)
		game.feed.roll=.18
	if cross(t,40.55):
		game._return_terminal()
		game._close()
		game.player.cinematic=true
		game.player.torch.visible=true
	if cross(t,43.0):
		game.player.torch.visible=false
		shift.tick(2460.0-shift.time)
		game.use("red")
	if cross(t,46.26):
		game._close()
		shift.act("heard:self_0")
	# In the silence after the knocks, one flash without thunder behind the door.
	if cross(t,51.95):
		assert(shift.horror==5)
		game.storm.sheet()
	if cross(t,53.07): game.storm.strike()
	if t>=37.58 and t<40.55:
		game.feed.update_frame(maxf(.04166,t-prior),shift,game._camera_echo())
	# Closing anything hands the camera back to the player.
	game.player.cinematic = true
	game._sync()
	game.hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var focus_id := ""
	if game.console.active=="crt":
		game.console.current_time.text=game.clock_text()
		game.console.screen_text.text=game.shift.screen	# The same second as the clock beside it.
		focus_id = "act|replay:bus"
	elif game.console.active=="dial" and game.console.digits!="":
		focus_id = "digit|"+(game.console.digits.right(1) if t<21.69 else "CALL")
	elif game.console.active=="call":
		focus_id = "act|bus_clue" if t<22.65 or t>=23.55 and t<24. else "act|crossing:Cider" if t<23.55 else "act|bus_warn"
	if focus_id!="":
		for b in game.console.actions:
			if b.get_meta("command")==focus_id: b.grab_focus()

## Through the telephone itself, so that a finger goes to the key.
func press(digit:String) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = (KEY_0+int(digit)) as Key
	event.physical_keycode = event.keycode
	event.unicode = event.keycode
	game.desk.dial_handle(event)

func direct(t:float) -> void:
	stamp(t)
	county.modulate.a = dissolve(t,.35,4.43,.62)
	title.visible = t>=53.07
	logo.scale = Vector2.ONE*lerpf(.96,1.02,smoothstep(53.,60.,t))
	# Nobody can count the pixels of the room behind the dark card.
	root.scaling_3d_scale = .5 if t>=53.7 else 1.
	# Smooth edges out there cost half of a frame and are lost in the blur. The game
	# copies the window's setting to that view, so this goes past it.
	if yard.is_valid(): RenderingServer.viewport_set_msaa_3d(yard,RenderingServer.VIEWPORT_MSAA_DISABLED)
	sub.modulate.a = dissolve(t,54.2,59.65,.72)
	title.modulate.a = dissolve(t,53.04,59.91,.45)
	var fade := maxf(1-smoothstep(.0,.75,t),smoothstep(58.8,59.8,t))
	if t>52.82 and t<53.52: fade = 1.-smoothstep(53.1,53.52,t)
	game.vignette.set_shader_parameter("fade",fade)
	if t < 4.51:
		move(t,0,4.51,Vector3(-1.61,1.71,-.82),Vector3(-1.29,1.64,-1.23),Vector3(-4.2,.93,-11),Vector3(-1.44,.73,-12),51,45)
	elif t < 9.49:
		move(t,4.51,9.49,Vector3(-.99,1.3,.85),Vector3(-.51,1.34,.86),Vector3(-.51,.91,-.16),Vector3(-.19,.956,-.195),41,43)
	elif t < 12.25:
		# From the operator's side, and held until the receiver has been taken.
		move(t,9.49,12.25,Vector3(.30,1.27,1.0),Vector3(.33,1.22,.92),Vector3(.33,.86,.18),Vector3(.33,.88,.16),42,40)
	elif t < 13.59:
		move(t,12.25,13.59,Vector3(.963,1.578,-.261),Vector3(1.076,1.592,-.355),game.station.CLOCK_CENTER+Vector3(.27,-.09,0.),game.station.CLOCK_CENTER+Vector3(.23,-.08,0.),27,25)
	elif t < 17.8:
		move(t,13.59,17.8,Vector3(.24,1.52,1.42),Vector3(-.055,1.41,1.17),Vector3(.08,1.04,-.25),Vector3(0.,.991,-.22),61,54)
	elif t < 20.10:
		move(t,17.8,20.1,Vector3(.12,1.38,1.0),Vector3(.18,1.29,.90),Vector3(.14,.92,.10),Vector3(.48,.90,.12),50,45)
	elif t < 25.62:
		move(t,20.1,25.62,Vector3(-.67,1.29,.96),Vector3(-.544,1.22,.96),Vector3(-.60,1.0,.0),Vector3(-.60,1.02,-.05),46,44)
	elif t < 28.68:
		pass	# The game holds the lens in front of its own tube.
	elif t < 31.8:
		move(t,28.68,31.8,Vector3(.50,1.23,.75),Vector3(.72,1.16,.81),Vector3(.20,.99,-.129),Vector3(.255,.958,-.053),47,43)
	elif t < 35.10:
		move(t,31.8,35.1,Vector3(1.9,1.68,.30),Vector3(2.35,1.80,.20),Vector3(3.61,1.70,.18),Vector3(3.61,1.80,.08),47,42)
	elif t < 37.58:
		move(t,35.1,37.58,Vector3(.24,1.12,.60),Vector3(.13,1.09,.50),Vector3(.02,.89,-.25),Vector3(-.02,.88,-.25),40,37)
	elif t < 40.55:
		pass
	elif t < 43.:
		move(t,40.55,43.,Vector3(.20,1.20,2.55),Vector3(.06,.92,3.55),Vector3(0,.12,5.5),Vector3(.02,.16,6.4),50,47)
	elif t < 46.26:
		move(t,43.,46.26,Vector3(.41,1.29,.869),Vector3(.35,1.18,.82),Vector3(.314,.921,.04),Vector3(.325,.94,-.12),43,39)
	elif t < 49.298:
		move(t,46.26,49.298,Vector3(0,1.51,1.31),Vector3(.045,1.48,2.12),Vector3(-.1,1.39,7.94),Vector3(0,1.40,7.94),60,52)
	elif t < 53.07:
		move(t,49.298,53.07,Vector3(.045,1.20,3.62),Vector3(.022,1.24,4.75),Vector3(.022,.98,7.62),Vector3(.022,1.22,7.62),50,45)
	else:
		move(t,53.07,60.,Vector3(1.06,1.58,.68),Vector3(.71,1.55,.9),Vector3(.26,1.5,-1.87),Vector3(0,1.56,-1.83),43,44)
	prior=t

func shoot() -> void:
	setup()
	# A proof runs through the same minute and draws only what it keeps, after
	# a few frames for the tubes, the panes and the shadows.
	var wanted := PROOF
	# A film can be drawn in parts that meet at a cut. Each plays from the start.
	var first := 0
	var last := FPS*60
	for option in options:
		if option.begins_with("--from="): first = roundi(option.trim_prefix("--from=").to_float()*FPS)
		if option.begins_with("--to="): last = roundi(option.trim_prefix("--to=").to_float()*FPS)
		if option.begins_with("--at="): wanted = Array(option.trim_prefix("--at=").split_floats(","))
	var marks := wanted.map(func(at): return roundi(at*FPS))
	for index in last:
		var t := index/float(FPS)
		var kept: bool = index in marks if proof else index>=first
		RenderingServer.render_loop_enabled = marks.any(func(at): return at>=index and at-index<LEAD) if proof else index>first-LEAD
		direct(t)
		if kept:
			await RenderingServer.frame_post_draw
			var filename := dest.path_join("%05d.png" % index)
			var code:=root.get_texture().get_image().save_png(filename)
			if code!=OK:
				push_error("Unable to write "+filename)
				quit(1)
				return
			if index%24==0 or proof: print("FRAME ",index,"  ",t,"s")
		await process_frame
	game.sound.shutdown()
	await create_timer(.3).timeout
	quit()
