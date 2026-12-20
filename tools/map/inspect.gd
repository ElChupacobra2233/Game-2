extends SceneTree
## Exercise the production paper viewer and map-to-wall coordinate convention.
const Papers = preload("res://ui/documents.gd")
const MAP_SIZE := Vector2(3000, 2000)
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

func _init() -> void:
	run.call_deferred()

func expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		push_error(description)
		failures += 1

func run() -> void:
	var panel := Papers.new()
	panel.pin_at.connect(func(uv: Vector2): placed.append(uv))
	root.add_child(panel)
	for item in panel.transcripts:
		panel.document(item, [])
		await process_frame
		expect(panel.active == item, item + " open")
		var sheet: TextureRect = panel.sheet
		expect(sheet.texture == load("res://art/" + item + ".png"), item + " resource")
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
		panel.change_zoom(0.25, center)
		expect(sheet.get_rect().is_equal_approx(initial), item + " minimum zoom")
		panel.map_pin(initial.position - Vector2.ONE)
		expect(placed.is_empty(), item + " outer margin")
		if item != "map":
			panel.map_pin(center)
			expect(placed.is_empty(), item + " avoids accidental pins")
			continue
		for location in LOCATIONS:
			var uv: Vector2 = LOCATIONS[location] / MAP_SIZE
			var anchor := initial.position + uv * initial.size
			for factor in [1.0, 1.25, 1.25, 2.0, 2.0]:
				panel.change_zoom(factor, anchor)
				panel.map_pin(anchor)
				expect(placed.size() == 1, location + " one pin")
				if not placed.is_empty():
					expect((placed.front() * MAP_SIZE).distance_to(LOCATIONS[location]) < 0.1, location + " stable UV")
				placed.clear()
			panel.change_zoom(0.1, center)
			expect(sheet.get_rect().is_equal_approx(initial), location + " zoom reset")
		panel.close()
		expect(panel.active.is_empty(), "map closed")
	panel.queue_free()
	await process_frame
	print("Document interaction checks ", checks, " / failures ", failures)
	quit(1 if failures else 0)
