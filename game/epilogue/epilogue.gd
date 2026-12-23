extends Node3D
## After the last decision, hold a few still views of the actual station.
## The voices continue over them. Nothing the player declined to investigate
## during the shift should have a compulsory second appearance here.
const Atmosphere := preload("res://world/atmosphere.gd")
const CUTS := {
	"nine_minutes":[["bolt",1.5],["lot",7.8],["chair",3.9]],
	"first_entry":[["form",4.6],["chair",6.0],["phone",2.6]],
	"roll_call":[["hall",3.4],["phone",3.8],["desk",3.5]],
	"low_water":[["clock",2.6],["phone",3.2],["attendance",7.3]],
	"carbon":[["bolt",1.9],["form",6.4]],
	"no_carrier":[["radio",2.2],["clock",2.2],["desk",6.2]],
	"folding_chairs":[["beige",3.5],["photo",3.2],["hall",3.8]],
	"relief":[["bolt",1.8],["desk",2.8],["hall",5.4]],
	"long_book":[["form",6.1],["photo",3.5]],
	"staffed":[["radio",2.4],["desk",4.9],["phone",2.8]],
	"chorus":[["beige",2.8],["phone",2.8],["desk",4.3]],
	"county_line":[["photo",3.5],["clock",2.3],["chair",4.2]],
	"late_relief":[["hall",3.1],["desk",5.8]],
	"low_count":[["lot",4.4],["attendance",4.3]],
	"lost_station":[["radio",2.6],["hall",4.2],["phone",4.4]]
}
const EXTRA_LINES := {"nine_minutes":[.45,"coda_vega"],"roll_call":[4.3,"coda_present"],
	"folding_chairs":[.45,"coda_ora"],"no_carrier":[4.5,"coda_old"]}
# Whoever spoke last in these is still there when the picture goes.
const OPEN := {"nine_minutes":"radio","no_carrier":"radio","low_count":"radio",
	"low_water":"phone","chorus":"phone","staffed":"phone","late_relief":"phone"}
# With the mains off a picture needs longer in the camera. The windows are all
# the light there is then, and an empty chair has to be seen to be empty.
const OPENED := {"desk":2.3,"chair":2.3,"phone":1.9,"beige":1.9,"photo":1.9,"clock":1.9,"radio":1.7,"attendance":1.4}
# The last picture outstays the last voice by this much, fade included.
const REST := 2.6
# The sound that answers that voice, its caption, and how long before the end.
const REPLY := {
	"nine_minutes":["sit","[A chair creaks.]",2.4],
	"relief":["sit","[Chair creaks at the desk.]",2.4],
	"late_relief":["graphite","[A pencil writes.]",2.4,2.1,1.65],
	"roll_call":["cassette_stop","[The tape stops.]",2.1],
	"first_entry":["disconnect","[The line goes dead.]",1.6],
	"lost_station":["disconnect","[The line goes dead.]",1.6]
}
# Seconds into the roll at which each child is marked present. One is late.
const MARKS := [.7,1.05,1.5,1.85,2.3,2.65,3.1,3.45,4.9]
const COUNTY := {
	"amos":preload("res://epilogue/amos.jpg"),"tess":preload("res://epilogue/tess.jpg"),
	"first":preload("res://epilogue/first.jpg"),"six":preload("res://epilogue/six.jpg")
}
var lines:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sound/coda.json"))
var draw_time := 0.0
var fade := 0.0
var running := false
var complete := false
var paper:MeshInstance3D
var paper_ink := ShaderMaterial.new()
var paper_shade:MeshInstance3D
const Hall := preload("res://world/hall.gd")
var kind := ""
var open_line := ""
var shot := ""
var elapsed := 0.0
var duration := 0.0
var cuts := []
var previous := ""
var played := {}
var seconds := 0.0
var blend := 0.0
var present := 0
var eye := Vector3.ZERO
var skip_requested := false

