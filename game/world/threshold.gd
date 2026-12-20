extends RefCounted
## The aperture stays mechanical. The glass registers a pressure change
## precisely once, sampled from the interval owned by the shift clock.

const PANE := Vector2(.782,.784)
const GLASS := Vector3(0.,1.604,.023)
const LIGHT := Vector3(.632,1.863,7.075)
const BULKHEAD := Vector3(.89,1.866,7.084)
const WINDOW := Vector3(.0,1.617,7.461)
const SHADOW := preload("res://world/finishes/impression.png")

var pane := ShaderMaterial.new()
var lino := ShaderMaterial.new()
var gasket := ShaderMaterial.new()
var enamel := ShaderMaterial.new()
var spray := ShaderMaterial.new()
var shell: ShaderMaterial
var brass: ShaderMaterial
var hall: ShaderMaterial
var spill: OmniLight3D
var bounce: OmniLight3D
var sill: OmniLight3D
var crossbar: Node3D
var contact := Vector4.ZERO
var storm := Vector4.ZERO
var _synced:=false

# Only the cold patch on wet tile clears late. The mark on the glass,
# the knock and the live bolt keep their own times. Sample from shift age
# so a reload, a pause or looking away cannot start a second visit.
const FLOOR_DELAY := 2.62

static func silhouette(seconds:float, release_delay:=0.) -> float:
	return smoothstep(.23,2.653,seconds)*(1.-smoothstep(11.641,16.883,seconds-release_delay))

static func pressure(seconds: float) -> Vector4:
	if seconds<=0. or seconds>=31.: return Vector4.ZERO
	var mass:=silhouette(seconds)
	var touch:=smoothstep(1.088,2.77,seconds)*(1.-smoothstep(10.435,12.974,seconds))
	var trace:=smoothstep(1.128,2.78,seconds)*(1.-smoothstep(12.14,31.,seconds))
	var retreat:=smoothstep(10.613,14.087,seconds)*(1.-smoothstep(17.,20.,seconds))
	return Vector4(mass,touch,trace,retreat)

func sync(state: Dictionary) -> void:
	var age:=float(state.get("threshold_age",-1.))
	var next:=pressure(age)
	if next!=contact or not _synced:
		contact=next
		pane.set_shader_parameter("contact",contact)
		lino.set_shader_parameter("presence",silhouette(age,FLOOR_DELAY))
	var rain:=clampf(float(state.get("rain",.54)),.0,1.)
	var flood:=clampf(float(state.get("flood",.18)),.0,1.)
	var sky:=clampf(float(state.get("lightning",0.)),0.,.057 if state.get("reduced_flashes",false) else 1.)
	var line:=1. if state.get("power",true) else 0.
	var weather:=Vector4(rain,flood,sky,line)
	if not _synced or storm.w!=line:
		shell.set_shader_parameter("lit",line>0.)
		spray.set_shader_parameter("lit",line>0.)
		brass.set_shader_parameter("caged",line>0.)
		bounce.light_energy=.084*line
	if weather!=storm or not _synced:
		storm=weather
		pane.set_shader_parameter("storm",storm)
		lino.set_shader_parameter("storm",storm)
		gasket.set_shader_parameter("storm",storm)
		enamel.set_shader_parameter("storm",storm)
		hall.set_shader_parameter("storm",storm)
		spill.light_energy=.234+.086*rain+.364*sky
		sill.light_energy=.082+.068*flood+.172*sky
	if state.has("water_time"):
		pane.set_shader_parameter("water_time",float(state.water_time))
	_synced=true

func build(s) -> void:
	var paint:StandardMaterial3D=s._mat.hall
	hall=s._surface[paint]
	hall.shader=preload("res://world/hall.gdshader")
	hall.set_shader_parameter("occlusion",preload("res://world/finishes/contact_volume.png"))
	hall.set_shader_parameter("surface",paint.albedo_texture)
	hall.set_shader_parameter("pigment",paint.albedo_color)
	hall.set_shader_parameter("density",paint.uv1_scale.x)
	var patina:StandardMaterial3D=s._finish("oxidized","fff3db",.414,.602,"threshold_brass",.229)
	brass=s._surface[patina]
	brass.shader=preload("res://world/threshold_brass.gdshader")
	brass.set_shader_parameter("occlusion",preload("res://world/finishes/contact_volume.png"))
	brass.set_shader_parameter("surface",patina.albedo_texture)
	brass.set_shader_parameter("density",patina.uv1_scale.x)
	var front:Node3D=s._at(s,Vector3(0.,0.,8.),180.)
	_leaf(s,front)
	_frame(s,front)
	_latch(s,front)
	_viewer(s,front)
	_drain(s,front)
	_cage(s)
	_skins(s)
	_soffit(s)
	_shelves(s)
	_extinguisher(s)
	spill=s._bulb(s,WINDOW,"80b2e2",.26,2.678)
	spill.omni_attenuation=.92
	spill.light_specular=.56
	bounce=s._bulb(s,Vector3(-.313,1.815,5.247),"ffad64",.103,1.752)
	bounce.omni_attenuation=.927
	bounce.light_specular=.74
	sill=s._bulb(front,Vector3(.083,.097,.292),"8bc4fb",.148,1.89)
	sill.omni_attenuation=1.03
	sill.light_specular=.139

func _skin_panel(skin:SurfaceTool,r:Rect2,shoe:=false) -> void:
	# Viewed from inside, each face runs clockwise and the normal points
	# into the hall. The second UV set selects the separate steel finish.
	for u in [Vector2.ZERO,Vector2.ONE,Vector2.RIGHT,Vector2.ZERO,Vector2.DOWN,Vector2.ONE]:
		var p:Vector2=r.position+u*r.size
		skin.set_normal(Vector3.BACK)
		skin.set_uv(Vector2(.5+p.x/1.01,1.-p.y/2.145))
		skin.set_uv2(Vector2(1.+u.x,1.-u.y) if shoe else Vector2.ZERO)
		skin.add_vertex(Vector3(p.x,p.y,.055 if shoe else .041))

