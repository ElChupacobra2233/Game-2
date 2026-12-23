extends RefCounted
## A controller-accessible county record. Only the left page turns. The right
## keeps its place in the selected run so the two can be read together.
## It is a sewn book of the same make as the shift log, written up by hand.
const Pages := preload("res://ui/documents.gd")
const PLACE := Rect2(73,44,1134,632)
const LEFT := Pages.LEFT
const RIGHT := Pages.RIGHT
const ROW := Pages.PITCH
const LEAF := Vector2(790,290)	# The middle of what can be chosen on the right one.
const LEAD := Color(.30,.32,.35)	# Pencil, for what is not settled yet.
const ROWS := 5
# The printed file starts with administrative subjects. A signed entry
# replaces its subject with the actual discovery and its description.
const SUBJECTS := {
	"ON_DUTY":"Shift handover", "OVERDUB":"Recorded calls",
	"PINPOINT":"Patrol assignment", "CATWALK":"Medical dispatch",
	"NO_VACANCY":"Temporary beds", "IDLE_PAIR":"Line quality",
	"PARTY_LINE":"Local connections", "SEEN":"Weather log",
	"ARCHIVIST":"County records", "MONITOR":"Video record",
	"RELIEF":"Night duty", "ALL_CLEAR":"Responder reports",
	"READBACK":"Dispatch log", "DUPLICATE":"Personal effects",
	"CONTACT":"Service test", "PAYROLL":"Attendance",
	"OVERCOAT":"Lost property", "C2":"Tape archive",
	"EXHIBITS":"Field binder", "CROSSBAR":"Line service",
	"FIELDWORK":"County network", "NAMES":"Inquest",
	"IDENT":"Missing persons", "TRANSMIT":"Public warning",
	"DAYBREAK":"Full watch", "NO_LOSS":"Final count",
	"TWO_VOICES":"County reports"
}
var profile
var full:=false
var badges:Array=[]
var reports:Array=[]
var page:=0
var pages:=1
var night:=false
var detail:=""
var count:=0
var book:Control
var ink:ShaderMaterial
var lines:Array[Label]=[]
var report_text:Label

func open(m,data,extended:bool,default_night:bool=false)->void:
	profile=data
	full=extended
	badges=profile.available_badges(extended)
	count=profile.file_count(extended)
	night=full and (default_night or (profile.report_ids(false).is_empty() and not profile.report_ids(true).is_empty()))
	page=0
	pages=maxi(1,ceili(float(badges.size())/ROWS))
	detail=""
	_show(m)

