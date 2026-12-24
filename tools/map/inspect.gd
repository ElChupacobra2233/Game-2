extends SceneTree
## Exercise the production paper viewer and map-to-wall coordinate convention.
const Papers = preload("res://ui/documents.gd")
const Hud = preload("res://ui/hud.gd")
const UiBase = preload("res://ui/skin.gd")
const MAP_SIZE := Vector2(3000, 2000)
const PRINT_SIZE := Vector2(1536, 1024)
# Independent samples from the original photograph in texture pixels.
# Leave the remaining telephonist and the sign clear of either route.
const EVIDENCE := [
	[Vector2(170, 359), "orchard", "apple tree"],
	[Vector2(469, 499), "orchard", "door handle"],
	[Vector2(509, 800), "orchard", "step"],
	[Vector2(705, 476), "miss", "remaining telephonist"],
	[Vector2(784, 349), "miss", "exchange sign"],
	[Vector2(947, 481), "meter", "electrical service cabinet"],
	[Vector2(1121, 397), "meter", "office window"],
	[Vector2(1398, 355), "meter", "truck-side window"],
]
const LOCATIONS := {
	"Ridge": Vector2(1520, 468),
	"Pine Rest": Vector2(1920, 762),
	"Cider": Vector2(1610, 1000),
	"Quarry": Vector2(1710, 1508),
	"Dispatch": Vector2(726, 1340),
	"Exchange": Vector2(1395, 1340),
	"Fire 2": Vector2(1395, 780)
}
var checks := 0
var failures := 0
var placed: Array[Vector2] = []
var approaches: Array[String] = []

func _init() -> void:
	run.call_deferred()

func expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		push_error(description)
		failures += 1

func pointer(panel: Papers, at: Vector2, button: MouseButton, pressed: bool) -> void:
	# The sheet receives a local event position. Leave the OS pointer still so
	# a later cursor query cannot accidentally stand in for this queued event.
	# Whoever clicks means what lies under the pointer on the leaning page.
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = panel.seen(at) - panel.sheet.position
	panel.paper_input(event)

func click_paper(panel: Papers, at: Vector2) -> void:
	pointer(panel, at, MOUSE_BUTTON_LEFT, true)
	pointer(panel, at, MOUSE_BUTTON_LEFT, false)

func drag_paper(panel: Papers) -> void:
	var start := panel.sheet.get_rect().get_center()
	pointer(panel, start, MOUSE_BUTTON_WHEEL_UP, true)
	var origin := panel.sheet.position
	pointer(panel, start, MOUSE_BUTTON_LEFT, true)
	for offset in [Vector2(-28,15), Vector2(-43,9)]:
		var event := InputEventMouseMotion.new()
		event.position = panel.seen(start + offset) - panel.sheet.position
		panel.paper_input(event)
		expect(panel.sheet.position.is_equal_approx(origin + offset), "queued drag uses sheet coordinates")
	pointer(panel, start + Vector2(-43,9), MOUSE_BUTTON_LEFT, false)
	expect(not panel.dragging and approaches.is_empty() and placed.is_empty(), "drag never chooses a route")
	pointer(panel, start, MOUSE_BUTTON_WHEEL_DOWN, true)
	expect(panel.zoom_factor == 1.0, "wheel restores minimum zoom")

## Every page is held at its own angle with the far edge a little narrower. All
## of it stays between the notices and the controls, and what is under the
## pointer is what the page takes a click for.
func held(panel: Papers, item: String) -> void:
	var page := panel.sheet.get_rect()
	var corners: Array = [page.position, Vector2(page.end.x,page.position.y), page.end, Vector2(page.position.x,page.end.y)].map(panel.seen)
	var narrower: float = 1.-corners[0].distance_to(corners[1])/corners[3].distance_to(corners[2])
	expect(narrower > .03 and narrower < .06, "%s far edge %.3f narrower" % [item, narrower])
	var lean: float = absf(rad_to_deg((corners[2]-corners[3]).angle()))
	expect(lean > .3 and lean < 2.2, "%s held at %.2f degrees" % [item, lean])
	for corner: Vector2 in corners:
		expect(Rect2(100,20,1080,650).has_point(corner), "%s in view %s" % [item, corner])
	for i in 7:
		for j in 7:
			var there := page.position+page.size*Vector2(i,j)/6.
			expect(panel.pointed(panel.seen(there)).distance_to(there) < .01, "%s pointer at %s" % [item, there])

