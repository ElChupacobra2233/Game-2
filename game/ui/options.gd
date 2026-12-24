extends "res://ui/skin.gd"
## The bindings and visual preferences belong to the machine, outside either shift.
const Keys := preload("res://controls.gd")
const CATEGORIES := ["Sound","Picture","Look & movement","Accessibility","Keyboard"]
const ROWS := [
	[
		["master","Master volume",0,1,.01],
		["speech","Speech",0,1,.01],
		["ambience","Ambience and music",0,1,.01],
		["effects","Rings and effects",0,1,.01],
		["subtitles","Speech captions"],
		["caption_size","Caption size",18,34,1]
	],[
		["brightness","Brightness",.65,1.8,.05],
		["fullscreen","Full screen"],
		["limit","Frame limit",["Off","30","40","60","90","120","144"]],
		["drawn","3D resolution",["Automatic","100%","90%","80%","70%","60%"]],
		["shadows","Dynamic shadows"],
		["msaa","Edge smoothing"],
		["reflections","Window reflections"],
		["hq_glass","Detailed reflections"],
		["grain","Film grain"]
	],[
		["sensitivity","Mouse sensitivity",.1,3.,.05],
		["look_speed","Controller sensitivity",.2,2.5,.05],
		["dead_zone","Stick dead zone",.04,.4,.01],
		["field","Vertical field of view",50,88,1],
		["sway","Camera movement",0,1,.05],
		["focus","Depth of field"],
		["invert","Invert vertical look"],
		["hands","First-person hands"],
		["hold","Hold buttons down"]
	],[
		["flash_reduce","Reduce flashes"],
		["physical","Physical desk controls"],
		["guide","Show current task"],
		["stay","Keep task on screen"],
		["contrast","High contrast prompts"],
		["subtitles","Speech captions"],
		["caption_size","Caption size",18,34,1],
		["after_hours","Calls after the shift"],
		["pace","Time passes while you sit still"]
	],[]
]
## These have nothing to do in the night that leaves the station. Its clock never
## runs, it jumps, and nobody calls after it.
const OLD_NIGHTS := ["after_hours","pace"]
const HINTS := {
	"master":"Sets the level of every sound in the station.",
	"speech":"Adjusts callers, tape recordings and dispatch radio voices.",
	"ambience":"Adjusts the storm, electrical hum, passing traffic and music.",
	"effects":"Adjusts telephone bells, footsteps, knocks and equipment sounds.",
	"subtitles":"Sound clues still appear if you switch off speech captions.",
	"caption_size":"Preview the size of a spoken line.",
	"brightness":"Adjust until you can see the dark wall behind the desk.",
	"fullscreen":"Switch between a resizable window and the full display.",
	"limit":"Sets a maximum frame rate. Display sync can impose a lower limit.",
	"drawn":"Automatic lowers it while the computer cannot keep up. Menus and paper stay sharp.",
	"shadows":"Turn off moving shadows to reduce the work for the graphics card.",
	"msaa":"Smooths jagged edges on objects in the station.",
	"reflections":"The room in the wet windows and floor. Turning it off helps a slow computer.",
	"hq_glass":"When reflections are on, draw windows and wet floor at a higher resolution.",
	"grain":"A faint layer of noise across the picture.",
	"sensitivity":"Set how far the camera turns when you move the mouse.",
	"look_speed":"Set how fast you turn with the right stick or the arrow keys.",
	"dead_zone":"Increase this if your view drifts or you walk without touching the stick.",
	"field":"A wider angle shows more of the room. Equipment uses a closer view.",
	"sway":"Reduce head movement while walking. Zero removes the walking bob.",
	"focus":"Your eyes adjust. While you look at the desk, the yard outside is out of focus.",
	"invert":"Push forward to look down. Applies to mouse and controller.",
	"hands":"Show your hands at the telephones, the radio, the map and the door.",
	"hold":"Turn off to press once to start and once more to stop.",
	"flash_reduce":"Soften lightning and fluorescent flicker. Storm and power cues remain.",
	"physical":"Turn off for larger phone, radio and terminal buttons.",
	"guide":"What to do next stands small in the corner and comes forward when it changes.",
	"stay":"With guidance on, keep the task visible while moving between calls.",
	"after_hours":"After you quit, the red line keeps its own time. Nothing runs while the game is closed.",
	"pace":"Any movement brings the clock back to normal speed.",
	"contrast":"Larger prompts on a dark background, and papers without shadows."
}
## The same in the night that leaves the station, where something else is true.
const TONIGHT := {
	"master":"Sets the level of every sound.",
	"speech":"Adjusts his voice, the callers and everybody you meet.",
	"ambience":"Adjusts the storm, the water, everything that hums, and the music.",
	"effects":"Adjusts the telephones, your footsteps, knocks and everything you touch.",
	"msaa":"Smooths jagged edges.",
	"reflections":"Show the surroundings reflected in wet windows, floors and water. Off helps a slow computer.",
	"field":"A wider angle shows more of what is around you.",
	"hands":"Show your hands at the telephones, on the map and with what you carry.",
	"hold":"For hurrying, bending down, looking closer and driving. Off: press once to start, once more to stop.",
	"flash_reduce":"Soften lightning and flickering lights.",
	"physical":"Turn off for a larger keypad and a flat map in place of the ones on the desk.",
	"stay":"Keeps what to do next large until it is done. Needs “Show current task” as well."
}
const FPS := [0,30,40,60,90,120,144]
const DRAWN := [0.,1.,.9,.8,.7,.6]
const KEY_PAGE := 4
const SAMPLE := "Desk, this is County. Can you hear me?"
const SAMPLE_TONIGHT := "Stay on the line with me. Somebody’s coming."
const STRIP := Color("111918")
const SURFACE := Color("182220")
const DEPTH := preload("res://ui/depth.gdshader")
var open_town := false	# The night that leaves the station is the one that is played.
var plain := false	# High contrast.
var holds := true	# Off for whoever presses once to start and once to stop.
var film := 0.	# Grain for whatever is held up to the eyes, see film.gdshaderinc.
var room:ColorRect
var category := 0
var options_data:Dictionary
var capture_key := ""
var capture_dialog:Control
var capture_note:Label
var detail:Label
var preview_text:Label
var preview:Panel
var tab_controls:Array[Button]
var widgets:Dictionary
var default_button:Button
var done_button:Button
var column := 7	# Keys one below the other.

