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
const PIN_AT := Vector3(-.685,1.202,5.776)
const SLOT := Vector3(.292,.02,.079)
const CLAIM_SIZE := Vector2(.118,.177)
var _crystal := ShaderMaterial.new()
var _caged := true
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
	_finish("recorder","657668",.57,.16,"paint",.67)
	_finish("biscuit","d6c6a7",.65,.07,"paint",.52)
	_finish("button","953026",.39,.13,"paint",.64)
	_finish("floss","a98d54",.91)
	var body := _at(self,Vector3(.89,1.46,6.88),-90.)
	_case(body)
	_dial(body)
	_rack(body)
	_crank(body)
	_batch_static()
	_show_claim("none")

func _case(body: Node3D) -> void:
	# The heavy recorder sits on an oak mounting board with a lower
	# ledge. The slim recess and folded sides remain visible in profile.
	_b(body,Vector3(.106,-.003,.019),Vector3(.616,.54,.014),"strap")
	_piece(body,_rounded(Vector3(.636,.558,.026)),Vector3(.106,0,.034),"oak")
	_b(body,Vector3(.106,-.275,.05),Vector3(.633,.018,.024),"oak")
	_b(body,Vector3(-.002,-.246,.088),Vector3(.379,.024,.093),"strap")
	_b(body,Vector3(-.002,-.232,.09),Vector3(.375,.007,.094),"steel")
	for side in [-1.,1.]:
		_b(body,Vector3(.106+side*.31,.0,.043),Vector3(.011,.539,.011),"strap")
		_c(body,Vector3(.169*side,-.223,.085),.009,.013,"seal")
		_c(body,Vector3(.169*side,-.223,.126),.009,.013,"seal")
	_b(body,Vector3(.106,-.259,.048),Vector3(.635,.019,.011),"strap")
	_b(body,Vector3(.106,.263,.048),Vector3(.635,.019,.011),"strap")
	for x in [-.191,.404]:
		for y in [-.238,.238]:
			_c(body,Vector3(x,y,.048),.009,.003,"grille",true)
			_c(body,Vector3(x,y,.05),.006,.005,"brass",true)
			_b(body,Vector3(x,y,.0529),Vector3(.007,.0014,.0015),"seal").rotation.z=.335
	_shade(body,Vector3(-.004,-.034,.048),Vector2(.487,.628),true,true)
	_b(body,Vector3(0,0,.064),Vector3(.348,.452,.03),"seal")
	_piece(body,_rounded(Vector3(.357,.463,.104)),Vector3(0,0,.109),"recorder")
	_b(body,Vector3(0,0,.156),Vector3(.359,.464,.012),"seal")
	_b(body,Vector3(0,0,.164),Vector3(.354,.461,.013),"steel")
	_piece(body,_rounded(Vector3(.349,.451,.027)),Vector3(0,0,.178),"recorder")
	# Hinges and a lock plate on the side nearest the main office.
	for y in [-.156,.153]:
		_b(body,Vector3(-.18,y,.139),Vector3(.009,.058,.046),"iron")
		_c(body,Vector3(-.184,y,.157),.007,.067,"steel")
		for k in [-1.,1.]:
			_c(body,Vector3(-.184,y+k*.021,.157),.0077,.017,"grille")
			_c(body,Vector3(-.185,y+k*.016,.131),.0028,.003,"brass").rotation.z=PI*.5
	_b(body,Vector3(-.179,-.016,.104),Vector3(.004,.123,.07),"iron")
	for y in [-.068,.036]:
		_c(body,Vector3(-.182,y,.104),.0031,.003,"steel").rotation.z=PI*.5
	for x in [-.146,.146]:
		for y in [-.194,.194]:
			_c(body,Vector3(x,y,.191),.006,.006,"steel",true)
			_b(body,Vector3(x,y,.1948),Vector3(.009,.0016,.001),"seal")
		for i in 6:
			var offset:=signf(x)
			var y:float=-.052+i*.014
			_b(body,Vector3(.181*offset,y,.106),Vector3(.003,.006,.053),"rubber")
			_b(body,Vector3(.184*offset,y+.0034,.106),Vector3(.008,.003,.055),"recorder").rotation.z=-.22*offset
	_b(body,Vector3(0,.178,.195),Vector3(.212,.038,.008),"brass")
	_printed(body,Vector3(0,.178,.201),Vector2(.209,.035),0,0.,0.,"payroll_badges",3,1)
	# Mouth of the stamp block and an enamel guide plate.
	_b(body,Vector3(0,-.101,.201),Vector3(.239,.049,.026),"seal")
	_b(body,Vector3(0,-.104,.206),Vector3(.214,.017,.026),"rubber")
	_b(body,Vector3(0,-.125,.212),Vector3(.248,.009,.052),"steel").rotation.x=-.19
	for x in [-.117,.117]:
		_b(body,Vector3(x,-.115,.215),Vector3(.012,.036,.05),"chrome")
	_b(body,Vector3(-.019,-.177,.195),Vector3(.178,.031,.008),"seal")
	_printed(body,Vector3(-.019,-.177,.201),Vector2(.172,.027),1,0.,0.,"payroll_badges",3,1)
	_c(body,Vector3(.104,-.179,.201),.017,.024,"chrome",true)
	_b(body,Vector3(.104,-.179,.214),Vector3(.0035,.016,.002),"seal")
	# Fabric-covered service lead, fastened above the wainscot.
	var previous := Vector3(-.121,-.22,.118)
	for i in range(1,12):
		var u := i/11.
		var p := Vector3(-.121-.129*u*u,-.22-.145*sin(2.189*u),.118-.076*smoothstep(.51,1.,u))
		var span := _c(body,(previous+p)*.5,.0056,previous.distance_to(p)+.002,"seal")
		span.quaternion = Quaternion(Vector3.UP,previous.direction_to(p))
		previous=p
	_b(body,Vector3(-.251,-.337,.038),Vector3(.063,.081,.039),"iron")
	_c(body,Vector3(-.251,-.337,.061),.016,.014,"rubber",true)
	_hit(body,Vector3(.111,0,.125),Vector3(.609,.504,.237),"timecard")