func verify_wax(sheet: TextureRect, route: String) -> void:
	# Measure the mark relative to the actual photographic negative after
	# drawing and zooming it. It must never intercept a click on the doors.
	var mark := sheet.get_child(0) as TextureRect
	expect(mark != null, "photographic pencil impression")
	if not mark: return
	var center := Vector2(.304,.568) if route == "orchard" else Vector2(.722,.391)
	expect((mark.get_rect().get_center()/sheet.size).distance_to(center)<.001, "pencil centered on "+route)
	expect((mark.size/sheet.size).distance_to(Vector2(.126,.145))<.001, "pencil grows with the print")
	expect(mark.texture == Papers.Glass.WAX and mark.mouse_filter == Control.MOUSE_FILTER_IGNORE, "pencil is dry and click-through")

func glass_state() -> void:
	var layer := Papers.Glass.new()
	var page := {"context":{"approach":"meter"}}
	for site in ["meter","orchard","none","missing"]:
		page.context.approach = site
		for hide in [false,true]:
			page.title = hide
			layer.sync(page)
			var spot := Papers.Glass.bounds(site)
			var expected := Vector2(-1,-1) if hide or not spot.has_area() else spot.position
			expect(layer.get_shader_parameter("origin") == expected, "glass follows "+site+" and clears on title")
			expect(layer.get_shader_parameter("wax") == Papers.Glass.WAX, "same wax on the desk and in hand")

func print_clues(panel: Papers, id: String) -> void:
	var options := {"approach:orchard":"Front steps","approach:meter":"Windows","approach:none":"Clear"}
	panel.document(id, [], options)
	var sheet := panel.sheet
	var initial := sheet.get_rect()
	panel.map_pin(panel.cursor)
	expect(approaches == ["miss"], "neutral pencil position does not choose a route")
	approaches.clear()
	drag_paper(panel)
	for point in EVIDENCE:
		var anchor: Vector2 = initial.position + point[0] / PRINT_SIZE * initial.size
		for factor in [1.0, 1.25, 2.0, 2.0]:
			panel.change_zoom(factor, anchor)
			click_paper(panel, anchor)
			expect(approaches == [point[1]], "%s • %s at %.2fx" % [id, point[2], panel.zoom_factor])
			expect(placed.is_empty(), "photo never marks the wall map")
			approaches.clear()
		panel.change_zoom(.1)
		expect(sheet.get_rect().is_equal_approx(initial), "photo zoom reset")
		if point[1] == "miss": continue
		panel.update_approach(point[1], true)
		expect(sheet.get_child_count() == 1, "visual pencil mark on " + point[2])
		verify_wax(sheet, point[1])
		panel.change_zoom(4.2, anchor)
		verify_wax(sheet, point[1])
		panel.change_zoom(.1, anchor)
		panel.map_pin(anchor)
		expect(approaches == ["none"], "marking the same approach removes the mark")
		approaches.clear()
		panel.update_approach("none", true)
		expect(sheet.get_child_count() == 0, "clear photo mark")
	panel.update_approach("orchard", false)
	panel.map_pin(initial.position + Vector2(.72,.40) * initial.size)
	expect(approaches.is_empty() and sheet.get_child_count() > 0, "read-only print keeps the original mark")
	panel.toggle_read()
	for pad in [true,false]:
		panel.use_pad=pad
		panel.hints()
		expect("Front steps" in panel.instructions.text and "Text size" in panel.instructions.text, "retain the visible mark in readable text")
		for choice in ["meter","orchard","none"]:
			panel.update_approach(choice,true)
			for paper in [true,false]:
				panel.toggle_read()
				var line := panel.instructions
				var width:=line.get_theme_font("font").get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,line.get_theme_font_size("font_size")).x
				expect(width<=line.size.x, "reader controls fit in one line")
				expect(("Zoom" if paper else "Text size") in line.text, "keep magnification hints with the warning")
		panel.update_approach("orchard",false)
	panel.close()

