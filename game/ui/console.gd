extends "res://ui/skin.gd"
const CHANNELS := ["155.7","154.3","162.4","150.9"]
const CHANNEL_NAMES := ["COUNTY","FIRE  2","WEATHER","AUX"]
var digits := ""
var digit_label:Label
var current_time:Label
var screen_text:Label
var waiting:Label
var current_options:Dictionary
var history_scroller:ScrollContainer
var last_log := ""
var action_scroller:ScrollContainer
var page:CanvasGroup		# What the beam writes while the tube itself is looked at.
var plain := false		# High contrast: nothing softens the letters.
var steady := false		# Flashes reduced: one page simply takes the place of another.
var _entry := ""
var _stood := 0.		# Seconds since this page was cleared.
var _writing := false

func clear() -> void:
	page = null
	super()

func exit() -> void:
	clear()
	active = ""
	_entry = ""
	digits = ""

func dial() -> void:
	clear()
	active = "dial"
	digits = ""
	shade(0.21)
	var shell := card(self,Rect2(72,93,351,509),Color("b5ae97"),15)
	label(shell,"BELLWETHER    •    LOCAL",Rect2(23,15,303,35),17,Color("3b3c33"),MONO,HORIZONTAL_ALIGNMENT_CENTER)
	var bezel := card(shell,Rect2(30,57,291,67),Color("4d493f"),5,3)
	fill(bezel,Rect2(5,5,281,57),Color("e9e3ce"))
	digit_label = label(bezel,"_   _   _   _",Rect2(0,0,291,65),30,INK,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	for i in range(12):
		var value:String = ["1","2","3","4","5","6","7","8","9","DEL","0","CALL"][i]
		button(shell,"digit|"+value,value,Rect2(30+(i%3)*99,143+int(i/3.0)*70,93,62),"key",18 if value.length()>1 else 29,true)
	button(shell,"close","Hang up",Rect2(30,432,291,47),"dark",19,true)
	focus_first()

func update_digits() -> void:
	if active!="dial": return
	var display := []
	for i in range(4):
		display.append(digits[i] if i<digits.length() else "_")
	digit_label.text = "   ".join(display)

func radio(frequency:String,options:Dictionary) -> void:
	clear()
	active = "radio"
	current_options = options.duplicate()
	shade(0.23)
	var shell := card(self,Rect2(53,70,528,494),Color("232625"),11)
	fill(shell,Rect2(12,10,504,1),Color("575854"))
	label(shell,"VHF  /  BASE STATION",Rect2(28,19,299,29),16,PALE,MONO)
	var bezel := card(shell,Rect2(26,61,476,91),Color("121513"),6,5)
	label(bezel,"CH 0"+str(CHANNELS.find(frequency)+1),Rect2(25,26,83,32),19,AMBER,MONO)
	label(bezel,frequency,Rect2(174,1,212,84),53,AMBER,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	label(bezel,"MHz",Rect2(400,36,70,32),20,AMBER,MONO)
	for i in range(4):
		var id:String = CHANNELS[i]
		var key := button(shell,"tune|"+id,CHANNEL_NAMES[i]+"\n"+id,Rect2(26+i*120,168,114,59),"amber" if frequency==id else "dark",16,true)
		if frequency==id:
			key.add_theme_stylebox_override("normal",flat(Color("674324"),2))
			first = key
	choice_list(shell,options,Rect2(26,245,476,174),"dark",18,46)
	button(shell,"close","Return",Rect2(360,431,142,43),"plain",18,true)
	focus_first()

func radiogram(frequency:String,options:Dictionary) -> void:
	clear()
	active = "radio"
	current_options = options.duplicate()
	var selected := CHANNELS.find(frequency)
	var shell := card(self,Rect2(674,112,539,422),Color("101615f0"),5)
	fill(shell,Rect2(0,0,4,422),Color("c48743"))
	label(shell,"VHF    /    "+CHANNEL_NAMES[selected],Rect2(28,16,285,44),19,AMBER,MONO)
	label(shell,frequency+" MHz",Rect2(290,16,218,44),19,AMBER,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	choice_list(shell,options,Rect2(26,80,486,246),"lamp",19,48)
	button(shell,"close","Step back",Rect2(345,350,167,46),"plain",19,true)
	focus_first()

func telephone(receiver:String,options:Dictionary,number:String="",hands:bool=true) -> void:
	clear()
	active = "call"
	current_options = options.duplicate()
	var choice_height := mini(255,options.size()*52)
	var height := 151+choice_height
	var side := 756 if receiver=="beige" and hands else 45
	var p := card(self,Rect2(side,127,479,height),Color("0f1617ed"),3)
	fill(p,Rect2(0,0,4,height),RED if receiver=="red" else CREAM)
	var title := "LINE  2" if receiver=="red" else "LINE  1"
	label(p,title+"     /     "+(number if number else "INCOMING"),Rect2(25,13,369,40),17,AMBER,MONO)
	card(p,Rect2(437,26,12,12),AMBER,6,3)
	if choice_height>0: choice_list(p,options,Rect2(24,65,432,choice_height),"lamp")
	button(p,"close","Hang up",Rect2(24,height-66,142,44),"primary",18,true)
	focus_first()

func terminal(screen:String, history:Array, options:Dictionary, heading:String="CALL RECORDS") -> void:
	clear()
	active = "crt"
	current_options = options.duplicate()
	shade(0.68)
	var shell := card(self,Rect2(109,49,1062,566),Color("4e4b3f"),25)
	var bezel := card(shell,Rect2(15,14,1032,520),Color("161c19"),23,4)
	var p := card(bezel,Rect2(9,9,1014,502),Color("0d211b"),20,0)
	label(p,"BELLWETHER COUNTY   /   "+heading,Rect2(35,14,622,44),19,GREEN,MONO)
	current_time = label(p,"",Rect2(737,14,240,44),19,GREEN,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	fill(p,Rect2(36,63,941,2),Color("528361"))
	screen_text = label(p,screen,Rect2(35,74,448,236),18,GREEN,MONO)
	screen_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var logs := scroll_stack(p,Rect2(36,334,425,135))
	history_scroller=logs.get_parent()
	add_traffic(history,false)
	choice_list(p,options,Rect2(485,81,493,327),"green",17,41)
	button(p,"close","[ Exit ]",Rect2(820,429,156,41),"green",17,true)
	for i in range(123):
		fill(p,Rect2(22,6+i*4,970,1),Color(0.01,0.06,0.02,0.11))
	fill(shell,Rect2(966,546,20,6),GREEN)
	focus_first()

func decisions(id:String,options:Dictionary,caption:String) -> void:
	clear()
	active = id
	current_options = options.duplicate()
	var p := card(self,Rect2(58,125,501,386),DARK)
	label(p,caption,Rect2(29,17,430,41),19,AMBER,MONO)
	choice_list(p,options,Rect2(28,80,450,223))
	button(p,"close","Step away",Rect2(286,320,186,44),"plain",19,true)
	focus_first()

func dispatch_summary(shift) -> String:
	var town:Dictionary = shift.town
	var rows := PackedStringArray()
	rows.append("VALLEY   /   %.2f m"%town.get("flood_m",0.0))
	var units:Dictionary = town.get("responders",{})
	for name_ in units:
		rows.append("%-10s  %s" % [str(name_).left(10).to_upper(),str(units[name_]).left(17).to_upper()])
	rows.append("---------------------------")
	var roads:Dictionary = town.get("roads",{})
	if roads.size()<=4:
		for name_ in roads:
			rows.append("%-10s  %s" % [str(name_).left(10).to_upper(),str(roads[name_]).left(17).to_upper()])
	else:
		# The spillway opens three more routes on the board. The tube has four
		# road rows, so double the columns instead of cutting off live closures.
		var cells:=PackedStringArray()
		for name_ in roads:
			var status:String=roads[name_]
			if status=="foot only": status="foot"
			cells.append((name_+" "+status).to_upper())
		for i in range(0,cells.size(),2):
			rows.append("%-16s %s"%[cells[i],cells[i+1]] if i+1<cells.size() else cells[i])
	return "\n".join(rows)

func field_options(shift) -> Dictionary:
	var choices := {"back_log":"[ Return to call records ]"}
	var timeline:Dictionary = shift.town.get("timeline",{})
	var now:float = shift.time
	for key in timeline:
		var deadline:float = timeline[key].get("deadline",-1)
		if deadline>now and deadline-now<=540:
			var left := ceili(deadline-now)
			choices["deadline:"+str(key)] = "%s   /   %02d:%02d remaining" % [str(key).to_upper().left(24),left/60,left%60]
	choices["staff"]="Unit availability"
	return choices

# Position the live console at the measured surface of the convex desk screen.
# Interactive glyphs stay in viewport coordinates for native focus and pointer routing.
const CRT_SURFACE := Vector3(-0.436670792,1.004636388,-0.171752617)
const CRT_NORMAL := Vector3(0.555870385,0.041987653,0.830207897)
const CRT_UP := Vector3(-0.023360294,0.999118130,-0.034889249)
const CRT_HEIGHT := .1978
const STANDOFF := .394
const FACE_HEIGHT := 624.
const FACE_Y := 335.

func frame_terminal(cam:Camera3D) -> void:
	var h:float = get_viewport_rect().size.y
	var pitch := CRT_HEIGHT/(FACE_HEIGHT*scale.y)
	var drop := pitch*(360.-FACE_Y*scale.y)
	var center := CRT_SURFACE-CRT_UP*drop
	cam.global_position = center+CRT_NORMAL*STANDOFF
	cam.look_at(center,CRT_UP)
	cam.fov=rad_to_deg(2.*atan(.5*h*pitch/STANDOFF))

# The page is laid out flat, in greys that say how hard the beam writes. The
# tube bends it, colours it and carries its light on into the case.
const GLASS := preload("res://ui/glass.gdshader")
const MIDDLE := Vector2(640.,FACE_Y)
const BOW := .025
const BLANK := .16		# Between two entries. The glass has nothing in it then but the room behind the chair.
const LINE_RATE := 2700.	# How fast the line writes a page, in units of it a second.
const BRIGHT := Color(.90,.90,.90)
const DIM := Color(.60,.60,.60)

## Whatever can be chosen on the tube is chosen where it is seen.
class Seen extends Control:
	## Which part of the page shows at this place on the glass.
	static func behind(at:Vector2) -> Vector2:
		var off := at-MIDDLE
		return MIDDLE+off*(1.+BOW*off.length_squared()/(FACE_HEIGHT*FACE_HEIGHT*.25))/(1.+BOW)

	func _has_point(at:Vector2) -> bool:
		var tube:CanvasItem = get_parent()
		while tube and not tube is CanvasGroup: tube = tube.get_parent() as CanvasItem
		if tube:
			var onto := tube.get_global_transform().affine_inverse()*get_global_transform()
			at = onto.affine_inverse()*behind(onto*at)
		return Rect2(Vector2.ZERO,size).has_point(at)

func _tube() -> CanvasGroup:
	var tube := CanvasGroup.new()
	tube.material = ShaderMaterial.new()
	tube.material.shader = GLASS
	tube.material.set_shader_parameter("plain",1. if plain else 0.)
	tube.draw.connect(func(): tube.draw_rect(Rect2(MIDDLE-Vector2(440.,352.),Vector2(880.,704.)),Color.WHITE))
	add_child(tube)
	return tube

func _phosphor(text:String,rect:Rect2,fs:int=17,align:HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return label(page,text,rect,fs,BRIGHT,MONO,align)

func button(parent:Node,id:String,caption:String,rect:Rect2,theme_id:String="dark",fs:int=19,centered:bool=false) -> Button:
	var b := super(parent,id,caption,rect,theme_id,fs,centered)
	if theme_id!="glass": return b
	b.set_script(Seen)
	# A row that is chosen is written the other way round, dark on light.
	for state in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		var hot:bool = state not in ["normal","disabled"]
		var style:StyleBoxFlat = b.get_theme_stylebox(state)
		style.draw_center = hot
		style.bg_color = Color.WHITE
		style.border_width_left = 0
		style.content_margin_right = 8
		style.set_corner_radius_all(0)
		b.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",Color.BLACK if hot else BRIGHT)
	return b

func scroll_stack(parent:Node,rect:Rect2,spacing:int=6) -> VBoxContainer:
	var list := super(parent,rect,spacing)
	if parent!=page: return list
	var area:ScrollContainer = list.get_parent()
	area.set_script(Seen)
	var bar := area.get_v_scroll_bar()
	bar.set_script(Seen)
	# The list makes room for as much as the empty track says it needs.
	var bare := StyleBoxEmpty.new()
	bare.content_margin_left = 13.
	for part in ["scroll","scroll_focus","grabber","grabber_highlight","grabber_pressed"]:
		bar.add_theme_stylebox_override(part,bare if part.begins_with("scroll") else StyleBoxEmpty.new())
	bar.draw.connect(_scroll_mark.bind(bar))
	return list

## The tube has letters and nothing else: strokes down the side, and blanks
## written the other way round for the part that can be seen.
func _scroll_mark(bar:VScrollBar) -> void:
	var rows := maxi(3,roundi(bar.size.y/19.5))
	var high := bar.size.y/rows
	var span := clampi(roundi(rows*bar.page/maxf(bar.max_value,1.)),1,rows)
	var top := roundi((rows-span)*bar.value/maxf(bar.max_value-bar.page,1.))
	for i in rows:
		if i>=top and i<top+span: bar.draw_rect(Rect2(4.,i*high+1.,9.,high-2.),DIM)
		else: bar.draw_rect(Rect2(7.6,i*high+3.,1.8,high-6.),DIM)

func on_glass(screen:String,history:Array,options:Dictionary,heading:String="CALL RECORDS") -> void:
	# A page that has stood for a while is cleared before the next is written.
	_writing=_entry!="" and _entry!=heading+screen and _stood>.4 and not steady
	_entry=heading+screen
	_stood=0.
	clear()
	active="crt"
	current_options=options.duplicate()
	page=_tube()
	_phosphor("BW-02  /  "+heading,Rect2(270,63,490,32),19)
	current_time=_phosphor("",Rect2(782,63,229,32),19,HORIZONTAL_ALIGNMENT_RIGHT)
	fill(page,Rect2(270,100,742,2),BRIGHT)
	screen_text=_phosphor(screen,Rect2(270,119,320,224),16)
	screen_text.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	fill(page,Rect2(271,347,303,2),Color(.75,.75,.75))
	_phosphor("RECENT TRAFFIC",Rect2(271,357,300,26),15)
	# Three two-line entries fit before the bottom rule, including
	# Cal’s bell when the siren and packing bins have just been logged.
	var list:=scroll_stack(page,Rect2(271,385,307,156),6)
	history_scroller=list.get_parent()
	add_traffic(history,true)
	choice_list(page,options,Rect2(597,116,413,417),"glass",17,42)
	if actions.size()>0:
		action_scroller=actions.front().get_parent().get_parent()
	fill(page,Rect2(271,551,739,2.8),BRIGHT)
	_phosphor("BELLWETHER COUNTY   /   DISPATCH",Rect2(271,565,483,29),15)
	button(page,"close","[ Exit ]",Rect2(850,559,160,42),"glass",18,true)
	if _writing: _write()
	focus_first()

func add_traffic(history:Array,glass:bool) -> void:
	if not is_instance_valid(history_scroller): return
	last_log=str(history.back()) if not history.is_empty() else ""
	var list:=history_scroller.get_child(0)
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var row:=Rect2(0,0,292,24) if glass else Rect2(0,0,419,27)
	var ink:=Color(.72,.72,.72) if glass else Color("7fc48a")
	for index in range(history.size()-1,maxi(history.size()-71,-1),-1):
		label(list,str(history[index]),row,15 if glass else 14,ink,MONO,HORIZONTAL_ALIGNMENT_LEFT,true)

func _write() -> void:
	var low := maxf(0.,_stood-BLANK)*LINE_RATE
	_writing = low<720.
	page.material.set_shader_parameter("written",low if _writing else 4000.)

## The row that is written the other way round is the one bright thing in the
## tube. Its light is worked out from where it stands.
func _light_row() -> void:
	var lit := Vector4()
	var at := get_viewport().gui_get_focus_owner()
	if at is Button and page.is_ancestor_of(at):
		var box:Rect2 = page.get_global_transform().affine_inverse()*at.get_global_rect()
		if at.get_parent() is Container:
			box = box.intersection(page.get_global_transform().affine_inverse()*action_scroller.get_global_rect())
		var half := box.size*.5
		if box.has_area(): lit = Vector4(box.position.x+half.x,box.position.y+half.y,half.x,half.y)
	page.material.set_shader_parameter("chosen",lit)

func _process(dt:float) -> void:
	if page and is_visible_in_tree():
		_light_row()
		_stood+=dt
		if _writing: _write()
	if active in ["crt","units","pair"] and is_visible_in_tree() and is_instance_valid(history_scroller):
		stick_scroll(history_scroller,dt*stick_axis(JOY_AXIS_RIGHT_Y)*590)
