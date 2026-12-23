extends SceneTree
## Every page round the new night: no word of the old ones, nothing cut off,
## nothing on top of something else, and every key and option in its place.
## Needs no station: godot --headless --path game -s ../tools/town/pages/words.gd
const Pages := preload("pages.gd")
const Keys := preload("res://controls.gd")
const Options := preload("res://ui/options.gd")
const GONE := ["shift","incident","checkpoint","terminal","phone book","county map","exhibit","case file","duty","lower view","sit still"]
const PAGE := Rect2(0.,0.,1280.,720.)
const PHONE := Rect2(612.,172.,330.,384.)	# Display and keys, as they fill the picture.
var checks := 0
var wrong := 0
var pages: Pages

func _init() -> void: run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if ok: return
	wrong += 1
	print("FAIL  ",what)

func run() -> void:
	pages = Pages.new()
	root.add_child(pages)
	await process_frame
	for plain in [false,true]:
		for pad in [false,true]:
			for hold in [true,false]:
				pages.plain = plain
				pages.pad = pad
				pages.prefs.hold = hold
				for id in pages.all():
					pages.open(id)
					await process_frame
					await process_frame
					_look("%s%s%s%s" % [id," plain" if plain else ""," pad" if pad else "","" if hold else " press once"])
	pages.prefs.hold = true
	for plain in [false,true]:
		for pad in [false,true]:
			for large in [false,true]:
				pages.plain = plain
				pages.pad = pad
				pages.large = large
				for id in pages.screens():
					pages.open(id)
					for i in 2: await process_frame
					# Its lines have their height now.
					pages.show_screen(id)
					await process_frame
					_look("%s%s%s%s" % [id," plain" if plain else ""," pad" if pad else ""," large" if large else ""])
					_screen(id,plain)
	pages.large = false
	_long_keys()
	for id in ["help0","help1","settings4"]:
		pages.open(id)
		await process_frame
		await process_frame
		_look(id+" with long key names")
	_options()
	_answers()
	_layouts()
	_refused()
	_old()
	print("pages: %d checks, %d faults" % [checks,wrong])
	pages.free()
	quit(int(wrong>0))

## The goal with its keys, what is said and what can be used, each clear of the others.
func _screen(id: String, plain: bool) -> void:
	var hud: Control = pages.screen
	var beside: bool = id=="book" or id.begins_with("map")
	check(hud.solid_back.visible==(plain and not beside),"%s: the plate under the goal is %s" % [id,"there" if hud.solid_back.visible else "missing"])
	check(hud.strip_back.visible==beside,"%s: the strip is %s" % [id,"there" if hud.strip_back.visible else "missing"])
	var plate: Rect2 = hud.solid_back.get_rect() if plain and not beside else hud.strip_back.get_rect() if beside else Rect2()
	for each in _texts():
		var ink: Rect2 = each.ink.grow_individual(0.,-4.,0.,-4.)
		if id.begins_with("keypad"): check(not ink.intersects(PHONE),"%s: '%s' at %s stands on the phone" % [id,each.text.left(30),ink])
		if not plate.has_area(): continue
		if hud.key_row.is_ancestor_of(each.node) or each.node in [hud.front_goal,hud.quiet_goal,hud.pin_words]:
			check(plate.encloses(each.ink),"%s: '%s' at %s is not on its plate %s" % [id,each.text.left(30),each.ink,plate])
		else: check(not plate.intersects(ink),"%s: '%s' at %s is under the plate %s" % [id,each.text.left(30),ink,plate])
	if hud.caption_bg.visible and hud.prompt_bg.visible:
		check(not hud.caption_bg.get_rect().intersects(hud.prompt_bg.get_rect()),"%s: what is said covers '%s'" % [id,hud.prompt.text])
	var row := " ".join(hud.key_row.find_children("*","Label",true,false).map(func(each): return each.text))
	var way: String = {"book":"Put it down","dial":"Hang up","keypad":"Hang up","outside":"Step back"}.get(id.trim_suffix("_said"),"Put it down" if beside else "")
	check(row.ends_with(("B " if pages.pad else "Esc ")+way) if way!="" else not "Esc" in row and hud.key_row.modulate.a>.5,"%s: the keys are '%s'" % [id,row])
	check(way=="" or hud.key_row.modulate.a>.9,"%s: the way out cannot be seen" % id)
	check(("Ask Kit" in row)==(id!="map_no_goal" and not (pages.pad and way=="Hang up")),"%s: he is not to be asked as '%s'" % [id,row])
	check(hud.pin_words.visible==(id=="map"),"%s: how a pin is placed %s" % [id,"stands there" if hud.pin_words.visible else "is missing"])
	if id.begins_with("map"):
		var bar: String = pages.documents.instructions.text
		check(("Click to pin" in bar or "A  Pin" in bar)==(id=="map"),"%s: the bar says '%s'" % [id,bar])
	check(hud.dot.ring==(1. if id in ["window","answers"] else 0.),"%s: the ring in the middle is %.1f" % [id,hud.dot.ring])
	if id!="window": return
	check("Skip" in hud.hook.text,"nothing says how to skip")
	hud.caption("Kit","",23)
	pages.show_screen(id,false)
	check(not hud.caption_bg.visible and "Skip" in hud.hook.text,"without captions nothing says how to skip")