func caption_catalog(panel: Papers, hud: Hud, size: int) -> void:
	# Optional full sweep. Allow the same two UI passes as the running game
	# so wrapped text has its actual height before measuring the last row.
	var last_button := 0.
	for b in panel.actions:
		if b.is_visible_in_tree():
			last_button = maxf(last_button,b.get_global_rect().end.y)
	var count := 0
	var clearance := INF
	for bank in ["sim","campaign"]:
		var path := "res://%s/lines.json" % bank
		if not FileAccess.file_exists(path) and bank == "campaign": continue
		var cues: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for key in cues:
			for row in cues[key]:
				hud.caption(row.speaker,row.text,size)
				await process_frame
				await process_frame
				hud.place_caption()
				var rect := hud.caption_bg.get_global_rect()
				clearance = minf(clearance,rect.position.y-last_button)
				var id: String = "%s %s at %d px" % [key,row.text,size]
				expect(rect.position.y > last_button and root.get_visible_rect().encloses(rect), "caption clear of controls " + id)
				expect(hud.speech.get_visible_line_count() >= hud.speech.get_line_count(), "caption fully visible " + id)
				count += 1
	print(root.size, " • ", count, " captions at ", size, " px • minimum button clearance ", snappedf(clearance,.01))

func reading_clearance(panel: Papers) -> void:
	var hud := Hud.new()
	var fixed := UiBase.new()
	root.add_child(hud)
	root.add_child(fixed)
	hud.instrument = "map"
	hud.reading = true
	var marks: Array = []
	for i in 20:
		marks.append([.09+.05*(i%5),.61+.08*floorf(i/5.)])
	for spot: Vector2 in panel.spots.values():
		marks.append([spot.x,spot.y])
	panel.document("map", marks)
	var neutral := panel.cursor
	panel.restore_reader({})
	expect(panel.cursor == neutral and panel.transcript_scale == 22, "earlier save without reader fields")
	panel.restore_reader({"transcript_scale":null,"paper_cursor":Vector2.INF})
	expect(panel.cursor == neutral and panel.transcript_scale == 22, "ignore invalid optional reader values")
	panel.restore_reader({"transcript_scale":48,"paper_cursor":Vector2(-170,950)})
	expect(panel.transcript_scale == 36 and panel.sheet.get_rect().has_point(panel.cursor), "keep saved point and reading size in range")
	panel.restore_reader({"transcript_scale":22,"paper_cursor":neutral})
	panel.toggle_read()
	var focal: Button
	for b in panel.actions:
		if b.get_meta("command") == "pin|Cider": focal = b
	focal.grab_focus()
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sim/lines.json"))
	var line: Dictionary = lines.bridge_radio[0]
	for display in [Vector2i(1280,720), Vector2i(1280,800), Vector2i(1024,768), Vector2i(1920,1080)]:
		root.size = display
		await process_frame
		await process_frame
		var bounds := root.get_visible_rect()
		var margin := (bounds.size.y-720.)*.5
		for fs in [23,34]:
			var note := "%s at %d px" % [display,fs]
			var reserve: float = 62.+2.5*fs
			panel.reserve(reserve)
			fixed.reserve(reserve)
			hud.caption(line.speaker,line.text,fs)
			await process_frame
			await process_frame
			hud.message("Last marker   /   Cider")
			hud.frame(0.,"","","","",true,false,true)
			hud.paper_notices(panel)
			var rect := panel.get_global_rect()
			var caption := hud.caption_bg.get_global_rect()
			expect(bounds.grow(.5).encloses(rect) and bounds.encloses(caption), "document and caption on screen " + note)
			expect(absf(rect.end.y-(margin+720.-reserve)) < .51, "fixed caption baseline " + note)
			expect(absf(rect.size.y-minf(720.,720.+margin-reserve)) < .01, "use spare reading height " + note)
			expect(fixed.position.y == roundf(margin) and is_equal_approx(fixed.scale.y,1.-reserve/720.), "camera panels keep their origin " + note)
			expect(hud.speaker.visible and hud.speech.get_visible_line_count() >= hud.speech.get_line_count(), "full spoken line " + note)
			expect(not panel.reader.get_global_rect().intersects(caption), "transcript above caption " + note)
			var row: Array[Rect2] = []
			for b in panel.actions:
				if not b.is_visible_in_tree(): continue
				var target: Rect2 = b.get_global_rect()
				expect(bounds.encloses(target) and not caption.intersects(target), "readable " + b.get_meta("command") + " " + note)
				if not str(b.get_meta("command")).begins_with("pin|"): continue
				var width: float = b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font")).x
				expect(b.text.begins_with("Lift ") and width<=b.size.x-12., "readable full pin row " + b.text + " " + note)
				expect(panel.transcript.get_global_rect().encloses(target) and not panel.reader.get_global_rect().intersects(target), "pin row within transcript " + note)
				for other in row: expect(not target.intersects(other), "separate pin buttons " + note)
				row.append(target)
			expect(row.size()==(11 if panel.open_town else 5), "lift latest and all named stops " + note)
			expect(root.gui_get_focus_owner() == focal, "keep pin focus when speech begins " + note)
			for label in [hud.alert,hud.bell]:
				if label == hud.bell:
					hud.frame(5.,"","","red","",true,false,true)
					hud.paper_notices(panel)
				var y: float = label.get_global_rect().get_center().y
				var first_row := panel.transcript.get_global_rect().position.y
				expect(label.visible and y >= 12. and y+12. <= first_row, "notice clear of paper " + note)
			if "--captions" in OS.get_cmdline_user_args():
				await caption_catalog(panel,hud,fs)
			panel.reserve(0)
			expect(root.gui_get_focus_owner() == focal and panel.scale == Vector2.ONE, "keep focus and restore the full sheet " + note)
	panel.close()
	fixed.queue_free()
	hud.queue_free()