func _leaf(s, front:Node3D) -> void:
	# Four mortised stiles and their raised kick plate share one surface.
	var skin:=SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in [Rect2(-.505,.0,1.01,1.212), Rect2(-.505,1.996,1.01,.149),
			Rect2(-.505,1.212,.114,.784),Rect2(.391,1.212,.114,.784)]:
		s._b(front,Vector3(r.get_center().x,r.get_center().y,-.018),Vector3(r.size.x,r.size.y,.116),"iron")
		_skin_panel(skin,r)
	_skin_panel(skin,Rect2(-.4635,.043,.927,.208),true)
	enamel.shader=preload("res://world/entry_skin.gdshader")
	enamel.set_shader_parameter("surface",preload("res://world/finishes/door_enamel.png"))
	enamel.set_shader_parameter("plate",preload("res://world/finishes/kick.png"))
	enamel.set_shader_parameter("runoff",preload("res://storm/runoff.png"))
	enamel.set_shader_parameter("pools",preload("res://world/finishes/seepage.png"))
	var face:=MeshInstance3D.new()
	face.name="Enamel"
	face.mesh=skin.commit()
	face.material_override=enamel
	face.set_meta("movable",true)
	front.add_child(face)
	var sheet:=MeshInstance3D.new()
	sheet.name="WiredGlass"
	var mesh:=QuadMesh.new()
	mesh.size=PANE
	sheet.mesh=mesh
	pane.shader=preload("res://world/threshold.gdshader")
	pane.set_shader_parameter("weather",preload("res://storm/weather.png"))
	pane.set_shader_parameter("runoff",preload("res://storm/runoff.png"))
	pane.set_shader_parameter("traces",preload("res://storm/traces.png"))
	pane.set_shader_parameter("impression",SHADOW)
	sheet.material_override=pane
	sheet.position=GLASS
	sheet.set_meta("movable",true)
	front.add_child(sheet)
	for sign_value in [-1.,1.]:
		for side in [false,true]:
			var axis:=Vector3.RIGHT if side else Vector3.UP
			var width:=Vector3(.0,.785,0.) if side else Vector3(.834,.0,0.)
			var base:=Vector3(0.,1.604,.0)
			s._b(front,base+axis*.397*sign_value+Vector3.BACK*.037,width+axis*.038+Vector3.BACK*.041,"seal")
			s._b(front,base+axis*.408*sign_value+Vector3.BACK*.05,width+axis*.027+Vector3.BACK*.034,"iron")
			s._b(front,base+axis*.393*sign_value+Vector3.BACK*.059,width+axis*.005+Vector3.BACK*.009,"grille")
			for j in [-.332,-.173,.173,.332]:
				var pt:Vector3=base+axis*.408*sign_value+Vector3.BACK*.067+(Vector3.UP if side else Vector3.RIGHT)*j
				s._c(front,pt,.0045,.004,"steel",true)
				s._b(front,pt+Vector3.BACK*.0021,Vector3(.006,.001,.001),"rubber").rotation.z=j*8.

func _frame(s,front:Node3D) -> void:
	for side in [-1.,1.]:
		s._b(front,Vector3(.557*side,1.105,.021),Vector3(.104,2.219,.128),"iron")
		s._b(front,Vector3(.504*side,1.076,.046),Vector3(.015,2.144,.012),"rubber")
		s._b(front,Vector3(.53*side,1.102,.085),Vector3(.023,2.218,.014),"grille")
		s._b(front,Vector3(.603*side,1.11,.059),Vector3(.027,2.23,.089),"strap")
		s._shade(front,Vector3(.614*side,1.106,.018),Vector2(.39,2.334),true,true)
		for i in 3:
			s._c(front,Vector3(side*.437,.042+.075*i,.062),.006,.005,"steel",true)
	s._b(front,Vector3(0,2.185,.048),Vector3(1.25,.091,.114),"iron")
	s._b(front,Vector3(0,2.153,.102),Vector3(1.177,.022,.026),"grille")
	var strip:=MeshInstance3D.new()
	strip.name="Door sweep"
	var seal:=QuadMesh.new()
	seal.size=Vector2(.931,.021)
	strip.mesh=seal
	strip.position=Vector3(0,.036,.061)
	gasket.shader=preload("res://world/entry_sill.gdshader")
	gasket.set_shader_parameter("pools",preload("res://world/finishes/seepage.png"))
	strip.material_override=gasket
	strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.set_meta("movable",true)
	front.add_child(strip)
	s._b(front,Vector3(0,.017,.078),Vector3(1.058,.021,.131),"grille")
	for i in 4:
		s._b(front,Vector3(.0,.028,.074+i*.015),Vector3(.983,.003,.005),"steel")
	s._b(front,Vector3(0,.027,.124),Vector3(1.044,.009,.013),"seal")
	for x in [-.363,-.142,.142,.363]:
		s._c(front,Vector3(x,.03,.1),.006,.005,"steel")
		s._b(front,Vector3(x,.0326,.1),Vector3(.008,.0007,.0012),"seal").rotation.y=13.04*x
	s._b(front,Vector3(0,.147,.047),Vector3(.946,.213,.014),"grille")
	for x in [-.443,-.219,0.,.219,.443]:
		for y in [.059,.235]:
			s._c(front,Vector3(x,y,.056),.005,.005,"steel",true)
			s._b(front,Vector3(x,y,.059),Vector3(.007,.0014,.0009),"seal").rotation.z=x*23.13-y*7.2
	for y in [.361,1.065,1.927]:
		s._c(front,Vector3(.501,y,.083),.015,.148,"grille")
		s._b(front,Vector3(.472,y,.054),Vector3(.048,.11,.022),"iron")
		for j in [-1.,1.]:
			s._c(front,Vector3(.504,y+.036*j,.083),.017,.043,"oxidized")
			s._c(front,Vector3(.504,y+.073*j,.083),.017,.005,"oxidized")
			s._c(front,Vector3(.462,y+.032*j,.071),.005,.007,"steel",true)
			s._b(front,Vector3(.462,y+.032*j,.075),Vector3(.007,.0011,.0008),"seal").rotation.z=4.7*y+j*.431

