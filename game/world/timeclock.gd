extends "res://world/fixtures.gd"
## The dial follows the office clock. Only the host can supply a second stamp.
## The separate coat ticket belongs to the long shift.

const IMPACT := .19
const RELEASE := .52
const EARLY := "res://art/timecard.png"
const LATE := "res://art/timecard_late.png"
const TICKET := "res://art/ticket.png"
const RECEIPT := "res://art/coat_ticket.png"
const RECEIPT_SIZE := Vector2(.198,.1152)
const WET_AT := Vector3(-.237,.006,7.58)
const PIN_AT := Vector3(-.633,.982,5.767)
const SLOT := Vector3(.292,.02,.079)
const CLAIM_SIZE := Vector2(.118,.177)
var _crystal := ShaderMaterial.new()
var _hands: Array[Node3D] = []
var _lever: Node3D
var _slip: MeshInstance3D
var _carriage: Node3D
var _age := -1.
var _stamped := false
var _shown := false
var _stage := ""
var _string: Node3D
var _whole: Node3D
var _stub: Node3D
var _wet: Node3D
var _cut_mask := -1
var _issued := -2
var _copies: Array[ShaderMaterial] = []
var _pinned: Node3D
var _pocket: StaticBody3D
var _peg: StaticBody3D
var _floor: StaticBody3D

func _ready() -> void:
	if _mat.is_empty():
		_palette()
	if not _hall:
		_hall = preload("res://world/hall.gd").new()
	if not _mat.has("tinned"):
		preload("res://world/threshold.gd").stocks(self)
	_finish("recorder","4d5647",.50,.02,"paint",.67)
	_finish("biscuit","a3957a",.38,.02,"paint",.52)
	_finish("button","3a1c18",.3,.02,"paint",.64)
	_finish("floss","a98d54",.91)
	var body := _at(self,Vector3(.89,1.46,6.88),-90.)
	_case(body)
	_dial(body)
	_rack(body)
	_crank(body)
	_batch_static()
	_hall.take(self)
	_show_claim("none")

func _part_zone(_point: Vector3) -> int:
	return HALL

func _case(body: Node3D) -> void:
	# The heavy recorder sits on a timber mounting board with a lower ledge.
	# Its lead drops to an outlet box above the wainscot.
	_shade(body,Vector3(-.004,-.034,.048),Vector2(.487,.628),true,true)
	_fixture(body,"recorder")
	_hit(body,Vector3(.111,0,.125),Vector3(.609,.504,.237),"timecard")

func _dial(body: Node3D) -> void:
	var dial := _at(body,Vector3(0,.037,.194))
	var face := _finish("ink_recorder","ffffff",.89)
	face.albedo_texture=load(FINISHES+"payroll_dial.png")
	_crystal.shader=preload("res://world/payroll_glass.gdshader")
	_crystal.set_shader_parameter("dial",face.albedo_texture)
	_hall.special[face]=_hall.adopt(_crystal)
	var disc := SurfaceTool.new()
	disc.begin(Mesh.PRIMITIVE_TRIANGLES)
	disc.set_normal(Vector3.BACK)
	disc.set_uv(Vector2(.5,.5))
	disc.add_vertex(Vector3.ZERO)
	for i in 48:
		var a := TAU*i/48.
		disc.set_uv(Vector2(.5+.5*sin(a),.5-.5*cos(a)))
		disc.add_vertex(Vector3(.104*sin(a),.104*cos(a),0.))
	for i in 48:
		disc.add_index(0)
		disc.add_index(i+1)
		disc.add_index((i+1)%48+1)
	_piece(dial,disc.commit(),Vector3(0,0,.012),"ink_recorder")
	for k in 3:
		var h := _at(dial,Vector3(0,0,.014+.0025*k),0,true)
		_hands.append(h)
		var length: float = [.055,.082,.089][k]
		_b(h,Vector3(0,(length-.014)*.5,0),Vector3([.008,.0047,.0024][k],length+.014,.0018),"red" if k==2 else "seal")
	_c(dial,Vector3(0,0,.019),.006,.01,"brass",true)
	_c(dial,Vector3(0,0,.026),.003,.005,"nickel",true)

