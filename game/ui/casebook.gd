extends RefCounted
## A controller-accessible county record. Only the left page turns. The right
## keeps its place in the selected run so the two can be read together.
const LEDGER := preload("res://art/journal.png")
const LAMP := preload("res://ui/page_light.gdshader")
const PLACE := Rect2(73,44,1134,632)
const STAMP := Color("80362a")
const IRON := Color("36403c")
const BLUE := Color("173d51")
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
var box:="pencil"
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
	m.behind(PLACE)
	lines=[]
	report_text=null
	reports=profile.report_ids(night)
	box="paper" if m.plain else "pencil"
	var book=m.card(m,PLACE,m.PAPER,6,25)
	m.picture(book,LEDGER,Rect2(0,0,1134,632)).texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.label(book,"DISPATCH   /   BELLWETHER COUNTY",Rect2(55,21,412,30),15,IRON,m.MONO)
	m.label(book,"PERSONNEL FILE",Rect2(52,45,360,65),43,m.INK,m.DISPLAY)
	m.label(book,"%02d / %02d"%[count,badges.size()],Rect2(413,60,107,36),18,BLUE,m.MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	m.fill(book,Rect2(54,110,467,2),STAMP)
	m.label(book,"DISCOVERIES",Rect2(55,116,331,32),15,STAMP,m.MONO)
	for i in ROWS:
		var index:=page*ROWS+i
		if index>=badges.size(): break
		var id:String=badges[index]
		var owned:bool=profile.earned.has(id)
		var y:=154+75*i
		m.label(book,"%02d"%(index+1),Rect2(55,y,35,28),16,IRON,m.MONO)
		var tick:=Rect2(93,y+4,19,19)
		m.fill(book,tick,BLUE if owned else IRON)
		m.fill(book,tick.grow(-1.5),m.PAPER)
		if owned:
			m.label(book,"✓",Rect2(92,y-8,30,30),26,STAMP,m.MONO)
		var data:Array=profile.BADGES[id]
		var title:String=data[0] if owned else SUBJECTS.get(id,"Unfiled")
		lines.append(m.label(book,title,Rect2(128,y-2,395,30),21,BLUE if owned else IRON,m.BOLD))
		if owned:
			var description=m.label(book,data[1],Rect2(128,y+26,410,44),17,m.INK,m.BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
			description.vertical_alignment=VERTICAL_ALIGNMENT_TOP
			lines.append(description)
	var left=m.button(book,"file|left","←  Previous",Rect2(55,540,137,47),box,18,true)
	var right=m.button(book,"file|right","Next  →",Rect2(385,540,133,47),box,18,true)
	m.label(book,"PAGE   %02d / %02d"%[page+1,pages],Rect2(194,540,187,47),16,IRON,m.MONO,HORIZONTAL_ALIGNMENT_CENTER)
	m.label(book,"NOV 15–16 1997    /    NIGHT DESK",Rect2(612,21,445,30),15,IRON,m.MONO)
	m.label(book,"CLOSING REPORTS",Rect2(609,45,342,65),43,m.INK,m.DISPLAY)
	m.label(book,"%02d / %02d"%[reports.size(),7 if night else 8],Rect2(967,60,108,36),18,BLUE,m.MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	m.fill(book,Rect2(611,110,466,2),STAMP)
	var chain:Array[Button]=[]
	if full:
		for i in 2:
			var tab=m.button(book,"file|"+("night" if i else "demo"),"Extended shift" if i else "The Wrong Time",Rect2(611+i*236,121,229,43),box,18,true)
			if i==int(night): m.fill(book,Rect2(611+i*236,162,229,3),STAMP)
			chain.append(tab)
	else:
		m.label(book,"THE WRONG TIME",Rect2(612,116,300,36),15,STAMP,m.MONO)
	_draw_right(m,book,chain)
	var close=m.button(book,"back","Close file",Rect2(902,540,168,47),box,19,true)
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
	if not m.plain: _lamp_over(m)
	m.footer("Q / E   or   LB / RB     Turn pages             Esc   or   B     Back")
	m.focus_first()

## The same lamp as on every other page. It burns on the title, too.
func _lamp_over(m)->void:
	var place:=Vector4(PLACE.position.x,PLACE.position.y,PLACE.size.x,PLACE.size.y)
	var lamp:ColorRect=m.fill(m,PLACE,Color.WHITE)
	lamp.material=ShaderMaterial.new()
	lamp.material.shader=LAMP
	lamp.material.set_shader_parameter("field",place)
	lamp.material.set_shader_parameter("page",place)
	lamp.material.set_shader_parameter("steady",1.)
	lamp.material.set_shader_parameter("film",m.film)

func _draw_right(m,book,chain:Array[Button])->void:
	if reports.is_empty():
		m.label(book,"No reports filed.",Rect2(615,211,395,42),24,BLUE,m.BOLD)
		m.label(book,"A copy stays here when you finish the shift.",Rect2(615,261,409,85),20,IRON,m.BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	elif detail in reports:
		var report:String=profile.reports[detail]
		m.label(book,report.get_slice("\n",0),Rect2(613,182,458,48),28,BLUE,m.BOLD)
		report_text=m.label(book,report.substr(report.find("\n")+1).strip_edges(),Rect2(615,240,440,283),21,m.INK,m.BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
		report_text.vertical_alignment=VERTICAL_ALIGNMENT_TOP
		lines.append(report_text)
		chain.append(m.button(book,"file|index","All reports",Rect2(611,540,167,47),box,18,true))
	else:
		for i in reports.size():
			var id:String=reports[i]
			var title:String=profile.reports[id].get_slice("\n",0)
			var b=m.button(book,"report|"+id,"%02d    %s"%[i+1,title],Rect2(612,179+i*44,461,40),box,18)
			chain.append(b)
		if full:
			for tab in [chain[0],chain[1]]: tab.focus_neighbor_bottom=tab.get_path_to(chain[2])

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