func rows_of(page:int) -> Array:
	return ROWS[page].filter(func(row): return not open_town or row[0] not in OLD_NIGHTS)

## Whoever reads a page has the eyes on it. The room behind goes out of focus.
func behind(page:Rect2,level:float=.62) -> void:
	if plain:
		shade(.86)
		return
	room = fill(self,Rect2(-2500,-1600,6400,4000),Color.WHITE)
	room.material = ShaderMaterial.new()
	room.material.shader = DEPTH
	room.material.set_shader_parameter("level",level)
	room.material.set_shader_parameter("page",Vector4(page.position.x,page.position.y,page.size.x,page.size.y))
	_frame_room()

func _frame_room() -> void:
	if not is_instance_valid(room): return
	room.material.set_shader_parameter("origin",position)
	room.material.set_shader_parameter("size",scale.x)
	room.material.set_shader_parameter("frame",get_viewport_rect().size)

func recenter() -> void:
	super()
	_frame_room()

func intercept(event:InputEvent) -> bool:
	if active!="settings" or not visible: return false
	if capture_key!="":
		if event.is_pressed() and not event.is_echo():
			if event is InputEventKey:
				var code:=Keys.physical(event)
				if code in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER]: finish_capture()
				elif open_town and Keys.allowed(code) and Keys.refusal(options_data.keys_map,capture_key,code)!="":
					capture_note.text=Keys.refusal(options_data.keys_map,capture_key,code)
				elif Keys.allowed(code): command.emit("assign|"+str(code))
				else: capture_note.text="That key is reserved. Try a letter or function key, or cancel with Esc or B."
			elif event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_A,JOY_BUTTON_B]:
				finish_capture()
		return event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion
	if not event.is_pressed() or event.is_echo(): return false
	var by:=0
	if event is InputEventKey:
		if event.keycode in [KEY_Q,KEY_PAGEUP]: by=-1
		if event.keycode in [KEY_E,KEY_PAGEDOWN]: by=1
	elif event is InputEventJoypadButton:
		if event.button_index==JOY_BUTTON_LEFT_SHOULDER: by=-1
		if event.button_index==JOY_BUTTON_RIGHT_SHOULDER: by=1
	if by!=0:
		settings(options_data,posmod(category+by,CATEGORIES.size()))
		return true
	return false