func ledger_focus(panel: Papers) -> void:
	var refs:=["roster","archive","map","directory","photo","evidence","timecard"]
	for count in [0,1,4,5,7]:
		var note:=" with %d references"%count
		panel.journal_size=32
		panel.journal("An entry",[],"Listen to the recorded handover.","23:47",false,refs.slice(0,count))
		await process_frame
		var paths:={}
		for b in panel.actions:
			var id:String=b.get_meta("command")
			var choices:=[]
			expect(not b.get_global_rect().intersects(panel.editor.get_global_rect()),id+" clears the writing area"+note)
			for key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
				b.grab_focus()
				for down in [true,false]:
					var arrow:=InputEventKey.new()
					arrow.keycode=key
					arrow.pressed=down
					root.push_input(arrow)
				var target:=root.gui_get_focus_owner()
				expect(target in panel.actions,"arrow from "+id+" keeps button focus"+note)
				if target in panel.actions: choices.append(target.get_meta("command"))
			paths[id]=choices
		# The log grows from no references to three rows of them.
		# Follow the actual focus edges in both directions at each size.
		for start in paths:
			var reached:=[start]
			var index:=0
			while index<reached.size():
				for id in paths[reached[index]]:
					if id not in reached: reached.append(id)
				index+=1
			expect(reached.size()==paths.size(),"all controls reachable from "+start+note)
		expect("write_notes" in paths and "review|duty" in paths,"writing and carbon controls"+note)
		panel.close()

