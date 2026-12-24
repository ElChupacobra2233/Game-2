extends "res://ui/options.gd"
const TITLE = preload("res://ui/title.png")
const NIGHT := "SOMEBODY’S COMING"	# The night that leaves the station.
var help_page:=0
var pad_stops := false	# See touchpad_stops() in dispatcher.gd.
var in_hall:=false	# The title is seen from the doorway and not from the desk.
const HAND := preload("res://ui/fonts/Caveat.ttf")
const Slip := preload("res://ui/slip.gd")
const SLIP_BOXES := {"telephoned":"[x] TELEPHONED","came":"[x] CAME TO SEE YOU","wants":"[x] WANTS TO SEE YOU",
	"returned":"[x] RETURNED YOUR CALL","call":"[x] PLEASE CALL","again":"[x] WILL CALL AGAIN"}
const Report := preload("res://ui/report.gd")
const Entry := preload("res://duty/entry.gd")
var second_line:Control
var confirm_origin:=""
var warning_banner:Label
var page:Control
var choices:Control
var open_cue:Label
var open_prompt:Label
var prose:Array[FontFile]=[]
var report:Report
var second:Control
var turn_hint:Label
var files:=preload("res://ui/casebook.gd").new()
func gradient_back() -> void:
	var grad := GradientTexture2D.new()
	grad.width = 512
	grad.height = 1
	var g := Gradient.new()
	# Keep the receiver in full light. Stop the radio's amber dial from
	# reading as part of the second title action on the same baseline.
	g.colors = PackedColorArray([Color("060a0bf8"),Color("080e10df"),Color("080e10cb"),Color("05080700")])
	g.offsets = PackedFloat32Array([0,0.38,0.58,0.94])
	grad.gradient = g
	fill(self,Rect2(-2400,-2000,2401,4500),Color("060a0bf8"))
	picture(self,grad,Rect2(0,-1600,910,4000))

## In the doorway the dark is that of the hall. It only has to deepen behind the
## words, and it leaves the lantern and the open receiver alone.
func _hall_back() -> void:
	var across := ColorRect.new()
	var dusk := ShaderMaterial.new()
	dusk.shader = preload("res://ui/dusk.gdshader")
	across.material = dusk
	across.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(across,self,Rect2(-2400,-1600,3680,4000))

func _station_name(top:int) -> void:
	# Align the baseline and the ink on the logo with the menu's text.
	label(self,"BELLWETHER, WASHINGTON",Rect2(79,top,329,27),17,CREAM,MONO)
	fill(self,Rect2(327,top+13,89,1),Color("b2bcb690"))
	label(self,"NOV 1997",Rect2(418,top,102,27),17,AMBER,MONO,HORIZONTAL_ALIGNMENT_RIGHT)

## A night that is over offers a new one first and then its last decision. One
## that is closed has no decision to go back to.
func front(saved:bool,archive:bool=false,extended:bool=false,night:String="open") -> void:
	clear()
	active = "title"
	if in_hall: _hall_back()
	else: gradient_back()
	_station_name(41)
	picture(self,TITLE,Rect2(75,86,450,249))
	label(self,"THE WRONG TIME",Rect2(80,350,234,24),15,AMBER,MONO)
	var items := {}
	if saved and night=="open": items["continue"] = "Continue demo" if extended else "Continue"
	if extended: items["new"] = "New demo" if saved else "Play demo"
	else: items["new"] = "New shift" if saved else "Begin night shift"
	if saved and night=="over": items["continue"] = "Last decision"
	items.merge({"settings":"Settings","help":"Controls","credits":"Credits"})
	if archive: items["casebook"] = "Case files"
	items["quit"] = "Quit"
	var y := 382
	var h := mini(42,224/(items.size()-1))
	for id in items:
		var top := y==382
		button(self,id,items[id],Rect2(67,y,232,42 if top else h-2),"menu",22 if top else 20)
		y += 50 if top else h
	if extended:
		label(self,"SIX CHAPTERS",Rect2(330,350,210,24),15,AMBER,MONO)
		var other := button(self,"campaign_menu","Extended shift",Rect2(317,382,216,42),"menu",22)
		# Both shifts are peers. Keep a straight column to Settings and
		# preserve the returning operator's Continue selection on the left.
		first.focus_neighbor_right = first.get_path_to(other)
		other.focus_neighbor_left = other.get_path_to(first)
		other.focus_neighbor_bottom = other.get_path_to(actions[1])
	label(self,"HEADPHONES RECOMMENDED",Rect2(80,658,430,26),15,PALE,MONO)
	focus_first()

