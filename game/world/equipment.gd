extends RefCounted
## The west cabinet repeats the selected VHF receiver. The red line has
## never been landed on these terminals. Positive Z faces the dispatcher.

const CHANNELS := ["162.4","155.7","154.3","150.9"]
const SCALE := .00052
const FACE := .690
const TOP := 1.155
const PIVOT := 819
const DIALS := [275,718]
# The host normalizes the lot from -0.446 to -0.019 m. The float
# drives a US-made 18-inch gauge with 1.19 inches of headroom.
const LOT_RISE := .427
const FULL_SCALE := 18.*.0254
const CELL := .000805
const SKIN := .119
const OUTLINE := Vector3(.884,1.24,.728)

var panel := ShaderMaterial.new()
var diffuser: StandardMaterial3D
var needles: Array[Node3D] = []
var _sent := -1
var _water := -1.

static func at(x: float,y: float,z := 0.) -> Vector3:
	return Vector3((x-512.)*SCALE,TOP-y*SCALE,FACE+z)

static func sweep(fraction: float) -> float:
	return deg_to_rad(48. - 96.*clampf(fraction,0.,1.))

func sync(state: Dictionary) -> void:
	var wet := clampf(state.get("flood",0.),0.,1.)
	if absf(_water-wet)>.0001:
		_water=wet
		needles[0].rotation.z=sweep(wet*LOT_RISE/FULL_SCALE)
	var mains: bool = state.get("power",true)
	var rx: bool = state.get("radio_playing",false)
	var tel: bool = state.get("receiver","")=="beige"
	var bank := maxi(CHANNELS.find(state.get("frequency",CHANNELS[0])),0)
	var code := (int(mains)<<4)|(int(rx)<<3)|(int(tel)<<2)|bank
	if code==_sent:
		return
	_sent=code
	panel.set_shader_parameter("mains",mains)
	panel.set_shader_parameter("rx",rx)
	panel.set_shader_parameter("tel",tel)
	panel.set_shader_parameter("bank",bank)
	needles[1].rotation.z=sweep((13.42 if mains else 11.84)/15.)

func rack(s) -> void:
	var body: Node3D = s._at(s,Vector3(-3.66,0,2.446),90.)
	body.name="Base station"
	s._hit(body,Vector3(0,.62,.349),OUTLINE)
	s._shade(body,Vector3(0,.004,.515),Vector2(1.19,1.098))
	s._b(body,Vector3(0,.624,.348),Vector3(.861,1.207,.621),"iron")
	s._b(body,Vector3(0,1.232,.347),Vector3(.866,.027,.623),"grille")
	s._b(body,Vector3(0,.613,.67),Vector3(.807,1.154,.036),"rubber")
	s._b(body,Vector3(0,.623,.686),Vector3(.524,1.067,.006),"seal")
	for k in [-1.,1.]:
		s._b(body,Vector3(.403*k,.611,.695),Vector3(.031,1.164,.039),"grille")
		s._b(body,Vector3(.347*k,.611,.687),Vector3(.083,1.154,.016),"iron")
		s._b(body,Vector3(.278*k,.622,.690),Vector3(.029,1.069,.023),"steel")
		s._b(body,Vector3(.261*k,.622,.699),Vector3(.006,1.065,.008),"iron")
		for y in [.108,.465,.743,1.115]:
			s._c(body,Vector3(.346*k,y,.695),.011,.004,"grille",true)
			s._b(body,Vector3(.346*k,y,.697),Vector3(.013,.002,.001),"seal").rotation.z=y*9.
		for y in [.161,1.02]:
			_handle(s,body,.318*k,y)
		_side(s,body,k)
		for z in [.117,.588]:
			s._c(body,Vector3(.341*k,.021,z),.036,.04,"rubber")
			s._b(body,Vector3(.341*k,.041,z),Vector3(.089,.025,.092),"grille")
			s._shade(body,Vector3(.341*k,.003,z),Vector2(.211,.21))
	# 19-inch chassis in an older, much wider equipment cabinet.
	var face: MeshInstance3D = s._card(body,at(512.,1024.),Vector2(1024.,2048.)*SCALE,"substation")
	panel.shader=load("res://world/substation.gdshader")
	panel.set_shader_parameter("surface",face.material_override.albedo_texture)
	panel.set_shader_parameter("occlusion",load("res://world/finishes/contact_volume.png"))
	panel.set_shader_parameter("channels",load("res://world/finishes/substation_vhf.png"))
	s._surface[face.material_override]=panel
	for y in [455,920,1216]:
		s._b(body,at(512.,y,.002),Vector3(.481,.004,.005),"seal")
	for x in [72,952]:
		for y in [37,418,491,884,957,1180,1253,2010]:
			s._c(body,at(x,y,.001),.0057,.0024,"steel",true)
			s._b(body,at(x,y,.0025),Vector3(.007,.0012,.0007),"seal").rotation.z=y*1.52
	_radio(s,body)
	for x in DIALS:
		_gauge(s,body,x)
	_supply(s,body)
	s._box_file(s._at(body,Vector3(.107,1.248,.332),8.),19)

