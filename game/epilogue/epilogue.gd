extends Node3D
## Short live-action blocking in the same station, sampled by elapsed time so slow frames
## cannot miss a voice, a shutter or the moment a piece of evidence reaches the floor.
const CUTS := {
	"nine_minutes":[["bolt",1.5],["lot",7.8],["chair",3.2]],
	"first_entry":[["chair",3.0],["form",5.4],["phone",2.4]],
	"roll_call":[["hall",3.4],["phone",3.8],["desk",2.1]],
	"low_water":[["clock",2.6],["attendance",4.1],["phone",3.2]],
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
var shot := ""
var elapsed := 0.0
var duration := 0.0
var cuts := []
var previous := ""
var played := {}
var witness := false
var seconds := 0.0
var blend := 0.0
var skip_requested := false

func _ready() -> void:
	# A creased, ruled sheet. The leading edge catches the tile as it moves.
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
	witness = false
	kind = game.shift.ending_id
	if kind=="relief" and game.full_shift: kind="late_relief"
	cuts = CUTS.get(kind,CUTS.lost_station)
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

func close(game) -> void:
	if witness and game.storm.has_method("set_witness"): game.storm.set_witness(false)
	hide()
	running=false
	witness=false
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
	if seconds>=duration-1.0 and _once("tail"): game.sound.fx("disconnect")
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
	var blink := .28 if game.prefs.flash_reduce else .15
	fade=1.-smoothstep(0.,blink,minf(elapsed,length-elapsed))
	fade=maxf(fade,smoothstep(duration-1.05,duration,draw_time))
	if kind=="lost_station" and shot=="hall": fade=maxf(fade,.2)
	var outside:bool = shot=="lot" and elapsed>=1.4 and kind=="nine_minutes"
	if witness!=outside:
		witness=outside
		if game.storm.has_method("set_witness"): game.storm.set_witness(witness)
	paper.visible=shot=="form"
	paper_light.visible=paper.visible
	if shot!=previous:
		match shot:
			"bolt": game.sound.fx("locked" if kind!="relief" else "switch")
			"chair": game.sound.fx("creak")
			"form": game.sound.fx("paper")
			"radio": game.sound.fx("static")
			"attendance": game.sound.fx("beep")
			"hall": game.sound.fx("wet_step")
		previous=shot
	var cam:Camera3D=game.player.camera
	var f := blend*clampf(game.prefs.sway,0.,1.)
	match shot:
		"bolt":
			_frame(cam,Vector3(.12,1.4,7.35),Vector3(.396,1.21,7.85),31.-4.*f)
		"lot":
			_frame(cam,Vector3(-1.35,1.47,-1.28),Vector3(-3.43,.48,-9.89),22.-9.*f)
		"chair":
			_frame(cam,Vector3(-.57,1.08,1.45),Vector3(-2.055,.66,2.626),44.-7.*f)
		"form":
			var track:=smoothstep(.07,1.75,elapsed)
			paper.position=Vector3(.04,.0315,lerpf(8.14,7.53,track))
			paper.rotation.y=.2-.16*track
			_frame(cam,Vector3(.04,.422,7.425),Vector3(.04,.0315,7.57-.04*track),48.-11.*f)
		"phone":
			_frame(cam,Vector3(.129,1.044,.8),Vector3(.316,.856,.341),33.-4.*f)
		"beige":
			_frame(cam,Vector3(-.415,1.112,.423),Vector3(-.704,.834,-.042),29.-2.*f)
		"desk":
			_frame(cam,Vector3(0,1.45,4.65-.69*f),Vector3(.04,1.207,.547),34.-12.*f)
		"radio":
			_frame(cam,Vector3(-.217,.981,.403),Vector3(-.043,.838,-.112),26.-2.*f)
		"photo":
			_frame(cam,Vector3(1.004,1.028,.078),Vector3(1.084,.866,-.354),24.-3.*f)
		"clock":
			_frame(cam,Vector3(.997,1.516,-.226),game.station.CLOCK_CENTER,25.-6.*f)
		"attendance":
			_frame(cam,Vector3(-.166,1.086,.126),Vector3(-.468,.977,-.2),35.-6.*f)
		"hall":
			_frame(cam,Vector3(.17,1.49,3.118+.43*f),Vector3(0,1.23,7.848),46.-8.*f)

func _frame(cam:Camera3D,eye:Vector3,focus:Vector3,angle:float) -> void:
	cam.global_position=eye
	cam.look_at(focus)
	cam.fov=angle

func overlay(state:Dictionary) -> void:
	state.receiver=""
	state.ringing=""
	state.double=shot=="desk" and kind in ["relief","late_relief","roll_call","staffed","chorus"]
	state.double_time=elapsed if state.double else 0.0
	state.lift_red=smoothstep(.4,2.05,elapsed) if shot=="phone" else 0.
	state.bolt_turn=-.5*PI*smoothstep(.32,1.21,elapsed) if kind=="relief" and shot=="bolt" else 0.
	if shot=="chair": state.chair_yaw=lerpf(.82,-2.34,smoothstep(.3,2.75,elapsed))
	if shot=="attendance":
		var count:=clampi(ceili(9.*smoothstep(.02,3.25,elapsed)),0,9)
		state.screen="BELLWETHER  /  DISPATCH\nATTENDANCE   16 NOV 97\n------------------------\n\nRETURN PAIR   0009\nPRESENT    "+str(count)+" / 9\n\n"+"I  ".repeat(count)+"\n\nLINE OPEN" if kind=="low_water" else "BELLWETHER   03:32\n\nSOUTH BANK\nNO RESPONSE\n\nEND OF REGISTER\n\nSTART AGAIN"