func set_bolt(lever: Node3D,angle: float) -> void:
	lever.rotation.z=angle
	# The cam retracts the bolt through the guide. Leave a short dead
	# travel at each end so a partially turned lever still bars entry.
	crossbar.position.x=.081*smoothstep(.071,.941,clampf(-angle*2./PI,.0,1.))

func _barrel() -> ArrayMesh:
	# A turned sleeve with a through-bore. Once the bolt withdraws,
	# the worn edge and the dark inside of the keeper are both visible.
	const RADIAL:=22
	var profile:=[Vector2(-.017,.0158),Vector2(-.017,.02),Vector2(-.015,.0219),
		Vector2(-.013,.0219),Vector2(-.012,.021),Vector2(.012,.021),
		Vector2(.013,.0219),Vector2(.015,.0219),Vector2(.017,.02),
		Vector2(.017,.0158),Vector2(.014,.0147),Vector2(-.014,.0147)]
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var faces:=PackedInt32Array()
	for i in profile.size():
		var j:=(i+1)%profile.size()
		var p:Vector2=profile[i]
		var q:Vector2=profile[j]
		var normal:=Vector2(p.y-q.y,q.x-p.x).normalized()
		var first:=vertices.size()
		for k in RADIAL:
			var phase:=TAU*k/RADIAL
			var axis:=Vector3(.0,sin(phase),cos(phase))
			for point in [p,q]:
				vertices.append(Vector3.RIGHT*point.x+axis*point.y)
				normals.append(Vector3.RIGHT*normal.x+axis*normal.y)
			var a:=first+2*k
			var b:=first+2*((k+1)%RADIAL)
			faces.append_array([a,b,a+1,b,b+1,a+1])
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_INDEX]=faces
	var sleeve:=ArrayMesh.new()
	sleeve.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return sleeve

func _latch(s,front:Node3D) -> void:
	# A rectangular brass keeper extends across the inner stile. The
	# operating cylinder retains its pivot for both door outcomes.
	s._shade(front,Vector3(-.369,1.16,.045),Vector2(.435,.337),true,true)
	s._b(front,Vector3(-.35,1.177,.069),Vector3(.287,.094,.036),"grille")
	s._piece(front,s._rounded(Vector3(.278,.084,.014)),Vector3(-.35,1.177,.086),"oxidized")
	s._b(front,Vector3(-.544,1.177,.089),Vector3(.075,.094,.024),"iron")
	var guide:=_barrel()
	for x in [-.536,-.468,-.275,-.229]:
		s._piece(front,s._rounded(Vector3(.038,.084,.009)),Vector3(x,1.17,.096),"oxidized")
		# Cast knuckles bridge the bar. The bearing edges have worn
		# through to bright metal on the side that takes the load.
		s._piece(front,guide,Vector3(x,1.168,.116),"oxidized")
		for j in [-1.,1.]:
			var head:=Vector3(x,1.17+j*.032,.102)
			s._b(front,Vector3(x,1.168+j*.019,.102),Vector3(.034,.009,.011),"oxidized")
			s._c(front,head,.0063,.002,"grille",true)
			s._c(front,head+Vector3.BACK*.0014,.0055,.0026,"steel",true)
			s._b(front,head+Vector3.BACK*.0032,Vector3(.0088,.0014,.0007),"rubber").rotation.z=17.28*x+j*.83
	crossbar=s._at(front,Vector3.ZERO,0,true)
	var rod:MeshInstance3D=s._c(crossbar,Vector3(-.381,1.168,.116),.014,.364,"oxidized")
	rod.rotation.z=PI*.5
	rod.mesh.radial_segments=32
	for x in [-.198,-.209]:
		s._c(crossbar,Vector3(x,1.168,.116),.016,.003,"oxidized").rotation.z=PI*.5
	# The polished travel marks are on the sliding member.
	for x in [-.548,-.522,-.438,-.429,-.358,-.353,-.346,-.307,-.299]:
		s._c(crossbar,Vector3(x,1.168,.116),.01425,.0016,"oxidized").rotation.z=PI*.5
	s._c(crossbar,Vector3(-.196,1.168,.116),.013,.006,"oxidized").rotation.z=PI*.5
	s._batch_unit(crossbar)
	s._c(front,Vector3(-.386,1.206,.09),.045,.052,"oxidized",true).mesh.radial_segments=44
	s._ring(front,Vector3(-.386,1.206,.119),.037,.005,"chrome").rotation.x=PI/2.
	s._c(front,Vector3(-.386,1.206,.126),.028,.03,"grille",true)
	s._c(front,Vector3(-.386,1.206,.138),.023,.017,"oxidized",true)
	# Scars on the stop ring indicate the available quarter turn. The
	# last two are rubbed wider by use.
	for i in 9:
		var a:=i*PI/16.
		var middle:=Vector3(-.386,1.206,.123)+Vector3(-cos(a),sin(a),.0)*.036
		var scale:=1.291 if i in [0,8] else .721
		s._b(front,middle,Vector3(.005*scale,.00145,.0016),"grille").rotation.z=-a
	s._bolt=s._at(front,Vector3(-.386,1.206,.133),0,true)
	s._piece(s._bolt,s._rounded(Vector3(.078,.027,.026)),Vector3(0.,.0,.018),"oxidized")
	s._b(s._bolt,Vector3(0,0,.031),Vector3(.057,.006,.003),"iron")
	for x in [-.033,.033]:
		var collar:MeshInstance3D=s._c(s._bolt,Vector3(x,0.,.016),.012,.026,"oxidized",true)
		collar.mesh.radial_segments=16
	for i in range(-3,4):
		s._b(s._bolt,Vector3(i*.007,-.0085,.031),Vector3(.001,.0035,.0015),"grille")
	s._c(front,Vector3(-.381,.994,.069),.064,.044,"grille",true).mesh.radial_segments=48
	s._c(front,Vector3(-.381,.994,.09),.053,.007,"oxidized",true).mesh.radial_segments=44
	for i in 3:
		var axis:=Vector3(cos(i*TAU/3.),sin(i*TAU/3.),.0)
		var spot:=Vector3(-.381,.994,.094)+axis*.047
		s._c(front,spot,.0049,.005,"steel",true)
		s._b(front,spot+Vector3.BACK*.0027,Vector3(.008,.0012,.0007),"rubber").rotation.z=2.17*i
	s._ring(front,Vector3(-.381,.994,.089),.058,.007,"oxidized").rotation.x=PI*.5
	s._ring(front,Vector3(-.381,.994,.094),.035,.0022,"grille").rotation.x=PI*.5
	s._c(front,Vector3(-.381,.994,.109),.028,.049,"oxidized",true)
	for z in [.104,.116]:
		s._ring(front,Vector3(-.381,.994,z),.029,.0023,"oxidized").rotation.x=PI*.5
	var handle:MeshInstance3D=s._ball(front,Vector3(-.381,.994,.156),Vector3(.087,.087,.074),"oxidized")
	handle.mesh.radial_segments=44
	handle.mesh.rings=24
	var cylinder:Node3D=s._at(front,Vector3(-.381,.994,.189))
	cylinder.rotation.z=.054
	s._c(cylinder,Vector3.ZERO,.021,.007,"iron",true).mesh.radial_segments=32
	s._ring(cylinder,Vector3(0,0,.003),.019,.0028,"oxidized").rotation.x=PI*.5
	s._c(cylinder,Vector3(0,0,.004),.015,.0025,"oxidized",true).mesh.radial_segments=32
	# A stepped key shoulder with a narrow, blackened slot.
	s._c(cylinder,Vector3(0,.005,.005),.0033,.0013,"seal",true)
	s._b(cylinder,Vector3(-.001,.001,.0057),Vector3(.0031,.009,.0005),"seal")
	s._b(cylinder,Vector3(.001,-.004,.0057),Vector3(.0031,.009,.0005),"rubber")
	s._b(cylinder,Vector3(.003,-.005,.0057),Vector3(.0009,.007,.0005),"steel")
	s._b(cylinder,Vector3(0,-.008,.0057),Vector3(.006,.0013,.0005),"seal")
	s._insert(front,Vector3(-.211,1.033,.045),Vector2(.152,.035),23,-1.75)

