extends SceneTree
## Test edition boundaries on a shared profile, keep the edition-specific
## discoveries on disk, and reach every spread with controller and keyboard.
var g
var m
var profile
var checks:=0
var errors:=0
var render:=DisplayServer.get_name()!="headless"
var folder:=ProjectSettings.globalize_path("res://../build/files")
var keyboard:=false

func _init()->void: run.call_deferred()

func check(ok:bool,id:String)->void:
	checks+=1
	if not ok:
		push_error(id)
		errors+=1

func button(id:String)->Button:
	for b in m.actions:
		if b.get_meta("command")==id: return b
	return null

func tap(code:int,key:bool=false)->void:
	for down in [true,false]:
		var e:InputEvent
		if key:
			e=InputEventKey.new()
			e.keycode=code
			e.physical_keycode=code
		else:
			e=InputEventJoypadButton.new()
			e.button_index=code
		e.pressed=down
		root.push_input(e,true)
		await process_frame

func inspect(id:String="")->void:
	for _i in 3: await process_frame
	check(m.active=="casebook","In file")
	check(root.gui_get_focus_owner() in m.actions,"File focus")
	for item in m.actions:
		check(root.get_visible_rect().encloses(item.get_global_rect()),"Inside file "+item.get_meta("command"))
		for other in m.actions:
			if item!=other: check(not item.get_global_rect().intersects(other.get_global_rect()),"Control overlap "+item.text+" / "+other.text)
	for line in m.files.lines:
		# Two rulings for a description, ten for a report.
		check(line.size.y<=m.files.ROW*(10 if line==m.files.report_text else 2),"Tall "+line.text)
		check(line.get_line_count()==line.get_visible_line_count(),"Cut off "+line.text)
	if render and id!="":
		RenderingServer.force_draw(true)
		check(root.get_texture().get_image().save_png(folder.path_join(id+".png"))==OK,"Save "+id)
		print("Saved ",id)

func run()->void:
	DirAccess.make_dir_recursive_absolute(folder)
	g=preload("res://main.tscn").instantiate()
	g.record.directory="user://qa-casebook-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(g.record.directory)
	root.add_child(g)
	m=g.menu
	g.curtain=0
	g.vignette.set_shader_parameter("fade",0.)
	profile=g.profile
	profile.unlock("CROSSBAR")
	check(not profile.has_file(false) and profile.has_file(true),"Extended-only activity")
	profile.unlock("CONTACT")
	m.files.open(m,profile,false)
	check(m.files.count==1 and m.files.badges.size()==15,"Only a demo accomplishment")
	await inspect("clean")
	m.files.open(m,profile,true)
	var subjects := {}
	for page in m.files.pages:
		var visible := PackedStringArray()
		for line in m.files.lines: visible.append(line.text)
		var expected := PackedStringArray()
		var start:int=page*m.files.ROWS
		for id in m.files.badges.slice(start,start+m.files.ROWS):
			var subject:String=m.files.SUBJECTS.get(id,"")
			check(subject!="" and not subjects.has(subject),id+" / distinct file entry")
			subjects[subject]=true
			if profile.earned.has(id):
				expected.append_array(PackedStringArray(profile.BADGES[id]))
			else:
				check(subject!=profile.BADGES[id][0],id+" / no unearned title")
				expected.append(subject)
		check(visible==expected,"Only the checked rows disclose their findings on page "+str(page+1))
		await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(subjects.size()==profile.BADGES.size(),"All sections present")
	for key in profile.BADGES: profile.unlock(key)
	check(profile.file_count(true)==27 and profile.file_count(false)==15,"Complete lists")
	for i in 8:
		profile.reports[str(i)]="REPORT %d\n\nOra calls from the Pine Rest."%i
	profile.reports["5"]="FOLDING CHAIRS\n\nThe clinic takes every dry bed at the Pine Rest.\nAt the Grange, Cal makes his daughter a bed on two chairs.\nHe ties the legs together with his belt."
	for i in 7:
		profile.reports["night/"+str(i)]="AFTER MIDNIGHT %d\n\nThe battery carries us through."%i
	profile.reports["night/0"]="THE LONG BOOK\n\nThe inquest acquires a new page. Six men from Fir Bend, each in his own hand.\nOne has written his name twice.\nWren asks if she can borrow your pencil."
	profile.flush()
	for full in [false,true]:
		m.files.open(m,profile,full)
		var pages:int=m.files.pages
		check(pages==(6 if full else 3),"Page count")
		check(m.files.reports.size()==8 and not button("report|night/3"),"Opening reports only")
		check((button("file|night")!=null)==full,"Hide extended tab in demo")
		for i in pages:
			await inspect(("all" if full else "demo") if i==0 else ("last" if i==pages-1 and full else ""))
			check(m.files.page==i,"Continuous paging")
			var row:=0
			var start:int=i*m.files.ROWS
			for id in m.files.badges.slice(start,start+m.files.ROWS):
				for text in profile.BADGES[id]:
					check(m.files.lines[row].text==text,id+" / earned text in its original row")
					row+=1
			await tap(JOY_BUTTON_RIGHT_SHOULDER)
		check(m.files.page==0,"Wrap forward")
		await tap(KEY_Q,true)
		check(m.files.page==pages-1,"Previous page with Q")
		await tap(KEY_E,true)
		check(m.files.page==0,"Next page with E")
		await tap(JOY_BUTTON_DPAD_RIGHT)
		if full: await tap(JOY_BUTTON_DPAD_DOWN)
		check(root.gui_get_focus_owner()==button("report|0"),"Top of report index")
		for i in 5: await tap(JOY_BUTTON_DPAD_DOWN)
		check(root.gui_get_focus_owner()==button("report|5"),"Report six")
		await tap(JOY_BUTTON_A)
		check(m.files.detail=="5","Open report")
		await inspect("report" if full else "")
		await tap(JOY_BUTTON_LEFT_SHOULDER)
		check(m.files.detail=="5" and m.files.page==pages-1,"Read alongside another page")
		await tap(JOY_BUTTON_B)
		check(m.files.detail=="" and root.gui_get_focus_owner()==button("report|5"),"Index restores focus")
		if full:
			for i in 6: await tap(JOY_BUTTON_DPAD_UP)
			await tap(JOY_BUTTON_DPAD_RIGHT)
			await tap(JOY_BUTTON_A)
			check(m.files.night and m.files.reports.size()==7,"Select night")
			await tap(JOY_BUTTON_DPAD_DOWN)
			await tap(JOY_BUTTON_A)
			check(m.files.detail=="night/0","Night detail")
			await inspect("extended")
			await tap(KEY_ESCAPE,true)
			check(m.active=="casebook" and m.files.detail=="","Return to index")
		await tap(JOY_BUTTON_B)
		check(m.active=="title","Exit file")
	var preserved=g.record.read("casebook")
	check(preserved.reports.size()==15 and preserved.earned.size()==27,"Keep files shared across editions")
	for slot in ["auto","manual","checkpoint","settings","casebook"]: g.record.erase(slot)
	DirAccess.remove_absolute(g.record.directory)
	print("Case files ",checks," checks, ",errors," failures")
	g.quitting=true
	await g.sound.drain()
	g.queue_free()
	await process_frame
	quit(int(errors>0))