func _rack(body: Node3D) -> void:
	var frame := _at(body,Vector3(.292,0,.05))
	_shade(frame,Vector3(-.01,-.013,.002),Vector2(.242,.526),true,true)
	_b(frame,Vector3(0,.023,.008),Vector3(.172,.389,.016),"iron")
	_b(frame,Vector3(0,.181,.021),Vector3(.161,.029,.008),"biscuit")
	_b(frame,Vector3(0,.048,.021),Vector3(.135,.212,.008),"seal")
	for side in [-1.,1.]:
		_b(frame,Vector3(side*.066,.051,.029),Vector3(.017,.222,.025),"tinned")
		_b(frame,Vector3(side*.06,.049,.041),Vector3(.009,.224,.007),"recorder")
		for y in [-.041,.142]:
			_c(frame,Vector3(side*.066,y,.043),.004,.005,"brass",true)
	for i in 3:
		_b(frame,Vector3(0,-.061-.042*i,.044),Vector3(.154,.035,.022),"recorder")
		_b(frame,Vector3(0,-.045-.042*i,.057),Vector3(.154,.004,.009),"tinned")
		for side in [-1.,1.]:
			_c(frame,Vector3(side*.064,-.062-.042*i,.055),.003,.007,"tinned",true)
	_carriage = _at(body,SLOT,0,true)
	_slip = _card(_carriage,Vector3.ZERO,Vector2(.112,.168),EARLY,-1.38)

func _crank(body: Node3D) -> void:
	_c(body,Vector3(.179,-.175,.127),.021,.067,"nickel",true)
	_lever = _at(body,Vector3(.179,-.175,.168),0,true)
	_c(_lever,Vector3.ZERO,.019,.035,"seal",true)
	_c(_lever,Vector3(0,0,.019),.008,.009,"nickel",true)
	_b(_lever,Vector3(.079,0,0),Vector3(.158,.014,.016),"nickel")
	_c(_lever,Vector3(.149,0,0),.012,.026,"brass").rotation.z=PI/2.
	_ball(_lever,Vector3(.173,0,0),Vector3(.058,.048,.048),"seal")
	_batch_unit(_lever)
	_pose(0.)

func _display(stamp: bool) -> void:
	if stamp==_shown:
		return
	_shown=stamp
	_slip.material_override.set_shader_parameter("ink",load(LATE if stamp else EARLY))

func sync(state: Dictionary, hands: Array[Node3D], restored: bool) -> void:
	for i in 3:
		_hands[i].rotation.z=hands[i].rotation.z
	var title: bool = state.get("title",false)
	var stamped: bool = not title and state.get("director_memory",{}).get("punched",false)
	if restored or title:
		_age=-1.
		_pose(0.)
		_display(stamped)
	elif stamped and not _stamped:
		punch()
		if _age>=IMPACT:
			_display(true)
	elif not stamped and _stamped:
		_display(false)
	_stamped=stamped
	var claim: Dictionary = state.get("context",{}).get("coat",{})
	# The ticket over the coat belongs to the old night, and so does its riddle.
	var stage: String = claim.get("stage","blank") if state.get("campaign",false) and not title and not state.has("place") else "none"
	_show_claim(stage,claim.get("cuts",0),int(claim.get("issued",-1.)))

func punch() -> void:
	if _age<0.:
		_age=0.

func _pose(t: float) -> void:
	var stroke := smoothstep(.015,IMPACT,t)*(1.-smoothstep(.241,.48,t))
	var spring := sin((t-.229)*38.)*maxf(0.,.52-t)*.085 if t>.229 else 0.
	_lever.rotation.z=.228-.754*stroke+spring
	_carriage.position.y=SLOT.y-.026*stroke+spring*.27

func advance(delta:float) -> bool:
	if _age<0.:
		return false
	var hit := _age<IMPACT and _age+delta>=IMPACT
	_age+=delta
	_pose(_age)
	if hit:
		_display(_stamped)
	if _age>=RELEASE:
		_age=-1.
		_pose(0.)
	return hit

func _paper(parent: Node3D, part: String) -> void:
	var wet := part=="wet"
	var stub := part=="stub"
	var joined := part=="joined"
	var sheet := QuadMesh.new()
	sheet.size = CLAIM_SIZE if joined else (CLAIM_SIZE*Vector2(1.,.25) if stub else RECEIPT_SIZE)
	var data := _paper_mesh(sheet,.0031 if wet else .009)
	if stub:
		var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
		for n in uv.size():
			uv[n].y*=.25
		data[Mesh.ARRAY_TEX_UV]=uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var paper := _piece(parent,mesh,Vector3.ZERO,"ticket")
	paper.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if stub:
		return
	var material := ShaderMaterial.new()
	material.shader=load("res://world/claim.gdshader")
	material.set_shader_parameter("stock",load(TICKET if joined else RECEIPT))
	material.set_shader_parameter("print_die",load(FINISHES+"claim_ink.png"))
	material.set_shader_parameter("fibers",load(FINISHES+"grain.png"))
	material.set_shader_parameter("wet",wet)
	material.set_shader_parameter("joined",joined)
	paper.material_override=_hall.adopt(material)
	paper.layers=_hall.LAYER
	_copies.append(material)
	if wet:
		paper.rotation.x=-PI/2.