## What can be read, and where it stands on the page. The card that waits for a
## key lies over the settings, which are dark behind it.
func _texts() -> Array:
	var out := []
	var card: Control = pages.menu.capture_dialog if pages.menu.capture_key!="" else null
	for page: Control in [pages.menu,pages.documents,pages.keypad,pages.screen]:
		for each: Control in page.find_children("*","Label",true,false)+page.find_children("*","Button",true,false):
			if each.is_queued_for_deletion() or not each.is_visible_in_tree() or each.text=="": continue
			if card and not card.is_ancestor_of(each) or _pale(each): continue
			var font := each.get_theme_font("font")
			var points := each.get_theme_font_size("font_size")
			var at: Rect2 = page.get_global_transform().affine_inverse()*each.get_global_rect()
			var room := at.size.x-(0. if each is Label else 8.)
			var wraps: bool = each.autowrap_mode!=TextServer.AUTOWRAP_OFF
			var text: String = each.text
			var size := font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,room if wraps else -1.,points)
			if each is Label and wraps: size.y = each.get_line_count()*each.get_line_height()
			var side := 0.
			var align: int = each.horizontal_alignment if each is Label else each.alignment
			if align==HORIZONTAL_ALIGNMENT_CENTER: side = (at.size.x-size.x)*.5
			elif align==HORIZONTAL_ALIGNMENT_RIGHT: side = at.size.x-size.x
			elif each is Button: side = each.get_theme_stylebox("normal").content_margin_left
			var high := 0. if each is Label and each.vertical_alignment==VERTICAL_ALIGNMENT_TOP else (at.size.y-size.y)*.5
			out.append({"node":each,"text":text,"box":at,"ink":Rect2(at.position+Vector2(side,high),size),"room":room})
	return out

func _look(where: String) -> void:
	var all := _texts()
	check(not all.is_empty(),where+": nothing to read")
	for each in all:
		var short: String = each.text.left(44).replace("\n"," ")
		var low: String = each.text.to_lower().replace("shift + tab","")
		if low!="shift":
			for word: String in GONE: check(not word in low,"%s says '%s' in '%s'" % [where,word,short])
		# With that option off nothing in the night has to be held down.
		if not pages.prefs.hold: check(not low.begins_with("hold") or low=="hold buttons down","%s says '%s' to somebody who does not hold keys" % [where,short])
		check(not "{" in each.text,"%s shows the sign of a key: %s" % [where,short])
		if _scrolls(each.node): continue
		check(each.ink.size.x<=each.room+1.,"%s: '%s' is %.0f wide in %.0f" % [where,short,each.ink.size.x,each.room])
		check(PAGE.grow(1.).encloses(each.ink),"%s: '%s' leaves the page, %s" % [where,short,each.ink])
	for i in all.size():
		for k in range(i+1,all.size()):
			var a: Node = all[i].node
			var b: Node = all[k].node
			if a.is_ancestor_of(b) or b.is_ancestor_of(a) or _scrolls(a) or _scrolls(b): continue
			# Lines of type are a little higher than their letters.
			check(not all[i].ink.grow_individual(0.,-4.,0.,-4.).intersects(all[k].ink.grow_individual(0.,-4.,0.,-4.)),
				"%s: '%s' lies on '%s'" % [where,all[i].text.left(30),all[k].text.left(30)])

func _pale(node: Node) -> bool:
	while node is CanvasItem:
		if node.modulate.a<.05: return true
		node = node.get_parent()
	return false

func _scrolls(node: Node) -> bool:
	while node:
		if node is ScrollContainer: return true
		node = node.get_parent()
	return false

func _long_keys() -> void:
	var map: Dictionary = pages.prefs.keys_map
	for row in [["forward",KEY_PAGEUP],["left",KEY_LEFT],["backward",KEY_PAGEDOWN],["right",KEY_RIGHT],["use",KEY_INSERT],["lower",KEY_SEMICOLON],["help",KEY_HOME]]:
		Keys.assign(map,row[0],row[1])
	pages.keys = Keys.names(map)

func _options() -> void:
	var offered := []
	pages.menu.open_town = true
	for page in Options.ROWS.size():
		for row in pages.menu.rows_of(page):
			offered.append(row[0])
			check(Options.HINTS.has(row[0]),"no hint for "+row[0])
			check(pages.prefs.has(row[0]),"no value for "+row[0])
	for id in Options.OLD_NIGHTS: check(id not in offered,id+" is still offered")
	for id in Options.TONIGHT: check(id in offered,"a hint for %s, which nobody can choose" % id)
	for id in Keys.STANDARD: check(Keys.TONIGHT.has(id),"no name for the key "+id)
	for id in Keys.TONIGHT: check(Keys.STANDARD.has(id),"a name for the key %s, which does not exist" % id)
	var hud = load("res://ui/hud.gd").new()
	root.add_child(hud)
	var map := Keys.STANDARD.duplicate()
	check(Keys.assign(map,"help",KEY_G)=="" and map.help==KEY_G,"his key can be changed")
	hud.controls(Keys.names(map),false,false)
	check(hud.with_keys("{help}")=="G","the screen still shows '%s' for him" % hud.with_keys("{help}"))
	hud.free()

