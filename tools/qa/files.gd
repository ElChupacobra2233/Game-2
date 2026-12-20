extends SceneTree
## Verify the desk archive across changed-record fixtures. Tests use public menu
## actions and controlled simulation flags. The full route has its own input pass.
var game
var checks:=0
var failures:=0
var target:=ProjectSettings.globalize_path("res://../build/records")
var proof:=DisplayServer.get_name()!="headless"
func _init()->void: call_deferred("run")

func verify(yes:bool,detail:String)->void:
	checks+=1
	if not yes:
		failures+=1
		push_error(detail)

func grab(key:String)->void:
	game._process(0.0)
	verify(not game.hud.intro.visible,"No chapter heading across paper")
	if not proof: return
	for _i in 4: await process_frame
	RenderingServer.force_draw(true)
	verify(root.get_texture().get_image().save_png(target.path_join(key+".png"))==OK,key)
	print("Saved ",key)

func act(ui,id:String)->void:
	for b in ui.actions:
		if b.get_meta("command")==id and b.is_visible_in_tree():
			b.pressed.emit()
			return
	verify(false,"Missing control "+id+" on "+game.modal)

func mark(point:Vector2,down:bool)->void:
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=down
	click.position=point
	click.global_position=point
	root.push_input(click,true)

func reader()->void:
	var file=game.documents
	verify(file.active==game.modal and file.active in file.EVIDENCE,"Sheet "+game.modal)
	verify(file.transcripts.get(file.active,"").length()>120,"Accessible text")
	var texture:Texture2D=file.sheet.texture
	verify(texture!=null and absf(float(texture.get_width())/texture.get_height()-1.5)<.001,"Print aspect")
	for b in file.actions:
		if b.is_visible_in_tree():
			var rect:Rect2=b.get_global_rect()
			verify(root.get_visible_rect().encloses(rect),"Action in view: "+str(b.get_meta("command")))

func run()->void:
	DirAccess.make_dir_recursive_absolute(target)
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-effects-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.set_process(false)
	game.curtain=0
	game.use("cabinet")
	verify(not game.console.current_options.has("effects"),"Campaign records not offered in opening")
	game._close()
	game.use("photo")
	verify(not game.documents.routing,"Do not reveal the approach early")
	game._close()
	game.shift.tick(1891)
	game.dialogue.clear()
	game.use("photo")
	verify(game.documents.routing,"Enable approach during exchange emergency")
	var file=game.documents
	var resting:Rect2=file.sheet.get_global_rect()
	game.hud.caption("Tess","The service wire is down.",25)
	game._process(.01)
	await process_frame
	# The reader lifts into spare space on tall displays before reducing
	# the print. Check the actual target, including both scale and origin.
	var lifted:Rect2=file.sheet.get_global_rect()
	verify(lifted.end.y<resting.end.y and lifted.size.y<=resting.size.y,"Clear room for Tess")
	var p:=lifted.position+lifted.size*Vector2(.722,.391)
	mark(p,true)
	verify(file.dragging,"Pressed print")
	game.hud.caption("","",25)
	game._process(.6)
	verify(file.dragging and lifted.is_equal_approx(file.sheet.get_global_rect()),"No target motion while clicking")
	mark(p,false)
	verify(game.shift.state.approach=="meter","Click windows on last caption frame")
	game._process(.1)
	verify(not file.dragging and resting.is_equal_approx(file.sheet.get_global_rect()),"Restore full sheet")
	game.hud.alert_timer=0
	game._process(.1)
	await grab("mark-meter")
	act(file,"read")
	act(file,"aim|orchard")
	verify(game.shift.state.approach=="orchard","Change mark from transcript")
	await grab("mark-transcript")
	act(file,"read")
	await grab("mark-steps")
	game._close()
	game.begin({},true)
	game.set_process(false)
	game.curtain=0
	game._process(.1)
	game.shift.tick(2450)
	game.dialogue.clear()
	for id in ["map","directory","manual","photo","archive"]:
		game.use(id)
		game._close()
	verify(game.items.tray=="archive","Register drawer selected")
	game.use("cabinet")
	game.use("cabinet")
	verify(game.items.cabinet and game.items.tray=="records","Green drawer selected after archive")
	act(game.console,"act|effects")
	verify(game.modal=="carbon","First file")
	await grab("prior-carbon")
	for id in ["carbon","wren","sol","booth"]:
		act(file,"supplement|"+id)
		reader()
	verify(game.items.files.has_all(["carbon","wren","sol","booth"]),"Four original documents")
	await grab("ticket")
	game._close()
	game.shift.state.flags.merge({"names_saved":true,"child_home":true,"word_delivered":true},true)
	game.use("notes",false)
	verify(game._references().size()==6,"Six quick references")
	await grab("six-notes")
	act(file,"review|evidence")
	verify(game.modal=="booth" and game.reference_open,"Last file on return")
	for base in ["carbon","wren","sol"]:
		act(file,"supplement|"+base)
		var variant:String=file.IMPRINTS[base]
		verify(file.active==variant,"New version "+variant)
		reader()
		act(file,"revision|"+base)
		verify(file.active==base,"First version retained")
		act(file,"revision|"+variant)
		verify(file.active==variant,"Current version")
		game.hud.alert_timer=0
		game._process(.01)
		await grab(variant)
	verify(game.profile.earned.has("DUPLICATE"),"Compare versions achievement")
	for b in file.actions:
		if b.get_meta("command")=="revision|sol":
			b.grab_focus()
			break
	for down in [true,false]:
		var pad:=InputEventJoypadButton.new()
		pad.button_index=JOY_BUTTON_A
		pad.pressed=down
		root.push_input(pad,true)
		await process_frame
	verify(game.modal=="sol","A opens a focused revision outside a map or rescue print")
	act(file,"read")
	game._save("manual")
	game._load_slot("manual")
	verify(game.modal=="sol" and file.reading and file.active=="sol","Restore earlier copy, not current")
	act(file,"revision|sol_late")
	verify(file.reading and file.active=="sol_late","Keep clean text while switching copies")
	game._close()
	verify(game.modal=="notes","Return to journal")
	game._close()
	game.use("beige")
	game._digit("2")
	var tab:=InputEventKey.new()
	tab.keycode=KEY_TAB
	tab.pressed=true
	game._input(tab)
	act(file,"review|evidence")
	game._close()
	game._close()
	verify(game.modal=="dial" and game.console.digits=="2","Look at effects during a number")
	game._close()
	game.quitting=true
	for slot in ["auto","manual","casebook","settings","checkpoint","campaign_auto","campaign_manual","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Document checks: ",checks," errors: ",failures)
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