func _ready() -> void:
	# A second copy lying just inside the sill, in what the rain has let in.
	paper = MeshInstance3D.new()
	var net := PlaneMesh.new()
	net.size = Vector2(.298,.211)
	net.subdivide_width = 71
	net.subdivide_depth = 51
	paper.mesh = net
	paper_ink.shader = preload("res://epilogue/record.gdshader")
	paper_ink.set_shader_parameter("soaked",preload("res://epilogue/soaked.png"))
	paper_ink.set_shader_parameter("treads",preload("res://world/finishes/hall_prints.png"))
	paper.material_override = paper_ink
	paper.layers = Hall.LAYER
	# The shader rolls a corner up. Without this it could leave with the flat one.
	paper.custom_aabb = AABB(Vector3(-.17,-.01,-.13),Vector3(.34,.09,.26))
	add_child(paper)
	paper_shade = MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2(.46,.38)
	paper_shade.mesh = ground
	paper_shade.material_override = ShaderMaterial.new()
	paper_shade.material_override.shader = preload("res://epilogue/record_shade.gdshader")
	paper_shade.material_override.render_priority = 1
	paper_shade.layers = Hall.LAYER
	paper_shade.position.y = -.0005
	paper.add_child(paper_shade)
	hide()

func begin(game) -> void:
	running = true
	complete = false
	skip_requested = false
	kind = game.shift.ending_id
	if kind=="relief" and game.full_shift: kind="late_relief"
	cuts = CUTS.get(kind,CUTS.lost_station)
	open_line = OPEN.get(kind,"")
	if kind=="long_book":
		var answer:String = game.shift.Relief.attendance(game.shift)
		# Ruth asked for a name. Only reading it back lets her go.
		if answer!="readback": open_line = "phone"
		if answer=="unattended":
			# Same rescued names. Stay on the cradle after Ruth tries again.
			cuts = [["form",5.4],["photo",2.3],["phone",3.8]]
	game.sound.hold_line(open_line)
	duration = 0
	for cut in cuts: duration+=cut[1]
	played.clear()
	present=0
	previous=""
	seconds=0
	draw_time=0
	fade=1
	var key := "six" if kind=="long_book" else "first"
	if kind=="carbon": key = "amos" if game.shift.state.medic_result=="lost" else "tess"
	paper_ink.set_shader_parameter("ink",COUNTY[key])
	paper_ink.set_shader_parameter("tile",Hall.TILE.surface)
	game.station._hall.adopt(paper_ink)
	game.player.cinematic = true
	game.player.walking = false
	game.player.torch.visible = false
	game.player.camera.make_current()
	game.pressed.visible = false
	game.hud.instrument=""
	game.hud.reading=false
	# The list is answered at her ear while the picture is still black. It is
	# printed here, since whatever stood there before the film has been wiped.
	if kind=="roll_call": game.hud.message("[ A breath, very close. ]",2.6)
	show()
	_sample(game)

func _expose(game,open:float) -> void:
	game.environment.tonemap_exposure = game.prefs.brightness*Atmosphere.EXPOSURE*open

func close(game) -> void:
	hide()
	running=false
	complete=false
	_expose(game,1.)
	# The report behind it does without the room.
	game.get_viewport().disable_3d=false

func skip() -> void:
	skip_requested=true

func _once(id:String) -> bool:
	if played.has(id): return false
	played[id]=true
	return true

func advance(dt:float,game) -> void:
	if skip_requested:
		game.dialogue.clear()
		complete=true
		fade=1.0
		return
	# Nobody has to finish a sentence over black, or to be answered at once.
	var reply:Array = REPLY.get(kind,[])
	var rest := REST if reply.is_empty() else maxf(REST,reply[2]+1.)
	seconds=minf(seconds+dt,maxf(seconds,duration-rest) if game.dialogue.busy() else duration)
	draw_time=minf(seconds,duration-.001)
	if EXTRA_LINES.has(kind):
		var voice:Array = EXTRA_LINES[kind]
		if seconds>=voice[0] and _once("voice"):
			var idx:=0
			for line in lines[voice[1]]:
				game.dialogue.enqueue(voice[1]+"_"+str(idx),line.speaker,line.text)
				idx+=1
	_sample(game)
	for at in reply.slice(2):
		if seconds>=duration-at and _once(str(at)):
			game.sound.fx(reply[0])
			game.hud.caption("",reply[1],game.prefs.caption_size)
	complete = seconds>=duration
	if complete: game.hud.caption("","",21)