## The first two lists of answers say how one is given, also when one of them comes
## again. After that she knows.
func _answers() -> void:
	var hud: Control = pages.screen
	pages.keys = Keys.names(Keys.STANDARD)
	hud.opening_night()
	var says := func(list: Dictionary, direct := true) -> String:
		hud._answer_rows(list,-1,direct)
		var words := ""
		for each in hud.answer_box.get_children():
			if not each.is_queued_for_deletion() and each is Label: words = each.text
		return words
	var three := {"a":"Yes.","b":"No.","c":"Who is this?"}
	for pad in [false,true]:
		hud.opening_night()
		hud.use_pad = pad
		for row in [[{"a":"Yes."},"Press A" if pad else "Press 1"],[{},""],[three,"Press ↓, then A" if pad else "Press 1, 2 or 3"],[{},""],
				[{"a":"I heard apples.","b":"A bell."},""],[{},""],[three,"Press ↓, then A" if pad else "Press 1, 2 or 3"],[{},""]]:
			var said: String = says.call(row[0])
			check(said==row[1],"%s: '%s' instead of '%s'" % [row[0].values(),said,row[1]])
	hud.use_pad = false

## Whoever has chosen keys in an earlier version keeps them.
func _layouts() -> void:
	check(Keys.validate({})==Keys.STANDARD,"no layout")
	check(Keys.validate(null)==Keys.STANDARD,"none at all")
	var before := Keys.STANDARD.duplicate()
	before.erase("help")
	check(Keys.validate(before)==Keys.STANDARD,"an earlier layout gets the new key")
	before.use = KEY_T
	var now := Keys.validate(before)
	check(now.use==KEY_T and now.help==KEY_G,"T stays with what it was given to, and he gets a key that is free everywhere: %s" % now)
	before.erase("seat")
	before.light = KEY_C
	now = Keys.validate(before)
	check(now.use==KEY_T and now.light==KEY_C and now.size()==Keys.STANDARD.size() and _single(now),"C and T were both given away: %s" % now)
	var twice := Keys.STANDARD.duplicate()
	twice.help = KEY_W
	check(Keys.validate(twice)==Keys.STANDARD,"one key for two things")

## A key that has a job is exchanged or refused, and she is told so.
func _refused() -> void:
	var map := Keys.STANDARD.duplicate()
	for row in [["use",KEY_V,"plain text"],["help",KEY_LEFT,"job"],["turn",KEY_H,"job"],["use",KEY_T,"Ask him"],["light",KEY_SPACE,""],["use",KEY_F,""],
			["skip",KEY_SPACE,""],["help",KEY_G,""],["hurry",KEY_CTRL,""],["forward",KEY_UP,""],["log",KEY_R,""]]:
		var said := Keys.refusal(map,row[0],row[1])
		check(said=="" if row[2]=="" else row[2] in said,"%s on %s: '%s'" % [row[0],Keys.name_of(row[1]),said])
	pages.menu.open_town = true
	pages.menu.settings(pages.prefs,pages.Menu.KEY_PAGE)
	pages.prefs.keys_map = Keys.STANDARD.duplicate()
	pages.menu.start_capture("use")
	var sent := []
	pages.menu.command.connect(func(word: String): sent.append(word))
	for code in [KEY_T,KEY_V,KEY_F]:
		var press := InputEventKey.new()
		press.physical_keycode = code
		press.keycode = code
		press.pressed = true
		pages.menu.intercept(press)
		if code!=KEY_F: check(sent.is_empty() and Keys.name_of(code) in pages.menu.capture_note.text,"%s for using: '%s' %s" % [Keys.name_of(code),pages.menu.capture_note.text,sent])
	check(sent==["assign|%d" % KEY_F],"F for using is taken: %s" % [sent])
	pages.menu.finish_capture(Keys.assign(pages.prefs.keys_map,"use",KEY_F))
	check("“Use” and “Flashlight”" in pages.menu.detail.text,"and she is told what it cost: "+pages.menu.detail.text)

func _single(map: Dictionary) -> bool:
	var seen := []
	for code in map.values():
		if code in seen: return false
		seen.append(code)
	return true

func _old() -> void:
	pages.tonight = false
	pages.plain = false
	pages.pad = false
	pages.open("settings4")
	check(pages.menu.widgets.keys()==Keys.LABELS.keys() and not pages.menu.widgets.has("help"),"the old nights have their own keys: %s" % [pages.menu.widgets.keys()])
	pages.open("settings3")
	for id in Options.OLD_NIGHTS: check(pages.menu.widgets.has(id),"the old nights have lost "+id)
	pages.open("pause")
	check("SHIFT PAUSED" in _texts().map(func(each): return each.text),"the old nights pause a shift")
