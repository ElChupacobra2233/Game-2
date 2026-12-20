extends "res://ui/skin.gd"
## A carbon sheet and three verbatim counter ranges. All evidence is readable in silence.
const STOCK := preload("res://desk/dub/slip.jpg")
const TEAL := Color("194b43")
const SEPIA := Color("665e4c")
const RUST := Color("963524")
const LIGHT := Color("fef2d1")
const PLATE := Color("171f20f4")
const RANGE := Color("cec5a9")
const PAGE := Rect2(660,43,579,636)
const HEAD := Rect2(689,216,264,44)
const CUE := Rect2(689,309,165,46)
const STAMP := Rect2(689,566,520,77)
const CLOSE := Rect2(447,649,180,42)
const INDEX := 10
const ROUTE := 20
const RETURN := 30
const GUIDE := "Find the man asking for the time on LINE.\nSwitch to DESK at his counter and mark the reply."
const SOLVED := "Glen Yates asked Jean Parr for the time.\nShe put all six calls on a single test slip."
var _tracks: Array[ColorRect] = []
var _tabs: Array[Label] = []
var _blocks: Array[ColorRect] = []
var _cues: Array[Label] = []
var _markers: Array[ColorRect] = []
var _who: Label
var _excerpt: Label
var _order: Label
var _mode: Label
var _counter: Label
var _feedback: Label
var _stamp: ColorRect
var _keys: Label
var _back: Label
var _last_track := -1
var _last_index := -1
var _last_mask := -1
var _finished := false
var _hover := -1

func _ready() -> void:
	super()
	card(self,PAGE,INK,2,23)
	picture(self,STOCK,PAGE)
	fill(self,Rect2(689,67,520,38),TEAL)
	label(self,"BELLWETHER  /  COUNTY INQUEST",Rect2(701,64,358,42),17,LIGHT,MONO)
	label(self,"C–2",Rect2(1100,62,94,44),25,LIGHT,BOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	label(self,"Fir Bend bunkhouse",Rect2(688,107,526,53),39,INK,DISPLAY)
	_order = label(self,GUIDE,Rect2(689,154,532,56),21,INK,BOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	for i in 2:
		var box := Rect2(HEAD.position+Vector2(i*264,0),Vector2(256,44))
		_tracks.append(fill(self,box,RANGE))
		_tabs.append(label(self,["LINE    /    Caller","DESK    /    Exchange"][i],box,20,TEAL,BOLD,HORIZONTAL_ALIGNMENT_CENTER))
	label(self,"COUNTER",Rect2(690,265,96,39),17,SEPIA,MONO)
	_counter = label(self,"000",Rect2(780,262,86,44),27,RUST,MONO)
	_mode = label(self,"STOPPED",Rect2(911,263,294,41),18,SEPIA,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 3:
		var box := Rect2(CUE.position+Vector2(i*177,0),CUE.size)
		_blocks.append(fill(self,box,RANGE))
		_cues.append(label(self,"%03d – %03d" % [60*i,60*i+59],box,18,INK,MONO,HORIZONTAL_ALIGNMENT_CENTER))
		_markers.append(fill(self,Rect2(box.position+Vector2(0,42),Vector2(165,4)),TEAL))
	_who = label(self,"",Rect2(689,368,518,33),18,TEAL,MONO)
	_excerpt = label(self,"",Rect2(689,400,520,152),25,INK,BOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	_excerpt.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	fill(self,Rect2(689,548,520,2),Color("998f77"))
	_stamp = fill(self,STAMP,TEAL)
	_feedback = label(self,"",Rect2(704,STAMP.position.y+3,489,71),20,LIGHT,BOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	label(self,"NOV 16 1965",Rect2(689,643,220,30),15,SEPIA,MONO)
	label(self,"FIELD TRANSCRIPT",Rect2(938,643,270,30),15,SEPIA,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	card(self,Rect2(36,616,590,85),PLATE,2,12)
	_keys = label(self,"",Rect2(51,622,562,72),17,CREAM,MONO)
	_back = label(self,"",CLOSE,18,AMBER,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	controls(false)

func controls(pad: bool) -> void:
	_keys.text = "D-pad Cue    A Play    X Stop    LB Rewind\nStick Seek    Y Track    RB Mark" if pad else "← → Cue    Space Play    S Stop    R Rewind\nWheel Seek    Tab Track    Enter Mark"
	_back.text = "B  Leave" if pad else "Esc  Leave"

func begin(fs: int, pad: bool) -> void:
	_last_index = -1
	_last_track = -1
	_last_mask = -1
	_hover = -1
	_excerpt.add_theme_font_size_override("font_size",clampi(fs,23,34))
	controls(pad)

func show_record(memo: Dictionary, record: Dictionary, cue: int, mode: String, note: String) -> void:
	var counter := mini(179,floori(float(memo.counter)*10.))
	var track := int(memo.track)
	var mask := int(memo.read)
	_counter.text = "%03d" % counter
	_mode.text = mode
	if _last_index!=cue or _last_track!=track or _last_mask!=mask:
		_last_index = cue
		_last_track = track
		_last_mask = mask
		_who.text = str(record.speaker).to_upper()+"    /    "+("LINE" if track==0 else "DESK")
		_excerpt.text = str(record.text)
		_highlight()
	if _finished!=bool(memo.marked):
		_finished = memo.marked
		_order.text = SOLVED if _finished else GUIDE
	var text := note
	if text.is_empty():
		if _finished:
			text = "Matched at 00:46. Ask Lyle Fitch about the bus on 5036."
		elif track==0:
			text = "Select a counter range or play the tape. The transcript follows the selected passage."
		else:
			text = "PLAY starts the selected passage. Press MARK when the reply matches the caller."
	_stamp.color = TEAL if note.is_empty() else RUST
	_feedback.text = text

func _highlight() -> void:
	for i in 2:
		_tracks[i].color = (RUST if _hover==ROUTE+i else TEAL) if i==_last_track or _hover==ROUTE+i else RANGE
		_tabs[i].add_theme_color_override("font_color",LIGHT if i==_last_track or _hover==ROUTE+i else TEAL)
	for i in 3:
		var on := i==_last_index
		_blocks[i].color = RUST if on else TEAL if _hover==INDEX+i else RANGE
		_cues[i].add_theme_color_override("font_color",LIGHT if on or _hover==INDEX+i else INK)
		_markers[i].visible = not on and (_last_mask&(1<<(_last_track*3+i)))!=0
	_back.add_theme_color_override("font_color",Color.WHITE if _hover==RETURN else AMBER)

func hover(id: int) -> void:
	if _hover!=id:
		_hover = id
		_highlight()

func pick(pixel: Vector2) -> int:
	var at := get_global_transform().affine_inverse()*pixel
	for i in 2:
		if _tracks[i].get_rect().has_point(at): return ROUTE+i
	for i in 3:
		if _blocks[i].get_rect().has_point(at): return INDEX+i
	if CLOSE.has_point(at): return RETURN
	return -1