func _viewer(s,front:Node3D) -> void:
	# A brass through-glass viewer and a steel saddle for the test circuit.
	for z in [.008,.051]:
		s._c(front,Vector3(0.,1.54,z),.061,.026,"rubber",true).mesh.radial_segments=40
	s._c(front,Vector3(0.,1.54,.065),.049,.051,"seal",true).mesh.radial_segments=44
	s._c(front,Vector3(0.,1.54,.089),.037,.024,"oxidized",true).mesh.radial_segments=44
	s._ring(front,Vector3(0.,1.54,.1),.034,.0024,"grille").rotation.x=PI/2.
	s._c(front,Vector3(0.,1.54,.106),.028,.018,"iron",true).mesh.radial_segments=44
	s._c(front,Vector3(0.,1.54,.12),.018,.017,"rubber",true).mesh.radial_segments=44
	for i in 4:
		var a:=PI*(.27+.5*i)
		s._c(front,Vector3(.051*cos(a),1.54+.051*sin(a),.064),.004,.005,"oxidized",true)
	s.entry_contact.lens(s,front)
	s._hit(front,Vector3(0,1.098,.013),Vector3(1.106,2.208,.167),"door")
	s._hit(front,Vector3(0,1.54,.124),Vector3(.232,.2,.074),"peephole")
	s._b(front,Vector3(.294,1.372,.032),Vector3(.332,.428,.027),"iron")
	s.entry_contact.build(s,front)

func _drain(s,front:Node3D) -> void:
	# Retain clearance for Kit's receipt while exposing the inward trail.
	s._b(front,Vector3(0,.001,.234),Vector3(.836,.007,.127),"seal")
	for n in 6:
		s._b(front,Vector3(0,.005,.179+n*.02),Vector3(.803,.006,.006),"grille")
		s._b(front,Vector3(0,.008,.179+n*.02),Vector3(.796,.001,.002),"steel")
	for i in range(-4,5):
		s._b(front,Vector3(.098*i,.006,.234),Vector3(.006,.003,.119),"grille")
	for side in [-1.,1.]:
		s._b(front,Vector3(.412*side,.007,.234),Vector3(.023,.008,.127),"iron")
		for z in [.192,.276]:
			s._c(front,Vector3(.413*side,.011,z),.004,.002,"steel")
	lino.shader=preload("res://world/threshold_floor.gdshader")
	lino.set_shader_parameter("surface",s._mat.entry_tile.albedo_texture)
	lino.set_shader_parameter("density",s._mat.entry_tile.uv1_scale.x)
	lino.set_shader_parameter("occlusion",preload("res://world/finishes/contact_volume.png"))
	lino.set_shader_parameter("pools",preload("res://world/finishes/seepage.png"))

