extends "res://world/fixtures.gd"
## The dial follows the office clock. Only the host can supply a second stamp.
## The separate coat ticket belongs to the long shift.

const IMPACT := .19
const RELEASE := .52
const EARLY := "res://art/timecard.png"
const LATE := "res://art/timecard_late.png"
const TICKET := "res://art/ticket.png"
const SLOT := Vector3(.292,.02,.079)
const CLAIM_SIZE := Vector2(.118,.177)
var _face: StandardMaterial3D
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
	_shade(body,Vector3(.099,-.038,.022),Vector2(.89,.756),true,true)
	_b(body,Vector3(.106,0,.034),Vector3(.636,.558,.024),"oak")
	_b(body,Vector3(.106,-.259,.048),Vector3(.635,.019,.011),"strap")
	_b(body,Vector3(.106,.263,.048),Vector3(.635,.019,.011),"strap")
	for x in [-.191,.404]:
		for y in [-.238,.238]:
			_c(body,Vector3(x,y,.048),.006,.007,"brass",true)
			_b(body,Vector3(x,y,.052),Vector3(.007,.0014,.0015),"seal").rotation.z=.335
	_shade(body,Vector3(-.012,-.017,.049),Vector2(.484,.559),true,true)
	_b(body,Vector3(0,0,.065),Vector3(.351,.457,.034),"seal")
	_b(body,Vector3(0,0,.109),Vector3(.344,.449,.102),"recorder")
	_b(body,Vector3(0,0,.164),Vector3(.331,.432,.016),"steel")
	_b(body,Vector3(0,0,.18),Vector3(.324,.424,.023),"recorder")
	for x in [-.146,.146]:
		for y in [-.194,.194]:
			_c(body,Vector3(x,y,.191),.006,.006,"steel",true)
			_b(body,Vector3(x,y,.1948),Vector3(.009,.0016,.001),"seal")
		for i in 6:
			_b(body,Vector3(.172*signf(x),.003+i*.014,.114),Vector3(.003,.006,.055),"seal")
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
	_face = _finish("ink_recorder","ffffff",.89)
	_face.albedo_texture = load(FINISHES+"payroll_dial.png")
	_face.emission_enabled=true
	_face.emission_texture=_face.albedo_texture
	_face.emission_energy_multiplier=.062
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
	var stage: String = state.get("context",{}).get("coat",{}).get("stage","blank")
	_show_claim(stage if state.get("campaign",false) and not title else "none")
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

func _paper(parent: Node3D, top: float, bottom: float, wet:=false) -> void:
	var sheet := QuadMesh.new()
	sheet.size = CLAIM_SIZE*Vector2(1.,bottom-top)
	var data := _paper_mesh(sheet,.0031 if wet else .009)
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	for n in uv.size():
		uv[n].y=lerpf(top,bottom,uv[n].y)
	data[Mesh.ARRAY_TEX_UV]=uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var paper := _piece(parent,mesh,Vector3.ZERO,"wet_ticket" if wet else "ticket")
	paper.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if wet:
		paper.rotation.x=-PI/2.

func _claim() -> void:
	for key in ["wet_ticket","ticket"]:
		var face := _finish(key,"c2c7bd" if key=="wet_ticket" else "fffcf6",.39 if key=="wet_ticket" else .82)
		face.albedo_texture=load(TICKET)
		face.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		face.emission_enabled=true
		face.emission_texture=face.albedo_texture
		face.emission_energy_multiplier=.076 if key=="wet_ticket" else .047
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
	_paper(_whole,0.,1.)
	_stub = _at(peg,Vector3(-.004,.0662,0))
	_stub.rotation.z=.06
	_paper(_stub,0.,.25)
	_peg = _hit(peg,Vector3(0,.026,0),Vector3(.29,.385,.112),"ticket")
	# The mat ribs rise to 28.5 mm. The loose paper must never block movement.
	_wet = _at(self,Vector3(-.21,.031,7.663),168.)
	_paper(_wet,.25,1.,true)
	_shade(_wet,Vector3(.004,-.001,.003),Vector2(.178,.193))
	_floor = _hit(self,Vector3(-.21,.032,7.663),Vector3(.362,.045,.364),"ticket")
	for body in [_peg,_floor]:
		body.collision_mask=0

func _show_claim(stage: String) -> void:
	if stage==_stage:
		return
	_stage=stage
	if not _whole:
		if stage=="none":
			return
		_claim()
	_string.visible=stage!="none"
	_whole.visible=stage in ["blank","kit"]
	_stub.visible=stage in ["cut","floor","taken","matched","kept","sent","filed"]
	_wet.visible=stage=="floor"
	_peg.collision_layer=2 if _whole.visible or stage in ["cut","matched","kept","sent","filed"] else 0
	_floor.collision_layer=2 if _wet.visible else 0
