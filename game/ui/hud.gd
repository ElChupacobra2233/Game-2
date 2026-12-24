extends "res://ui/skin.gd"
const VERBS := {
	"strike":"Entry contact plate","watch":"Inspect monitor",
	"timecard":"Check time card","ticket":"Inspect claim ticket",
	"dub":"Review county dub","patch":"Emergency tie lines","manual":"Field binder","telemetry":"Spillway selector",
	"red":"Red telephone","beige":"Beige telephone","crt":"CRT terminal",
	"radio":"VHF radio","lamp":"Desk lamp","fan":"Desk fan","directory":"Telephone directory",
	"notes":"Write a note","names":"Shift log","photo":"Inspect photograph","tape":"Play handover tape",
	"drawer":"Desk drawer","clock":"Check time","door":"Front door","peephole":"Look through",
	"cabinet":"Records cabinet","archive":"Read file","switch":"Ceiling lights",
	"breaker":"Main breaker","window":"Look outside","map":"County map","atlas":"Mark desk map"
}
var keys:Dictionary = preload("res://controls.gd").names({})
var keep_task := false
var solid_back:ColorRect
var prompt:Label
var dot:Dot
var alert:Label
var objective:Label
var bell:Label
var caption_bg:PanelContainer
var speech:Label
var speaker:Label
var subtitle_stack:VBoxContainer
var hint:Label
var key_hint := ""
var seat_hint := ""
## Real seconds since the clock on the wall began to run in front of her.
var rested := 0.
var seated := false
var waiting_at_crt := false
var company := false	# She is looking at somebody at the glass.
var single := ""	# The number that rings the beige phone once.
var intro:Control
var dateline:Label
var title:Label
var prompt_bg:Panel
var alert_timer := 0.0
var task_timer := 0.0
var intro_timer := 0.0
var shown_task := ""
var prompt_id := ""
var help_timer := 0.0
var use_pad := false
var reading := false
var instrument := ""
var handover_playing := false
var left_receiver := false
var hook:Label
var plate:Panel
var plate_label:Label
var plate_help:Label
var impacts:Array[ColorRect]
# For the night that leaves the station: what to do now, once small in the
# corner and once in front, and the answers she can give.
const CORNER := Vector2(43,28)
const RIGHT_OF_PANEL := 452.	# The flat keypad stands where the goal would be.
var _real_keypad := false	# The phone fills the picture. Its display and its keys stay in sight.
const ROW := 40.
const AHEAD := 4.
var near := 0.
var quiet_goal:Label
var front_goal:Label
var answer_box:Control
var key_row:Control	# Small keys under the goal line, for as long as she does not know them.
var _row_shows := "none"
var _row_y := 0.
var _row_high := 0.
var _row_wide := 0.
var _grown := 1.	# Goal, keys and sounds grow with the size that was chosen for speech.
var _goal_parts:Array[Rect2] = []	# Where the goal and its keys are, from the top down.
## The first keys of all, below everything, each until she has used it once.
var first_row:Control
var _first_shows := "none"
## An open map or book is moved to the right (main.gd). The goal stands beside it at the
## top left, as large as everywhere, below it the keys and how a pin is placed.
const STRIP := Rect2(40,34,280,0)
var _beside := false
var strip_back:Panel
var pin_words:Label
var _answers := {}
var _picked := -2
var _pad_answers := false
var _direct := true	# A takes a single answer at once: nothing else is under her eyes.
var _taught := []	# The first two lists of answers say which keys choose one.
var _floor := 651.	# Where captions stand on.

# Keep the seated sightline to the clock clear. The paper reader uses
# the outside margin so the notice stays off the centre of the sheet.
const BELL_DESK := Vector2(686,30)
const BELL_PAPER := Vector2(933,-3)

## The middle of the picture. The dark rim keeps it in sight on white paper and on the
## pale phone, and a ring goes round it over whatever can be used.
class Dot extends Control:
	const LIGHT := Color("fff5d6")
	const RIM := Color("050b0b")
	var core := 3.
	var ring := 0.

	func grow_to(radius:float) -> void:
		core = radius
		size = Vector2.ONE*(radius+1.5)*2.
		position = Vector2(640.,360.)-size*.5
		queue_redraw()

	func over(something:bool,dt:float) -> void:
		var to := move_toward(ring,1. if something else 0.,dt*8.)
		if to==ring: return
		ring = to
		queue_redraw()

	func _draw() -> void:
		var at := size*.5
		draw_circle(at,core+1.5,Color(RIM,.8),true,-1.,true)
		draw_circle(at,core,LIGHT,true,-1.,true)
		if ring<=0.: return
		draw_circle(at,core+6.,Color(RIM,.7*ring),false,4.,true)
		draw_circle(at,core+6.,Color(LIGHT,ring),false,core*.6,true)