func _cage(s) -> void:
	var light:Node3D=s._at(s,BULKHEAD,-90.)
	s._shade(light,Vector3(0.,.065,.024),Vector2(.477,.821),true)
	s._b(light,Vector3.ZERO,Vector3(.193,.259,.065),"iron")
	s._b(light,Vector3(0.,0.,.046),Vector3(.163,.235,.046),"grille")
	s._c(light,Vector3(0.,.424,.057),.012,.654,"steel")
	s._b(light,Vector3(0.,.708,.058),Vector3(.086,.087,.051),"iron")
	for y in [.292,.586]:
		s._b(light,Vector3(0,y,.042),Vector3(.043,.018,.073),"steel")
	s._sconce_halo=s._halo(light,Vector3(.0,.0,.234),Vector2(1.325,1.227),"ff7243",.334)
	s._ball(light,Vector3(.0,.0,.123),Vector3(.129,.218,.129),"bulkhead")
	for k in [-1.,1.]:
		s._ring(light,Vector3(.0,.091*k,.123),.059,.0031,"grille")
		s._c(light,Vector3(0.,.113*k,.123),.073,.021,"iron")
		s._c(light,Vector3(0.,.129*k,.123),.059,.015,"brass")
		s._ring(light,Vector3(0.,.062*k,.123),.086,.006,"iron")
		s._ring(light,Vector3(0.,.007*k,.123),.087,.0034,"iron")
		s._c(light,Vector3(0.,.14*k,.123),.019,.014,"steel")
	for j in range(-2,3):
		var angle:=j*.757
		s._c(light,Vector3(.087*sin(angle),.0,.123+.087*cos(angle)),.004,.221,"iron")

func _skins(s) -> void:
	var wall:Node3D=s._at(s,Vector3(-.89,1.969,6.454),90.)
	s._b(wall,Vector3.ZERO,Vector3(.849,.097,.073),"strap")
	for x in [-.272,.0,.264]:
		s._b(wall,Vector3(x,.0,.042),Vector3(.051,.068,.013),"iron")
		s._c(wall,Vector3(x,-.01,.106),.009,.101,"brass",true)
		s._c(wall,Vector3(x,.007,.149),.012,.044,"brass").rotation.x=.42
	s._shade(wall,Vector3(.0,-.651,.03),Vector2(.992,1.43),true,true)
	var hanger:Node3D=s._at(wall,Vector3(.066,-.009,.016),11.,true)
	hanger.name="SpareShell"
	var coat:Node3D=preload("res://world/slicker.glb").instantiate()
	hanger.add_child(coat)
	coat.scale=Vector3(.871,.928,.857)
	spray.shader=preload("res://world/slicker.gdshader")
	spray.set_shader_parameter("cloth",preload("res://world/finishes/slicker.png"))
	spray.set_shader_parameter("spare",true)
	spray.set_shader_parameter("droplets",preload("res://storm/runoff.png"))
	for part:MeshInstance3D in coat.find_children("*","MeshInstance3D",true,false):
		part.material_override=spray

func _extinguisher(s) -> void:
	# Keep one hand span clear of the outgoing shelf and turn the nozzle
	# into its retaining clip, away from the route to the front door.
	var tank:Node3D=s._at(s,Vector3(-.89,.618,4.347),90.)
	tank.name="FireCylinder"
	s._hit(tank,Vector3(.0,.356,.132),Vector3(.326,.618,.231))
	s._shade(tank,Vector3(.0,.302,.031),Vector2(.497,.865),true,true)
	s._b(tank,Vector3(.0,.357,.076),Vector3(.132,.393,.071),"iron")
	s._b(tank,Vector3(.0,.069,.106),Vector3(.146,.017,.137),"iron")
	s._b(tank,Vector3(.0,.144,.062),Vector3(.093,.16,.049),"iron")
	for edge in [-1.,1.]:
		s._c(tank,Vector3(.054*edge,.53,.112),.006,.005,"steel",true)
	s._finish("fire","c03d25",.347,.21,"paint",.416)
	s._c(tank,Vector3(.0,.298,.144),.085,.443,"fire").mesh.radial_segments=36
	s._ball(tank,Vector3(.0,.52,.144),Vector3(.17,.112,.17),"fire").mesh.radial_segments=36
	s._c(tank,Vector3(.0,.078,.144),.0868,.027,"seal").mesh.radial_segments=36
	for y in [.11,.493]:
		s._ring(tank,Vector3(.0,y,.144),.084,.0026,"wine")
	s._c(tank,Vector3(.0,.177,.144),.0866,.023,"iron").mesh.radial_segments=36
	s._b(tank,Vector3(-.081,.177,.135),Vector3(.054,.037,.026),"grille")
	s._b(tank,Vector3(.021,.177,.233),Vector3(.039,.018,.007),"steel").rotation.y=.231
	# Wrap the label around the cylinder. The card is visible from both
	# directions of travel without a flat rectangle protruding in air.
	var band:=SurfaceTool.new()
	band.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			var uv:=Vector2((i+corner.x)/16.,corner.y)
			var angle:float=(uv.x-.5)*1.702
			var normal:=Vector3(sin(angle),0.,cos(angle))
			band.set_normal(normal)
			band.set_uv(uv)
			band.add_vertex(.0862*normal+Vector3.UP*(.5-uv.y)*.182)
	s._card(tank,Vector3(.0,.301,.144),Vector2(.145,.182),"abc").mesh=band.commit()
	# Valve, pressure gauge and the ring through the safety pin.
	s._c(tank,Vector3(.0,.589,.144),.022,.08,"oxidized")
	s._c(tank,Vector3(.0,.57,.144),.029,.021,"steel")
	s._c(tank,Vector3(.0,.596,.181),.009,.056,"oxidized",true)
	s._c(tank,Vector3(.0,.596,.208),.031,.023,"iron",true).mesh.radial_segments=32
	s._c(tank,Vector3(.0,.596,.221),.027,.007,"ivory",true).mesh.radial_segments=32
	s._ring(tank,Vector3(.0,.596,.224),.027,.0028,"steel").rotation.x=PI*.5
	for i in range(-6,7):
		var a:=.244*i
		var tick:MeshInstance3D=s._b(tank,Vector3(.019*sin(a),.596+.019*cos(a),.225),Vector3(.0039,.007,.0007),"green" if abs(i)<3 else "wine")
		tick.rotation.z=-a
	s._c(tank,Vector3(.0,.596,.226),.003,.002,"grille",true)
	s._b(tank,Vector3(.001,.604,.226),Vector3(.0019,.02,.001),"seal").rotation.z=-.107
	s._b(tank,Vector3(.05,.616,.144),Vector3(.115,.012,.032),"iron").rotation.z=-.17
	s._b(tank,Vector3(.058,.638,.144),Vector3(.157,.014,.037),"iron").rotation.z=.061
	s._c(tank,Vector3(.013,.625,.171),.002,.033,"steel",true)
	s._ring(tank,Vector3(.026,.626,.188),.013,.0019,"steel").rotation.x=PI*.5
	# The flexible section bows past the shoulder into the hose clip.
	s._c(tank,Vector3(-.03,.588,.144),.013,.032,"steel").rotation.z=PI*.5
	var start:=Vector3(-.042,.588,.144)
	var point:=start
	for i in range(1,15):
		var next:=start.bezier_interpolate(Vector3(-.182,.617,.144),Vector3(-.141,.428,.145),Vector3(-.115,.239,.144),i/14.)
		var segment:MeshInstance3D=s._c(tank,(point+next)*.5,.011,point.distance_to(next)+.0018,"seal")
		segment.quaternion=Quaternion(Vector3.UP,(next-point).normalized())
		point=next
	s._c(tank,Vector3(-.115,.233,.144),.013,.017,"steel")
	s._c(tank,Vector3(-.115,.193,.144),.016,.072,"rubber",false,.013)
	s._c(tank,Vector3(-.115,.177,.144),.018,.018,"grille")

