extends "res://ui/skin.gd"
## A single sheet of paper can be examined, dragged or pinned. The physical wall reads the same coordinates.
signal changed_notes(text:String)
signal pin_at(uv:Vector2)
signal approach_at(id:String)
signal crossed(id:String,share:float)
signal stroke(speed:float)
const NoteKeys = preload("res://ui/note_keys.gd")
const NameRow := preload("res://ui/name_row.gd")
const Shift := preload("res://sim/shift.gd")
const RoadCard := preload("res://art/road_card.gd")
const COUNTY := ["map","crossings"]
const TRACES := ["","E1","E2","E4","D2"]
var road_flap:Button
var trace_controls:Dictionary
var trace:=""
var typescript:Label
var map_view:={}

const CARDS := ["timecard","timecard_late"]
const JOURNAL := preload("res://art/journal.png")
const STOCK := preload("res://ui/paper.gdshader")
const LIGHT := preload("res://ui/page_light.gdshader")
const DEPTH := preload("res://ui/depth.gdshader")
const CARD := preload("res://ui/card.gdshader")
const RELIEF := preload("res://ui/paper_relief.png")
## Where each page has been folded, down it and across it. The print carries
## the same creases, see "folds" in tools/map.
const CREASES := {
	"map":[[.25,.5,.75],[.4995]],"crossings":[[.3367,.6647],[.75]],"directory":[[],[.5125]],
	"archive":[[.4913],[.2575,.755]],"roster":[[],[.713]],"gates":[[.5367],[.4795]],
	"pairs":[[.5143],[.7555]],"routes":[[.34,.6603],[]],"inquest":[[.5337],[.3695,.697]],
	"relief":[[],[.552]],"carbon":[[],[.522]],"carbon_named":[[],[.522]],
}
const PHOTOGRAPHS := ["photo","photo_late","wren","wren_late"]
const PRINTS := ["photo","photo_late"]
const Glass := preload("res://art/exchange_glass.gd")
const AIM_MARKS := Glass.POINTS
# UV regions refer to the same negative in both versions of the exchange print.
const STEPS := Rect2(.191,.252,.238,.608)
const TREE := Rect2(.023,.089,.168,.592)
const WINDOWS := Rect2(.579,.260,.412,.290)
var approach := "none"
var route_choices := {}
var routing := false
var sheet:TextureRect
var light:ColorRect	# What the lamp does to the page. Gone with high contrast.
var behind:ColorRect
## High contrast keeps every page flat and evenly lit.
var plain := false
## Whoever reads along behind the chair, from nobody to one. See the director.
var company := 0.
var _breath := 0.
var rest:=Rect2(171,32,938,625)
var zoom_factor := 1.0
var pins := []
var dragging := false
var drag_start := Vector2.ZERO
var origin := Vector2.ZERO
var editor:TextEdit
var journal_rows:VBoxContainer
var journal_toggle:Button
var journal_write:Button
var note_keys:NoteKeys
var note_heading:Label
var journal_scroll:ScrollContainer
var journal_heading:Label
var journal_time:Label
var journal_task:Label
var journal_point:Label
var journal_size:=18
var journal_last:=""
var journal_count:=0
var journal_help:Label
var log_voices := false
var log_history := []
var log_lines := []
## Tonight's names as they stand on the clipboard, oldest first.
var names := []
var holds := true
var use_key := KEY_E
var reading := false
var transcript:Panel
var reader:ScrollContainer
var instructions:Label
var use_pad := false:
	set(value):
		if value==use_pad: return
		use_pad=value
		if active=="notes" and is_instance_valid(journal_help):
			journal_help.text=_journal_hint()
var paper_toggle:Button
var transcript_scale := 22
const BINDER := ["roster","routes","gates","pairs","inquest","relief"]
const INDEX := ["carbon","wren","booth","sol"]
const FILE_LABELS := ["Carbon 2","Motel","Line 52174","Packing"]
const IMPRINTS := {"carbon":"carbon_named","wren":"wren_late","sol":"sol_late"}
const CHANGES := {"carbon":"names_saved","wren":"child_home","sol":"word_delivered"}
const EVIDENCE := INDEX + ["carbon_named","wren_late","sol_late"]
const SHEETS := CARDS + ["archive","photo","photo_late","directory","map","crossings","duty"] + BINDER + EVIDENCE
const TABS := ["Roster","Routes","Spillway","Lines","Inquest","Relief"]
const PIN_SPOTS := {"Pine Rest":Vector2(0.64,0.38),"Cider":Vector2(0.537,0.50),"Quarry":Vector2(0.57,0.754),"Ridge":Vector2(0.506,0.235)}
# Both surveys and the transcript use the same index. Include the lettering
# as well as the structures, e.g. Cider's title below the field truss.
const MAP_PIN_AREAS := {
	"Cider":Rect2(.477,.43,.123,.135),
	"Quarry":Rect2(.49,.69,.15,.11),
	"Ridge":Rect2(.42,.145,.30,.155),
	"Pine":Rect2(.607,.30,.143,.11),
}
var transcripts:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/transcripts.json"))
var cursor := Vector2(640,345)
var aim := Vector2(640,345)	# Of the flashlight, when nothing else is on.
var reticle:Node2D
var aperture:Control
const BOUNDS := Rect2(135,32,1010,625)