func _handle(s,body: Node3D,x: float,y: float) -> void:
	for oy in [0.,.123]:
		s._c(body,Vector3(x,y+oy,.706),.012,.024,"grille",true)
		s._c(body,Vector3(x,y+oy,.726),.007,.033,"steel",true)
	s._c(body,Vector3(x,y+.0615,.739),.009,.137,"steel")
	s._c(body,Vector3(x,y+.0615,.739),.011,.107,"seal")

func _side(s,body: Node3D,k: float) -> void:
	var side: Node3D = s._at(body,Vector3(.431*k,.603,.342),90.*k)
	s._b(side,Vector3.ZERO,Vector3(.519,1.085,.005),"rubber")
	s._b(side,Vector3(0,0,.004),Vector3(.516,1.08,.009),"grille")
	for x in [-.211,.211]:
		for y in [-.471,.465]:
			s._c(side,Vector3(x,y,.009),.008,.003,"steel",true)
			s._b(side,Vector3(x,y,.011),Vector3(.011,.0014,.0007),"seal").rotation.z=x+8.*y
	for y in [-.416,.288]:
		for i in 9:
			s._b(side,Vector3(0,y+i*.017,.009),Vector3(.347,.011,.002),"rubber")
			s._b(side,Vector3(0,y+i*.017+.005,.012),Vector3(.35,.009,.008),"iron").rotation.x=-.58
	s._insert(side,Vector3(0,.158,.01),Vector2(.151,.034),22,1.4)

func _radio(s,body: Node3D) -> void:
	s._ring(body,at(245,235,.003),.066,.004,"grille").rotation.x=PI*.5
	s._ring(body,at(245,235,.002),.063,.002,"steel").rotation.x=PI*.5
	s._c(body,at(826,215,.009),.042,.017,"grille",true)
	s._c(body,at(826,215,.028),.039,.031,"seal",true,.037)
	s._c(body,at(826,215,.045),.029,.004,"iron",true)
	for i in 22:
		var spoke := Vector3(sin(i*TAU/22.),cos(i*TAU/22.),0.)
		var grip = s._b(body,at(826,215,.031)+spoke*.038,Vector3(.004,.004,.023),"grille")
		grip.rotation.z=-i*TAU/22.
	s._b(body,at(804,175,.048),Vector3(.004,.03,.002),"ivory").rotation.z=.49
	for x in [449,543,642]:
		s._ring(body,at(x,346,.001),.0088,.0017,"steel").rotation.x=PI*.5

func _gauge(s,body: Node3D,x: int) -> void:
	for k in [-1.,1.]:
		s._b(body,at(x+168*k,731,.006),Vector3(.009,.146,.014),"seal")
		s._b(body,at(x,731+k*134,.006),Vector3(.179,.009,.014),"seal")
	s._c(body,at(x,PIVOT,.008),.011,.016,"grille",true)
	s._c(body,at(x,PIVOT,.016),.007,.003,"steel",true)
	var arm: Node3D = s._at(body,at(x,PIVOT,.006),0.,true)
	arm.name="Sump" if needles.is_empty() else "Reserve"
	s._b(arm,Vector3(0,.046,0),Vector3(.0023,.095,.0016),"rubber")
	s._b(arm,Vector3(0,.091,0),Vector3(.0028,.014,.0017),"red")
	s._batch_unit(arm)
	needles.append(arm)