func _soffit(s) -> void:
	# A single softened fibre board has fallen out of its retaining lip.
	# It has the same cut as the neighbouring two-foot modules.
	var tile:=Vector3(-.59333,2.824,6.57143)
	s._b(s,tile+Vector3(0.,.024,.0),Vector3(.581,.003,.556),"rubber")
	var warped:MeshInstance3D=s._b(s,tile,Vector3(.568,.012,.543),"acoustic")
	warped.rotation=Vector3(.048,.0,-.006)
	s._b(s,tile+Vector3(.284,-.021,.211),Vector3(.031,.005,.055),"grille")
	s._c(s,tile+Vector3(.286,-.026,.212),.005,.005,"steel")
	for side in [-1.,1.]:
		# The two steel conduits end in a common pull box. Only one
		# bulkhead circuit is still live.
		var pipe:Node3D=s._at(s,Vector3(.89*side,2.56,6.),-90.*side)
		var far_end:float=1.874*side
		s._b(pipe,Vector3(far_end,.0,.041),Vector3(.168,.163,.082),"iron")
		s._b(pipe,Vector3(far_end,.0,.087),Vector3(.158,.156,.014),"grille")
		for sign_value in [-1.,1.]:
			s._c(pipe,Vector3(far_end+.064*sign_value,.061,.095),.005,.004,"steel",true)
			s._c(pipe,Vector3(far_end+.064*sign_value,-.061,.095),.005,.004,"steel",true)
			var y:float=.0305*sign_value
			for x in [-1.794*side,.29*sign_value,1.765*side]:
				var band:MeshInstance3D=s._c(pipe,Vector3(x,y,.056),.023,.064,"iron")
				band.rotation.z=PI*.5
				s._c(pipe,Vector3(x+.023,y,.056),.024,.006,"steel").rotation.z=PI*.5
		for i in 5:
			var x:float=-1.7+i*.81
			for y in [-.063,.063]:
				s._c(pipe,Vector3(x,y,.083),.004,.003,"grille",true)

func _outgoing(s,filing:Node3D) -> void:
	# The feed slot faces the clerk. A bent rail keeps the ring-bound
	# carbons from curling out into the passage. The actual drawer and
	# lid remain below the top of the collision-free corridor.
	var basket:Node3D=s._at(filing,Vector3(.003,1.425,.001),-1.3)
	for h in [.006,.067]:
		for side in [-1.,1.]:
			s._b(basket,Vector3(.171*side,h,.0),Vector3(.0054,.006,.293),"grille")
			s._b(basket,Vector3(.0,h,.141*side),Vector3(.348,.006,.0054),"grille")
	for side in [-1.,1.]:
		for i in 11:
			s._b(basket,Vector3(.171*side,.037,-.14+.028*i),Vector3(.0024,.061,.0024),"grille")
		for i in 13:
			if side>0. and i>=3 and i<=9: continue
			s._b(basket,Vector3(-.159+i*.0265,.037,.141*side),Vector3(.0024,.061,.0024),"grille")
	s._b(basket,Vector3(.0,.011,.0),Vector3(.339,.004,.276),"iron")
	s._b(basket,Vector3(.0,.024,-.011),Vector3(.277,.019,.225),"khaki").rotation.y=.035
	for i in 6:
		var folder:Node3D=s._at(basket,Vector3(.004*sin(3.7*i),.035+i*.0031,.007+.021*sin(i*1.73)),2.4*sin(i*3.9))
		s._b(folder,Vector3.ZERO,Vector3(.274,.002,.207),"paper" if i%2 else "ticket")
		s._b(folder,Vector3(.041-.027*i,.0,.112),Vector3(.053,.0014,.024),"khaki")
	s._form(basket,Vector3(-.027,.052,.023),Vector2(.182,.237),8,-2.1,.008).rotation.x=-PI*.5
	s._form(basket,Vector3(.063,.055,.08),Vector2(.09,.17),14,5.3,.006).rotation.x=-PI*.5
	s._shade(basket,Vector3(.0,.002,.0),Vector2(.437,.345))
	var carton:Node3D=s._at(filing,Vector3(-.011,1.497,-.012),4.32)
	carton.scale=Vector3(.736,.677,.489)
	s._box_file(carton)

