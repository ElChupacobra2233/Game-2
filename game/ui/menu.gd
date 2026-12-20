extends "res://ui/skin.gd"
const TITLE = preload("res://ui/title.png")
const SETTINGS := [
	["master","Master volume",0,1,0.01],
	["speech","Voice volume",0,1,0.01],
	["ambience","Ambience and effects",0,1,0.01],
	["sensitivity","Mouse sensitivity",0.1,3.0,0.05],
	["look_speed","Controller sensitivity",0.2,2.5,0.05],
	["field","Vertical field of view",50,88,1],
	["sway","Camera movement",0,1,0.05],
	["brightness","Exposure",0.65,1.8,0.05],
	["caption_size","Caption size",18,34,1],
	["subtitles","Spoken captions"],
	["invert","Invert vertical look"],
	["guide","Show current task"],
	["flash_reduce","Reduce lightning flashes"],
	["grain","Film grain"],
	["fullscreen","Full screen"],
	["shadows","Dynamic shadows"],
	["msaa","Edge smoothing"],
	["reflections","Window reflections"],
	["physical","Use physical desk controls"],
	["hands","Show hands on receivers"],
]
const HELP := [
	["Walk","W A S D","Left stick"],
	["Look","Mouse","Right stick"],
	["Use / lift / put down","E  or  Left click","A"],
	["Back / hang up","Esc  or  Right click","B"],
	["Inspect closely","Hold right click","Left trigger"],
	["Lower viewpoint","Hold Ctrl","Left stick press"],
	["Turn around","R","Right stick press"],
	["Flashlight","F","Y"],
	["Shift log / task","Tab","View"],
	["Skip current line","Space","X"],
	["Pause / settings","Esc","Menu"],
	["Quick save / load","F5  /  F9","Pause menu"],
]
func gradient_back() -> void:
	var grad := GradientTexture2D.new()
	grad.width = 512
	grad.height = 1
	var g := Gradient.new()
	g.colors = PackedColorArray([Color("060a0bf8"),Color("080e10da"),Color("05080700")])
	g.offsets = PackedFloat32Array([0,0.38,1])
	grad.gradient = g
	fill(self,Rect2(-2400,-2000,2401,4500),Color("060a0bf8"))
	picture(self,grad,Rect2(0,-1600,910,4000))

func front(saved:bool,archive:bool=false,extended:bool=false) -> void:
	clear()
	active = "title"
	gradient_back()
	label(self,"B E L L W E T H E R    /    W A",Rect2(79,66,430,26),15,CREAM,MONO)
	picture(self,TITLE,Rect2(70,111,454,251))
	var items := {"new":"Begin night shift","settings":"Settings","help":"Controls","credits":"Credits","quit":"Quit"}
	if saved:
		items = {"continue":"Continue", "new":"New shift","settings":"Settings","help":"Controls","credits":"Credits","quit":"Quit"}
	if archive:
		items.erase("quit")
		items["casebook"] = "Case files"
		items["quit"] = "Quit"
	if extended:
		items["new"] = "New demo" if saved else "Play demo"
		if saved: items["continue"] = "Continue demo"
	var y := 382
	var h := mini(42,268/items.size())
	for id in items:
		button(self,id,items[id],Rect2(67,y,246,h-2),"menu",21)
		y += h
	if extended:
		button(self,"campaign_menu","Extended shift   →",Rect2(325,382,214,40),"dark",20,true)
	label(self,"HEADPHONES RECOMMENDED",Rect2(80,659,430,25),13,PALE,MONO)
	focus_first()