func _show(m,focus_id:String="")->void:
	m.clear()
	m.active="casebook"
	lines=[]
	report_text=null
	reports=profile.report_ids(night)
	book=_spread(m)
	_write(m,"PERSONNEL FILE",0,LEFT,300,27)
	_write(m,"%02d / %02d"%[count,badges.size()],0,LEFT+330,124,27,Pages.PEN,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in ROWS:
		var index:=page*ROWS+i
		if index>=badges.size(): break
		var id:String=badges[index]
		var owned:bool=profile.earned.has(id)
		var row:=1+3*i
		_write(m,"%02d"%(index+1),row,LEFT,34,23,LEAD)
		var data:Array=profile.BADGES[id]
		lines.append(_write(m,data[0] if owned else SUBJECTS.get(id,"Unfiled"),row,LEFT+42,412,28 if owned else 25,Pages.PEN if owned else LEAD))
		if owned:
			lines.append(_write(m,data[1],row+1,LEFT+42,424,23,Pages.PEN))
			_tick(row,id)
	var left=_lay(m,"file|left","←  Previous",115,112)
	var right=_lay(m,"file|right","Next  →",487,82)
	m.shadow(m.label(m,"PAGE   %02d / %02d"%[page+1,pages],Rect2(262,622,190,31),16,m.CREAM if m.plain else m.PALE,m.MONO,HORIZONTAL_ALIGNMENT_CENTER))
	_write(m,"CLOSING REPORTS",0,RIGHT,300,27)
	_write(m,"%02d / %02d"%[reports.size(),7 if night else 8],0,RIGHT+330,124,27,Pages.PEN,HORIZONTAL_ALIGNMENT_RIGHT)
	var chain:Array[Button]=[]
	if full:
		for i in 2:
			var words:="Extended shift" if i else "The Wrong Time"
			chain.append(_choice(m,"file|"+("night" if i else "demo"),words,1,RIGHT+i*224-4,212,25,Pages.PEN if i==int(night) else LEAD))
			if i==int(night): _stroke([Vector2(RIGHT+i*224-2.,ROW+1.5),Vector2(RIGHT+i*224+(_wide(words,25) if ink else 200.)+4.,ROW-.5)],1,words,2.6)
	else:
		_write(m,"The Wrong Time",1,RIGHT,300,25,Pages.PEN)
	_draw_right(m,chain)
	var close=_lay(m,"back","Close file",1059,106)
	# Connect the two columns even if no reports have been filed yet.
	left.focus_neighbor_left=left.get_path_to(close)
	left.focus_neighbor_right=left.get_path_to(right)
	right.focus_neighbor_left=right.get_path_to(left)
	right.focus_neighbor_right=right.get_path_to(chain.front() if chain else close)
	for item in chain:
		if item.get_meta("command")!="file|night": item.focus_neighbor_left=item.get_path_to(right)
	close.focus_neighbor_right=close.get_path_to(left)
	close.focus_neighbor_left=close.get_path_to(chain.back() if detail!="" else right)
	if not chain.is_empty():
		close.focus_neighbor_top=close.get_path_to(chain.back())
		chain.back().focus_neighbor_bottom=chain.back().get_path_to(close)
	for b in m.actions:
		if b.get_meta("command")==focus_id:
			m.first=b
			break
	if focus_id=="": m.first=right
	var hint:Label=m.footer("Q / E   or   LB / RB     Turn pages             Esc   or   B     Back")
	hint.position.y=688
	hint.size.y=26
	m.focus_first()

## The open book on the blotter. High contrast has two flat pages.
func _spread(m)->Control:
	ink=null
	var leaves:=Leaves.new()
	leaves.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if m.plain:
		m.behind(PLACE)
		m.place(leaves,m,Pages.BOOK)
		m.fill(leaves,Rect2(Vector2.ZERO,Pages.BOOK.size),m.PAPER)
		m.fill(leaves,Rect2(Pages.BOOK.size.x*.5-1.,0,2,Pages.BOOK.size.y),Color("6f6a58"))
		return leaves
	m.fill(m,Rect2(-2500,-1600,6400,4000),Color.BLACK)
	var picture:ColorRect=m.fill(m,Pages.BOOK_SEEN.grow_individual(Pages.MARGIN.x,Pages.MARGIN.y,Pages.MARGIN.x,Pages.MARGIN.y),Color.WHITE)
	picture.material=Pages._made_of(Pages.BOOK_LOOK)
	picture.material.set_shader_parameter("margin",Pages.MARGIN)
	picture.material.set_shader_parameter("by_lamp",Pages.BY_LAMP)
	picture.material.set_shader_parameter("from_above",Pages.FROM_ABOVE)
	picture.material.set_shader_parameter("steady",1.)	# It burns on the title, too.
	picture.material.set_shader_parameter("film",m.film)
	ink=Pages._made_of(Pages.PEN_LINE)
	ink.set_shader_parameter("relief",Pages.RELIEF)
	leaves.inks.append(ink)
	m.place(leaves,m,Pages.BOOK)
	leaves._process(0.)
	return leaves

## Ink runs over the leaves, so it has to know where they are on the screen.
class Leaves extends Control:
	var inks:Array[ShaderMaterial]=[]
	func _process(_dt:float)->void:
		var at:Transform2D=get_parent().get_global_transform()
		for one in inks: one.set_shader_parameter("layout",Vector3(at.origin.x,at.origin.y,at.x.x))

func _wide(words:String,points:int)->float:
	return Pages.HAND_FACE.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x

## Something written on a ruling, counted from the double one at the top.
func _write(m,words:String,row:int,x:float,wide:float,points:int,tone:=Pages.PEN,align:=HORIZONTAL_ALIGNMENT_LEFT)->Label:
	var font:Font=(m.BOLD if tone==Pages.PEN else m.BODY) if m.plain else Pages.hand_of(words,true)
	if m.plain: points=roundi(points*.74)
	var l:Label=m.label(book,words,Rect2(x,0,wide,ROW),points,m.INK if m.plain else tone,font,align,align==HORIZONTAL_ALIGNMENT_LEFT)
	l.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	l.add_theme_constant_override("line_spacing",roundi(ROW-font.get_height(points)))
	l.position.y=_stands(font,points,row)
	l.material=ink
	return l

## Where a line begins that has its feet on this ruling.
func _stands(font:Font,points:int,row:int)->float:
	return Pages.RULE+ROW*row-(1. if ink else 3.)-roundf(font.get_ascent(points))-(6. if row==0 else 0.)

## A word on the page that can be chosen. It is pressed where it is seen, which
## on the swell of the leaves is not where it was laid out.
func _choice(m,id:String,words:String,row:int,x:float,wide:float,points:int,tone:Color)->Button:
	var there:=Rect2(x,Pages.RULE+ROW*(row-1)+1.,wide,ROW-2.)
	if m.plain:
		there.position.y+=8.*maxi(row-3,0)	# Nothing has to stand on a ruling.
		return m.button(book,id,words,there.grow_individual(0.,2.,0.,3.),"paper",roundi(points*.72))
	var font:Font=Pages.hand_of(words,true)
	# A button writes across its middle. The letters shall stand on the ruling.
	there.position.y=_stands(font,points,row)-roundf((ROW-font.get_height(points))*.5)
	var b:Button=m.button(book,id,words,there,"leaf",points)
	b.autowrap_mode=TextServer.AUTOWRAP_OFF
	b.add_theme_font_override("font",font)
	b.size.y=ROW
	b.add_theme_color_override("font_color",tone)
	var off:=roundf(Pages.open_of(LEAF).y-LEAF.y)
	b.position.y+=off
	b.material=ink.duplicate()
	b.material.set_shader_parameter("slip",-off)
	book.inks.append(b.material)
	return b

## What can be done with the book is not written in it. It stands on the pad.
func _lay(m,id:String,words:String,x:float,wide:float)->Button:
	return m.button(m,id,words,Rect2(x,622,wide,31),"paper" if m.plain else "bare",17,true)

## Red pencil in the margin, two strokes without looking.
func _tick(row:int,id:String)->void:
	_stroke([Vector2(17,ROW-13.),Vector2(22,ROW-5.),Vector2(24,ROW-6.),Vector2(36,ROW-27.)],row,id,2.8)

func _stroke(way:Array,row:int,seed_of:String,wide:float)->void:
	var line:=Control.new()
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	line.material=ink
	book.add_child(line)
	line.position=Vector2(0,Pages.RULE+ROW*(row-1))
	line.draw.connect(func():
		var hand:=RandomNumberGenerator.new()
		hand.seed=hash(seed_of)
		var points:=PackedVector2Array()
		var force:=PackedColorArray()
		for i in way.size()-1:
			var from:Vector2=way[i]+Vector2(hand.randf_range(-1.4,1.4),hand.randf_range(-1.2,1.2))
			var to:Vector2=way[i+1]+Vector2(hand.randf_range(-1.8,1.8),hand.randf_range(-1.6,1.6))
			if i>0: from=points[-1]
			var steps:=maxi(3,roundi(from.distance_to(to)/6.))
			for k in steps+1:
				var t:=float(k)/steps
				points.append(from.lerp(to,t)+Vector2(0.,sin(t*PI)*.8+hand.randf_range(-.2,.2)))
				force.append(Color(Pages.RED_PEN,hand.randf_range(.66,.95)))
		line.draw_polyline_colors(points,force,wide,true))

func _draw_right(m,chain:Array[Button])->void:
	if reports.is_empty():
		_write(m,"No reports filed.",3,RIGHT,440,27)
		_write(m,"A copy stays here when you finish the shift.",4,RIGHT,440,25,LEAD)
	elif detail in reports:
		var report:String=profile.reports[detail]
		_write(m,report.get_slice("\n",0),3,RIGHT,454,29)
		report_text=_write(m,report.substr(report.find("\n")+1).strip_edges(),4,RIGHT,454,27)
		lines.append(report_text)
		chain.append(_lay(m,"file|index","All reports",668,112))
	else:
		for i in reports.size():
			var id:String=reports[i]
			var title:String=profile.reports[id].get_slice("\n",0)
			chain.append(_choice(m,"report|"+id,"%02d   %s"%[i+1,title],3+i,RIGHT-4,454,25,Pages.PEN))
		if full:
			for tab in [chain[0],chain[1]]: tab.focus_neighbor_bottom=tab.get_path_to(chain[2])
			chain[2].focus_neighbor_top=chain[2].get_path_to(chain[int(night)])

func command(m,id:String)->bool:
	if id.begins_with("report|"):
		var key:=id.get_slice("|",1)
		if key in reports:
			detail=key
			_show(m,"file|index")
		return true
	if not id.begins_with("file|"): return false
	var focus_id:=id
	match id.get_slice("|",1):
		"index":
			focus_id="report|"+detail
			detail=""
		"left","right": page=posmod(page+(-1 if id=="file|left" else 1),pages)
		"demo","night":
			night=full and id=="file|night"
			detail=""
		_: return false
	_show(m,focus_id)
	return true

func intercept(m,event:InputEvent)->bool:
	if not event.is_pressed() or event.is_echo(): return false
	var key:Key=event.keycode if event is InputEventKey else KEY_NONE
	var pad:int=event.button_index if event is InputEventJoypadButton else -1
	var mouse:int=event.button_index if event is InputEventMouseButton else -1
	if detail!="" and (key==KEY_ESCAPE or pad==JOY_BUTTON_B or mouse==MOUSE_BUTTON_RIGHT):
		m.send("file|index")
	elif key in [KEY_Q,KEY_PAGEUP] or pad==JOY_BUTTON_LEFT_SHOULDER or mouse==MOUSE_BUTTON_WHEEL_UP:
		m.send("file|left")
	elif key in [KEY_E,KEY_PAGEDOWN] or pad==JOY_BUTTON_RIGHT_SHOULDER or mouse==MOUSE_BUTTON_WHEEL_DOWN:
		m.send("file|right")
	elif mouse==MOUSE_BUTTON_RIGHT:
		m.send("back")
	else: return false
	return true