func _init() -> void:
	use_top_margin=true

func close() -> void:
	note_keys=null
	active = ""
	reading = false
	dragging = false
	reticle = null
	aperture = null
	light = null
	behind = null
	approach = "none"
	routing = false
	route_choices={}
	clear()

func _backdrop(alpha:float) -> void:
	if plain:
		shade(alpha)
		return
	behind = fill(self,Rect2(-2500,-1600,6400,4000),Color.WHITE)
	behind.material = ShaderMaterial.new()
	behind.material.shader = DEPTH

func _lamp_over(parent:Node,frame:Rect2,page:Rect2) -> void:
	if plain: return
	light = fill(parent,frame,Color.WHITE)
	light.material = ShaderMaterial.new()
	light.material.shader = LIGHT
	light.material.set_shader_parameter("field",_corners(frame))
	light.material.set_shader_parameter("aim",aim)
	_laid(page)

static func _corners(box:Rect2) -> Vector4:
	return Vector4(box.position.x,box.position.y,box.size.x,box.size.y)

## In the dark somebody has to hold a flashlight to the page. It follows the
## pointer a little late, or the pencil when playing with a controller.
func _hold_light(dt:float) -> void:
	if not light: return
	var to := Vector2(640,330)
	if not use_pad: to = get_local_mouse_position().clamp(light.position,light.position+light.size)
	elif reticle and reticle.visible: to = cursor
	aim = aim.lerp(to,1.-exp(-9.*dt))
	light.material.set_shader_parameter("aim",aim)
	_breath += dt
	var come := smoothstep(0.,1.,company)
	light.material.set_shader_parameter("beside",Vector3(lerpf(.20,.53,come)+.004*sin(_breath*.83),
		lerpf(.80,.43,come)+.006*sin(_breath*1.37),smoothstep(0.,.45,company)))
	if behind:
		var mat:ShaderMaterial = behind.material
		mat.set_shader_parameter("origin",position)
		mat.set_shader_parameter("size",scale.x)
		mat.set_shader_parameter("frame",get_viewport_rect().size)

## The lamp stays where it is. The page moves under it.
func _laid(page:Rect2) -> void:
	if not light: return
	var place := _corners(page)
	light.material.set_shader_parameter("page",place)
	if behind: behind.material.set_shader_parameter("page",place)
	if is_instance_valid(sheet) and sheet.material: sheet.material.set_shader_parameter("page",place)

func _stock(id:String) -> ShaderMaterial:
	if plain: return null
	var mat := ShaderMaterial.new()
	mat.shader = STOCK
	mat.set_shader_parameter("relief",RELIEF)
	mat.set_shader_parameter("rest",rest.size)
	var creases:Array = CREASES.get(id,[[],[]])
	for side in 2:
		var at := Vector3.ONE*-9.
		for i in creases[side].size(): at[i] = creases[side][i]
		mat.set_shader_parameter("across" if side else "down",at)
	if id in PHOTOGRAPHS: mat.set_shader_parameter("gloss",.42)
	if id in PHOTOGRAPHS or id in CARDS: mat.set_shader_parameter("limp",.45)
	return mat

## A tab beside the page is cut from card and lies under the same lamp.
func _index(tab:Button) -> Button:
	if plain: return tab
	tab.material = ShaderMaterial.new()
	tab.material.shader = CARD
	tab.material.set_shader_parameter("relief",RELIEF)
	tab.material.set_shader_parameter("corner",tab.position)
	tab.material.set_shader_parameter("size",tab.size)
	return tab

func _mount_print(texture:Texture2D) -> void:
	# Leave the notices above the print and prevent the zoomed sheet from
	# taking clicks through the command strip or a page tab.
	var frame := Rect2(0,32,1280,625)
	if active in COUNTY:
		frame = BOUNDS
	elif active in BINDER or active in EVIDENCE or active in CARDS:
		frame = Rect2(112,32,1168,625)
	aperture = Control.new()
	aperture.clip_contents = true
	aperture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(aperture,self,frame)
	# Keep all pan, save and aiming coordinates in the original page space.
	var plane := Node2D.new()
	plane.position = -frame.position
	aperture.add_child(plane)
	sheet = picture(plane,texture,rest)
	sheet.material = _stock(active)
	_lamp_over(plane,frame,rest)
	if active == "map" or active in PRINTS:
		# A drawing on the parent is hidden under the opaque sheet. This
		# sibling stays above its marks, including an active route trace.
		reticle = Node2D.new()
		reticle.visible = false
		reticle.draw.connect(_draw_aim)
		plane.add_child(reticle)