func _dial(body: Node3D) -> void:
	var dial := _at(body,Vector3(0,.037,.194))
	var shell := _c(dial,Vector3.ZERO,.118,.017,"seal",true)
	shell.mesh.radial_segments=48
	var bezel := _ring(dial,Vector3(0,0,.013),.111,.009,"steel")
	bezel.rotation.x=PI/2.
	bezel.mesh.rings=48
	var lip := _ring(dial,Vector3(0,0,.013),.102,.002,"brass")
	lip.rotation.x=PI/2.
	lip.mesh.rings=48
	var face := _finish("ink_recorder","ffffff",.89)
	face.albedo_texture=load(FINISHES+"payroll_dial.png")
	_crystal.shader=preload("res://world/payroll_glass.gdshader")
	_crystal.set_shader_parameter("dial",face.albedo_texture)
	_surface[face]=_crystal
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
	_c(dial,Vector3(0,0,.026),.003,.005,"chrome",true)

func _rack(body: Node3D) -> void:
	var frame := _at(body,Vector3(.292,0,.05))
	_shade(frame,Vector3(-.01,-.013,.002),Vector2(.242,.526),true,true)
	_b(frame,Vector3(0,.023,.008),Vector3(.172,.389,.016),"iron")
	_b(frame,Vector3(0,.181,.021),Vector3(.161,.029,.008),"biscuit")
	_printed(frame,Vector3(0,.181,.027),Vector2(.155,.025),2,0.,0.,"payroll_badges",3,1)
	_b(frame,Vector3(0,.048,.021),Vector3(.135,.212,.008),"seal")
	for side in [-1.,1.]:
		_b(frame,Vector3(side*.066,.051,.029),Vector3(.017,.222,.025),"steel")
		_b(frame,Vector3(side*.06,.049,.041),Vector3(.009,.224,.007),"recorder")
		for y in [-.041,.142]:
			_c(frame,Vector3(side*.066,y,.043),.004,.005,"brass",true)
	for i in 3:
		_b(frame,Vector3(0,-.061-.042*i,.044),Vector3(.154,.035,.022),"recorder")
		_b(frame,Vector3(0,-.045-.042*i,.057),Vector3(.154,.004,.009),"steel")
		for side in [-1.,1.]:
			_c(frame,Vector3(side*.064,-.062-.042*i,.055),.003,.007,"steel",true)
	_carriage = _at(body,SLOT,0,true)
	_slip = _card(_carriage,Vector3.ZERO,Vector2(.112,.168),EARLY,-1.38)
	# The card is yellowed stock, bright enough to locate under the work light.
	var paper := _slip.material_override as StandardMaterial3D
	paper.emission_enabled=true
	paper.emission_texture=paper.albedo_texture
	paper.emission_energy_multiplier=.067

