extends SceneTree
## Pins in the night that leaves the station: ten places, by mouse, keyboard and
## controller. Also holds the other nights to the four places they always had.
## From a display, -- --capture=FOLDER saves the reader and the sheet.
const Paper = preload("res://ui/documents.gd")
const Shift = preload("res://sim/shift.gd")
# What the cases of the short and the extended night were written for.
const BEFORE := {
	"Cider":Rect2(.477,.43,.123,.135), "Quarry":Rect2(.49,.69,.15,.11),
	"Ridge":Rect2(.42,.145,.30,.155), "Pine":Rect2(.607,.30,.143,.11),
}
const ROW := {
	"last":Rect2(41,548,168,46), "Pine Rest":Rect2(221,548,190,46), "Cider":Rect2(423,548,190,46),
	"Quarry":Rect2(625,548,190,46), "Ridge":Rect2(827,548,190,46),
}
const PLACES := {
	"School":"Bellwether Elementary", "Bench":"West Bench", "Pine":"Pine Rest", "Sheriff":"Sheriff", "Exchange":"Old exchange",
	"Kit":"Kit’s lane", "Fire2":"Fire 2", "Cider":"Cider Bridge", "Quarry":"Quarry Bridge", "Ridge":"Ridge Cut",
}
var paper := Paper.new()
var marks := []
var checks := 0
var failures := 0
var output := ""

func _init() -> void: run.call_deferred()

