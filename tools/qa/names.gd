extends SceneTree
## Tonight's names in the real host, one frame after the other by hand: who
## sees them being written, a line that goes on as long as a button is held,
## the number that rings once and what is left of all that without the sound.
## The rules themselves are in game/tests/shift_names.gd.
## Names of scenes as arguments run only those.
const Tally := preload("res://sim/tally.gd")
const Entry := preload("res://duty/entry.gd")
const NameRow := preload("res://ui/name_row.gd")
const DT := 1./60.
const NOTES := "Ora  6211\nthree rooms, not six\n\n  Cal?  2174 \t+ 9\nü – „nobody“ …\n"
const KEEP := "Hold  /  Cross out"
const ROOMS := ["tape","radio:155.7","checkin","map","directory","dial:6211","heard:motel_1","hangup","file_count","file"]
var game
var checks := 0
var failures := 0
var clock := 0.
var nights := {}
var bells := []
var ticks := []

func _init() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label+"   "+game.shift._clock(game.shift.time,true))

func frame() -> void:
	var before:int = game.sound._ring_count
	var tick:float = game.sound._dead_at
	game.player._physics_process(DT)
	game._process(DT)
	if game.documents.visible: game.documents._process(DT)
	for row in rows(): row._process(DT)
	game.papers.names._process(DT)
	for part in [game.storm,game.station,game.desk,game.sound]: part._process(DT)
	clock += DT
	if game.sound._ring_count!=before and game.sound._ring_count>0 and game.sound._ring=="beige": bells.append(clock)
	if game.sound._dead_at>tick+.5 and game.sound._dead: ticks.append(clock)

func step(seconds:float) -> void:
	for i in roundi(seconds/DT): frame()

func until(done:Callable,limit:float) -> bool:
	for i in roundi(limit/DT):
		if done.call(): return true
		frame()
	return done.call()

func rows() -> Array:
	if game.documents.active!="notes": return []
	return game.documents.journal_rows.get_children().filter(func(row): return row is NameRow)

func row(id:String) -> NameRow:
	for line in rows():
		if line.row.id==id: return line
	return null