## The title of the night that leaves the station.
func night(open:bool,lost:bool=false,kept:=false) -> void:
	clear()
	active = "title"
	if in_hall: _hall_back()
	else: gradient_back()
	_station_name(41)
	picture(self,TITLE,Rect2(75,86,450,249))
	label(self,NIGHT,Rect2(80,350,300,24),15,AMBER,MONO)
	var items := {"night_continue":"Continue","night":"Start over"} if open else {"night":"Begin the night"}
	if lost: items = {"night_back":"Go back nine minutes","night":"Start over"}
	# What she saved by hand outlives the end of the night, for another ending.
	if kept: items["night_kept"] = "Load the saved night"
	items.merge({"settings":"Settings","help":"Controls","credits":"Credits","quit":"Quit"})
	var y := 382
	for id in items:
		var top := y==382
		var h := mini(42,224/(items.size()-1))
		button(self,id,items[id],Rect2(67,y,250,42 if top else h-2),"menu",22 if top else 20)
		y += 50 if top else h
	label(self,"HEADPHONES RECOMMENDED",Rect2(80,658,430,26),15,PALE,MONO)
	focus_first()

## The version that ends at the south door says so.
func part_over() -> void:
	clear()
	active = "part"
	var sheet := Rect2(300,213,680,294)
	behind(sheet,.45)
	var p := card(self,sheet,DARK)
	label(p,"This is as far as this version goes.",Rect2(40,32,600,44),29,CREAM,BOLD)
	label(p,"Outside are the yard, the truck and six people who are still waiting. They come with the next version.",Rect2(40,90,600,96),22,PALE,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	button(p,"back","Back to the title",Rect2(424,218,216,46),"primary",20,true)
	focus_first()

## She has died for the third time and the night is lost. She can still set out once more, or begin again.
func somebody_hung_up() -> void:
	clear()
	active = "part"
	var sheet := Rect2(300,196,680,328)
	behind(sheet,.45)
	var p := card(self,sheet,DARK)
	label(p,"Somebody hung up.",Rect2(40,32,600,44),29,CREAM,BOLD)
	label(p,"You died three times tonight, and he can only ring you twice. You can go back nine minutes. Whoever is lost stays lost.",Rect2(40,90,600,110),22,PALE,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	button(p,"night_back","Go back nine minutes",Rect2(40,250,262,46),"primary",20,true)
	button(p,"night","New night",Rect2(318,250,150,46),"dark",19,true)
	button(p,"back","Title",Rect2(484,250,156,46),"dark",19,true)
	focus_first()

func _spot() -> Button:
	# Shares the Settings row, clear of both lists of shifts.
	return actions[1] if actions.size()>1 else first

## Somebody signed on at the time of the stamp.
func message_lamp(at:String) -> void:
	fill(self,Rect2(318,443,8,8),RED)
	label(self,at+"   ON THE DESK",Rect2(334,434,230,26),15,AMBER,MONO)
	_aside(button(self,"message","1 message",Rect2(317,461,216,42),"menu",22))

func incoming() -> void:
	label(self,"LINE 2",Rect2(330,434,230,26),15,RED,MONO)
	_aside(button(self,"answer","Answer",Rect2(317,461,216,42),"primary",22))

func next_call(at:String) -> void:
	set_meta("due",true)
	label(self,"STAMPED",Rect2(330,434,120,26),15,PALE,MONO)
	label(self,at,Rect2(330,459,200,36),26,RED,MONO)

func _aside(b:Button) -> void:
	for i in range(1,actions.size()-1):
		if actions[i].position.x<200.: actions[i].focus_neighbor_right = actions[i].get_path_to(b)
	b.focus_neighbor_left = b.get_path_to(_spot())
	focus_first()

func open_line(heard:String="[ Open line ]") -> void:
	clear()
	active = "line"
	label(self,heard,Rect2(340,640,600,40),22,PALE,BODY,HORIZONTAL_ALIGNMENT_CENTER)

## Somebody took a call for this desk. BW-02 is the desk itself.
func message_slip(data:Dictionary) -> void:
	clear()
	active = "slip"
	if plain: _plain_slip(data)
	else:
		behind(Slip.PLACE,.5)
		var slip := Slip.new()
		slip.film = film
		place(slip,self,Rect2(0,0,1280,720))
		slip.fill_in(data)
		label(self,"BW-02   YOUR STATION",Rect2(360,650,190,46),15,PALE,MONO)
		button(self,"back","Put it down",Rect2(748,650,172,46),"dark",19,true)
	focus_first()

func _plain_slip(data:Dictionary) -> void:
	shade(.86)
	var p := card(self,Rect2(360,96,560,528),PAPER,2,34)
	label(p,"TELEPHONE MESSAGE",Rect2(36,20,380,40),30,INK,DISPLAY)
	label(p,"LINE 2",Rect2(400,24,124,32),17,Color("a5281f"),MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	fill(p,Rect2(36,64,488,2),INK)
	var y := 78
	for row in [["TO","Night desk"],["DATE",data.date],["TIME",data.time],["OF","Would not say"]]:
		label(p,row[0],Rect2(36,y,70,34),13,Color("6a6350"),MONO)
		label(p,row[1],Rect2(112,y-3,400,38),29,Color("23355c"),HAND)
		fill(p,Rect2(108,y+33,416,1),Color("8f866c90"))
		y += 41
	label(p,"MESSAGE",Rect2(36,254,120,24),13,Color("6a6350"),MONO)
	var boxes := Slip.ticked(data.get("id","")).map(func(id): return SLIP_BOXES[id])
	label(p,"   ".join(boxes),Rect2(140,254,384,24),13,Color("6a6350"),MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 4: fill(p,Rect2(36,316+i*36,488,1),Color("8f866c90"))
	var words := label(p,data.words,Rect2(38,281,486,148),31,Color("23355c"),HAND,HORIZONTAL_ALIGNMENT_LEFT,true)
	words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	words.add_theme_constant_override("line_spacing",Slip.SPACING)
	label(p,"TAKEN BY",Rect2(36,446,100,28),13,Color("6a6350"),MONO)
	label(p,"BW-02",Rect2(126,440,200,38),31,Color("23355c"),HAND)
	label(p,"YOUR STATION",Rect2(36,476,200,24),13,Color("6a6350"),MONO)
	button(p,"back","Put it down",Rect2(352,452,172,46),"dark",19,true)

## Two rows in the type of the shift log. Everything else has gone dark.
func off_desk(entry:String,call:String) -> void:
	clear()
	active = "leaving"
	modulate.a = 1.
	shade(1.)
	if entry!="": label(self,entry,Rect2(234,302,860,40),26,PALE,MONO)
	second_line = Control.new()
	place(second_line,self,Rect2(0,0,1280,720))
	label(second_line,call,Rect2(234,346,860,40),26,RED,MONO)
	second_line.modulate.a = 0.

## Nobody says who this is.
func off_desk_words(text:String,fs:int) -> void:
	label(self,text,Rect2(120,560,1040,90),fs,CREAM,BOLD,HORIZONTAL_ALIGNMENT_CENTER,true)

func off_desk_end() -> void:
	clear()
	shade(1.)

func campaign(saved:bool,chapter:int=1,night:String="open") -> void:
	clear()
	active = "campaign"
	gradient_back()
	_station_name(73)
	label(self,"EXTENDED SHIFT",Rect2(76,118,655,96),71,CREAM,DISPLAY)
	label(self,"SIX CHAPTERS    /    11:47 PM – 3:32 AM",Rect2(80,221,602,38),17,AMBER,MONO)
	label(self,"I left the field binder by the calendar. If you need the line room, it’s halfway down the hall.",Rect2(80,269,454,102),22,CREAM,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	label(self,"— Kit",Rect2(80,374,440,32),20,CREAM,BOLD)
	label(self,"Your demo save stays separate.",Rect2(80,411,480,36),18,PALE,BODY)
	var items := {}
	if saved and night=="open": items["campaign_continue"] = "Continue   /   Chapter %d"%chapter
	items["campaign_new"] = "Begin extended shift"
	if saved and night=="over": items["campaign_continue"] = "Last decision"
	items["back"] = "Main menu"
	var y := 465
	for id in items:
		button(self,id,items[id],Rect2(67,y,305,45),"menu",21)
		y += 49
	focus_first()

func pause_menu(manual:bool, retry:bool, time:String, objective:String) -> void:
	clear()
	active = "pause"
	gradient_back()
	label(self,"B E L L W E T H E R     /     D I S P A T C H",Rect2(80,74,630,25),15,AMBER,MONO)
	label(self,"PAUSED" if open_town else "SHIFT PAUSED",Rect2(76,110,515,93),78,CREAM,DISPLAY)
	# The clocks of that night jump from one minute to another and have no seconds.
	label(self,time.left(5) if open_town else time,Rect2(80,222,350,24),18,AMBER,MONO)
	label(self,objective,Rect2(80,252,490,65),21,CREAM,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	var items := {"resume":"Resume","save":"Save the night" if open_town else "Save shift"}
	if manual: items["load"] = "Load the saved night" if open_town else "Load saved shift"
	if retry: items["retry"] = "Back to the last call" if open_town else "Retry from checkpoint"
	items.merge({"settings":"Settings","help":"Controls","title":"Leave the night" if open_town else "End shift","quit":"Quit to desktop"})
	var y := 331
	for id in items:
		button(self,id,items[id],Rect2(67,y,293,40),"menu",21)
		y += 42
	if open_town: label(self,"The night is saved when you leave it.",Rect2(80,y+5,480,26),17,PALE)
	focus_first()

func help(legends:Dictionary={},page:int=0) -> void:
	clear()
	active = "help"
	help_page=page
	var k := Keys.names(Keys.STANDARD) if legends.is_empty() else legends
	if open_town:
		_help_tonight(k)
		return
	var rows := [
		[
			["Walk",k.walk,"Left stick"],
			["Sit / stand at desk",k.seat,"D-pad down"],
			["Look","Mouse or arrow keys","Right stick"],
			["Use / lift / put down",k.use+"  or  Left click","A"],
			["Back / hang up","Esc  or  Right click","B"],
			["Inspect closely","Hold right click" if holds else "Right click","Left trigger"],
			["Lower viewpoint",("Hold " if holds else "")+k.lower,"Left stick press"],
			["Turn around",k.turn,"Right stick press"],
			["Flashlight",k.light,"Y"],
			["Shift log / task",k.log,"View"],
			["Skip current line",k.skip,"X"],
			["Pause / settings","Esc  or  "+k.pause,"Menu"],
			["Quick save / load",k.save+"  /  "+k.load,"Pause menu"]
		],[
			["Dial","0–9  or  Click","D-pad  +  A"],
			["Erase digit","Backspace","LB"],
			["Place call","Enter  or  Call","RB"],
			["Radio channels","1–4  or  Knob","LB  /  RB"],
			["Select a response","Click  or  Enter","D-pad  +  A"],
			["Camera feeds","1–4","LB  /  RB"],
			["Read transcript","T","Y"],
			["Road card / trace route","Q  /  Left or Right","D-pad  ↑  /  ← →"],
			["Zoom paper","Wheel  or  + / –","LB  /  RB"],
			["Pan paper","Drag","Right stick"],
			["Place or lift a pin","Click","Left stick  +  A"],
			["Stop waiting","Esc  or  Move","B  or  Move"],
			["Pause at equipment",k.pause,"Menu"]
		]
	]
	behind(Rect2(126,38,1028,644))
	var p:=card(self,Rect2(126,38,1028,644),DARK)
	label(p,"CONTROLS",Rect2(42,16,341,72),48,CREAM,DISPLAY)
	button(p,"help_page|0","Around the room",Rect2(500,32,228,45),"amber" if page==0 else "dark",19,true)
	button(p,"help_page|1","At the desk",Rect2(741,32,237,45),"amber" if page==1 else "dark",19,true)
	label(p,"ACTION",Rect2(45,93,251,25),15,AMBER,MONO)
	label(p,"KEYBOARD",Rect2(376,93,261,25),15,AMBER,MONO)
	label(p,"CONTROLLER",Rect2(742,93,198,25),15,AMBER,MONO)
	var y:=126
	for row in rows[page]:
		fill(p,Rect2(45,y,936,1),Color("394040"))
		label(p,row[0],Rect2(45,y,310,32),19)
		label(p,row[1],Rect2(376,y,350,32),17,PALE,MONO)
		label(p,row[2],Rect2(742,y,237,32),17,PALE,MONO)
		y+=32
	var tip:="Change keys in Settings. Your shift log always keeps the current task." if page==0 else "The clock runs while you work. Use the terminal to replay calls or wait for reports."
	label(p,tip,Rect2(45,557,727,67),19,PALE,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	first=button(p,"back","Back",Rect2(813,570,165,45),"primary",20,true)
	focus_first()

## The keys of the night that leaves the station. What the first minutes ask for is
## on one page, in that order. A row: what it does, the keyboard, the controller.
func _help_tonight(k:Dictionary) -> void:
	var hold := "Hold" if holds else "Press"
	var rows := [
		["Look around",["Mouse","or","Arrows"],["R","stick"]],
		["Walk",[k.forward,"",k.left,"",k.backward,"",k.right],["L","stick"]],
		["Use what you look at",[k.use,"or","Left click"],["A"]],
		["Give an answer",["1","","2","","3","or","Wheel","then","Left click"],["↓","D-pad, then","A"]],
		["Hear the call again",[k.turn],["←","D-pad"]],
		["Ask him, the man on the phone",[k.help],["↑","D-pad"]],
		["See what to do next",[k.log],["View"]],
		["Put a pin in a map, or take it out",["Left click"],["L","stick, then","A"]],
		["Dial a number",["0","to","9","then","Enter"],["","D-pad and","A","then","RB"]],
		["Hang up, put away, step back",["Esc"],["B"]],
		["Stand up or sit down",[k.seat],["↓","D-pad"]],
		["Flashlight",[k.light],["Y"]],
		["Skip a line",[k.skip],["X"]],
		["Pause",[k.pause,"or","Esc"],["Menu"]]
	] if help_page==0 else [
		["Look closer",["",hold,"Right click"],["",hold,"LT"]],
		["Swing what you carry",["Left click"],["RB"]],
		["Hurry, outside",["",hold,k.hurry],["",hold+" down","L"]],
		["Bend down",["",hold,k.lower],["",hold+" down","L","inside"]],
		["Turn around",["Mouse"],["","Press","R"]],
		["Drive the truck",["",hold,k.forward,"and look where to turn"],["L","stick, and look"]],
		["Erase a digit",["Backspace"],["LB"]],
		["Read a paper as plain text",["V"],["Y"]],
		["Bring a paper closer",["Wheel","or","+","","–"],["LB","","RB"]],
		["Move a paper",["","Drag with the mouse"],["R","stick"]],
		["Save the night",[k.save],["","In the pause menu"]],
		["Load the saved night",[k.load],["","In the pause menu"]]
	]
	if help_page==1 and (pad_stops or not holds): rows.insert(1,["Keep walking, for a touchpad",["","Press",k.forward,"twice"],[]])
	behind(Rect2(126,38,1028,644))
	var p := card(self,Rect2(126,38,1028,644),DARK)
	label(p,"CONTROLS",Rect2(42,16,341,72),48,CREAM,DISPLAY)
	button(p,"help_page|0","The first minutes",Rect2(500,32,228,45),"amber" if help_page==0 else "dark",19,true)
	button(p,"help_page|1","Later on",Rect2(741,32,237,45),"amber" if help_page==1 else "dark",19,true)
	label(p,"IN THE ORDER YOU NEED THEM" if help_page==0 else "GOOD TO KNOW",Rect2(45,93,320,25),15,AMBER,MONO)
	label(p,"KEYBOARD AND MOUSE",Rect2(376,93,261,25),15,AMBER,MONO)
	label(p,"CONTROLLER",Rect2(742,93,198,25),15,AMBER,MONO)
	var y := 124
	var high := mini(39,434/rows.size())
	for row in rows:
		fill(p,Rect2(45,y,936,1),Color("394040"))
		label(p,row[0],Rect2(45,y,326,high),19)
		_caps(p,Vector2(376,y+(high-21)/2),row[1])
		_caps(p,Vector2(742,y+(high-21)/2),row[2])
		y += high
	label(p,"You do not have to learn these. Most stand on the screen when you need them." if help_page==0 else
		"You can change the keys in Settings. The buttons of a controller stay as they are.",Rect2(45,568,700,58),18,PALE,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	first = button(p,"back","Back",Rect2(813,577,165,45),"primary",20,true)
	focus_first()

## Keys as they stand under a goal, see hud.gd. A key, a word, a key and so on.
func _caps(into:Control,at:Vector2,parts:Array) -> void:
	for i in parts.size():
		var words:String = parts[i]
		if words=="": continue
		if i%2:
			var long := BODY.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+2.
			label(into,words,Rect2(at.x,at.y-2.,long,25),17,PALE)
			at.x += long+8.
		else:
			var wide := maxf(24.,MONO.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+13.)
			var cap := card(into,Rect2(at.x,at.y,wide,22),Color("22302fee"),3,2)
			label(cap,words,Rect2(0,1,wide,20),15,AMBER,MONO,HORIZONTAL_ALIGNMENT_CENTER)
			at.x += wide+8.

func confirm(id:String,question:String,confirm_text:String) -> void:
	confirm_origin=active
	clear()
	active = "confirm"
	behind(Rect2(344,245,592,230),.45)
	var p := card(self,Rect2(344,245,592,230),DARK)
	label(p,question,Rect2(36,22,520,106),23,CREAM,BOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	button(p,"back","Cancel",Rect2(36,150,170,44),"dark",19,true)
	button(p,"yes|"+id,confirm_text,Rect2(352,150,203,44),"primary",19,true)
	focus_first()

func storage_notice(message:String) -> void:
	# The in-world HUD is hidden on these screens. Leave a persistent,
	# non-modal message until the player leaves the page or retries.
	if not is_instance_valid(warning_banner) or not warning_banner.is_inside_tree():
		var box := card(self,Rect2(643,46,562,86),DARK)
		fill(box,Rect2(0,0,4,86),AMBER)
		warning_banner=label(box,"",Rect2(25,6,512,74),20,CREAM,BOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	warning_banner.text=message

func credits() -> void:
	clear()
	active = "credits"
	behind(Rect2(212,65,856,590))
	var p := card(self,Rect2(212,65,856,590),DARK)
	picture(p,TITLE,Rect2(45,43,250,138)).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label(p,NIGHT if open_town else "BELLWETHER   /   NIGHT SHIFT",Rect2(48,202,736,50),32,CREAM,DISPLAY)
	label(p,"A work of fiction set in the Washington Cascades.\n\nCreated in Godot with original models, materials, writing and sound.\nTemporary synthetic voices. Some photographs use generated imagery.\n\nHands    MakeHuman base mesh, CC0\nType      Barlow, Barlow Condensed, IBM Plex Mono and Caveat\nThe licenses are included in the Notices folder.",Rect2(48,264,774,219),20,PALE,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	var version: String = ProjectSettings.get_setting("application/config/version","")
	if version: label(p,"Version "+version,Rect2(48,524,560,26),15,PALE,MONO)
	button(p,"back","Back",Rect2(658,511,148,44),"primary",20,true)
	focus_first()

func _layer() -> Control:
	var node := Control.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(node,self,Rect2(0,0,1280,720))
	return node

## The closing report. It can stand alone for as long as a line is open. The
## bracketed text is a sound cue, so it ignores the speech caption setting.
## The type is larger than on the title. A finished shift is also read from
## across the room.
##
## The page from the clipboard comes on a second sheet. `remarks` are up to four
## lines about the night, typed beside the names.
func end_card(text:String, chapter:String, cue:String="", shift=null, remarks:=[]) -> void:
	clear()
	active = "ending"
	if prose.is_empty():
		# Whole-pixel advances leave uneven word spaces above 20 px. There is
		# nothing on this page but type, and it can stay up for a long time.
		for font in [BODY,BOLD]:
			prose.append(font.duplicate())
			prose[-1].subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER
	report = null
	second = null
	shade(.9)
	page = _layer()
	var names:Array = shift.names() if shift!=null else []
	var title := text.get_slice("\n",0)
	var words := text.substr(text.find("\n")+1).strip_edges()
	if plain or shift==null:
		label(page,"BELLWETHER     /     INCIDENT REPORT",Rect2(155,91,915,31),17,AMBER,MONO)
		label(page,chapter,Rect2(155,138,965,102),76,CREAM,DISPLAY)
		var list := scroll_stack(page,Rect2(155,264,1010,284),9)
		label(list,title,Rect2(0,0,925,40),30,CREAM,prose[1])
		label(list,words,Rect2(0,0,925,240),26,CREAM,prose[0],HORIZONTAL_ALIGNMENT_LEFT,true)
		if names.size()+remarks.size()>0: _names(names.slice(-8),remarks)
	else:
		report = Report.new()
		report.film = film
		report.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place(report,page,Rect2(0,0,1280,720))
		report.fill_in(chapter+"  /  "+title,words,shift)
		report.attach(names,remarks)
	var low := Rect2(155,549,700,46) if report==null else Rect2(201,622,700,44)
	open_cue = label(self,cue,low,28,PALE,prose[0])
	low.position.y += 52. if report==null else 44.
	open_prompt = label(self,"",low,28,CREAM,prose[1])

func _names(names:Array,remarks:Array) -> void:
	second = _layer()
	second.hide()
	label(second,"BELLWETHER     /     INCIDENT REPORT     /     SHEET 2",Rect2(155,91,915,31),17,AMBER,MONO)
	for i in names.size():
		var line := Control.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place(line,second,Rect2(155,142+48*i,510,48))
		line.draw.connect(func():
			var points := Entry.fit(names[i],29,500.,prose[0])
			line.draw_set_transform(Vector2(0.,35.))
			Entry.write(line,names[i],points,CREAM,prose[0])
			Entry.straight(line,names[i],points,names[i].share,Color("f0705c"),prose[0]))
	var list := scroll_stack(second,Rect2(705,144,440,384),14)
	for remark in remarks.slice(0,4):
		label(list,remark,Rect2(0,0,420,60),26,CREAM,prose[0],HORIZONTAL_ALIGNMENT_LEFT,true)

func two_sheets() -> bool:
	return second!=null or (report!=null and report.under!=null)

func turn(names:bool,at_once:=false) -> void:
	if report: report.turn(names,at_once)
	elif second:
		second.visible = names
		page.visible = not names
	if is_instance_valid(turn_hint): turn_hint.text = ("↑" if names else "↓")+"    Turn page"

func end_buttons(retry:bool,names:=false) -> void:
	open_cue.hide()
	open_prompt.hide()
	choices = _layer()
	# In line with what is printed on the sheet above them.
	if report: choices.position = Vector2(46,44)
	# None of these is red. Going back on the last decision comes last.
	button(choices,"title","Main menu",Rect2(142,601,142,48),"plain",24)
	button(choices,"casebook","Case files",Rect2(312,601,132,48),"plain",24)
	button(choices,"new","Restart shift",Rect2(472,601,163,48),"plain",24)
	if retry: button(choices,"retry","Retry last decision",Rect2(663,601,226,48),"plain",24)
	if two_sheets():
		turn_hint = label(choices,"",Rect2(909,601,190,48),24,PALE,BODY,HORIZONTAL_ALIGNMENT_RIGHT)
		turn(names,true)
	focus_first()

func intercept(event:InputEvent)->bool:
	if active=="casebook" and visible: return files.intercept(self,event)
	return super.intercept(event)
