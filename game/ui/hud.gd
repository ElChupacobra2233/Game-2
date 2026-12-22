extends "res://ui/skin.gd"
const VERBS := {
	"strike":"Entry contact plate","watch":"Inspect monitor",
	"timecard":"Check time card","ticket":"Inspect claim ticket",
	"dub":"Review county dub","patch":"Emergency tie lines","manual":"Field binder","telemetry":"Spillway selector",
	"red":"Red telephone","beige":"Beige telephone","crt":"Dispatch terminal",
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
var dot:ColorRect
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

# Keep the seated sightline to the clock clear. The paper reader uses
# the outside margin so the notice stays off the centre of the sheet.
const BELL_DESK := Vector2(686,30)
const BELL_PAPER := Vector2(933,-3)

func _ready() -> void:
	super()
	dot = fill(self,Rect2(638,358,4,4),Color("fff5d6cc"))
	prompt_bg = card(self,Rect2(490,396,300,40),Color("091010da"),2,4)
	prompt = label(prompt_bg,"",Rect2(0,0,300,40),18,CREAM,BOLD,HORIZONTAL_ALIGNMENT_CENTER)
	alert = label(self,"",Rect2(154,89,972,60),21,AMBER,BOLD,HORIZONTAL_ALIGNMENT_CENTER,true)
	shadow(alert)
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
	ink.shader=Shader.new()
	ink.shader.code="""shader_type canvas_item;
void fragment() {
    float edge=1.0-smoothstep(.64,.96,UV.x);
    float band=smoothstep(.03,.30,UV.y)*(1.0-smoothstep(.54,.96,UV.y));
    COLOR=vec4(.012,.035,.042,COLOR.a*.81*edge*band);
}"""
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

func controls(labels:Dictionary,strong:bool,stay:bool) -> void:
	keys=labels
	_key_hint()
	keep_task=stay
	solid_back.set_meta("enabled",strong)
	prompt.add_theme_font_size_override("font_size",21 if strong else 18)
	prompt_bg.add_theme_stylebox_override("panel",flat(Color("030909") if strong else Color("091010da"),2,1))
	_place_prompt(prompt_id)
	var dot_size:=6 if strong else 4
	dot.position=Vector2(640,360)-Vector2.ONE*dot_size*.5
	dot.size=Vector2.ONE*dot_size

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
	var width := 572.0 if instrument in ["call","dial","radio","cabinet","door"] else 1136.0
	var fs := speech.get_theme_font_size("font_size")
	speech.custom_minimum_size.x = clampf(BOLD.get_string_size(speech.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x+12,280,width)

func place_caption() -> void:
	set_caption_width()
	caption_bg.reset_size()
	var base := 651.0
	if reading: base = 716.0
	if instrument in ["remote","feeds"]: base = 513.0
	if instrument in ["patch","telemetry","base"]: base = 710.0
	var center := 942 if instrument in ["call","dial","radio","cabinet","door"] else 640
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