func document(id:String,marks:Array,routes:Dictionary={},route:String="none") -> void:
	close()
	approach=route
	route_choices=routes.duplicate()
	routing=id in PRINTS and not routes.is_empty()
	active = id
	pins = marks
	_backdrop(.80)
	var texture = load("res://art/"+id+".png")
	zoom_factor = 1
	rest=Rect2(171,32,938,625)
	if active in CARDS or active=="duty":
		rest.size.x=625.0*texture.get_width()/texture.get_height()
		rest.position.x=640.-rest.size.x*.5
	_mount_print(texture)
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet.gui_input.connect(paper_input)
	fill(self,Rect2(-2000,662,5500,1200),Color("111817") if plain else Color("0a0f0fd0"))
	button(self,"zoom_out","−",Rect2(46,672,42,36),"dark",22,true)
	button(self,"zoom_in","+",Rect2(94,672,42,36),"dark",21,true)
	instructions = label(self,"",Rect2(144,664,782,50),16,CREAM,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	paper_toggle = button(self,"read","Read text  [T]",Rect2(940,672,157,36),"dark",17,true)
	button(self,"close","Put down",Rect2(1112,672,125,36),"dark",17,true)
	transcript = card(self,Rect2(111,32,1058,625),DARK,4)
	var stack := scroll_stack(transcript,Rect2(41,33,976,484 if id=="map" or routing else 560))
	reader = stack.get_parent()
	typescript=label(stack,transcripts.get(id,""),Rect2(0,0,945,420),transcript_scale,CREAM,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	if id=="map":
		var last_pin:=button(transcript,"pin|last","",Rect2(41,548,168,46),"dark",20,true)
		last_pin.add_theme_color_override("font_disabled_color",Color("a5afa8"))
		for index in PIN_SPOTS.size():
			var area:String = PIN_SPOTS.keys()[index]
			button(transcript,"pin|"+area,"Pin "+area,Rect2(221+index*202,548,190,46),"dark",20,true)
	if routing:
		var index:=0
		for key in route_choices:
			var aim:String = key.trim_prefix("approach:")
			button(transcript,"aim|"+aim,route_choices[key],Rect2(41+index*325,548,313,46),"dark",18,true)
			index+=1
	transcript.visible = false
	if id in COUNTY: _county_tabs()
	if id in BINDER:
		# Tabs are siblings of the paper. Panning a large sheet never hides them.
		for i in BINDER.size():
			var here:bool = BINDER[i] == active
			var tab := button(self,"page|"+BINDER[i],"%d  %s"%[i+1,TABS[i]],Rect2(6,114+i*59,100,52),"primary" if here else "paper",16,true)
			tab.position.x = 7 if here else 3
			_index(tab)
			if here: first = tab
		if use_pad: focus_first()
	elif use_pad and active!="map" and not routing:
		# A opens the large-print version on ordinary sheets. Aiming at a
		# crossing or photograph instead reserves A for the pencil.
		paper_toggle.grab_focus()
	draw_marks()
	# Start clear of every actionable landmark. A single confirm should never
	# supply the right bridge without the dispatcher moving the pencil.
	cursor = sheet.position+sheet.size*Vector2(.41,.59) if id=="map" else BOUNDS.get_center()
	_move_aim()

func _county_tabs()->void:
	# This tab and the pencil marks never supply a pin to the simulation.
	# Turning the small inspection card over preserves the previous zoom.
	road_flap=button(self,"road_card","",Rect2(9,201,122,81),"paper",17,true)
	if active!="map": return
	label(self,"TRACE",Rect2(1157,119,102,34),15,AMBER,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	trace_controls={}
	for i in TRACES.size():
		var key:String=TRACES[i]
		var b:=_index(button(self,"road|"+key,"None" if key=="" else key,Rect2(1165,159+56*i,88,49),"paper",18,true))
		trace_controls[key]=b
	_choose_trace()
	hints()

func _choose_trace()->void:
	if active!="map": return
	var text:String=transcripts.map
	if trace!="": text=trace+"     "+RoadCard.DESCRIPTIONS[trace]+"\n\n"+text
	typescript.text=text
	for code in trace_controls:
		var chosen:bool=code==trace
		var b:Button=trace_controls[code]
		b.add_theme_stylebox_override("normal",flat(Color("753023") if chosen else Color("cfc5ac"),2,2))
		b.add_theme_color_override("font_color",CREAM if chosen else INK)
		b.text=("• " if chosen else "")+("None" if code=="" else code)

func choose_trace(code:String)->void:
	if active!="map" or code not in TRACES: return
	trace=code
	_choose_trace()
	draw_marks()
	if reading:
		reader.scroll_vertical=0
	# On the paper itself A pins the map. The reader keeps its button focus.
	elif get_viewport().gui_get_focus_owner():
		get_viewport().gui_get_focus_owner().release_focus()

func flip_card()->void:
	if active not in COUNTY: return
	var text_first:=reading
	if active=="map":
		map_view={"zoom":zoom_factor,"pan":sheet.position,"cursor":cursor,"scroll":reader.scroll_vertical}
		document("crossings",pins)
	else:
		document("map",pins)
		change_zoom(map_view.get("zoom",1.))
		sheet.position=map_view.get("pan",sheet.position)
		cursor=map_view.get("cursor",cursor)
		confine()
	if text_first:
		toggle_read()
		if active=="map": reader.set_deferred("scroll_vertical",int(map_view.get("scroll",0)))
	hints()

func county_input(key:int,pad:int)->bool:
	if active not in COUNTY: return false
	if key==KEY_Q or (not reading and pad==JOY_BUTTON_DPAD_UP):
		send("road_card")
		return true
	if active!="map": return false
	var delta:=0
	if not reading and (key==KEY_LEFT or pad==JOY_BUTTON_DPAD_LEFT): delta=-1
	if not reading and (key==KEY_RIGHT or pad==JOY_BUTTON_DPAD_RIGHT): delta=1
	if delta!=0:
		send("road|"+TRACES[posmod(TRACES.find(trace)+delta,TRACES.size())])
		return true
	if key>=KEY_0 and key<=KEY_4:
		send("road|"+TRACES[key-KEY_0])
		return true
	return false

static func original(id:String) -> String:
	return str(IMPRINTS.find_key(id)) if id in IMPRINTS.values() else id

static func latest(id:String,flags:Dictionary) -> String:
	var base:=original(id)
	if CHANGES.has(base) and flags.get(CHANGES[base],false):
		return IMPRINTS[base]
	return base

func add_file_tabs(flags:Dictionary,previous:Dictionary) -> void:
	if active not in EVIDENCE: return
	var original_id:=original(active)
	var current:=latest(original_id,flags)
	for i in INDEX.size():
		var id:String=INDEX[i]
		var selected:=original_id==id
		var printed:String=FILE_LABELS[i]
		if previous.has(id) and not previous.has(latest(id,flags)): printed+=" *"
		var tab:=_index(button(self,"supplement|"+id,printed,Rect2(5 if selected else 2,144+58*i,103,51),"primary" if selected else "paper",16,true))
		if selected: first=tab
	if current!=original_id and previous.has(original_id):
		var historical:=active==original_id
		button(self,"revision|"+(current if historical else original_id),"Current" if historical else "Earlier",Rect2(4,415,103,49),"dark",16,true)
		label(self,"Filed at" if historical else "Changed",Rect2(3,478,104,28),15,AMBER,MONO,HORIZONTAL_ALIGNMENT_CENTER)
		label(self,previous[active],Rect2(3,504,104,28),15,CREAM,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	if use_pad: focus_first()

func card_copy() -> void:
	var early:=active=="timecard"
	first=button(self,"card_copy|"+("timecard_late" if early else "timecard"),"Current" if early else "Earlier",Rect2(5,297,101,54),"dark",17,true)
	if use_pad: focus_first()

func toggle_read() -> void:
	reading = not reading
	transcript.visible = reading
	sheet.visible = not reading
	if light: light.visible = not reading
	hints()
	if reading: reader.scroll_vertical = 0
	paper_toggle.grab_focus()
	_move_aim()

func restore_reader(view:Dictionary) -> void:
	# Reflow before restoring the scroll offset. Earlier saves used the
	# current text size and reset the pencil to a neutral point.
	if view.get("transcript_scale") is int:
		transcript_scale = clampi(view.transcript_scale,18,36)
		typescript.add_theme_font_size_override("font_size",transcript_scale)
	if reticle and view.get("paper_cursor") is Vector2 and view.paper_cursor.is_finite():
		cursor = view.paper_cursor
		_move_aim()

func update_approach(route:String,receiving:bool) -> void:
	if active not in PRINTS: return
	approach=route
	routing=receiving
	for b in actions:
		var code:String=b.get_meta("command","")
		if code.begins_with("aim|"): b.visible=routing
	draw_marks()
	hints()

func pin_index(area:String) -> int:
	# An area may have several marks at different magnifications. Match
	# the most recent one, even if it is far from the canonical pin.
	if area=="last": return pins.size()-1
	if not PIN_SPOTS.has(area): return -1
	var bounds:Rect2=MAP_PIN_AREAS["Pine" if area=="Pine Rest" else area]
	for i in range(pins.size()-1,-1,-1):
		if bounds.has_point(Vector2(pins[i][0],pins[i][1])): return i
	return -1

func _pin_labels() -> void:
	for b in actions:
		var command_id:String=b.get_meta("command","")
		if not command_id.begins_with("pin|"): continue
		var area:=command_id.trim_prefix("pin|")
		if area=="last":
			if pins.is_empty() and b.has_focus(): paper_toggle.grab_focus()
			b.text="No marks yet" if pins.is_empty() else "Lift last (%d)"%pins.size()
			b.disabled=pins.is_empty()
			b.focus_mode=Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL
			b.mouse_default_cursor_shape=Control.CURSOR_ARROW if b.disabled else Control.CURSOR_POINTING_HAND
		else:
			b.text=("Lift " if pin_index(area)>=0 else "Pin ")+area

func draw_marks() -> void:
	if active!="map" and active not in PRINTS: return
	for child in sheet.get_children():
		sheet.remove_child(child)
		child.queue_free()
	if active in PRINTS:
		if AIM_MARKS.has(approach):
			var spot := Glass.bounds(approach)
			var mark := picture(sheet,Glass.WAX,Rect2(spot.position*sheet.size,spot.size*sheet.size))
			mark.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		return
	_pin_labels()
	if trace!="": sheet.add_child(RoadCard.new(trace))
	for marker in pins:
		var pos := Vector2(marker[0],marker[1])*sheet.size
		var pin := card(sheet,Rect2(pos-Vector2(8,8),Vector2(16,16)),Color("a52a17"),9,4)
		fill(pin,Rect2(4,3,5,4),Color("ffab80"))

func map_pin(point:Vector2) -> void:
	if not aperture.get_rect().has_point(point) or not sheet.get_rect().has_point(point): return
	var uv:=(point-sheet.position)/sheet.size
	if active in PRINTS and routing:
		var route:="miss"
		if STEPS.has_point(uv) or TREE.has_point(uv): route="orchard"
		elif WINDOWS.has_point(uv): route="meter"
		approach_at.emit("none" if route==approach else route)
		return
	if active!="map": return
	pin_at.emit(uv)
	draw_marks()

func paper_input(event:InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			if dragging:
				# Click positions belong to the sheet at event time. Querying the
				# current OS cursor here can pick up a later queued motion.
				drag_start = event.position+sheet.position
				origin = sheet.position
			elif drag_start.distance_to(event.position+sheet.position) < 5:
				map_pin(event.position+sheet.position)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			change_zoom(1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.8,event.position+sheet.position)
	elif event is InputEventMouseMotion and dragging:
		sheet.position = origin+event.position+sheet.position-drag_start
		confine()

func change_zoom(factor:float, anchor:Vector2=Vector2(640,345)) -> void:
	if reading:
		transcript_scale = clampi(transcript_scale+(2 if factor>1 else -2),18,36)
		reader.get_child(0).get_child(0).add_theme_font_size_override("font_size",transcript_scale)
		return
	if not is_instance_valid(sheet):
		return
	var old := zoom_factor
	zoom_factor = clampf(zoom_factor*factor,1,4.2)
	sheet.position = anchor+(sheet.position-anchor)*zoom_factor/old
	sheet.size = rest.size*zoom_factor
	confine()
	draw_marks()

func confine() -> void:
	sheet.position = sheet.position.clamp(rest.end-sheet.size,rest.position)
	_laid(sheet.get_rect())

func hints() -> void:
	if use_pad:
		instructions.text = ("LB/RB  Text size     Stick  Scroll" if reading else "LB/RB  Zoom     R  Pan")
		if active=="map" and not reading: instructions.text += "     L  Aim    A  Pin"
	else:
		instructions.text = ("+ / −  Text size      Wheel  Scroll" if reading else "Wheel  Zoom      Drag to pan")
		if active=="map" and not reading: instructions.text += "      Click to pin"
	if active in PRINTS and (routing or AIM_MARKS.has(approach)):
		var current:String = {"orchard":"Front steps","meter":"Office windows"}.get(approach,"No approach marked")
		if routing and not reading:
			var control:="LB/RB  Zoom    R  Pan    L  Aim    A  Mark" if use_pad else "Wheel  Zoom    Drag to pan    Click the approach"
			instructions.text=control+"    /    "+current
		else:
			# Once the crew has left, its mark is still visible in large print.
			instructions.text+="    /    "+("Crew approach  " if routing else "Marked  ")+current
	if active in COUNTY:
		road_flap.text=("Road card" if active=="map" else "Road map")+("\nD-pad ↑" if use_pad and not reading else ("" if use_pad else "\n[Q]"))
		# In text mode arrows belong to the focus graph and the transcript.
		if active=="map" and not reading: instructions.text+="    D-pad ← →  Trace" if use_pad else "    ← →  Trace"
	if active in BINDER or active in EVIDENCE: instructions.text += "     D-pad  Pages" if use_pad else "     ← / →  Pages"
	paper_toggle.text = ("View paper" if reading else "Read text")+("  [Y]" if use_pad else "  [T]")

func _process(dt:float) -> void:
	if not is_visible_in_tree(): return
	_hold_light(dt)
	if active=="notes" and is_instance_valid(journal_scroll):
		if note_keys and note_keys.visible:
			note_keys.advance(dt,device,dead_zone)
		else:
			stick_scroll(journal_scroll,dt*stick_axis(JOY_AXIS_RIGHT_Y)*550)
		return
	if active not in SHEETS: return
	hints()
	var pan := Vector2(stick_axis(JOY_AXIS_RIGHT_X),stick_axis(JOY_AXIS_RIGHT_Y))
	var stick := Vector2(stick_axis(JOY_AXIS_LEFT_X),stick_axis(JOY_AXIS_LEFT_Y))
	if reading:
		_move_aim()
		stick_scroll(reader,dt*(pan.y+stick.y)*580)
		return
	if pan!=Vector2.ZERO:
		sheet.position -= pan*dt*700
		confine()
	if reticle and stick!=Vector2.ZERO:
		cursor += stick*dt*500
	_move_aim()

func _move_aim() -> void:
	if not reticle: return
	reticle.visible = use_pad and (active=="map" or routing) and not reading
	var visible_paper := sheet.get_rect().intersection(aperture.get_rect())
	cursor = cursor.clamp(visible_paper.position+Vector2.ONE,visible_paper.end-Vector2.ONE)
	reticle.position = cursor

func _draw_aim() -> void:
	reticle.draw_circle(Vector2.ZERO,11,Color.BLACK,false,4,true)
	reticle.draw_circle(Vector2.ZERO,11,CREAM,false,2,true)
	reticle.draw_circle(Vector2.ZERO,4,Color.BLACK,true,-1,true)
	reticle.draw_circle(Vector2.ZERO,3,RED,true,-1,true)

func journal(notes:String,history:Array,objective:String,time:String,typing:bool,reference:Array=[],lines:Array=[],voices:bool=false,bookmark:Dictionary={}) -> void:
	close()
	active = "notes"
	_backdrop(.65)
	var box := "paper" if plain else "pencil"
	var book := card(self,Rect2(115,64,1050,587),PAPER,6)
	picture(book,JOURNAL,Rect2(0,0,1050,587)).texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	journal_time = label(book,"DISPATCH   /   "+time,Rect2(43,22,452,45),19,INK,MONO)
	journal_heading = label(book,"SHIFT LOG",Rect2(562,23,260,42),20,INK,MONO)
	log_history = history
	log_lines = lines
	log_voices = voices
	journal_toggle = button(book,"listen_log","Voices",Rect2(830,26,178,39),box,17,true)
	journal_task = label(book,objective,Rect2(43,78,450,96),22,Color("7e2823"),BOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	note_heading=label(book,"PERSONAL NOTES",Rect2(43,207,165,24),15,INK,MONO)
	journal_write=button(book,"write_notes","Write",Rect2(216,200,96,38),box,17,true)
	var copy := button(book,"review|duty","Duty form",Rect2(323,200,165,38),box,17,true)
	# A direct path across the fold keeps arrow and D-pad navigation
	# clear of the text editor when reading the filed copy.
	journal_toggle.focus_neighbor_left=journal_toggle.get_path_to(copy)
	copy.focus_neighbor_right=copy.get_path_to(journal_toggle)
	editor = TextEdit.new()
	# The journal has an explicit Write action. Moving the D-pad between
	# the log and the tabs must never divert the next arrows into typing.
	editor.focus_mode=Control.FOCUS_CLICK
	editor.text = notes.left(NoteKeys.LIMIT)
	_note_status()
	editor.placeholder_text = "Write here…"
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.add_theme_stylebox_override("normal",flat(Color("eee6cd44") if plain else Color.TRANSPARENT,1))
	editor.add_theme_stylebox_override("focus",flat(Color("f9f1d955") if plain else Color("fdf6e01c"),1))
	editor.add_theme_font_override("font",MONO)
	editor.add_theme_font_size_override("font_size",journal_size)
	editor.add_theme_color_override("font_color",Color("13395b"))
	editor.add_theme_color_override("font_placeholder_color",Color("515955"))
	editor.add_theme_color_override("caret_color",INK)
	editor.add_theme_color_override("selection_color",Color("9fbaaf"))
	var rows:=ceili(reference.size()/3.0) if reference.size()>4 else 1
	place(editor,book,Rect2(43,248,445,284-(rows-1)*39))
	editor.text_changed.connect(_note_changed)
	for i in mini(reference.size(),9):
		var key:String = reference[i]
		var caption:String = {"timecard":"Time card","roster":"Field binder","archive":"Exhibit B","directory":"Phone book","map":"County map","evidence":"Effects file","photo":"Exchange print"}.get(key,key.capitalize())
		var pos:=Rect2(43+i*113,537,108,36)
		if reference.size()>4:
			pos=Rect2(43+(i%3)*150,537-(rows-1-i/3)*39,145,36)
		button(book,"review|"+key,caption,pos,box,15,true)
	journal_rows = scroll_stack(book,Rect2(561,80,455,397),14)
	journal_scroll = journal_rows.get_parent()
	button(book,"notes_smaller","A−",Rect2(561,504,72,42),box,20,true)
	journal_point=label(book,str(journal_size),Rect2(633,504,65,42),17,INK,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	button(book,"notes_larger","A+",Rect2(698,504,72,42),box,20,true)
	_fit_task()
	refresh_log(bookmark)
	first = button(book,"close","Close log",Rect2(842,504,167,42),box,19,true)
	_thread_names()
	# Append on a fresh visit. A restored bookmark takes precedence.
	editor.set_caret_line(editor.get_line_count()-1)
	editor.set_caret_column(editor.get_line(editor.get_caret_line()).length())
	if typing: editor.grab_focus()
	else: focus_first()
	_lamp_over(self,book.get_rect(),book.get_rect())
	journal_help=footer(_journal_hint())
	editor.focus_entered.connect(_writing_hint)
	editor.focus_exited.connect(_writing_hint)
	if not bookmark.is_empty():
		var at=bookmark.get("caret")
		if at is Vector2i:
			editor.set_caret_line(clampi(at.y,0,editor.get_line_count()-1))
			editor.set_caret_column(clampi(at.x,0,editor.get_line(editor.get_caret_line()).length()))
		if bookmark.get("notes_y") is float:
			editor.set_deferred("scroll_vertical",maxf(0.,bookmark.notes_y))
		var key=bookmark.get("tab","")
		for b in actions:
			if b.get_meta("command")==key:
				b.grab_focus()
				break
		_take_up(str(key))
		if bookmark.get("note_keys") is Dictionary:
			write_notes(true,bookmark.note_keys)

func _note_status()->void:
	var left:=NoteKeys.LIMIT-editor.text.length()
	note_heading.text="PERSONAL NOTES" if left>=100 else ("%d LEFT"%left if left else "NOTEBOOK FULL")
	if note_keys and note_keys.visible: note_keys.queue_redraw()

func _note_changed()->void:
	var excess:=editor.text.length()-NoteKeys.LIMIT
	if excess>0:
		# Clip only the overlong insertion, never lines that were already
		# below the caret. This includes a paste from a physical keyboard.
		var at:=editor.get_caret_column()
		for line in editor.get_caret_line(): at+=editor.get_line(line).length()+1
		var stop:=clampi(at-excess,0,NoteKeys.LIMIT)
		editor.text=editor.text.erase(stop,excess)
		var before:=editor.text.left(stop)
		editor.set_caret_line(before.count("\n"))
		editor.set_caret_column(stop-before.rfind("\n")-1)
	_note_status()
	changed_notes.emit(editor.text)

func write_notes(controller:bool, saved:Dictionary={}) -> void:
	editor.grab_focus()
	if not controller:return
	if not note_keys:
		note_keys=NoteKeys.new()
		journal_write.get_parent().add_child(note_keys)
		note_keys.finished.connect(_keys_closed)
	journal_toggle.hide()
	journal_scroll.hide()
	journal_heading.hide()
	note_keys.open(editor,saved)
	_writing_hint()

func _keys_closed(on_button:bool) -> void:
	journal_toggle.show()
	journal_scroll.show()
	journal_heading.show()
	if on_button: journal_write.grab_focus()
	else: editor.grab_focus()
	_writing_hint()

func note_input(event:InputEvent) -> bool:
	if active!="notes":return false
	if note_keys and note_keys.visible: return note_keys.handle(event)
	var row := get_viewport().gui_get_focus_owner() as NameRow
	if row and row.take(event,use_key):
		journal_scroll.ensure_control_visible(row)
		return true
	if editor.has_focus() and event is InputEventJoypadButton and event.button_index==JOY_BUTTON_A and event.pressed:
		write_notes(true)
		return true
	return false

func _writing_hint()->void:
	if active=="notes" and is_instance_valid(journal_help):
		journal_help.text=_journal_hint()

func _journal_hint()->String:
	if note_keys and note_keys.visible: return NoteKeys.HINT
	var typing:=is_instance_valid(editor) and editor.has_focus()
	if name_at_hand():
		return ("Hold" if holds else "Press")+"  /  Cross out     •     "+("B  /  Close     •     R  Scroll the log     •     LB / RB  Text size" if use_pad else
			"Esc  /  Close     •     Ctrl + / −  Text size")
	if use_pad:
		return "B  /  Close     •     R  Scroll the log     •     LB / RB  Text size"+("     •     D-pad  Done writing" if typing else "")
	if typing: return "Esc  /  Close     •     Ctrl + / −  Text size     •     Shift + Tab  Done writing"
	return "Esc  /  Close     •     Ctrl + / −  Text size     •     Notes are kept with your shift"

func _fit_task() -> void:
	# Long dispatch instructions share a fixed space with the writing area.
	var height:=maxi(journal_size,22)
	while height>22:
		var bounds:=BOLD.get_multiline_string_size(journal_task.text,HORIZONTAL_ALIGNMENT_LEFT,450,height)
		if bounds.y<=90.: break
		height-=1
	journal_task.add_theme_font_size_override("font_size",height)

func journal_status(objective:String,time:String,history:Array) -> void:
	if active!="notes": return
	journal_time.text="DISPATCH   /   "+time
	if journal_task.text!=objective:
		journal_task.text=objective
		_fit_task()
	log_history=history
	# A row about an earlier second can come in below the last one. The page
	# is not turned under a hand that is drawing a line on it.
	if not log_voices and (journal_last!=str(history.back() if not history.is_empty() else "") or journal_count!=history.size()):
		var hand := name_at_hand()
		if not hand or not hand.held: refresh_log()

func journal_zoom(by:int) -> void:
	if active!="notes": return
	var size_now:=clampi(journal_size+by,18,32)
	if size_now==journal_size: return
	journal_size=size_now
	journal_point.text=str(size_now)
	editor.add_theme_font_size_override("font_size",journal_size)
	_fit_task()
	refresh_log()

func journal_place(tab:String="") -> Dictionary:
	if active!="notes": return {}
	var y:=journal_scroll.scroll_vertical
	var mark:={"voices":log_voices,"scroll":y,"tab":tab,"notes_y":editor.scroll_vertical,
		"caret":Vector2i(editor.get_caret_column(),editor.get_caret_line())}
	if note_keys and note_keys.visible and tab=="": mark.note_keys=note_keys.bookmark()
	if tab=="":
		var focused:=get_viewport().gui_get_focus_owner()
		if focused in actions: mark.tab=focused.get_meta("command")
		elif focused is NameRow: mark.tab=focused.get_meta("entry")
	# While reading older testimony keep the same line under the eye, even
	# when a new recording arrives at the front of the live voice log.
	if y>0:
		for row:Control in journal_rows.get_children():
			if row.position.y+row.size.y>y and row.has_meta("entry"):
				mark.entry=row.get_meta("entry")
				mark.offset=y-roundi(row.position.y)
				mark.row_height=roundi(row.size.y)
				break
	return mark

func _restore_log(list:VBoxContainer,mark:Dictionary) -> void:
	if not is_instance_valid(list) or list!=journal_rows or active!="notes": return
	var y:=int(mark.scroll) if mark.get("scroll") is int else 0
	if mark.has("entry") and mark.get("offset") is int:
		for row:Control in list.get_children():
			if row.has_meta("entry") and row.get_meta("entry")==mark.entry:
				var offset:int=mark.offset
				# Reducing type can make the original offset taller than
				# the quote. Keep the same part of that speaker's line.
				if offset>0 and mark.get("row_height") is int and mark.row_height>0:
					offset=roundi(offset*row.size.y/mark.row_height)
					offset=mini(offset,roundi(row.size.y)-1)
				y=roundi(row.position.y)+offset
				break
	journal_scroll.set_deferred("scroll_vertical",maxi(y,0))

func refresh_log(bookmark:Dictionary={}) -> void:
	if active!="notes": return
	var mark:=bookmark if not bookmark.is_empty() else journal_place()
	journal_last=str(log_history.back() if not log_history.is_empty() else "")
	journal_count=log_history.size()
	var hand:=name_at_hand()
	var written:=[] if log_voices else names.duplicate()
	journal_heading.text = "VOICE LOG" if log_voices else "SHIFT LOG"
	journal_toggle.text = "Shift log" if log_voices else "Voices"
	for child in journal_rows.get_children():
		journal_rows.remove_child(child)
		child.queue_free()
	var rows := log_lines if log_voices else log_history
	if rows.is_empty():
		label(journal_rows,"No audio logged." if log_voices else "23:47   Shift opened.",Rect2(0,0,430,36),journal_size,INK,BODY)
	for i in range(rows.size()-1,maxi(rows.size()-251,-1),-1):
		var row = rows[i]
		if log_voices:
			var entry := VBoxContainer.new()
			journal_rows.add_child(entry)
			label(entry,str(row.at)+"   "+str(row.who).to_upper(),Rect2(0,0,430,22),journal_size-3,Color("7e2823"),MONO,HORIZONTAL_ALIGNMENT_LEFT,true)
			label(entry,str(row.words),Rect2(0,0,430,26),journal_size+1,INK,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
		else:
			# The stamp first, then who it was. The newest stands on top.
			while not written.is_empty() and written.back().at>=Shift.read_clock(str(row)):
				_write_name(written.pop_back())
			label(journal_rows,str(row),Rect2(0,0,430,36),journal_size,INK,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
		journal_rows.get_child(-1).set_meta("entry",str(row))
	while not written.is_empty(): _write_name(written.pop_back())
	_thread_names()
	if hand: _take_up(str(hand.get_meta("entry")))
	if mark.get("scroll",0)!=0:
		journal_rows.sort_children.connect(_restore_log.bind(journal_rows,mark),CONNECT_ONE_SHOT)

func _write_name(row:Dictionary) -> void:
	var line := NameRow.new()
	line.holds = holds
	line.write(row.duplicate(),journal_size,430.,plain,BODY)
	line.drawn.connect(crossed.emit)
	line.moving.connect(stroke.emit)
	line.approached.connect(_writing_hint)
	journal_rows.add_child(line)

func _open_names() -> Array:
	return journal_rows.get_children().filter(func(row): return row is NameRow and row.open())

## The name the pencil would go to now, if any.
func name_at_hand() -> NameRow:
	if active!="notes" or not is_instance_valid(journal_rows): return null
	for row in _open_names():
		if row.has_focus() or row.hovered: return row
	return null

func _take_up(entry:String) -> void:
	for row in _open_names():
		if row.get_meta("entry")==entry: row.grab_focus()

## Whoever points at the names on the desk has come for one of them.
func to_names() -> void:
	var open := _open_names()
	if not open.is_empty(): open[0].grab_focus()

## Arrows and the D-pad step from open name to open name and leave out
## everything typed between them.
func _thread_names() -> void:
	if not is_instance_valid(first) or first==journal_toggle: return
	var way := [journal_toggle]+(_open_names() if not log_voices else [])+[first]
	for i in way.size()-1:
		way[i].focus_neighbor_bottom=way[i].get_path_to(way[i+1])
		way[i+1].focus_neighbor_top=way[i+1].get_path_to(way[i])
		if i>0: way[i].focus_neighbor_left=way[i].get_path_to(journal_write)

func toggle_log() -> void:
	if active!="notes": return
	log_voices = not log_voices
	journal_scroll.scroll_vertical = 0
	refresh_log()
	journal_toggle.grab_focus()
