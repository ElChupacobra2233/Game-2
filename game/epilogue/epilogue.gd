extends Node3D
## After the last decision, hold a few still views of the actual station.
## The voices continue over them. Nothing the player declined to investigate
## during the shift should have a compulsory second appearance here.
const CUTS := {
	"nine_minutes":[["bolt",1.5],["lot",7.8],["chair",3.2]],
	"first_entry":[["chair",3.0],["form",5.4],["phone",2.4]],
	"roll_call":[["hall",3.4],["phone",3.8],["desk",2.1]],
	"low_water":[["clock",2.6],["phone",3.2],["attendance",4.1]],
	"carbon":[["bolt",1.9],["form",6.4]],
	"no_carrier":[["radio",2.2],["clock",2.2],["desk",5.0]],
	"folding_chairs":[["beige",3.5],["photo",3.2],["hall",3.8]],
	"relief":[["bolt",1.8],["hall",2.8],["desk",5.8]],
	"long_book":[["form",6.1],["photo",3.5]],
	"staffed":[["radio",2.4],["desk",4.9],["phone",2.8]],
	"chorus":[["beige",2.8],["phone",2.8],["desk",4.3]],
	"county_line":[["photo",3.5],["clock",2.3],["chair",4.2]],
	"late_relief":[["hall",3.1],["desk",5.8]],
	"low_count":[["lot",4.4],["attendance",4.3]],
	"lost_station":[["radio",2.6],["hall",4.2],["phone",2.6]]
}
const EXTRA_LINES := {"nine_minutes":[.45,"coda_vega"],"roll_call":[4.3,"coda_present"],
	"folding_chairs":[.45,"coda_ora"],"no_carrier":[4.5,"coda_old"]}
# Whoever spoke last in these is still there when the picture goes.
const OPEN := {"nine_minutes":"radio","no_carrier":"radio","low_count":"radio",
	"low_water":"phone","chorus":"phone","staffed":"phone","late_relief":"phone"}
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
var paper_ink := StandardMaterial3D.new()
var paper_light := OmniLight3D.new()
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
var skip_requested := false

func _ready() -> void:
	# A creased, ruled copy lying just inside the sill.
	paper = MeshInstance3D.new()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var point := func(i:int,j:int):
		var u := float(i)/24
		var v := float(j)/16
		var bow := .002*pow(absf(v-.48)*2.,3.)+.001*sin(38.*u)*cos(8.*v)
		var corner := .014*smoothstep(.65,1.,u)*smoothstep(.7,1.,v)
		var crease := .0025*maxf(0.,1.-absf(.5-u)*22.)
		surface.set_uv(Vector2(u,v))
		surface.add_vertex(Vector3((.5-u)*.298,bow+corner+crease,(.5-v)*.211))
	for j in 16:
		for i in 24:
			point.call(i,j)
			point.call(i+1,j)
			point.call(i+1,j+1)
			point.call(i+1,j+1)
			point.call(i,j+1)
			point.call(i,j)
	surface.index()
	surface.generate_normals()
	paper.mesh=surface.commit()
	paper_ink.roughness=.85
	paper_ink.cull_mode=BaseMaterial3D.CULL_DISABLED
	paper_ink.emission_enabled=true
	paper_ink.emission_energy_multiplier=.25
	paper.material_override=paper_ink
	add_child(paper)
	add_child(paper_light)
	paper_light.light_color=Color("fff0d1")
	paper_light.light_energy=.72
	paper_light.omni_range=.84
	paper_light.position=Vector3(-.2,.36,7.38)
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
	previous=""
	seconds=0
	draw_time=0
	fade=1
	var key := "six" if kind=="long_book" else "first"
	if kind=="carbon": key = "amos" if game.shift.state.medic_result=="lost" else "tess"
	paper_ink.albedo_texture = COUNTY[key]
	paper_ink.emission_texture = COUNTY[key]
	game.player.cinematic = true
	game.player.walking = false
	game.player.torch.visible = false
	game.player.camera.make_current()
	game.vignette.set_shader_parameter("aperture",0.0)
	game.hud.instrument=""
	game.hud.reading=false
	show()
	_sample(game)

func close(_game) -> void:
	hide()
	running=false
	complete=false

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
	seconds+=dt
	draw_time=minf(seconds,duration-.001)
	if EXTRA_LINES.has(kind):
		var voice:Array = EXTRA_LINES[kind]
		if seconds>=voice[0] and _once("voice"):
			var idx:=0
			for line in lines[voice[1]]:
				game.dialogue.enqueue(voice[1]+"_"+str(idx),line.speaker,line.text)
				idx+=1
	_sample(game)
	if open_line=="" and shot=="phone" and seconds>=duration-1.0 and _once("tail") and not game.dialogue.busy():
		game.sound.fx("disconnect")
	complete = seconds>=duration and not game.dialogue.busy()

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
	paper_light.visible=paper.visible
	if shot!=previous:
		match shot:
			"bolt": game.sound.fx("locked" if kind!="relief" else "switch")
			"chair":
				if kind=="nine_minutes" and not game.dialogue.busy(): game.sound.fx("creak")
			"form": game.sound.fx("paper")
			"radio":
				if not game.dialogue.busy(): game.sound.fx("static")
			"attendance": game.sound.fx("beep")
		previous=shot
	var cam:Camera3D=game.player.camera
	match shot:
		"bolt":
			_frame(cam,Vector3(.12,1.4,7.35),Vector3(.396,1.21,7.85),31.)
		"lot":
			# Vega can see the lot from where he is. We only get the same
			# rain-streaked glass the dispatcher has looked through all night.
			_frame(cam,Vector3(-.30,1.105,1.04),Vector3(.19,.83,-3.49),33.)
		"chair":
			_frame(cam,Vector3(1.615,1.175,2.398),Vector3(.08,.944,.85),36.)
		"form":
			paper.position=Vector3(.04,.0315,7.53)
			paper.rotation.y=.04
			_frame(cam,Vector3(.04,.422,7.425),Vector3(.04,.0315,7.53),39.)
		"phone":
			_frame(cam,Vector3(.055,1.02,1.01),Vector3(.247,.837,.029),26.)
		"beige":
			_frame(cam,Vector3(-.415,1.112,.423),Vector3(-.704,.834,-.042),28.)
		"desk":
			_frame(cam,Vector3(0,1.36,4.50),Vector3(0,1.118,.38),31.)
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
			_frame(cam,Vector3(.17,1.49,3.4),Vector3(0,1.23,7.848),41.)

func _frame(cam:Camera3D,eye:Vector3,focus:Vector3,angle:float) -> void:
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
	if shot=="attendance":
		var count:=clampi(ceili(9.*smoothstep(.02,3.25,elapsed)),0,9)
		state.screen="BELLWETHER  /  DISPATCH\nATTENDANCE   16 NOV 97\n------------------------\n\nRETURN PAIR   0009\nPRESENT    "+str(count)+" / 9\n\n"+"I  ".repeat(count)+"\n\nLINE OPEN" if kind=="low_water" else "BELLWETHER   03:32\n\nSOUTH BANK\nNO RESPONSE\n\nEND OF REGISTER\n\nSTART AGAIN"