func key(code:int,down:bool,echo:=false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.echo = echo
	root.push_input(event,true)

func pad(button:int,down:bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	root.push_input(event,true)

func mouse(at:Vector2,down:bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	event.global_position = at
	root.push_input(event,true)

func middle(line:Control) -> Vector2:
	return line.get_global_transform_with_canvas()*(line.size*.5)

func settle() -> void:
	game.dialogue.clear()
	for timer in ["intro_timer","help_timer","alert_timer","task_timer"]: game.hud.set(timer,0.)
	game.director.memory.hold = 0.
	game.silence = 0.
	game.curtain = 0.

func seat() -> void:
	game.player.get_up()
	game.player.position = Vector3(0,.005,1.5)
	game.player.velocity = Vector3.ZERO
	game.player.take_seat(true)
	look(0.,0.)

func look(yaw:float,pitch:float) -> void:
	game.player.rotation.y = yaw
	game.player.pitch = pitch
	game.player.head.rotation.x = pitch
	game.player._set_eye()

func keep(id:String) -> void:
	check(game._save("manual"),"Keep "+id)
	nights[id] = game.record.read(game._slot("manual"))

func open(id:String,at:=0.) -> void:
	game.begin(nights[id].duplicate(true))
	game.director.entry.data.stage = "expired"
	if at>game.shift.time: game.shift.tick(at-game.shift.time)
	game.items.receiver = ""
	seat()
	settle()
	frame()
	settle()
	bells.clear()
	ticks.clear()

func play(night:Array) -> void:
	for item in night:
		if item is String: game.shift.act(item)
		else: game.shift.tick(item-game.shift.time)

## The bus has gone down with Cal and nine children, Amos is out of the motel.
func evening() -> void:
	game.begin()
	seat()
	settle()
	game.items.notes = NOTES
	play(ROOMS+[960.,"red","hangup",1320.,"red","hangup","fire_run",1371.])
	game.dialogue.clear()
	game.shift.act("red")
	game.shift.act("hangup")
	settle()
	game.shift.tick(1494.-game.shift.time)
	keep("before")
	game.shift.tick(1560.-game.shift.time)
	game.shift.pen()
	keep("lost")
	# The exchange has been on the red phone in the meantime. A deputy is with
	# Tess, and nobody on the board needs the desk.
	play([1892.,"red","hangup","approach:orchard","relay_police",2020.])
	keep("late")
	print("   ",game.shift.names())

func leaf() -> Array:
	return game.papers.names._rows

func unseen_hand() -> void:
	var names = game.papers.names
	open("before")
	check(names.leaf!=null and not names.visible and names.leaf.get_node("Slip/Shape").disabled,"The leaf is ready before there is a name, and nobody can see it or point at it")
	check(not names.unseen(game.player.camera),"The place is in view from the chair")
	step(9.)
	check(game.shift.time>1500. and game.shift.unwritten,"The stamp has fallen")
	check(leaf().is_empty() and game.shift.names().is_empty(),"Nobody writes while she looks")
	step(20.)
	check(leaf().is_empty(),"However long she looks")
	look(PI,0.)
	frame()
	check(leaf().size()==1 and names.visible,"Written as soon as her back is turned")
	look(0.,0.)
	frame()
	check(leaf().size()==1 and leaf()[0].who=="Cal Mercer + 9" and leaf()[0].fate=="lost" and Entry.clock(leaf()[0].at)=="00:12","There it is: %s" % [leaf()])
	# With her back to the desk it is there at once.
	open("before")
	look(PI,0.)
	step(5.8)
	check(leaf().is_empty(),"Not before the stamp")
	step(.4)
	check(leaf().size()==1,"At the stamp")
	# The log writes it as well, but not under her eyes.
	open("before")
	game.use("notes",false)
	step(8.)
	check(game.shift.unwritten and row("bus")==null and leaf().is_empty(),"Not on an open page")
	game._close()
	frame()
	check(leaf().size()==1 and not game.shift.unwritten,"On the desk once the page is down")
	game.use("notes",false)
	frame()
	check(row("bus")!=null,"And in the log the next time")
	game._close()
	# The phone book in front of her hides it just as well.
	open("before")
	game.use("directory",false)
	step(5.8)
	check(game.documents.active=="directory" and leaf().is_empty(),"Not before the stamp, behind a page")
	step(.6)
	check(leaf().size()==1,"Behind another page")
	game._close()
	# So does the dark while she lets the night run at the terminal.
	game.begin()
	seat()
	play(ROOMS+[960.,"red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup",1320.,"red","hangup","radio:154.3","fire_run",1494.])
	settle()
	frame()
	check(game.shift.options("crt").has("advance") and leaf().is_empty(),"There is time to wait")
	game._watch("advance")
	check(game.shift.time>=1500. and leaf().is_empty(),"The stamp fell in the meantime")
	frame()
	check(leaf().size()>0 and leaf()[0].fate=="saved" and game.curtain>.95,"The page is written before there is light: %s" % [leaf()])
	game._title()
	step(.2)
	check(leaf().is_empty() and not names.visible,"Nobody finds the names of another night at the title")

## It comes out between the form and the first carbon, and touches neither.
## The highest point of a mesh every few millimetres over the leaf.
func tops(mesh:MeshInstance3D,surface:int) -> Dictionary:
	var names = game.papers.names
	var parts:Array = mesh.mesh.surface_get_arrays(surface)
	var at:PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
	var corners:PackedInt32Array = parts[Mesh.ARRAY_INDEX]
	var top := {}
	for t in range(0,corners.size(),3):
		var part := []
		for k in 3: part.append(names.global_transform.affine_inverse()*(mesh.global_transform*at[corners[t+k]]))
		var flat := part.map(func(p): return Vector2(p.x,p.z))
		var turn:float = (flat[1]-flat[0]).cross(flat[2]-flat[0])
		if absf(turn)<1e-12: continue
		var box := Rect2(flat[0],Vector2.ZERO).expand(flat[1]).expand(flat[2])
		for x in range(maxi(1,ceili(box.position.x/.005)),mini(20,floori(box.end.x/.005))+1):
			for z in range(maxi(1,ceili(box.position.y/.003)),mini(62,floori(box.end.y/.003))+1):
				var p := Vector2(x*.005,z*.003)
				var u:float = (p-flat[0]).cross(flat[2]-flat[0])/turn
				var v:float = (flat[1]-flat[0]).cross(p-flat[0])/turn
				if u<0. or v<0. or u+v>1.: continue
				var place := Vector2i(x,z)
				top[place] = maxf(top.get(place,-1.),part[0].y+u*(part[1].y-part[0].y)+v*(part[2].y-part[0].y))
	return top

## How far something is above the leaf where it comes closest.
func above(top:Dictionary) -> float:
	var least := INF
	for place in top: least = minf(least,top[place]-game.papers.names.height(place.x*.005,place.y*.003))
	return least

func between_two_sheets() -> void:
	var names = game.papers.names
	open("lost")
	var over := INF
	var under := {}
	for mesh in game.papers.clipboard.model.find_children("Fibreboard","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(i).resource_name=="Duty": over = minf(over,above(tops(mesh,i)))
			else: under = tops(mesh,i)
	check(over>.00005 and over<.001,"Under the form everywhere, %.2f mm" % (1000.*over))
	var stands := INF
	for place in under: stands = minf(stands,names.height(place.x*.005,place.y*.003)-under[place])
	check(stands>.00005 and stands<.001,"Over the carbon and the edge of the board, %.2f mm" % (1000.*stands))
	var map := above(tops(game.papers.survey.sheet,0))
	check(map>.0003,"The county map lies on its corner, %.2f mm" % (1000.*map))
	# One layer of shadow, or it would be black under the corner that stands up.
	var shade:PackedVector3Array = names.leaf.get_node("Shade").mesh.get_faces()
	var flat := Array(shade).map(func(p): return Vector2(p.x,p.z))
	for x in 10:
		for z in 16:
			var p := Vector2(.0031+.0106*x,.0295+.0106*z)
			var layers := range(0,flat.size(),3).filter(func(i): return Geometry2D.point_is_inside_triangle(p,flat[i],flat[i+1],flat[i+2]))
			check(layers.size()==1,"One layer of shadow at %s, not %d" % [p,layers.size()])

func a_line() -> void:
	open("lost")
	var typed:String = game.items.notes
	check(typed==NOTES,"The page has her own notes")
	check(leaf().size()==1,"One name")
	# Tab opens the log as always. The arrows reach the name.
	key(KEY_TAB,true)
	key(KEY_TAB,false)
	step(.1)
	var line := row("bus")
	check(line!=null and line.open() and line.focus_mode==Control.FOCUS_ALL,"The open name can be focused")
	check(game.documents.first.has_focus() and KEEP not in game.documents.journal_help.text,"Nobody points at it")
	game.documents.journal_toggle.grab_focus()
	key(KEY_DOWN,true)
	key(KEY_DOWN,false)
	frame()
	check(line.has_focus(),"Down from the top of the log")
	check(game.documents.journal_help.text.begins_with(KEEP+"     •"),"All the explanation there is: "+game.documents.journal_help.text)
	# Held for half a second, then let go.
	key(KEY_ENTER,true)
	var from := clock
	var shares := []
	for i in 30:
		if i%6==3: key(KEY_ENTER,true,true)
		frame()
		shares.append(line.row.share)
	check(is_instance_valid(game.sound._drag) and game.sound._drag.playing and game.sound._drag.volume_linear>.12,"The pencil scratches")
	key(KEY_ENTER,false)
	var half:float = line.row.share
	print("   half a second of the button draws %.2f of the line" % half)
	check(half>.2 and half<.6,"Part of a line, %.2f" % half)
	for i in range(1,shares.size()): check(shares[i]>shares[i-1],"Every frame of the hand adds to it")
	check(shares[29]-shares[15]>1.3*(shares[14]-shares[0]),"The hand gathers way: %.3f, then %.3f" % [shares[14]-shares[0],shares[29]-shares[15]])
	step(.12)
	check(not is_instance_valid(game.sound._drag),"The scratch stops with the hand")
	step(1.5)
	check(line.row.share==half and game.shift.state.struck.bus==half,"It stays where it was left")
	check(KEEP in game.documents.journal_help.text,"It is still open")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	step(.3)
	check(game.modal=="" and leaf()[0].share==half,"The same half line on the desk")
	# Saved and loaded in between.
	check(game._save("manual"),"Save")
	step(1.)
	game._load_slot("manual")
	settle()
	step(.2)
	check(game.shift.state.struck=={"bus":half} and leaf()[0].share==half,"It is the same line after a load")
	game.use("notes",false)
	frame()
	line = row("bus")
	check(line.row.share==half,"In the log, too")
	line.grab_focus()
	key(KEY_KP_ENTER,true)
	from = clock
	check(until(func(): return line.row.share>=1.,3.),"The rest of it")
	print("   and %.2f s more finish it" % (clock-from))
	check(clock-from<1.,"In less than a second")
	check(not line.held and game.shift.state.struck.bus==1. and game.shift.state.seen.has("struck:bus"),"Done")
	check(KEEP not in game.documents.journal_help.text,"And the key line is as it was")
	key(KEY_KP_ENTER,false)
	step(.2)
	check(not is_instance_valid(game.sound._drag),"Nothing scratches")
	for code in [KEY_ENTER,KEY_E]:
		key(code,true)
		step(.3)
		key(code,false)
	check(line.row.share==1. and not line.open(),"A finished line stays")
	key(KEY_UP,true)
	key(KEY_UP,false)
	frame()
	check(not line.has_focus() and line.focus_mode==Control.FOCUS_NONE,"Nobody comes back to it")
	game._close()
	step(.2)
	check(leaf()[0].share==1.,"The whole line on the desk")
	check(game.items.notes==typed and game.papers.clipboard.leaf._input==typed,"Her own notes, byte for byte")
	check(game.record.read(game._slot("manual")).items.notes.to_utf8_buffer()==NOTES.to_utf8_buffer(),"And in the save")

func in_one_go() -> void:
	# One after the other: E, the mouse, a controller, and pressed once.
	for hand in ["use","mouse","pad","click"]:
		open("lost")
		game.prefs.hold = hand!="click"
		game._apply()
		if hand in ["use","click"]:
			# The leaf on the desk has been pointed at with the same key.
			game.player.target = "names"
			game.player.set_physics_process(false)
			game.use("names")
			game.opened_by = KEY_E
			for i in 20:
				key(KEY_E,true,true)
				frame()
			check(row("bus").has_focus(),"Whoever points at the names comes for one of them, "+hand)
			check(row("bus").row.share==0.,"The key that opened the page draws nothing, "+hand)
			key(KEY_E,false)
		else: game.use("notes",false)
		game.player.set_physics_process(true)
		frame()
		var line := row("bus")
		check(game.documents._journal_hint().begins_with(("Press  /" if hand=="click" else "Hold  /")+"  Cross out")==line.has_focus(),"The key line, "+hand)
		var from := clock
		var at := middle(line)
		match hand:
			"use": key(KEY_E,true)
			"mouse": mouse(at,true)
			"pad":
				# From the top of the log down to the name, without a pointer.
				game.documents.journal_toggle.grab_focus()
				pad(JOY_BUTTON_DPAD_DOWN,true)
				pad(JOY_BUTTON_DPAD_DOWN,false)
				frame()
				check(line.has_focus() and game.documents.journal_help.text.begins_with(KEEP),"The controller finds it")
				pad(JOY_BUTTON_A,true)
			"click":
				key(KEY_E,true)
				key(KEY_E,false)
		if hand=="click":
			step(.4)
			key(KEY_E,true)
			key(KEY_E,false)
			var part:float = line.row.share
			step(.5)
			check(part>.1 and part<.6 and line.row.share==part,"Pressed again it stops, %.2f" % part)
			from += .5
			key(KEY_E,true)
			key(KEY_E,false)
		check(until(func(): return line.row.share>=1.,3.),"All the way, "+hand)
		print("   %s: %.2f s" % [hand,clock-from])
		check(clock-from>.7 and clock-from<1.35,"In about a second, "+hand)
		match hand:
			"use": key(KEY_E,false)
			"mouse": mouse(at,false)
			"pad": pad(JOY_BUTTON_A,false)
		frame()
		check(game.modal=="notes","The page stays open, "+hand)
		game._close()
	game.prefs.hold = true
	game._apply()
	# Whatever takes the page away takes the pencil off it.
	open("lost")
	game.use("names")
	key(KEY_ENTER,true)
	step(.3)
	var share:float = game.shift.state.struck.bus
	key(KEY_ESCAPE,true)
	step(.5)
	check(game.modal=="" and share>.05 and game.shift.state.struck.bus<=share+.05,"Closed in the middle of it")
	check(not is_instance_valid(game.sound._drag),"And quiet")
	key(KEY_ESCAPE,false)
	key(KEY_ENTER,false)

## The log gains a row, or larger type, while the eyes are somewhere else.
func a_new_row() -> void:
	open("lost")
	game.use("notes",true)
	frame()
	check(game.documents.editor.has_focus(),"She writes")
	row("bus")._near(true)
	check(row("bus").hovered and game.documents.editor.has_focus(),"With the pointer on a name")
	for change in ["a row","larger type"]:
		if change=="a row": game.shift._log("Something new")
		else: game.documents.journal_zoom(2)
		frame()
		check(game.documents.editor.has_focus(),"And goes on writing after "+change)
	key(KEY_E,true)
	step(.3)
	key(KEY_E,false)
	check(row("bus").row.share==0.,"Her letters draw no line")
	game._close()
	# A name that is crossed out takes no focus any more. The keys go on from
	# the top of the log.
	for change in ["a row","larger type"]:
		open("lost")
		game.use("notes",false)
		var line := row("bus")
		line.grab_focus()
		pad(JOY_BUTTON_A,true)
		check(until(func(): return line.row.share>=1.,3.),"Crossed out")
		pad(JOY_BUTTON_A,false)
		if change=="a row": game.shift._log("Something new")
		else: pad(JOY_BUTTON_RIGHT_SHOULDER,true)
		frame()
		check(row("bus")!=line and row("bus").row.share==1.,"The line stays after "+change)
		check(root.gui_get_focus_owner()==game.documents.journal_toggle,"The log keeps the focus after "+change)
		pad(JOY_BUTTON_RIGHT_SHOULDER,false)
		pad(JOY_BUTTON_DPAD_DOWN,true)
		pad(JOY_BUTTON_DPAD_DOWN,false)
		check(root.gui_get_focus_owner() not in [null,game.documents.journal_toggle],"And the arrows go on after "+change)
		game._close()

func one_ring() -> void:
	open("late",2034.)
	look(-.35,-.12)
	step(.5)
	check(game.shift.ringing=="" and game.hud.bell.text=="","Nothing yet")
	check(until(func(): return game.shift.ringing=="beige",8.),"It rings")
	check(absf(game.shift.time-2040.)<=2.*DT,"Nine minutes after the stamp, to the second: %.2f" % game.shift.time)
	frame()
	check(game.hud.bell.visible and game.hud.bell.text=="[ BEIGE PHONE • ONE RING ]\n2174","Without sound the screen says it once: "+game.hud.bell.text)
	check(game.hud.bell.get_line_count()==2,"On two lines")
	check(game.desk._dialer._digits=="2174","And the set shows whose number it is")
	check(not "phone" in game._goal().to_lower(),"Nobody asks her to answer")
	var lamp := 0
	for i in roundi(9./DT):
		frame()
		if game.desk._phones.beige.led.emission_energy_multiplier>0.: lamp += 1
	check(bells.size()==1,"One ring, not %d" % bells.size())
	check(lamp*DT>1.9 and lamp*DT<2.2,"The lamp only with the bell, %.2f s" % (lamp*DT))
	check(game.shift.ringing=="" and game.hud.bell.text=="" and game.desk._dialer._connected=="","Over")
	check(game.shift.history.back()=="00:21:00   2174   /   No message.","The row it leaves: "+game.shift.history.back())
	step(20.)
	check(game.shift.ringing=="" and bells.size()==1,"Once")
	# With a page in front of her there is a strip of one line above the print.
	for page in ["names","directory"]:
		open("late",2036.)
		game.use(page)
		check(until(func(): return game.shift.ringing=="beige",8.),"It rings over the "+page)
		frame()
		var bell:Label = game.hud.bell
		check(bell.visible and bell.text=="[ BEIGE • ONE RING • 2174 ]" and bell.get_line_count()==1,"On the page as well: "+bell.text)
		check(bell.size.x<=304.,"In its place, %.0f wide" % bell.size.x)
		game._close()
	# Picked up in time.
	for captions in [true,false]:
		open("late",2038.)
		game.prefs.subtitles = captions
		game._apply()
		until(func(): return game.shift.ringing=="beige",8.)
		step(6.5)
		game.use("beige")
		step(.4)
		check(game.items.number=="2174" and game.modal=="call" and game.shift.state.ticking=="bus","Her hand is quick enough")
		check(game.dialogue.current.get("id","")=="line_dead_0" and game.hud.caption_bg.visible and "Dead air" in game.hud.speech.text,"What there is to hear is written, captions %s" % captions)
		check(game.shift.options("call").is_empty() and game.hud.bell.text=="","Nobody to ask")
		step(30.)
		check(game.items.receiver=="beige" and game.modal=="call" and game.shift.state.contact=="2174","Nobody hangs up")
		check(ticks.size()>=24 and ticks.size()<=28,"It goes on ticking, %d times" % ticks.size())
		for i in range(1,ticks.size()): check(absf(ticks[i]-ticks[i-1]-1.08)<=2.*DT,"At its own pace")
		game._close()
		var many := ticks.size()
		step(5.)
		check(ticks.size()==many and game.shift.state.ticking=="" and "No message" not in str(game.shift.history),"Down, and that was all")
	game.prefs.subtitles = true
	game._apply()
	# A line that is finished in the last second.
	open("late",2032.)
	game.use("names")
	until(func(): return game.shift.time>=2038.7,9.)
	key(KEY_ENTER,true)
	step(1.35)
	key(KEY_ENTER,false)
	check(game.shift.state.struck.bus==1. and game.shift.time>2040.,"Crossed out as the ninth minute ends")
	step(12.)
	check(bells.is_empty() and "No message" not in str(game.shift.history),"It does not ring")
	game._close()
	# Loaded in the middle of it.
	open("late",2038.)
	until(func(): return game.shift.ringing=="beige",8.)
	step(3.)
	check(game._save("manual"),"Save during the ring")
	bells.clear()
	game._load_slot("manual")
	settle()
	step(1.)
	check(game.shift.ringing=="beige" and game.hud.bell.text.ends_with("2174") and bells.is_empty(),"The bell is not struck twice")
	step(5.)
	check(game.shift.ringing=="","It ends at the same second")

func large_and_plain() -> void:
	for plain in [false,true]:
		open("lost")
		game.shift.strike("bus",.5)
		game.prefs.contrast = plain
		game._apply()
		game.use("names")
		for size in [18,24,32]:
			while game.documents.journal_size<size: game.documents.journal_zoom(2)
			step(.1)
			var line := row("bus")
			check(line!=null and line.has_focus(),"The focus stays on the name, %d" % size)
			var wide:float = Entry.places(line.row,line.size_of,line.font).z
			check(wide<=430. and line.size_of>=18 and line.size.x<=440.,"It fits the page, %d: %.0f px at %d" % [size,wide,line.size_of])
			check(line.size.y>=line.size_of*1.2,"And its row")
			check((line._wax.material==null)==plain and (line.font==Entry.HAND)!=plain,"Plain type and a plain line, %s" % plain)
		var foot:Label = game.documents.journal_help
		check(foot.get_theme_font("font").get_string_size(foot.text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x<=1240.,"The key line fits")
		game._close()
	game.prefs.contrast = false
	game.documents.journal_size = 18
	game._apply()

## Several open names on one page, and what the messages keep of a ring. Only
## the edition with the longer shift has any of this.
func long_shift() -> void:
	if not ResourceLoader.exists("res://campaign/campaign.gd"): return
	var F = load("res://tests/campaign_fixture.gd")
	var lost := ["spur","release"]
	game.begin({},true)
	seat()
	settle()
	var s = game.shift
	F.opening(s,"none","none")
	var plan := []
	for id in s.book:
		for pause in [0.,45.]: plan.append([float(s.book[id].at)+pause,id,pause==0.])
	plan.sort_custom(func(a,b): return a[0]<b[0])
	for part in plan:
		if part[0]>3920.: break
		F.until(s,part[0])
		if part[2]: F.receive(s)
		elif part[1] not in lost:
			for action in F.BEST[part[1]]: F.command(s,part[1],action)
	F.until(s,3941.)
	s.pen()
	keep("county")
	open("county")
	look(-.35,-.12)
	step(.3)
	var all:Array = game.shift.names()
	check(leaf()==all.slice(-8) and all.size()==6,"The page of the longer shift: %s" % [all.map(func(row): return row.who+" "+row.fate)])
	check(until(func(): return game.shift.ringing=="beige",12.) and absf(game.shift.time-3950.)<=2.*DT,"To the second, %.2f" % game.shift.time)
	frame()
	check(game.hud.bell.text=="[ BEIGE PHONE • ONE RING ]\n6550","Hugo Marr had a number: "+game.hud.bell.text)
	step(9.)
	check(bells.size()==1 and game.shift.ringing=="","And that was it")
	# Four open names. The arrows go through them and nothing else.
	game.use("notes",false)
	frame()
	var open_rows:Array = rows().filter(func(line): return line.open())
	check(open_rows.map(func(line): return line.row.id)==["release","spur","medic","bus"],"The newest stands on top: %s" % [open_rows.map(func(line): return line.row.id)])
	game.documents.journal_toggle.grab_focus()
	for line in open_rows:
		pad(JOY_BUTTON_DPAD_DOWN,true)
		pad(JOY_BUTTON_DPAD_DOWN,false)
		frame()
		check(line.has_focus(),"Down to "+line.row.who)
		if line.row.id=="medic": continue
		pad(JOY_BUTTON_A,true)
		step(.6 if line.row.id=="spur" else 1.4)
		pad(JOY_BUTTON_A,false)
		frame()
	var cut:Dictionary = game.shift.state.struck
	check(cut.keys()==["release","spur","bus"] and cut.release==1. and cut.bus==1. and cut.spur>.2 and cut.spur<.8,"Two lines and a half: %s" % cut)
	game._close()
	step(.2)
	for line in leaf(): check(line.share==cut.get(line.id,0.),"The same on the desk, "+line.who)
	check(game.shift.state.knells.release>game.shift.time,"The next number was due")
	game.shift.tick(4380.-game.shift.time-3.)
	settle()
	bells.clear()
	step(12.)
	check(bells.is_empty() and game.shift.state.knells.release==Tally.NEVER,"And does not ring any more")
	# What the terminal has kept of the first one.
	game.shift.act("mailbox")
	var kept:String = game.shift.options("crt").get("mail:open:spur","")
	check(kept.begins_with("00:52:50  6550  No message."),"In the messages: "+kept)
	game.shift.act("mail:open:spur")
	step(.5)
	check(game.dialogue.current.get("id","")=="line_dead_0" and game.hud.caption_bg.visible,"Nothing is on it")
	ticks.clear()
	step(16.)
	check(ticks.is_empty(),"A message ends. Only a line that is open goes on ticking")

func run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://names"
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	for slot in ["auto","manual","checkpoint","settings","profile"]: game.record.erase(slot)
	root.add_child(game)
	await process_frame
	game.prefs.pace = false
	game._apply()
	game.set_process(false)
	game.player.set_physics_process(false)
	for part in [game.storm,game.station,game.desk,game.sound,game.documents,game.papers.names]: part.set_process(false)
	evening()
	var only := OS.get_cmdline_user_args()
	for scene in ["unseen_hand","between_two_sheets","a_line","in_one_go","a_new_row","one_ring","large_and_plain","long_shift"]:
		if not only.is_empty() and scene not in only: continue
		print(scene)
		call(scene)
	print("NAMES IN THE HOST  %d checks, %d failures" % [checks,failures])
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(mini(failures,1))