func campaign(saved:bool,chapter:int=1) -> void:
	clear()
	active = "campaign"
	gradient_back()
	label(self,"B E L L W E T H E R    /    W A",Rect2(79,80,510,26),15,AMBER,MONO)
	label(self,"EXTENDED SHIFT",Rect2(74,121,655,92),68,CREAM,DISPLAY)
	label(self,"SIX CHAPTERS     /     DEVELOPMENT BUILD",Rect2(80,221,602,38),17,AMBER,MONO)
	label(self,"Stay on duty until 3:32 AM. Use the field binder beside the calendar. The door to the line room is halfway down the hall.",Rect2(80,272,482,114),21,CREAM,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	label(self,"Your demo save is kept separately.",Rect2(80,389,479,42),18,PALE,BODY)
	var y := 465
	if saved:
		button(self,"campaign_continue","Continue   /   Chapter %d"%chapter,Rect2(67,y,305,45),"menu",21)
		y += 49
	button(self,"campaign_new","Begin extended shift",Rect2(67,y,305,45),"menu",21)
	button(self,"back","Main menu",Rect2(67,y+49,305,45),"menu",21)
	focus_first()

func pause_menu(manual:bool, retry:bool, time:String, objective:String) -> void:
	clear()
	active = "pause"
	gradient_back()
	label(self,"B E L L W E T H E R     /     D I S P A T C H",Rect2(80,74,630,25),15,AMBER,MONO)
	label(self,"SHIFT PAUSED",Rect2(76,110,515,93),78,CREAM,DISPLAY)
	label(self,time,Rect2(80,222,350,24),18,AMBER,MONO)
	label(self,objective,Rect2(80,252,490,65),21,CREAM,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	var items := {"resume":"Resume","save":"Save shift"}
	if manual: items["load"] = "Load saved shift"
	if retry: items["retry"] = "Retry from checkpoint"
	items.merge({"settings":"Settings","help":"Controls","title":"End shift","quit":"Quit to desktop"})
	var y := 331
	for id in items:
		button(self,id,items[id],Rect2(67,y,293,40),"menu",21)
		y += 42
	focus_first()

func settings(prefs:Dictionary) -> void:
	clear()
	active = "settings"
	shade()
	var sheet := card(self,Rect2(172,43,936,634),DARK)
	label(sheet,"SETTINGS",Rect2(40,20,390,72),52,CREAM,DISPLAY)
	var stack := scroll_stack(sheet,Rect2(40,110,850,430))
	for row in SETTINGS:
		var wrap := Control.new()
		wrap.custom_minimum_size = Vector2(0,44)
		stack.add_child(wrap)
		var id:String = row[0]
		label(wrap,row[1],Rect2(0,0,366,44),20,CREAM,BODY)
		if row.size()==2:
			var toggle := button(wrap,"toggle|"+id,"On" if prefs[id] else "Off",Rect2(697,2,115,39),"dark",18,true)
			toggle.set_meta("pref",id)
			continue
		var value := label(wrap,"",Rect2(715,0,95,44),18,AMBER,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
		var slider := HSlider.new()
		slider.min_value = row[2]
		slider.max_value = row[3]
		slider.step = row[4]
		slider.value = prefs[id]
		slider.scrollable = false
		place(slider,wrap,Rect2(353,5,340,34))
		show_number(slider.value,id,value)
		slider.value_changed.connect(func(n:float):
			show_number(n,id,value)
			adjustment.emit(id,n)
		)
		if not first: first = slider
	button(sheet,"defaults","Restore defaults",Rect2(35,562,203,45),"plain")
	button(sheet,"back","Done",Rect2(701,562,151,45),"primary",20,true)
	focus_first()

func show_number(n:float,id:String,value:Label) -> void:
	value.text = str(roundi(n)) if id in ["field","caption_size"] else str(roundi(n*100))+"%"

func help() -> void:
	clear()
	active = "help"
	shade()
	var p := card(self,Rect2(190,35,900,650),DARK)
	label(p,"CONTROLS",Rect2(43,13,300,80),52,CREAM,DISPLAY)
	label(p,"KEYBOARD",Rect2(391,44,225,28),15,AMBER,MONO)
	label(p,"GAMEPAD",Rect2(680,44,165,28),15,AMBER,MONO)
	var y := 101
	for row in HELP:
		fill(p,Rect2(45,y,810,1),Color("394040"))
		label(p,row[0],Rect2(45,y,312,35),19)
		label(p,row[1],Rect2(391,y,282,35),17,PALE,MONO)
		label(p,row[2],Rect2(680,y,179,35),17,PALE,MONO)
		y += 36
	label(p,"Use the computer to review calls or wait for a report.\nTime keeps moving while you use equipment.",Rect2(45,550,650,80),19,PALE)
	button(p,"back","Back",Rect2(700,566,150,45),"primary",20,true)
	focus_first()

func confirm(id:String,question:String,confirm_text:String) -> void:
	clear()
	active = "confirm"
	shade(0.79)
	var p := card(self,Rect2(344,245,592,230),DARK)
	label(p,question,Rect2(36,22,520,106),23,CREAM,BOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	button(p,"back","Cancel",Rect2(36,150,170,44),"dark",19,true)
	button(p,"yes|"+id,confirm_text,Rect2(352,150,203,44),"primary",19,true)
	focus_first()

func credits() -> void:
	clear()
	active = "credits"
	shade()
	var p := card(self,Rect2(212,65,856,590),DARK)
	picture(p,TITLE,Rect2(45,43,250,138))
	label(p,"THE WRONG TIME",Rect2(48,216,670,50),32,CREAM,DISPLAY)
	label(p,"A High Water Hotline development build\n\nCreated with Godot Engine and original procedural art and sound.\nTemporary synthetic performances. Bellwether and its residents are fictional.\n\nType    Barlow, Barlow Condensed, IBM Plex Mono\nEngine and font licenses are included with the build.",Rect2(48,276,780,219),20,PALE,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	button(p,"back","Back",Rect2(658,511,148,44),"primary",20,true)
	focus_first()

func end_card(text:String, retry:bool, chapter:String="THE WRONG TIME") -> void:
	clear()
	active = "ending"
	shade(0.9)
	label(self,"BELLWETHER     /     INCIDENT REPORT",Rect2(155,91,915,31),17,AMBER,MONO)
	label(self,chapter,Rect2(150,138,970,102),76,CREAM,DISPLAY)
	var list := scroll_stack(self,Rect2(155,270,965,288))
	label(list,text,Rect2(0,0,925,280),23,CREAM,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	if retry: button(self,"retry","Retry last decision",Rect2(155,601,230,48),"primary",20,true)
	button(self,"new","Restart shift",Rect2(397,601,189,48),"dark",20,true)
	button(self,"title","Main menu",Rect2(601,601,184,48),"plain",20,true)
	button(self,"casebook","Case files",Rect2(811,601,166,48),"plain",20,true)
	focus_first()

func casebook(profile, report_id:String="") -> void:
	clear()
	active = "casebook"
	shade(0.72)
	var folder := card(self,Rect2(112,53,1056,614),PAPER)
	fill(folder,Rect2(17,21,4,568),Color("813b2b"))
	label(folder,"PERSONNEL FILE",Rect2(44,9,600,75),46,INK,DISPLAY)
	label(folder,"BELLWETHER   /   NIGHT DESK",Rect2(644,24,363,41),16,INK,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	fill(folder,Rect2(44,86,963,2),Color("8f8a78"))
	label(folder,"DISCOVERIES   %02d / %02d" % [profile.earned.size(),profile.BADGES.size()],Rect2(45,100,470,47),17,Color("713026"),MONO)
	var stack := scroll_stack(folder,Rect2(45,155,520,366),11)
	for key in profile.BADGES:
		var owned:bool = profile.earned.has(key)
		var data:Array = profile.BADGES[key]
		var l := label(stack,("✓  " if owned else "·  ")+str(data[0]),Rect2(0,0,478,29),21,INK if owned else Color("5d6057"),BOLD)
		l.custom_minimum_size.y = 27
		if owned:
			label(stack,data[1],Rect2(0,0,478,28),17,INK,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	label(folder,"CLOSING REPORTS   %02d"%profile.reports.size(),Rect2(610,100,390,47),17,Color("713026"),MONO)
	var reports := scroll_stack(folder,Rect2(610,155,397,362))
	if profile.reports.is_empty():
		label(reports,"No incidents filed.",Rect2(0,0,375,37),20,INK)
	elif report_id!="" and profile.reports.has(report_id):
		label(reports,profile.reports[report_id],Rect2(0,0,378,311),18,INK,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
		button(folder,"casebook","All reports",Rect2(610,542,157,45),"paper",18,true)
	else:
		for key in profile.reports:
			var text:String = profile.reports[key]
			var b := button(reports,"report|"+key,text.get_slice("\n",0),Rect2(0,0,380,42),"paper",18)
			b.custom_minimum_size.y = 42
	label(folder,"RETAINED BETWEEN SHIFTS",Rect2(45,542,493,45),15,Color("6c6652"),MONO)
	button(folder,"back","Close",Rect2(845,542,159,45),"paper",19,true)
	focus_first()