func _crank(body: Node3D) -> void:
	_c(body,Vector3(.179,-.175,.127),.021,.067,"steel",true)
	_lever = _at(body,Vector3(.179,-.175,.168),0,true)
	_c(_lever,Vector3.ZERO,.019,.035,"seal",true)
	_c(_lever,Vector3(0,0,.019),.008,.009,"chrome",true)
	_b(_lever,Vector3(.079,0,0),Vector3(.158,.014,.016),"steel")
	_c(_lever,Vector3(.149,0,0),.012,.026,"brass").rotation.z=PI/2.
	_ball(_lever,Vector3(.173,0,0),Vector3(.066,.055,.055),"button")
	_batch_unit(_lever)
	_pose(0.)

func _display(stamp: bool) -> void:
	if stamp==_shown:
		return
	_shown=stamp
	var paper := _slip.material_override as StandardMaterial3D
	paper.albedo_texture=load(LATE if stamp else EARLY)
	paper.emission_texture=paper.albedo_texture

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
	var stage: String = claim.get("stage","blank") if state.get("campaign",false) and not title else "none"
	_show_claim(stage,claim.get("cuts",0),int(claim.get("issued",-1.)))
	if _caged!=state.get("power",true):
		_caged=state.get("power",true)
		_crystal.set_shader_parameter("caged",_caged)
	_set_field(state.get("power",true) and state.get("lights",true))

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
	paper.material_override=material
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
	# The loose paper settles on wet tile clear of the drain and door sweep.
	_wet = _at(self,WET_AT,168.)
	_paper(_wet,"wet")
	_shade(_wet,Vector3(.004,-.001,.003),Vector2(.263,.179))
	_floor = _hit(self,WET_AT+Vector3.UP*.017,Vector3(.362,.045,.364),"ticket")
	# The original stays on the garment only if the dispatcher put it there.
	# A folded lip supports the pin. The receipt remains clear of the sleeve.
	_pinned=_at(self,PIN_AT,90.)
	# The receipt lies flat across the folds, while the thicker
	# gusset reaches the fabric inside the hollow between them.
	var lip := _at(_pinned,Vector3.FORWARD*.03)
	lip.name="Canvas"
	var hardware := _at(lip,Vector3.ZERO)
	_finish("waxed_lip","bc722d",.59,.05,"paint",.343)
	_b(hardware,Vector3(.012,.04,-.046),Vector3(.176,.045,.066),"waxed_lip")
	_b(hardware,Vector3(.012,.039,-.009),Vector3(.182,.064,.011),"waxed_lip")
	_b(hardware,Vector3(.011,.067,-.003),Vector3(.181,.002,.002),"strap")
	for i in 20:
		_b(hardware,Vector3(-.075+.009*i,.064,-.002),Vector3(.006,.0008,.0012),"khaki")
	var receipt := _at(lip,Vector3.ZERO)
	receipt.rotation.z=-.105
	_paper(receipt,"dry")
	_shade(lip,Vector3(.006,-.011,-.0025),Vector2(.245,.164),true,true)
	_c(hardware,Vector3(.02,.047,-.001),.0065,.008,"brass",true)
	_c(hardware,Vector3(.02,.047,.003),.004,.002,"iron",true)
	_ball(hardware,Vector3(.02,.047,.004),Vector3(.006,.006,.002),"chrome")
	_batch_unit(hardware)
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