func _supply(s,body: Node3D) -> void:
	for x in [167,289,411,533]:
		s._c(body,at(x,1081,.011),.014,.022,"seal",true)
		s._c(body,at(x,1081,.023),.012,.003,"grille",true)
		s._b(body,at(x,1081,.025),Vector3(.015,.003,.001),"rubber").rotation.z=x*1.64
	for x in [732,860]:
		s._c(body,at(x,1081,.009),.014,.018,"wine" if x==732 else "seal",true)
		s._c(body,at(x,1081,.024),.009,.017,"grille",true)
		s._c(body,at(x,1081,.041),.006,.019,"seal",true)
	# One looped jumper, heavy enough to keep a shallow bow under both posts.
	var a := at(732,1081,.048)
	var d := at(860,1081,.048)
	var start := a
	for i in range(1,19):
		var t := i/18.
		var end := a.lerp(d,t)
		end.y-=sin(PI*t)*.171
		end.x-=sin(TAU*t)*.009
		end.z+=sin(PI*t)*.018
		var wire = s._c(body,(start+end)*.5,.0032,start.distance_to(end)+.002,"seal")
		wire.quaternion=Quaternion(Vector3.UP,(end-start).normalized())
		start=end
	for x in [312,705]:
		for j in 27:
			s._b(body,at(x,1303+j*16,.0008),Vector3(.166,.0032,.0036),"grille").rotation.x=-.54

# The printed panel and stamped louvres share the same 1536 x 576 master.
static func port(x: float,y: float,z := 0.) -> Vector3:
	return Vector3((x-768.)*CELL,.4+(288.-y)*CELL,SKIN+z)

func convector(s,root: Node3D) -> void:
	s._hit(root,Vector3(0,.393,.07),Vector3(1.28,.502,.163))
	s._shade(root,Vector3(0,.002,.13),Vector2(1.66,.77),false,true)
	s._b(root,Vector3(0,.39,.05),Vector3(1.26,.445,.13),"paint")
	s._b(root,Vector3(0,.403,.09),Vector3(1.22,.446,.056),"grille")
	var coat: MeshInstance3D = s._card(root,port(768,288),Vector2(1536,576)*CELL,"convector")
	if not s._surface.has(coat.material_override):
		var mat := ShaderMaterial.new()
		mat.shader=load("res://world/equipment_print.gdshader")
		mat.set_shader_parameter("surface",coat.material_override.albedo_texture)
		mat.set_shader_parameter("occlusion",load("res://world/finishes/contact_volume.png"))
		s._surface[coat.material_override]=mat
	# Openings at the lintel and inside the folded steel top cover.
	s._b(root,Vector3(0,.62,.055),Vector3(1.249,.017,.123),"seal")
	for z in [.007,.104]:
		s._b(root,Vector3(0,.624,z),Vector3(1.258,.021,.037),"paint")
	for i in 5:
		s._b(root,Vector3(0,.628,.03+.012*i),Vector3(1.18,.008,.005),"arch").rotation.x=.26
	for i in range(-3,4):
		s._b(root,Vector3(i*.202,.631,.054),Vector3(.012 if abs(i)<3 else .045,.007,.081),"paint")
	for k in [-1.,1.]:
		s._b(root,Vector3(k*.62,.4,.097),Vector3(.021,.461,.045),"paint")
		s._b(root,Vector3(k*.616,.617,.048),Vector3(.025,.031,.087),"paint")
		for y in [27,548]:
			var x := 79 if k<0. else 1455
			s._c(root,port(x,y,.001),.005,.002,"steel",true)
			s._b(root,port(x,y,.0023),Vector3(.006,.0012,.0007),"iron").rotation.z=y*.43
		_pipe(s,root,k)
	for bounds in [Vector2(69.,233.),Vector2(260.,747.),Vector2(775.,1262.),Vector2(1290.,1466.)]:
		var mid: float=(bounds.x+bounds.y)*.5
		var width: float=(bounds.y-bounds.x)*CELL
		for j in 8:
			s._b(root,port(mid,59+j*25,.004),Vector3(width,.006,.011),"paint").rotation.x=.296
		s._b(root,port(mid,52,.006),Vector3(width+.008,.007,.016),"paint")
	for x in [246,761,1276]:
		s._b(root,port(x,154,.006),Vector3(.014,.166,.014),"paint")
	# The thermostatic control points to 65 F. The valve below is a
	# separate hand shutoff, accessible without removing the front panel.
	s._ring(root,port(1322,410,.002),.08,.003,"grille").rotation.x=PI*.5
	s._c(root,port(1322,410,.012),.036,.021,"grille",true,.032)
	s._c(root,port(1322,410,.029),.031,.022,"strap",true,.029)
	s._c(root,port(1322,410,.04),.026,.002,"seal",true)
	s._b(root,port(1304,391,.042),Vector3(.004,.02,.001),"ivory").rotation.z=.756
	for j in 22:
		var a := j*TAU/22.
		s._b(root,port(1322,410,.03)+Vector3(sin(a),cos(a),0.)*.03,Vector3(.0035,.0035,.016),"grille").rotation.z=-a

