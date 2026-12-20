extends "res://ui/skin.gd"
const CHANNELS := ["155.7","154.3","162.4","150.9"]
const CHANNEL_NAMES := ["COUNTY","FIRE  2","WEATHER","AUX"]
var digits := ""
var digit_label:Label
var current_time:Label
var screen_text:Label
var waiting:Label
var current_options:Dictionary

func exit() -> void:
	clear()
	active = ""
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
	choice_list(shell,options,Rect2(26,80,486,246),"dark",19,48)
	button(shell,"close","Step back",Rect2(345,350,167,46),"plain",19,true)
	focus_first()

func telephone(receiver:String,options:Dictionary,number:String="") -> void:
	clear()
	active = "call"
	current_options = options.duplicate()
	var choice_height := mini(255,options.size()*52)
	var height := 151+choice_height
	var p := card(self,Rect2(45,127,479,height),Color("0f1617ed"),3)
	fill(p,Rect2(0,0,4,height),RED if receiver=="red" else CREAM)
	var title := "LINE  2" if receiver=="red" else "LINE  1"
	label(p,title+"     /     "+(number if number else "INCOMING"),Rect2(25,13,369,40),17,AMBER,MONO)
	card(p,Rect2(437,26,12,12),AMBER,6,3)
	if choice_height>0: choice_list(p,options,Rect2(24,65,432,choice_height))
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
	var rows := history.slice(maxi(0,history.size()-70))
	rows.reverse()
	var logs := scroll_stack(p,Rect2(36,334,425,135))
	for row in rows:
		label(logs,str(row),Rect2(0,0,419,27),14,Color("7fc48a"),MONO,HORIZONTAL_ALIGNMENT_LEFT,true)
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
	for name_ in roads:
		rows.append("%-10s  %s" % [str(name_).left(10).to_upper(),str(roads[name_]).left(17).to_upper()])
	return "\n".join(rows.slice(0,9))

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