func _service_pull() -> ArrayMesh:
	# Cast drawer bow with broad polished flats and tight return bends.
	# Straight slats do not leave enough space for a gloved grip.
	const RADIAL:=16
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var faces:=PackedInt32Array()
	for side in [-1.,1.]:
		for j in 8:
			var step:int=j if side<0. else 7-j
			var angle:=.5*PI*maxi(0,step-1)/6.
			var x:float=side*(.038+.018*cos(angle))
			var z:float=.038+.018*sin(angle) if step>0 else .021
			var axis:=Vector3(side*cos(angle),.0,sin(angle))
			var first:=vertices.size()
			for i in RADIAL:
				var a:=TAU*i/RADIAL
				var c:=cos(a)
				var h:=sin(a)
				var arc:Vector3=axis*signf(c)*pow(absf(c),.604)*.0071
				arc+=Vector3.UP*signf(h)*pow(absf(h),.604)*.0116
				vertices.append(Vector3(x,.0,z)+arc)
				normals.append((axis*c*1.27+Vector3.UP*h).normalized())
				if first:
					var u:=first+i
					var v:=first+(i+1)%RADIAL
					faces.append_array([u-RADIAL,v-RADIAL,u,v-RADIAL,v,u])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=faces
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _drawer_pull(s,box:Node3D,i:int,bow:ArrayMesh) -> void:
	# The face is pressed from a single sheet. Each surviving card stock
	# has slipped slightly inside a narrow turned metal lip.
	var sleeve:Node3D=s._at(box,Vector3(.0014*sin(i*2.49),.066,.018))
	sleeve.rotation.z=.008*sin(i*3.93)
	s._b(sleeve,Vector3.ZERO,Vector3(.148,.049,.005),"grille")
	s._b(sleeve,Vector3(.0,.0,.0031),Vector3(.142,.042,.002),"khaki")
	s._shade(sleeve,Vector3(.0,-.007,-.0019),Vector2(.198,.087),true,true)
	s._insert(sleeve,Vector3(.0,.001,.0048),Vector2(.137,.036),[3,26,25,1][i],.492*sin(i*4.31))
	for side in [-1.,1.]:
		s._b(sleeve,Vector3(.072*side,.0,.005),Vector3(.005,.049,.006),"steel")
		s._b(sleeve,Vector3(.0,.023*side,.005),Vector3(.141,.004,.005),"steel")
		s._b(sleeve,Vector3(-.002,.021*side,.0072),Vector3(.137,.0011,.002),"chrome")
		s._c(sleeve,Vector3(.071*side,.0,.008),.0029,.002,"oxidized",true)
		var tab:=Vector3(.056*side,-.041,.019)
		s._b(box,tab,Vector3(.025,.034,.007),"grille")
		s._b(box,tab+Vector3(.0,.0,.004),Vector3(.019,.027,.008),"steel")
		for end in [-1.,1.]:
			s._c(box,tab+Vector3(.0,.014*end,.0049),.0026,.002,"chrome",true)
			s._b(box,tab+Vector3(.0,.014*end,.006),Vector3(.0036,.0008,.0007),"grille").rotation.z=side*.731+end
	s._piece(box,bow,Vector3(.0,-.041,.0),"pewter")
	s._b(box,Vector3(.0,-.032,.0609),Vector3(.077,.001,.001),"chrome")
	s._shade(box,Vector3(.0,-.062,.016),Vector2(.211,.083),true,true)
	if i==3:
		# Only the top bin has a keyed lock. Two nicks in the escutcheon
		# are bright where the key has missed it in the dark.
		s._c(box,Vector3(.142,.115,.018),.017,.005,"grille",true)
		s._ring(box,Vector3(.142,.115,.021),.0138,.0023,"steel").rotation.x=PI*.5
		s._c(box,Vector3(.142,.115,.022),.012,.004,"oxidized",true)
		s._b(box,Vector3(.142,.115,.024),Vector3(.0025,.013,.001),"rubber")
		for n in 2:
			s._b(box,Vector3(.135,.106+n*.004,.0238),Vector3(.008,.0008,.0009),"chrome").rotation.z=.428+n*.069

func _steel(s,group:Node3D,drawer:=-1) -> void:
	# Four stamped faces over the transposed endcap in the same atlas.
	# Crop the blank border so that mip levels outside the lip stay clean.
	var panel:=drawer<0
	var size:=Vector2(.292,1.341) if panel else Vector2(.363,.316)
	var origin:=Vector3.ZERO if panel else Vector3(.0,.0,.015)
	var skin:MeshInstance3D=s._card(group,origin,size,"file_end")
	var stock:QuadMesh=skin.mesh
	var data:=stock.get_mesh_arrays()
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	for i in uv.size():
		var point:=uv[i]
		var at:=Vector2(.0,480.)+Vector2(point.y,point.x)*Vector2(1536.,320.)
		if not panel:
			at=(Vector2(drawer+.016,.016)+point*.968)*Vector2(544.,480.)
		uv[i]=at/Vector2(2176.,800.)
	data[Mesh.ARRAY_TEX_UV]=uv
	var face:=ArrayMesh.new()
	face.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	skin.mesh=face
	var finish:StandardMaterial3D=skin.material_override
	finish.roughness=.926
	finish.roughness_texture=finish.albedo_texture
	finish.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	finish.metallic=.369
	finish.emission_enabled=true
	finish.emission_texture=finish.albedo_texture
	finish.emission_energy_multiplier=.074