func require(ok:bool,what:String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(what)

# These two stand in for main.gd.
func host(id:String) -> void:
	if not id.begins_with("pin|"): return
	var place := id.trim_prefix("pin|")
	var index := paper.pin_index(place)
	if index>=0: marks.remove_at(index)
	elif paper.spots.has(place): marks.append([paper.spots[place].x,paper.spots[place].y])
	paper.draw_marks()

func recorded() -> String:
	if marks.is_empty(): return "none"
	for site in paper.areas:
		if paper.areas[site].has_point(Vector2(marks[-1][0],marks[-1][1])): return site
	return "other"

func buttons() -> Dictionary:
	var found := {}
	for b:Button in paper.actions:
		var id:String = b.get_meta("command")
		if id.begins_with("pin|"): found[id.trim_prefix("pin|")] = b
	return found

func tap(event:InputEvent) -> void:
	for down in [true,false]:
		event.pressed = down
		root.push_input(event.duplicate())
	await process_frame

func key(code:Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	return event

func pad(code:JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	return event

func click(b:Button) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = root.get_final_transform()*b.get_global_rect().get_center()
	event.global_position = event.position
	return event

## Every control of the reader can be walked to from every other one.
func reach(way:String,steps:Array) -> void:
	var next := {}
	var shown:Array = paper.actions.filter(func(b): return b.is_visible_in_tree() and b.focus_mode==Control.FOCUS_ALL)
	for b:Button in shown:
		next[b] = []
		for step:InputEvent in steps:
			b.grab_focus()
			await tap(step)
			var now := root.gui_get_focus_owner()
			require(now in shown,"%s from %s leaves the buttons"%[way,b.text])
			if now in shown: next[b].append(now)
	for from in next:
		var seen := [from]
		for b in seen:
			for to in next[b]:
				if to not in seen: seen.append(to)
		require(seen.size()==shown.size(),"%s from %s reach %d of %d controls"%[way,from.text,seen.size(),shown.size()])

func picture(name:String) -> void:
	if output=="": return
	# A parked pointer lights its button too.
	var away := InputEventMouseMotion.new()
	away.position = Vector2(4,4)
	root.push_input(away)
	await process_frame
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	require(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK,"Save "+name)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture=") and DisplayServer.get_name()!="headless":
			output = arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1920,1080) if output!="" else Vector2i(1280,720)
	InputMap.action_add_event("ui_accept",pad(JOY_BUTTON_A))	# As main.gd does.
	paper.command.connect(host)
	paper.pin_at.connect(func(uv:Vector2) -> void:
		marks.append([uv.x,uv.y])
		paper.draw_marks())
	root.add_child(paper)
	await process_frame
	# The nights in the station.
	require(not paper.open_town and paper.areas==BEFORE and paper.spots==Paper.PIN_SPOTS,"Four places unless the host says otherwise")
	for place in PLACES:
		marks = [[Paper.TOWN_SPOTS[place].x,Paper.TOWN_SPOTS[place].y]]
		require(recorded()==(place if BEFORE.has(place) else "other"),"An ordinary night on "+place)
	marks = []
	paper.document("map",marks)
	paper.toggle_read()
	await process_frame
	var row := buttons()
	require(row.keys()==ROW.keys() and paper.reader.size==Vector2(976,484),"The one row of the ordinary nights")
	for place in row: require(Rect2(row[place].position,row[place].size)==ROW[place],"Place of the button "+place)
	require(row.Cider.text=="Pin Cider" and row["Pine Rest"].text=="Pin Pine Rest" and row.last.text=="No marks yet","Captions of the ordinary nights")
	# The night outside.
	paper.open_town = true
	require(paper.areas.keys()==PLACES.keys() and paper.spots.keys()==PLACES.keys() and Paper.TOWN_NAMES==PLACES,"Ten places")
	for place in BEFORE: require(PLACES[place]==Shift.MAP_POINTS[place],"The same name in every night for "+place)
	paper.document("map",marks)
	await process_frame
	var start:Vector2 = (paper.cursor-paper.sheet.position)/paper.sheet.size
	marks.append([start.x,start.y])
	require(recorded()=="other","The pencil starts beside every place")
	marks.clear()
	for place in PLACES:
		paper.map_pin(paper.sheet.position+paper.sheet.size*paper.spots[place])
		require(recorded()==place,"A mark on the paper at %s counts for %s"%[place,recorded()])
	paper.draw_marks()
	await process_frame
	await picture("map-ten-pins")
	marks.clear()
	paper.draw_marks()
	paper.toggle_read()
	await process_frame
	row = buttons()
	require(row.keys()==["last"]+PLACES.keys(),"A button for every place")
	await picture("reader-no-marks")
	var ways := {"mouse":null,"Enter":key(KEY_ENTER),"A":pad(JOY_BUTTON_A)}
	for way in ways:
		for place in PLACES:
			var b:Button = row[place]
			require(b.text=="Pin "+PLACES[place],"Caption before the pin, %s: %s"%[place,b.text])
			b.grab_focus()
			var press:InputEvent = ways[way] if ways[way] else click(b)
			await tap(press)
			require(recorded()==place and marks.size()==1,"%s sets the pin at %s"%[way,place])
			require(b.text=="Lift "+PLACES[place] and row.last.text=="Lift last (1)","Caption with the pin, %s: %s"%[place,b.text])
			require(root.gui_get_focus_owner()==b,"%s keeps its place on %s"%[way,place])
			await tap(press)
			require(recorded()=="none","%s lifts the pin at %s"%[way,place])
	await reach("arrow keys without a mark",[KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT].map(key))
	for place in ["School","Kit"]: host("pin|"+place)
	await reach("arrow keys",[KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT].map(key))
	paper.use_pad = true
	await reach("D-pad",[JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT].map(pad))
	paper.use_pad = false
	row.Bench.grab_focus()
	await process_frame
	await picture("reader-two-marks")
	row.last.grab_focus()
	await tap(key(KEY_ENTER))
	require(recorded()=="School" and marks.size()==1,"Lift last leaves the older mark")
	paper.flip_card()
	paper.flip_card()
	await process_frame
	require(paper.reading and buttons().size()==11 and buttons().School.text=="Lift Bellwether Elementary","The road card and back")
	paper.toggle_read()
	await process_frame
	require("a lane down to the river" in paper.typescript.text,"The lane in large print")
	paper.close()
	require(paper.open_town,"Putting the map down does not change the night")
	paper.open_town = false
	require(paper.areas==BEFORE and paper.spots==Paper.PIN_SPOTS,"Back to four places")
	paper.queue_free()
	await process_frame
	print("Town pins • %d checks, %d failures."%[checks,failures])
	quit(int(failures>0))