func _claim() -> void:
	var face := _finish("ticket","fffcf6",.82)
	face.albedo_texture=load(TICKET)
	face.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	face.emission_enabled=true
	face.emission_texture=face.albedo_texture
	face.emission_energy_multiplier=.047
	var peg := _at(self,Vector3(-.716,1.62,6.11),90.)
	_string = _at(peg,Vector3.ZERO)
	for side in [-1.,1.]:
		var previous := Vector3(.048,.335,-.061+.009*side)
		for i in range(1,7):
			var s := float(i)/6.
			var point := Vector3(.048*(1.-s)-.0046*s+side*.004*sin(PI*s),.335-.258*s,-.061*(1.-s)+.002+side*.006)
			var cord := _c(_string,(point+previous)*.5,.00134,previous.distance_to(point)+.001,"floss")
			cord.quaternion=Quaternion(Vector3.UP,previous.direction_to(point))
			previous=point
	_batch_unit(_string)
	_whole = _at(peg,Vector3.ZERO)
	_whole.rotation.z=.06
	_paper(_whole,"joined")
	_stub = _at(peg,Vector3(-.004,.0662,0))
	_stub.rotation.z=.06
	_paper(_stub,"stub")
	_peg = _hit(peg,Vector3(0,.026,0),Vector3(.29,.385,.112),"ticket")
	# The loose paper settles on wet tile clear of the sill and door sweep.
	_wet = _at(self,WET_AT,168.)
	_paper(_wet,"wet")
	_shade(_wet,Vector3(.004,-.001,.003),Vector2(.263,.179))
	_floor = _hit(self,WET_AT+Vector3.UP*.017,Vector3(.362,.045,.364),"ticket")
	# The original stays on the garment only if the dispatcher put it there.
	# It hangs from the flap of the ticket pocket, under its brass snap, and
	# leans the way the sleeve does.
	_pinned=_at(self,PIN_AT,88.)
	_pinned.rotation.x=deg_to_rad(-7.5)
	var lip := _at(_pinned,Vector3.FORWARD*.03)
	lip.name="Canvas"
	# A safety pin: one wire in front of the paper, the other through the cloth.
	var hardware := _at(lip,Vector3(.012,.0515,0))
	hardware.rotation.z=.09
	for wire in [[-.017,.0024,.017,.0024,.0026],[-.017,-.0018,-.0085,-.0030,.0022],[.0085,-.0040,.017,-.0024,.0022]]:
		var from := Vector3(wire[0],wire[1],wire[4])
		var to := Vector3(wire[2],wire[3],wire[4])
		_c(hardware,(from+to)*.5,.00065,from.distance_to(to),"chrome").quaternion=Quaternion(Vector3.UP,from.direction_to(to))
	for x in [-.0085,.0085]: _c(hardware,Vector3(x,-.0035,-.010),.00065,.024,"chrome",true)
	_c(hardware,Vector3(.0178,0,.0024),.0027,.0016,"chrome",true)
	_b(hardware,Vector3(-.0178,.0003,.0024),Vector3(.0056,.0068,.0024),"chrome")
	_batch_unit(hardware)
	var receipt := _at(lip,Vector3.ZERO)
	receipt.rotation.z=-.105
	_paper(receipt,"dry")
	_shade(lip,Vector3(.004,-.007,-.0025),Vector2(.217,.136),true,true)
	_pocket=_hit(_pinned,Vector3.ZERO,Vector3(.267,.192,.133),"ticket")
	for body in [_peg,_floor,_pocket]:
		body.collision_mask=0

func _show_claim(stage: String, cuts:=0, issued:=-1) -> void:
	if stage==_stage and _cut_mask==cuts and _issued==issued:
		return
	_stage=stage
	_cut_mask=cuts
	_issued=issued
	if not _whole:
		if stage=="none":
			return
		_claim()
	_string.visible=stage!="none"
	_whole.visible=stage=="blank"
	_stub.visible=stage in ["cut","floor","taken","paired","matched","kept","sent","filed","kit"]
	_wet.visible=stage=="floor"
	_pinned.visible=stage=="kit"
	_peg.collision_layer=2 if _whole.visible or stage in ["cut","matched","kept","sent","filed","kit"] else 0
	_floor.collision_layer=2 if _wet.visible else 0
	_pocket.collision_layer=2 if _pinned.visible else 0
	var mask := Vector4(cuts&1,(cuts>>1)&1,(cuts>>2)&1,(cuts>>3)&1)
	var t := (23*3600+47*60+issued)%86400
	var stamp := Vector4(floori(t/3600.),floori(t/60.)%60,t%60,1 if issued>=780 else 0) if issued>=0 else -Vector4.ONE
	for copy in _copies:
		copy.set_shader_parameter("cuts",mask)
		copy.set_shader_parameter("issued",stamp)