func _sample(game) -> void:
	elapsed=draw_time
	var length := 0.0
	for cut in cuts:
		length = cut[1]
		if elapsed<length:
			shot=cut[0]
			break
		elapsed-=length
	blend=smoothstep(0.,1.,elapsed/length)
	var blink := .40 if game.prefs.flash_reduce else .28
	fade=1.-smoothstep(0.,blink,minf(elapsed,length-elapsed))
	fade=maxf(fade,smoothstep(duration-1.05,duration,draw_time))
	if kind=="lost_station" and shot=="hall": fade=maxf(fade,.2)
	paper.visible=shot=="form"
	if shot!=previous:
		match shot:
			"bolt": game.sound.fx("locked" if kind!="relief" else "switch")
			"form": game.sound.fx("paper")
			"radio":
				if not game.dialogue.busy(): game.sound.fx("static")
			"attendance": game.sound.fx("beep")
		if shot==cuts.back()[0]:
			# The room makes way for whatever is left to hear in it.
			game.sound.hold_line(open_line,true)
			if kind=="relief": game.sound.fx("silence")
		previous=shot
	if kind=="low_water" and shot=="attendance" and present<MARKS.size() and elapsed>=MARKS[present]:
		present+=1
		game.sound.fx("graphite")
	_expose(game,1. if game.shift.power else OPENED.get(shot,1.))
	var cam:Camera3D=game.player.camera
	match shot:
		"bolt":
			_frame(cam,Vector3(.12,1.4,7.35),Vector3(.396,1.21,7.85),31.)
		"lot":
			# Vega can see the lot from where he is. We only get the same
			# rain-streaked glass the dispatcher has looked through all night.
			_frame(cam,Vector3(-.30,1.105,1.04),Vector3(.19,.83,-3.49),33.)
		"chair":
			# The seat stays clear of the captions.
			_frame(cam,Vector3(1.3,1.2,2.75),Vector3(.02,.74,.95),34.)
		"form":
			# Whoever came in stood on the corner of the last one.
			var trodden:bool = kind=="carbon" and game.station._footprints.visible
			paper_ink.set_shader_parameter("trodden",1. if trodden else 0.)
			paper.position=Vector3(-.03,.0045,7.515) if trodden else Vector3(.04,.0045,7.53)
			paper.rotation.y=-.07 if trodden else .04
			_frame(cam,paper.position+Vector3(0.,.3905,-.105),paper.position,39.)
		"phone":
			_frame(cam,Vector3(.055,1.02,1.01),Vector3(.247,.837,.029),26.)
		"beige":
			_frame(cam,Vector3(-.415,1.112,.423),Vector3(-.704,.834,-.042),28.)
		"desk":
			# From the doorway, a hand off the middle. Nobody stands on an axis.
			_frame(cam,Vector3(.12,1.36,4.50),Vector3(.045,.92,.38),32.)
		"radio":
			# Sight across the right edge of the standing talkback mic.
			_frame(cam,Vector3(.184,1.035,.333),Vector3(-.041,.84,-.141),28.)
		"photo":
			_frame(cam,Vector3(1.004,1.028,.078),Vector3(1.084,.866,-.354),23.)
		"clock":
			_frame(cam,Vector3(.997,1.516,-.226),game.station.CLOCK_CENTER,22.)
		"attendance":
			_frame(cam,Vector3(-.166,1.086,.126),Vector3(-.468,.977,-.2),30.)
		"hall":
			# Low enough for the wet trail to run out of the picture at the bottom,
			# with the sill well above the captions.
			_frame(cam,Vector3(.11,1.24,3.46),Vector3(.02,.74,7.75),42.)

func _frame(cam:Camera3D,from:Vector3,focus:Vector3,angle:float) -> void:
	eye=from
	cam.global_position=eye
	cam.look_at(focus)
	cam.fov=angle

func overlay(state:Dictionary) -> void:
	state.receiver=""
	state.ringing=""
	state.double=false
	state.occupied=false
	state.lift_red=0.
	# The knob keeps its last angle through the cut back to the hall.
	# Extended relief can also be earned without letting anybody inside.
	var admitted:bool=state.get("context",{}).get("door_reply","")=="open"
	var turned:=smoothstep(.32,1.21,draw_time) if kind=="relief" else float(admitted)
	state.bolt_turn=-.5*PI*turned
	# Each picture sounds like the place it was taken in.
	state.listener_position=eye
	# The chair is back at the desk wherever it was left. Nobody is in it.
	state.seat_blend=1.
	state.operator_heading=0.
	if shot=="attendance":
		state.screen="BELLWETHER  /  DISPATCH\nATTENDANCE   16 NOV 97\n------------------------\n\nRETURN PAIR   0009\nPRESENT    "+str(present)+" / 9\n\n"+"I  ".repeat(present)+"\n\nLINE OPEN" if kind=="low_water" else "BELLWETHER   03:32\n\nSOUTH BANK\nNO RESPONSE\n\nEND OF REGISTER\n\nSTART AGAIN"