func _shelves(s) -> void:
	# Dispatch copies and road circulars are stored outside the service
	# opening. The clear path continues past the extinguisher and the drain.
	var filing:Node3D=s._at(s,Vector3(.711,.0,4.892),-90.)
	filing.name="RoadFiles"
	var grip:=_service_pull()
	s._finish("pewter","b9ad97",.328,.484,"paint",.197)
	s._hit(filing,Vector3(.0,.791,.0),Vector3(.395,1.582,.327))
	s._shade(filing,Vector3(.0,.003,.0),Vector2(.771,.707))
	s._b(filing,Vector3(.0,.711,.0),Vector3(.392,1.39,.296),"iron")
	s._b(filing,Vector3(.0,1.41,.0),Vector3(.401,.025,.311),"grille")
	s._b(filing,Vector3(.0,.043,.0),Vector3(.349,.081,.249),"seal")
	# A single folded, riveted side faces north. The old paint picks up
	# cool light from the dispatch windows as the player enters the hall.
	var side:Node3D=s._at(filing,Vector3(-.197,.724,.0),-90.)
	_steel(s,side)
	for x in [-.147,.147]:
		s._b(side,Vector3(x,.0,.002),Vector3(.008,1.348,.008),"grille")
	for x in [-.083,.079]:
		s._c(side,Vector3(x,.548,.0016),.0031,.0024,"steel",true)
	for y in [-.664,.67]:
		s._b(side,Vector3(.0,y,.002),Vector3(.299,.008,.008),"grille")
	for i in 4:
		var box:Node3D=s._at(filing,Vector3(.0,.251+.328*i,.154))
		s._b(box,Vector3.ZERO,Vector3(.375,.321,.029),"arch")
		_steel(s,box,i)
		s._b(box,Vector3(.0,.158,.014),Vector3(.359,.002,.002),"steel")
		_drawer_pull(s,box,i,grip)
	_outgoing(s,filing)
	var ledge:Node3D=s._at(s,Vector3(-.734,.0,4.834),180.)
	ledge.name="FormsShelf"
	s._hit(ledge,Vector3(.0,.928,.0),Vector3(.32,1.856,.302))
	s._shade(ledge,Vector3(.0,.003,.0),Vector2(.704,.66))
	s._b(ledge,Vector3(.0,.937,-.132),Vector3(.311,1.876,.022),"seal")
	for k in [-1.,1.]:
		s._b(ledge,Vector3(.151*k,.936,.0),Vector3(.024,1.872,.295),"panel")
		s._b(ledge,Vector3(.151*k,.936,.142),Vector3(.013,1.872,.019),"strap")
	var fasteners:Node3D=s._at(ledge,Vector3(-.163,.0,.0),-90.)
	for y in [.076,.411,.796,1.138,1.502,1.864]:
		for x in [-.107,.107]:
			var at:=Vector3(x,y,.0011)
			s._c(fasteners,at,.007,.002,"grille",true)
			s._c(fasteners,at+Vector3.BACK*.0011,.0057,.0018,"brass",true)
			s._b(fasteners,at+Vector3.BACK*.0021,Vector3(.009,.0013,.0007),"seal").rotation.z=2.24*y+x*12.
		s._b(ledge,Vector3(.0,y,.0),Vector3(.301,.022,.281),"oak")
		s._b(ledge,Vector3(.0,y,.141),Vector3(.303,.016,.016),"strap")
	for y in [.424,1.151,1.516]:
		var stack:Node3D=s._at(ledge,Vector3(.008,y,-.021+.012*sin(y*16.)),sin(y*4.11)*1.1)
		stack.scale=Vector3(.88,.956,.926)
		if y>1.5:
			s._binders(stack,3)
			stack.position.x=-.027
			var pending:Node3D=s._at(ledge,Vector3(.104,y+.016,.001),4.6)
			s._b(pending,Vector3(.0,.134,.0),Vector3(.047,.26,.195),"khaki")
			s._b(pending,Vector3(.0,.129,.098),Vector3(.051,.271,.004),"green")
			s._insert(pending,Vector3(.0,.174,.101),Vector2(.118,.023),28,-90.)
			s._b(pending,Vector3(.0,.259,-.037),Vector3(.003,.045,.079),"ivory")
		else:
			s._binders(stack,4)
	for i in 12:
		var folio:Node3D=s._at(ledge,Vector3(.002*sin(i*2.9),.817+i*.013,.013*cos(i*2.273)),sin(i*2.11)*5.)
		s._b(folio,Vector3(.0,.0,.0),Vector3(.232,.011,.238),"paper" if i%3 else "khaki")
		s._b(folio,Vector3(.0,.006,.0),Vector3(.246,.002,.24),"ticket" if i%2 else "box")
		s._b(folio,Vector3(.054*sin(1.31*i),.005,.117),Vector3(.063,.002,.036),"ivory")
		if i in [2,5,8,11]:
			var carbon:Node3D=s._at(folio,Vector3(.0,.0084,.028+.019*sin(5.1*i)),6.2*sin(i*4.72))
			s._form(carbon,Vector3.ZERO,Vector2(.185,.243),8+(i%2),.0,.019 if i==11 else .004).rotation.x=-PI*.5
			s._b(carbon,Vector3(.062,.0,.091),Vector3(.032,.0018,.041),"ticket")
	s._form(ledge,Vector3(-.016,.972,.052),Vector2(.154,.116),15,.0,.009).rotation_degrees=Vector3(-87.,-11.,.0)
	for j in 2:
		var block:Node3D=s._at(ledge,Vector3(.0,.094+j*.146,.0),1.-j*3.)
		block.scale=Vector3(.603,.434,.496)
		s._box_file(block)
	var wall:Node3D=s._at(s,Vector3(.89,.0,6.365),-90.)
	var manifest:Node3D=s._at(wall,Vector3(.0,1.496,.039))
	manifest.rotation.z=.027
	s._shade(manifest,Vector3(.014,-.016,-.017),Vector2(.429,.613),true,true)
	s._b(manifest,Vector3.ZERO,Vector3(.278,.394,.019),"strap")
	s._card(manifest,Vector3(.0,.0,.012),Vector2(.241,.339),"fax")
	s._b(manifest,Vector3(.0,.159,.024),Vector3(.116,.048,.022),"steel")
	s._b(manifest,Vector3(.0,.15,.037),Vector3(.085,.031,.007),"iron")
	var crossing:Node3D=s._at(wall,Vector3(1.196,1.434,.027))
	crossing.rotation.z=-.036
	s._shade(crossing,Vector3(.015,-.014,-.008),Vector2(.603,.389),true,true)
	s._card(crossing,Vector3.ZERO,Vector2(.438,.292),"res://art/map.png")
	for k in [-1.,1.]:
		s._c(crossing,Vector3(k*.187,.122,.008),.006,.015,"red",true)