func settings(prefs:Dictionary,page:int=0) -> void:
	clear()
	active="settings"
	category=clampi(page,0,CATEGORIES.size()-1)
	options_data=prefs
	capture_key=""
	tab_controls=[]
	widgets={}
	var place_of := Rect2(87,56,1106,608)
	behind(place_of)
	var left:=card(self,place_of,STRIP,3,28)
	fill(left,Rect2(303,0,803,608),SURFACE)
	fill(left,Rect2(0,0,1106,4),Color("ad3e30"))
	label(left,"SETTINGS",Rect2(33,28,266,76),54,CREAM,DISPLAY)
	label(left,"BELLWETHER  /  911",Rect2(36,104,255,24),15,AMBER,MONO)
	for i in CATEGORIES.size():
		var tab:=button(left,"tab|"+str(i),CATEGORIES[i],Rect2(23,168+i*56,257,49),"menu",21)
		if i==category:
			tab.add_theme_stylebox_override("normal",flat(Color("3b3930"),1,13))
			tab.add_theme_color_override("font_color",AMBER)
			fill(left,Rect2(21,168+i*56,4,49),AMBER)
		tab_controls.append(tab)
	label(left,"Q / E     or     LB / RB",Rect2(35,466,252,28),15,PALE,MONO)
	label(left,"Change section",Rect2(35,493,252,30),17,PALE)
	label(left,CATEGORIES[category].to_upper(),Rect2(340,21,598,52),32,CREAM,DISPLAY)
	label(left,"%02d  /  %02d" % [category+1,CATEGORIES.size()],Rect2(934,31,132,30),15,AMBER,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	fill(left,Rect2(340,82,727,1),Color("535d53"))
	if category==KEY_PAGE:
		_key_page(left,prefs.keys_map)
	else:
		var i:=0
		var list:=rows_of(category)
		for row in list:
			var y:=93+i*(42 if list.size()>8 else 48)
			label(left,row[1],Rect2(340,y,319,45),21,CREAM)
			var id:String=row[0]
			var node:Control
			match row.size():
				2:
					node=button(left,"toggle|"+id,"On" if prefs[id] else "Off",Rect2(921,y+3,146,39),"dark",19,true)
					node.set_meta("pref",id)
				3:
					node=button(left,"cycle|"+id,row[2][prefs[id]],Rect2(921,y+3,146,39),"dark",19,true)
				_:
					var value:=label(left,"",Rect2(977,y,90,44),18,AMBER,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
					node=_range(left,id,row,prefs[id],value,y)
			widgets[id]=node
			node.focus_entered.connect(_hint.bind(id))
			node.mouse_entered.connect(_hint.bind(id))
			i+=1
	if category==0:
		preview=card(left,Rect2(341,393,724,77),Color("0a100f"),3,2)
		preview_text=label(preview,SAMPLE_TONIGHT if open_town else SAMPLE,Rect2(8,0,708,77),int(prefs.caption_size),CREAM,BOLD,HORIZONTAL_ALIGNMENT_CENTER,true)
	else: preview_text=null
	detail=label(left,"",Rect2(340,476,729,58),18,PALE,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	fill(left,Rect2(23,538,1044,1),Color("4d5550"))
	default_button=button(left,"defaults","Reset this section",Rect2(23,548,257,46),"plain",19)
	done_button=button(left,"back","Done",Rect2(912,548,155,46),"primary",20,true)
	first=widgets.values()[0]
	_connect_focus()
	focus_first()

func _connect_focus() -> void:
	# A direction on the D-pad always has a clear exit from the slider column.
	for i in tab_controls.size():
		var node:Button=tab_controls[i]
		node.focus_neighbor_top=node.get_path_to(tab_controls[maxi(0,i-1)])
		node.focus_neighbor_right=node.get_path_to(first)
		node.focus_neighbor_bottom=node.get_path_to(tab_controls[i+1] if i+1<tab_controls.size() else default_button)
	var nodes:=widgets.values()
	for i in nodes.size():
		var c:Control=nodes[i]
		var tab:Button=tab_controls[category]
		var top:=i==0 or (category==KEY_PAGE and i==column)
		var bottom:=i==nodes.size()-1 or (category==KEY_PAGE and i==column-1)
		c.focus_neighbor_top=c.get_path_to(tab if top else nodes[i-1])
		c.focus_neighbor_bottom=c.get_path_to(done_button if bottom else nodes[i+1])
		if c is Button:
			c.focus_neighbor_left=c.get_path_to(nodes[i-column] if i>=column and category==KEY_PAGE else tab)
			if category==KEY_PAGE and i<column: c.focus_neighbor_right=c.get_path_to(nodes[mini(i+column,nodes.size()-1)])
	done_button.focus_neighbor_left=done_button.get_path_to(default_button)
	done_button.focus_neighbor_top=done_button.get_path_to(nodes.back())
	default_button.focus_neighbor_right=default_button.get_path_to(done_button)
	default_button.focus_neighbor_top=default_button.get_path_to(tab_controls.back())

func _range(parent:Node,id:String,row:Array,v:float,number:Label,y:int) -> HSlider:
	var slider:=HSlider.new()
	slider.min_value=row[2]
	slider.max_value=row[3]
	slider.step=row[4]
	slider.value=v
	slider.scrollable=false
	slider.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	slider.add_theme_stylebox_override("slider",flat(Color("3d4b46"),2,3))
	slider.add_theme_stylebox_override("grabber_area",flat(Color("b98652"),2,3))
	slider.add_theme_stylebox_override("grabber_area_highlight",flat(AMBER,2,3))
	var focus:=flat(Color("ffffff0a"),3,4)
	focus.set_border_width_all(2)
	focus.border_color=Color("dfb680")
	slider.add_theme_stylebox_override("focus",focus)
	place(slider,parent,Rect2(670,y+5,306,36))
	_number(v,id,number)
	slider.value_changed.connect(func(n:float):
		_number(n,id,number)
		adjustment.emit(id,n)
		if id=="caption_size" and is_instance_valid(preview_text): preview_text.add_theme_font_size_override("font_size",roundi(n))
	)
	return slider

func _number(n:float,id:String,node:Label) -> void:
	match id:
		"field": node.text=str(roundi(n))+"°"
		"caption_size": node.text=str(roundi(n))
		_: node.text=str(roundi(n*100.))+"%"

func _hint(id:String) -> void:
	if not is_instance_valid(detail): return
	detail.text=TONIGHT.get(id,HINTS[id]) if open_town else HINTS[id]
	if id=="caption_size" and category==3:
		detail.text="Affects speech and sound cues. Preview your changes in Sound."

func _key_page(left:Control,keys:Dictionary) -> void:
	var i:=0
	var names:=Keys.labels(open_town)
	column=ceili(names.size()*.5)
	for id in names:
		var x:=340+372*(i/column)
		var y:=(103+49*(i%column)) if column<8 else (94+47*(i%column))
		label(left,names[id],Rect2(x,y,188,43),19,CREAM)
		var node:=button(left,"bind|"+id,Keys.name_of(keys[id]),Rect2(x+183,y,157,40),"dark",17,true)
		node.focus_entered.connect(func():
			if is_instance_valid(detail): detail.text="Select a key to change it. If something else has the new key, the two change places."
		)
		widgets[id]=node
		i+=1

func start_capture(id:String) -> void:
	if not widgets.has(id) or not Keys.STANDARD.has(id): return
	capture_key=id
	capture_dialog=Control.new()
	place(capture_dialog,self,Rect2(-2300,-1500,6000,4000))
	capture_dialog.mouse_filter=Control.MOUSE_FILTER_STOP
	fill(capture_dialog,Rect2(0,0,6000,4000),Color("020607d0"))
	var pop:=card(capture_dialog,Rect2(2618,1734,644,252),DARK)
	label(pop,Keys.labels(open_town)[id].to_upper(),Rect2(32,16,563,64),37,CREAM,DISPLAY)
	capture_note=label(pop,"Press a letter, an arrow or a function key. Cancel with Esc or B on the controller.",Rect2(34,80,576,76),20,CREAM,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	var cancel:=button(pop,"cancel_bind","Cancel",Rect2(223,176,198,46),"dark",20,true)
	cancel.grab_focus()

func finish_capture(swap:String="") -> void:
	if capture_key=="": return
	var id:=capture_key
	capture_key=""
	for child in actions.duplicate():
		if child.get_meta("command","")=="cancel_bind": actions.erase(child)
	capture_dialog.visible=false
	capture_dialog.queue_free()
	for target in widgets: widgets[target].text=Keys.name_of(options_data.keys_map[target])
	widgets[id].grab_focus()
	# The other one may belong to a night that is not on offer.
	var names:=Keys.labels(open_town)
	if names.has(swap): detail.text="“%s” and “%s” exchanged keys." % [names[id],names[swap]]

func update_choice(id:String) -> void:
	if not widgets.has(id): return
	for row in ROWS[category]:
		if row[0]!=id: continue
		if row.size()==3: widgets[id].text=row[2][options_data[id]]
		else: widgets[id].text="On" if options_data[id] else "Off"

func next_choice(id:String) -> void:
	for row in ROWS[category]:
		if row[0]==id: options_data[id]=posmod(options_data[id]+1,row[2].size()) if row.size()==3 else not options_data[id]