func run() -> void:
	glass_state()
	var panel := Papers.new()
	panel.pin_at.connect(func(uv: Vector2): placed.append(uv))
	panel.approach_at.connect(func(id: String): approaches.append(id))
	root.add_child(panel)
	for item in panel.transcripts:
		# The green book is the phone book's page with another print, in the night
		# that leaves the station.
		var page: String = item.trim_suffix("_town")
		panel.open_town = page != item
		panel.plain = true
		panel.document(page, [])
		expect(panel.light == null and panel.sheet.material == null, item + " stays flat with high contrast")
		expect(panel.seen(Vector2(200,50)) == Vector2(200,50), item + " lies square with high contrast")
		panel.plain = false
		panel.document(page, [])
		await process_frame
		expect(panel.active == page, item + " open")
		var sheet: TextureRect = panel.sheet
		expect(sheet.texture == load("res://art/" + item + ".png"), item + " resource")
		# A clock card is portrait. A single landscape frame would stretch both
		# IN stamps and make the two copies impossible to compare at a glance.
		var ratio := 2.0 / 3.0 if item in ["timecard","timecard_late"] else 1.5
		if item=="duty": ratio=1100./1390.
		expect(absf(sheet.size.aspect() - ratio) < .002, item + " paper ratio")
		expect(sheet.get_rect().get_center().distance_to(Vector2(640,344.5)) < 1, item + " centered on opening")
		held(panel, item)
		panel.toggle_read()
		await process_frame
		var label: Label = panel.reader.get_child(0).get_child(0)
		expect(panel.reading and panel.reader.is_visible_in_tree() and not sheet.visible, item + " paper to text")
		expect(not label.text.is_empty() and label.text == panel.transcripts[item], item + " full text")
		for _i in 8: panel.change_zoom(1.25)
		await process_frame
		await process_frame
		expect(panel.transcript_scale == 36 and label.get_theme_font_size("font_size") == 36, item + " large print")
		var bar := panel.reader.get_v_scroll_bar()
		if bar.max_value > bar.page:
			panel.reader.scroll_vertical = ceili(bar.max_value)
			await process_frame
			expect(panel.reader.scroll_vertical > 0, item + " scroll to last line")
		for _i in 7: panel.change_zoom(.8)
		panel.toggle_read()
		expect(sheet.visible and not panel.reading and panel.transcript_scale == 22, item + " resume paper")
		var initial := sheet.get_rect()
		var center := initial.get_center()
		panel.change_zoom(2.0, center)
		expect(sheet.get_rect().get_center().is_equal_approx(center), item + " zoom pivot")
		var lit := Vector4(sheet.position.x, sheet.position.y, sheet.size.x, sheet.size.y)
		expect(panel.light.material.get_shader_parameter("page").is_equal_approx(lit), item + " light follows the page")
		panel.change_zoom(0.25, center)
		expect(sheet.get_rect().is_equal_approx(initial), item + " minimum zoom")
		panel.map_pin(initial.position - Vector2.ONE)
		expect(placed.is_empty(), item + " outer margin")
		if item != "map":
			panel.map_pin(center)
			expect(placed.is_empty(), item + " avoids accidental pins")
			expect(approaches.is_empty(), item + " has no approach outside rescue")
			if item in ["photo","photo_late"]: print_clues(panel, item)
			continue
		drag_paper(panel)
		for location in LOCATIONS:
			var uv: Vector2 = LOCATIONS[location] / MAP_SIZE
			var anchor := initial.position + uv * initial.size
			for factor in [1.0, 1.25, 1.25, 2.0, 2.0]:
				panel.change_zoom(factor, anchor)
				click_paper(panel, anchor)
				expect(placed.size() == 1, location + " one pin")
				if not placed.is_empty():
					expect((placed.front() * MAP_SIZE).distance_to(LOCATIONS[location]) < 0.1, location + " stable UV")
				placed.clear()
			panel.change_zoom(0.1, center)
			expect(sheet.get_rect().is_equal_approx(initial), location + " zoom reset")
		panel.close()
		expect(panel.active.is_empty(), "map closed")
	await ledger_focus(panel)
	await reading_clearance(panel)
	# The night that leaves the station has ten places, in two rows.
	panel.open_town = true
	await reading_clearance(panel)
	panel.open_town = false
	panel.queue_free()
	await process_frame
	print("Document interaction checks ", checks, " / failures ", failures)
	quit(1 if failures else 0)