func _ready() -> void:
	super()
	dot = Dot.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dot)
	dot.grow_to(3.)
	prompt_bg = card(self,Rect2(490,396,300,40),Color("091010da"),2,4)
	prompt = label(prompt_bg,"",Rect2(0,0,300,40),18,CREAM,BOLD,HORIZONTAL_ALIGNMENT_CENTER)
	alert = label(self,"",Rect2(154,89,972,60),21,AMBER,BOLD,HORIZONTAL_ALIGNMENT_CENTER,true)
	shadow(alert)
	# Seen from the chair these words can stand right on the lit sign over the hall.
	alert.add_theme_constant_override("shadow_outline_size",12)
	solid_back = fill(self,Rect2(31,30,653,63),Color("050b0bf3"))
	solid_back.visible=false
	objective = label(self,"",Rect2(43,28,620,65),21,CREAM,BOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	shadow(objective)
	bell = label(self,"",Rect2(BELL_DESK,Vector2(304,50)),18,AMBER,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	shadow(bell)
	hint = label(self,"",Rect2(70,656,1140,38),16,CREAM,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	_key_hint()
	shadow(hint)
	hook = label(self,"",Rect2(791,659,445,32),15,CREAM,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	shadow(hook)
	caption_bg = PanelContainer.new()
	caption_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := flat(Color("060b0ded"),3,23)
	style.content_margin_top = 10
	style.content_margin_bottom = 12
	caption_bg.add_theme_stylebox_override("panel",style)
	add_child(caption_bg)
	subtitle_stack = VBoxContainer.new()
	subtitle_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_bg.add_child(subtitle_stack)
	speaker = label(subtitle_stack,"",Rect2(),15,AMBER,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	speech = label(subtitle_stack,"",Rect2(),22,CREAM,BOLD,HORIZONTAL_ALIGNMENT_CENTER,true)
	caption_bg.visible = false
	intro = Control.new()
	intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(intro)
	# The first dateline can cross a bright desk form. Fade only the lower left.
	var backing:=fill(intro,Rect2(-180,390,1216,323),Color.WHITE)
	var ink:=ShaderMaterial.new()
	ink.shader=preload("res://ui/dateline.gdshader")
	backing.material=ink
	dateline = label(intro,"SAT   15 NOV 1997      /      11:47 PM",Rect2(65,480,660,38),16,AMBER,MONO)
	title = label(intro,"THE WRONG TIME",Rect2(62,517,740,83),62,CREAM,DISPLAY)
	shadow(dateline)
	shadow(title)
	intro.visible = false
	plate=card(self,Rect2(240,52,800,104),Color("0c1111ed"),3,10)
	plate_label=label(plate,"",Rect2(12,15,776,42),21,CREAM,BOLD,HORIZONTAL_ALIGNMENT_CENTER)
	plate_help=label(plate,"",Rect2(16,54,768,36),16,AMBER,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 3: impacts.append(fill(plate,Rect2(320+i*58,9,43,3),PALE))
	plate.visible=false
	strip_back = card(self,Rect2(STRIP.position-Vector2(16,14),Vector2(STRIP.size.x+24.,100.)),Color("0b1213e6"),3,6)
	strip_back.visible = false
	pin_words = label(self,"",Rect2(STRIP.position,Vector2(STRIP.size.x,20)),16,PALE,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	pin_words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	pin_words.visible = false
	quiet_goal = label(self,"",Rect2(CORNER,Vector2(560,60)),16,CREAM,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	front_goal = label(self,"",Rect2(CORNER,Vector2(640,90)),25,CREAM,BOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	for each in [quiet_goal,front_goal]:
		shadow(each)
		each.modulate.a = 0.
	key_row = Control.new()
	key_row.modulate.a = 0.
	first_row = Control.new()
	for each in [first_row,key_row,Control.new()]:
		each.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(each)
		answer_box = each
	answer_box.visible = false

func on_plate(entry,enabled:bool)->void:
	plate.visible=enabled
	if not enabled: return
	plate.position.y=53 if alert.visible or bell.text!="" else 28
	plate_label.text=entry.status()
	for i in 3:
		impacts[i].color=AMBER if entry.data.taps.size()>i else Color("4b554e")
	if entry.data.stage=="armed" and not entry.data.auto:
		plate_help.text="A  Tap     Y  Assisted pattern     B  Step back" if use_pad else "%s or Click  Tap     %s  Assisted pattern     Esc  Step back"%[keys.use,keys.light]
	else: plate_help.text="B   Step back" if use_pad else "Esc   Step back"

func controls(labels:Dictionary,strong:bool,stay:bool,speech_size:=23) -> void:
	keys=labels
	if maxf(1.,speech_size/23.)!=_grown: _grow(speech_size)
	_key_hint()
	keep_task=stay
	solid_back.set_meta("enabled",strong)
	prompt.add_theme_font_size_override("font_size",21 if strong else 18)
	prompt_bg.add_theme_stylebox_override("panel",flat(Color("030909") if strong else Color("091010da"),2,1))
	_place_prompt(prompt_id)
	dot.grow_to(4. if strong else 3.)

func _grow(speech_size:int) -> void:
	_grown = maxf(1.,speech_size/23.)
	quiet_goal.add_theme_font_size_override("font_size",roundi(16*_grown))
	front_goal.add_theme_font_size_override("font_size",maxi(25,speech_size))
	pin_words.add_theme_font_size_override("font_size",roundi(16*_grown))
	# Over a page there is one strip free for the sounds, and beside it the bell.
	alert.add_theme_font_size_override("font_size",clampi(speech_size-2,21,28))
	bell.add_theme_font_size_override("font_size",mini(roundi(18*_grown),21))
	_row_shows = "none"
	_first_shows = "none"
	_picked = -2

func _key_hint() -> void:
	# Full-size type, even when the walking keys all have long names.
	seat_hint="Mouse  Look     %s or click  Use     %s  Stand     %s  Shift log"%[keys.use,keys.seat,keys.log]
	var cues:=PackedStringArray([keys.walk+"  Move","Mouse  Look",keys.use+" or click  Use",keys.seat+"  Sit",keys.log+"  Shift log"])
	key_hint="     ".join(cues)
	if MONO.get_string_size(key_hint,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x>1140.:
		key_hint="   ".join(cues)

func _place_prompt(id:String) -> void:
	# From the seated eye the VHF display is directly below the reticle.
	# Leave the station number, signal lights and keys visible even on battery.
	prompt_id=id
	var width:=374. if solid_back.get_meta("enabled",false) else 340.
	if id in ["radio","notes","names","photo","peephole"]:
		width=maxf(164.,ceilf(prompt.get_combined_minimum_size().x)+44.)
	# A long name takes the room that it needs.
	else: width=maxf(width,ceilf(prompt.get_combined_minimum_size().x)+28.)
	prompt_bg.position=Vector2(640.-width*.5,220. if id=="radio" else 396.).round()
	prompt_bg.size.x=width
	prompt.size.x=width

func _beside_paper(shape:CollisionShape3D, speaking:bool) -> void:
	# The photograph and clipboard can both be read from the room, and there
	# may be somebody behind the glass of the door. Follow the existing hit
	# boxes while the player changes stance or leans in.
	var camera:=get_viewport().get_camera_3d()
	if not camera or not is_instance_valid(shape) or not shape.shape is BoxShape3D: return
	var span:Vector3=shape.shape.size
	var hit:=AABB(-span*.5,span)
	var local:=get_global_transform().affine_inverse()
	var paper:=Rect2(640,360,0,0)
	for corner in 8:
		var at:=shape.to_global(hit.get_endpoint(corner))
		paper=paper.expand(local*camera.unproject_position(at))
	paper=paper.grow(14.)
	var extent:=prompt_bg.size
	var above:=minf(206.,paper.position.y-extent.y)
	var below:=maxf(454.,paper.end.y)
	# Keep room for two lines at 34 px through the gaps in a conversation.
	var limit:=500. if speaking else 640.
	if caption_bg.visible: limit=minf(limit,caption_bg.position.y-10.)
	# The number for Pine Rest is below the photo. The VHF frequency
	# sits above the clipboard. Prefer the opposite side in each case.
	var photo:=prompt_id=="photo"
	var pos:=Vector2(640.-extent.x*.5,above if photo else below)
	if pos.y<160. or pos.y+extent.y>limit:
		# Leave the upper strip for sound clues and the lower one for speech.
		pos.y=minf(340.,limit-extent.y)
		# Choose one side consistently so head sway cannot flip the tag.
		pos.x=paper.position.x-extent.x
		if pos.x<24.: pos.x=minf(paper.end.x,1256.-extent.x)
	prompt_bg.position=pos.round()

func caption(who:String,text:String,fs:int) -> void:
	speaker.text = who.to_upper()
	speaker.visible = who!=""
	speech.text = text
	speech.add_theme_font_size_override("font_size",fs)
	caption_bg.visible = text!=""
	if text!="":
		set_caption_width()
		place_caption.call_deferred()

func set_caption_width() -> void:
	var width := 572.0 if instrument in ["call","dial","radio","cabinet","door"] and not _real_keypad else 1136.0
	var fs := speech.get_theme_font_size("font_size")
	speech.custom_minimum_size.x = clampf(BOLD.get_string_size(speech.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x+12,280,width)

func place_caption() -> void:
	set_caption_width()
	caption_bg.reset_size()
	var base := _floor
	# Under an open map or book its own line of keys stands where captions stand otherwise.
	if (reading or _beside) and not answer_box.visible: base = 716.0
	if instrument in ["remote","feeds"]: base = 513.0
	if instrument in ["patch","telemetry","base"] or _real_keypad: base = 710.0
	var center := 942 if instrument in ["call","dial","radio","cabinet","door"] and not _real_keypad else 640
	if instrument=="call" and left_receiver: center=338
	caption_bg.position = Vector2(center-caption_bg.size.x/2,base-caption_bg.size.y).round()

func message(text:String,seconds:float=4.1) -> void:
	alert.text = text
	alert_timer = seconds

func paper_notices(paper:Control) -> void:
	# The first 32 points above a document are clear of print. Follow that
	# strip as captions lift the sheet, keeping notices at full font size.
	var center := roundf(paper.position.y + 16.0*paper.scale.y - position.y)
	alert.position.y = center - alert.size.y*.5
	bell.position.y = center - bell.size.y*.5

func chapter(index:int,heading:String,at:String) -> void:
	intro.position.y = 0
	dateline.text = ("C H A P T E R    %02d       /       "%index)+at
	title.text = heading
	intro_timer = 5.2
	help_timer = 0

func opening() -> void:
	intro.position.y = 0
	dateline.text = "SAT   15 NOV 1997      /      11:47 PM"
	title.text = "THE WRONG TIME"
	intro_timer = 5.2
	help_timer = 25.0
	alert_timer = 0
	shown_task = ""

## The first picture: rain, a phone, and which keys to walk with.
func opening_night(first := true) -> void:
	intro.position.y = 0
	dateline.text = "SAT   15 NOV 1997      /      11:47 PM"
	title.text = "FIRST NIGHT" if first else ""
	intro_timer = 5.2
	help_timer = 30.
	alert_timer = 0
	shown_task = ""
	near = 0.
	task_timer = 0.
	_taught.clear()

## A goal may name a key: "Turn on the light. {light}"
func with_keys(text:String) -> String:
	if not "{" in text: return text
	var pad := {"walk":"Left stick","look":"Right stick","rise":"Left stick","use":"A","light":"Y","help":"D-pad up","replay":"D-pad left","goal":"View","lower":"Left stick","seat":"D-pad down","skip":"X","hurry":"Left stick","away":"B","hang":"B","back":"B","gas":"the left stick forward","swing":"RB"}
	var typed := {"walk":keys.walk,"look":"Mouse or arrows","rise":keys.walk,"use":keys.use,"light":keys.light,"help":keys.get("help","T"),"replay":keys.turn,"goal":keys.log,"lower":keys.lower,"seat":keys.seat,"skip":keys.skip,"hurry":keys.get("hurry","Shift"),"away":"Esc","hang":"Esc","back":"Esc","gas":keys.forward,"swing":"Left click"}
	return text.format(pad if use_pad else typed)

func _goal_line(dt:float,text:String,stays:bool,ahead:bool,clear_:bool) -> void:
	var words := with_keys(text)
	if words!=shown_task:
		shown_task = words
		# A new line comes forward by itself, unless nobody wants to see it.
		task_timer = AHEAD if stays and words!="" else 0.
	if clear_: task_timer = maxf(0.,task_timer-dt)
	near = move_toward(near,1. if ahead or task_timer>0. else 0.,dt/.35)
	if words!="":
		quiet_goal.text = words
		front_goal.text = words
	var there := 1. if clear_ and words!="" else 0.
	var strong:bool = solid_back.get_meta("enabled",false)
	var small := ((1. if strong else .62) if stays else 0.)*(1.-smoothstep(0.,.7,near))*there
	var large := smoothstep(.25,1.,near)*there
	if _beside:
		small = 0.
		large = there if stays or near>0. else 0.
	quiet_goal.modulate.a = move_toward(quiet_goal.modulate.a,small,dt*4.)
	front_goal.modulate.a = move_toward(front_goal.modulate.a,large,dt*5.)

## Where the goal and its keys are. With high contrast one dark plate lies under them.
## Beside a map or a book the strip has one of its own.
func _back_goal() -> void:
	_goal_parts.clear()
	solid_back.visible = false
	if _beside: return
	for each:Label in [quiet_goal,front_goal]:
		if each.modulate.a<=.05: continue
		var end := lines_end(each)
		var wide := each.get_theme_font("font").get_multiline_string_size(each.text,HORIZONTAL_ALIGNMENT_LEFT,each.size.x,each.get_theme_font_size("font_size")).x
		var part := Rect2(each.position.x,each.position.y*2.+each.size.y-end,wide,0.)
		part.end.y = end
		_goal_parts = [part.merge(_goal_parts[0]) if not _goal_parts.is_empty() else part]
	if key_row.modulate.a>.02: _goal_parts.append(Rect2(key_row.position,Vector2(_row_wide,_row_high)))
	if _goal_parts.is_empty() or not solid_back.get_meta("enabled",false): return
	var all := _goal_parts[0].merge(_goal_parts.back()).grow_individual(13.,8.,15.,10.)
	_goal_parts = [all]
	solid_back.visible = true
	solid_back.position = all.position
	solid_back.size = all.size
	solid_back.modulate.a = maxf(key_row.modulate.a,maxf(quiet_goal.modulate.a,front_goal.modulate.a))

## A sound is told in the middle at the top, or below the goal where that reaches so far.
## At the real keypad it stands to the right of the goal.
func _place_sound(top:float) -> void:
	var left := 154.
	var right := 1126.
	if _real_keypad:
		for part in _goal_parts: left = maxf(left,part.end.x+24.)
		right = 1240.
	alert.position.x = left
	alert.size.x = right-left
	var words := BOLD.get_multiline_string_size(alert.text,HORIZONTAL_ALIGNMENT_LEFT,alert.size.x,alert.get_theme_font_size("font_size"))
	var above := (alert.size.y-words.y)*.5
	var y := maxf(6.,top+above)
	for part in _goal_parts:
		if part.intersects(Rect2((left+right-words.x)*.5,y,words.x,words.y)): y = part.end.y+6.
	alert.position.y = y-above

const KEY_WORDS := {"help":"Ask Kit","replay":"Hear the call again","light":"Flashlight","rise":"Stand up","seat":"Sit down",
	"walk":"Walk","look":"Look","use":"Use what you look at","away":"Put it down","hang":"Hang up","back":"Step back","swing":"Swing it"}
const WAYS_OUT := {"map":"away","directory":"away","dial":"hang","window":"back"}

## The keys that are new to her stand under the goal, as they are on the keyboard
## or on the controller. The way out of what is open is the last of them, and it stands
## there without a goal, too.
func _key_hints(dt:float,ids:Array,way_out:String) -> void:
	var goal := front_goal.modulate.a if _beside else maxf(quiet_goal.modulate.a,front_goal.modulate.a)
	ids = (ids if goal>.02 else [])+([way_out] if way_out!="" else [])
	var shows := "%s %s %s %s" % [ids,use_pad,keys,_beside]
	if shows!=_row_shows:
		_row_shows = shows
		var takes := _caps(key_row,ids,0.)
		if _beside and takes.x>STRIP.size.x: takes = _caps(key_row,ids,STRIP.size.x)
		_row_high = maxf(roundf(22.*_grown),takes.y)
		_row_wide = takes.x
	if way_out!="": goal = 1.
	if _beside:
		key_row.modulate.a = 0. if ids.is_empty() else goal
		return
	# Below whichever of the two lines can still be seen. It goes down at once and
	# comes up only when the large one is gone.
	var above := front_goal if front_goal.modulate.a>.02 else quiet_goal
	var under := lines_end(above)+8. if above.modulate.a>.02 else CORNER.y
	_row_y = under if under>_row_y or key_row.modulate.a<=0. else move_toward(_row_y,under,dt*220.)
	key_row.position = Vector2(quiet_goal.position.x+1.,roundf(_row_y))
	key_row.modulate.a = 0. if ids.is_empty() else goal*(1. if solid_back.get_meta("enabled",false) else .92)

## Keys as they are on the keyboard or the controller, with what they do. In a row, or
## one below the other when there is only so much room. Returns how large it is.
func _caps(into:Control,ids:Array,room:float) -> Vector2:
	for child in into.get_children():
		into.remove_child(child)
		child.queue_free()
	var at := Vector2.ZERO
	var most := 0.
	var high := roundf(22.*_grown)
	var type := roundi(14*_grown)
	for id in ids:
		var sign := with_keys("{%s}" % id).replace("D-pad up","↑").replace("D-pad down","↓").replace("D-pad left","←").replace("Left stick","L").replace("Right stick","R")
		var wide := maxf(high,MONO.get_string_size(sign,HORIZONTAL_ALIGNMENT_LEFT,-1,type).x+12.)
		var cap := card(into,Rect2(at.x,at.y,wide,high),Color("22302fee"),3,2)
		label(cap,sign,Rect2(0,1,wide,high-2.),type,AMBER,MONO,HORIZONTAL_ALIGNMENT_CENTER)
		var words:String = KEY_WORDS[id]
		if room>0.:
			var text := label(into,words,Rect2(at.x+wide+8.,at.y+1.,room-wide-8.,high),type+1,CREAM,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
			text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			shadow(text)
			at.y += maxf(high,text.get_line_count()*text.get_line_height()+2.)+9.
			continue
		var long := BODY.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,type+1).x+6.
		shadow(label(into,words,Rect2(at.x+wide+8.,0,long,high),type+1,CREAM,BODY))
		at.x += wide+long+26.
		most = at.x-26.
	return Vector2(most,at.y)

func _stand_beside(paper:bool) -> void:
	if paper==_beside: return
	_beside = paper
	front_goal.position = STRIP.position if paper else CORNER
	front_goal.vertical_alignment = VERTICAL_ALIGNMENT_TOP if paper else VERTICAL_ALIGNMENT_CENTER
	front_goal.size = Vector2(STRIP.size.x,20.) if paper else Vector2(640.,90.)
	quiet_goal.modulate.a = 0.
	front_goal.modulate.a = 0.
	key_row.modulate.a = 0.
	_row_y = 0.

## The goal, the keys, and how a pin is placed as long as one is wanted.
func _down_the_strip(pins:bool,listed:bool) -> void:
	strip_back.visible = _beside
	pin_words.visible = _beside and pins
	if not _beside: return
	var y := STRIP.position.y
	if front_goal.modulate.a>0.: y = lines_end(front_goal)+9.
	key_row.position = Vector2(STRIP.position.x+1.,y)
	if key_row.modulate.a>0.: y += _row_high+14.
	if pins:
		pin_words.text = ("Choose a place in the list to put a pin in it." if listed else
			"Move the ring with the left stick. A puts a pin there." if use_pad else "Click a place on the map to put a pin in it.")
		pin_words.position = Vector2(STRIP.position.x,y)
		y = lines_end(pin_words)+8.
	strip_back.size.y = y-strip_back.position.y+6.

func _first_keys(ids:Array,clear_:bool) -> void:
	first_row.visible = clear_ and not ids.is_empty()
	var shows := "%s %s %s" % [ids,use_pad,keys]
	if shows==_first_shows: return
	_first_shows = shows
	first_row.position = Vector2(roundf(640.-_caps(first_row,ids,0.).x*.5),661.)

## Where the last line of a goal ends. Its lines stand in the middle of their box or
## at the top of it.
static func lines_end(goal:Label) -> float:
	var gap := goal.get_theme_constant("line_spacing")
	var high := goal.get_line_count()*(goal.get_line_height()+gap)-gap
	if goal.vertical_alignment==VERTICAL_ALIGNMENT_TOP: return goal.position.y+high
	return goal.position.y+(goal.size.y+high)*.5

## A short list low on the picture. She can still look round while she thinks.
func _answer_rows(list:Dictionary,picked:int,direct:bool) -> void:
	if list!=_answers or picked!=_picked or use_pad!=_pad_answers or direct!=_direct:
		_answers = list.duplicate()
		_picked = picked
		_pad_answers = use_pad
		_direct = direct
		for child in answer_box.get_children(): child.queue_free()
		var wide := 0.
		for id in list: wide = maxf(wide,BOLD.get_string_size(str(list[id]),HORIZONTAL_ALIGNMENT_LEFT,-1,21).x)
		wide = clampf(wide+92.,300.,900.)
		var top := 690.-ROW*list.size()
		if not list.is_empty() and list not in _taught and _taught.size()<2: _taught.append(list.duplicate())
		var says := _how(list.size(),direct) if list in _taught else ""
		_floor = 651. if list.is_empty() else top-12.
		if says!="":
			var high := roundf(22.*_grown)
			_floor -= high
			if solid_back.get_meta("enabled",false):
				var broad := BODY.get_string_size(says,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(16*_grown)).x+28.
				fill(answer_box,Rect2(roundf(640.-broad*.5),top-high-4.,roundf(broad),high),Color("030909"))
			shadow(label(answer_box,says,Rect2(340,top-high-3.,600,high),roundi(16*_grown),CREAM,BODY,HORIZONTAL_ALIGNMENT_CENTER))
		var i := 0
		for id in list:
			var lit := i==picked
			var row := card(answer_box,Rect2(640.-wide*.5,top+i*ROW,wide,ROW-4.),Color("1d2a29f2") if lit else Color("060b0ddd"),2,3)
			if lit: fill(row,Rect2(0,0,3,ROW-4.),AMBER)
			label(row,"" if use_pad else str(i+1),Rect2(18,5,24,26),18,AMBER,MONO)
			label(row,str(list[id]),Rect2(22 if use_pad else 48,4,wide-60,28),21,CREAM if lit or picked<0 else PALE,BOLD)
			if use_pad and (lit or (picked<0 and i==0)):
				label(row,"A" if lit or (direct and list.size()==1) else "↓",Rect2(wide-62,5,50,26),16,AMBER,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
			i += 1
	answer_box.visible = not list.is_empty()

## "Press 1, 2 or 3", or what it is on a controller.
func _how(many:int,direct:bool) -> String:
	if use_pad: return "Press A" if many==1 and direct else "Press ↓, then A"
	var row := range(1,many+1).map(func(i): return str(i))
	var last:String = row.pop_back()
	return "Press "+(", ".join(row)+" or " if row else "")+last

## The same for the night that leaves the station. What d holds is in town/host.gd.
func night_frame(dt:float,d:Dictionary) -> void:
	_stand_beside(d.modal in ["map","directory"])
	_real_keypad = d.modal=="dial" and not d.get("panel",true)
	quiet_goal.position.x = RIGHT_OF_PANEL if d.modal=="dial" and d.get("panel",false) else CORNER.x
	if not _beside: front_goal.position.x = quiet_goal.position.x
	var clear_:bool = d.dark<.4 and (d.free or _beside or d.modal in ["atlas","window","dial"])
	objective.visible = false
	_goal_line(dt,d.goal,d.guide,d.asked>0. or (d.guide and d.stay),clear_)
	_key_hints(dt,d.keys,WAYS_OUT.get(d.modal,"") if d.dark<.4 else "")
	_back_goal()
	_down_the_strip(d.modal=="map" and d.get("pins",true),d.get("listed",false))
	_first_keys(d.get("first",[]),d.free and d.dark<.4 and d.answers.is_empty())
	_answer_rows(d.answers if d.dark<.4 else {},d.picked,d.get("direct",true))
	if d.free:
		if not caption_bg.visible: intro_timer = maxf(0.,intro_timer-dt)
		help_timer = maxf(0.,help_timer-dt)
	alert_timer = maxf(0.,alert_timer-dt)
	_place_sound(89. if d.free else 57. if d.modal=="atlas" else -9.)
	alert.visible = alert_timer>0. and d.dark<.4
	alert.modulate.a = minf(alert_timer*2.,1.)
	intro.visible = d.free and intro_timer>0. and not caption_bg.visible
	intro.modulate.a = clampf(minf(5.2-intro_timer,intro_timer)*1.7,0.,1.)
	bell.text = "[ "+str(d.ringing).to_upper()+" PHONE RINGING ]" if d.ringing!="" else ""
	bell.position = BELL_DESK if d.free else BELL_PAPER
	bell.visible = d.dark<.4 and (d.free or alert_timer<=0.)
	dot.visible = d.free
	dot.modulate.a = 1.
	dot.over(d.free and d.word!="",dt)
	prompt_bg.modulate.a = 1.
	prompt_bg.visible = d.free and d.word!=""
	if prompt_bg.visible:
		var wording:String = (("A    " if use_pad else keys.use+"    ") if d.fresh else "")+d.word
		if d.id!=prompt_id or wording!=prompt.text:
			prompt.text = wording
			_place_prompt(d.id)
	else: prompt_id = ""
	hint.visible = false
	hook.visible = d.free and d.dark<.4
	var skip:String = "X  Skip" if use_pad else keys.skip+"  Skip"
	if d.receiver!="":
		# Nothing about hanging up while something else can be used, and never the same key.
		var down:String = "" if d.word!="" else ("B  Hang up" if use_pad else "Esc  Hang up")
		hook.text = down+("   " if down!="" and d.speaking else "")+(skip if d.speaking else "")
	else: hook.text = skip if d.speaking and d.get("skips",true) else ""
	if caption_bg.visible: place_caption()
	if prompt_bg.visible and d.id!="radio":
		# What there is to see in the glass is in the middle of it. Nothing that is said
		# may cover what she can do.
		var low := 496. if d.id=="window" else 396.
		prompt_bg.position.y = minf(low,caption_bg.position.y-46.) if caption_bg.visible else low
	if prompt_bg.visible and d.id in ["notes","photo"]: _beside_paper(d.shape,d.speaking)

func frame(dt:float,id:String,receiver:String,ringing:String,task:String,guide:bool,free:bool,speaking:bool=false,target_shape:CollisionShape3D=null) -> void:
	var available := free and not speaking and receiver==""
	# On an early start keep the opening dateline clear of Kit's subtitles.
	# Let it finish once, without flashing back in every gap in her speech.
	var early_tape := help_timer>0 and intro_timer>0 and handover_playing
	if early_tape: intro.position.y = -309
	if shown_task!=task:
		shown_task = task
		objective.text = task
		task_timer = 10.0
	if free:
		if early_tape or not caption_bg.visible: intro_timer = maxf(0,intro_timer-dt)
		help_timer = maxf(0,help_timer-dt)
		if intro_timer<=0 and available and not company: task_timer = maxf(0,task_timer-dt)
	else:
		if help_timer>0: intro_timer = 0
	if ringing=="waiting" and alert.text=="[ Open line ]": alert_timer = 0.
	alert_timer = maxf(0,alert_timer-dt)
	alert.position.y = 89 if free else (57 if instrument=="atlas" else -9)
	alert.visible = alert_timer>0
	alert.modulate.a = minf(alert_timer*2,1.0)
	intro.visible = free and intro_timer>0 and (early_tape or not caption_bg.visible)
	intro.modulate.a = clampf(minf(5.2-intro_timer,intro_timer)*1.7,0,1)
	objective.visible = available and guide and (keep_task or (task_timer>0 and not company)) and intro_timer<0.7 and not task.is_empty()
	objective.modulate.a = 1.0 if keep_task else minf(task_timer*2,1)
	solid_back.visible = objective.visible and solid_back.get_meta("enabled",false)
	solid_back.modulate.a = objective.modulate.a
	if ringing=="waiting":
		bell.text = "[ RED LINE • CALL WAITING ]"
	else:
		bell.text = "[ "+ringing.to_upper()+" PHONE RINGING ]" if ringing!="" else ""
		# Above an open page there is room for one line.
		if ringing!="" and single!="": bell.text = "[ BEIGE PHONE • ONE RING ]\n"+single if free else "[ BEIGE • ONE RING • "+single+" ]"
	bell.position = BELL_DESK if free else BELL_PAPER
	bell.visible = free or alert_timer<=0
	dot.visible = free
	prompt_bg.visible = free and id!="" and receiver=="" and (intro_timer<=0 or id=="tape")
	# Words that come through the door have the door to themselves.
	if id=="peephole" and caption_bg.visible: prompt_bg.visible = false
	var name_text:String = VERBS.get(id,id)
	if id=="crt" and waiting_at_crt and guide and not speaking:
		name_text="Terminal  /  Review or wait"
	if id=="tape" and handover_playing:
		name_text="Rewind     RB  Stop" if use_pad else "Rewind     Backspace  Stop"
	if id in ["red","beige"] and id==ringing:
		name_text = "Answer "+id+" phone"
	
	var wording:String=("A    " if use_pad else keys.use+"    ")+name_text
	if id!=prompt_id or wording!=prompt.text:
		prompt.text=wording
		_place_prompt(id)
	# Advice to sit still is no use to somebody who has forgotten the key.
	var advised := objective.visible and not seated and "sit still" in task.to_lower()
	hint.visible = free and intro_timer<.45 and (help_timer>0 or advised) and not caption_bg.visible and receiver==""
	if advised and help_timer<=0:
		hint.text = "↓  Sit" if use_pad else keys.seat+"  Sit"
	elif seated:
		hint.text = "R  Look     A  Use     ↓  Stand     View  Shift log" if use_pad else seat_hint
	else:
		hint.text = "L  Move    R  Look    A  Use    ↓  Sit    View  Shift log" if use_pad else key_hint
	# Nobody needs a prompt while the night passes by itself. The first touch
	# brings it back.
	dot.modulate.a = 1.-smoothstep(0.,1.5,rested)
	prompt_bg.modulate.a = dot.modulate.a
	hook.visible = free
	if receiver=="red" and free and id=="atlas":
		hook.text = "A  Mark map   B  Hang up   X  Skip" if use_pad else "%s  Mark map   Esc  Hang up   %s  Skip"%[keys.use,keys.skip]
	elif receiver=="red" and instrument in ["atlas","map"]:
		hook.text = ""
	elif receiver!="":
		# Nothing can be skipped on an open line.
		var middle:String = "" if not speaking else ("X  Skip   " if use_pad else keys.skip+"  Skip   ")
		hook.text = "B  Hang up   "+middle+"View  Log" if use_pad else "%s  Hang up   %s%s  Log"%[keys.use,middle,keys.log]
	elif caption_bg.visible:
		hook.text = "X  Skip" if use_pad else keys.skip+"  Skip"
	else:
		hook.text = ""
	if caption_bg.visible:
		place_caption()
	if prompt_bg.visible and id in ["notes","names","photo","peephole"]:
		_beside_paper(target_shape,speaking)