func _pipe(s,root: Node3D,k: float) -> void:
	var riser: Node3D=s._at(root,Vector3(k*.517,0,.089))
	s._shade(riser,Vector3(0,.003,0),Vector2(.184,.177))
	s._c(riser,Vector3(0,.005,0),.046,.009,"grille",false,.037)
	s._c(riser,Vector3(0,.009,0),.035,.009,"brass",false,.023)
	s._c(riser,Vector3(0,.092,0),.013,.177,"steel")
	for y in [.05,.148]:
		s._c(riser,Vector3(0,y,0),.019,.017,"brass")
		s._c(riser,Vector3(0,y+.009,0),.021,.009,"grille")
	if k>0.:
		s._c(riser,Vector3(0,.098,0),.023,.043,"brass",false,.021)
		s._c(riser,Vector3(0,.099,.03),.01,.058,"grille",true)
		s._c(riser,Vector3(0,.099,.064),.008,.018,"brass",true)
		s._ring(riser,Vector3(0,.099,.065),.033,.004,"wine").rotation.x=PI*.5
		for j in 3:
			s._b(riser,Vector3(0,.099,.065),Vector3(.063,.004,.005),"wine").rotation.z=j*PI/3.+.13

func troffer(s,node: Node3D,working: bool) -> void:
	# Magnetically ballasted T12s, one exhausted tube per live bank.
	if diffuser==null:
		var glass: Texture2D=load("res://world/finishes/phosphor.png")
		for tube:StandardMaterial3D in [s._mat.tube,s._mat.halftube]:
			tube.albedo_texture=glass
			tube.emission_texture=glass
			tube.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
			tube.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			tube.texture_repeat=false
	s._b(node,Vector3.ZERO,Vector3(1.212,.035,.557),"iron")
	s._b(node,Vector3(0,-.019,0),Vector3(1.177,.024,.521),"paint")
	if working:
		var card: MeshInstance3D=s._card(node,Vector3(0,-.032,0),Vector2(1.146,.505),"troffer")
		card.rotation.x=PI*.5
		if diffuser==null:
			diffuser=card.material_override
			diffuser.emission_enabled=true
			diffuser.emission=Color("d2eee9")
			diffuser.emission_texture=diffuser.albedo_texture
			# This gradient belongs to the incident light. A dark reflector
			# stays the same neutral grey behind all four tubes.
			diffuser.albedo_texture=null
			diffuser.albedo_color=Color("756f61")
			diffuser.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
			diffuser.texture_repeat=false
	for side in [-1.,1.]:
		s._b(node,Vector3(0,-.042,.261*side),Vector3(1.21,.061,.023),"grille")
		s._b(node,Vector3(.576*side,-.049,0),Vector3(.059,.065,.549),"enamel")
		s._b(node,Vector3(0,-.063,.27*side),Vector3(1.211,.026,.026),"paint")
		s._b(node,Vector3(.573*side,-.082,0),Vector3(.051,.011,.557),"grille")
		s._b(node,Vector3(.596*side,-.075,0),Vector3(.012,.017,.546),"paint")
		for z in [-.188,.188]:
			s._c(node,Vector3(.571*side,-.088,z),.006,.002,"steel")
			s._b(node,Vector3(.571*side,-.089,z),Vector3(.008,.001,.002),"seal")
		for x in [-.416,.11,.416]:
			s._b(node,Vector3(x,-.077,.266*side),Vector3(.048,.006,.033),"grille")
			s._b(node,Vector3(x,-.081,.266*side),Vector3(.031,.003,.015),"iron")
	for i in 4:
		var color: String = "tube" if working and i!=0 else "halftube"
		var z := (i-1.5)*.127
		s._c(node,Vector3(0,-.059,z),.019,1.08,color).rotation.z=PI*.5
		for side in [-1.,1.]:
			s._b(node,Vector3(side*.541,-.054,z),Vector3(.018,.048,.049),"ivory")
			s._c(node,Vector3(side*.53,-.059,z),.02,.011,"steel").rotation.z=PI*.5
			s._c(node,Vector3(side*.523,-.059,z),.0192,.003,"grille").rotation.z=PI*.5
	for i in 14:
		s._b(node,Vector3(-.552+i*.085,-.085,0),Vector3(.006,.02,.52),"enamel").rotation.z=.095
	s._b(node,Vector3(0,-.08,0),Vector3(1.134,.021,.021),"enamel")
