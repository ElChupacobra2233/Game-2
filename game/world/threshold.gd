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
var spray := ShaderMaterial.new()
var shell: ShaderMaterial
var spill: OmniLight3D
var bounce: OmniLight3D
var sill: OmniLight3D
var crossbar: Node3D
var contact := Vector4.ZERO
var storm := Vector4.ZERO
var _synced:=false

static func pressure(seconds: float) -> Vector4:
	if seconds<=0. or seconds>=31.: return Vector4.ZERO
	var mass:=smoothstep(.23,2.653,seconds)*(1.-smoothstep(11.641,16.883,seconds))
	var touch:=smoothstep(1.088,2.77,seconds)*(1.-smoothstep(10.435,12.974,seconds))
	var trace:=smoothstep(1.128,2.78,seconds)*(1.-smoothstep(12.14,31.,seconds))
	var retreat:=smoothstep(10.613,14.087,seconds)*(1.-smoothstep(17.,20.,seconds))
	return Vector4(mass,touch,trace,retreat)

func sync(state: Dictionary) -> void:
	var next:=pressure(float(state.get("threshold_age",-1.)))
	if next!=contact or not _synced:
		contact=next
		pane.set_shader_parameter("contact",contact)
		lino.set_shader_parameter("presence",contact.x)
	var rain:=clampf(float(state.get("rain",.54)),.0,1.)
	var flood:=clampf(float(state.get("flood",.18)),.0,1.)
	var sky:=clampf(float(state.get("lightning",0.)),0.,.057 if state.get("reduced_flashes",false) else 1.)
	var line:=1. if state.get("power",true) else 0.
	var weather:=Vector4(rain,flood,sky,line)
	if not _synced or storm.w!=line:
		shell.set_shader_parameter("lit",line>0.)
		spray.set_shader_parameter("lit",line>0.)
		bounce.light_energy=.084*line
	if weather!=storm or not _synced:
		storm=weather
		pane.set_shader_parameter("storm",storm)
		lino.set_shader_parameter("storm",storm)
		spill.light_energy=.234+.086*rain+.364*sky
		sill.light_energy=.178+.114*flood+.225*sky
	if state.has("water_time"):
		pane.set_shader_parameter("water_time",float(state.water_time))
	_synced=true

func build(s) -> void:
	var patina:StandardMaterial3D=s._finish("oxidized","fff3db",.414,.602,"threshold_brass",.229)
	s._surface[patina].set_shader_parameter("rough_map",true)
	s._surface[patina].set_shader_parameter("relief",.00033)
	var front:Node3D=s._at(s,Vector3(0.,0.,8.),180.)
	_leaf(s,front)
	_frame(s,front)
	_latch(s,front)
	_viewer(s,front)
	_drain(s,front)
	_cage(s)
	_skins(s)
	_shelves(s)
	spill=s._bulb(s,WINDOW,"80b2e2",.26,2.678)
	spill.omni_attenuation=.92
	spill.light_specular=.71
	bounce=s._bulb(s,Vector3(-.313,1.815,5.247),"ffad64",.103,1.752)
	bounce.omni_attenuation=.927
	bounce.light_specular=.74
	sill=s._bulb(front,Vector3(.083,.097,.292),"8bc4fb",.148,1.89)
	sill.omni_attenuation=1.03
	sill.light_specular=.49

func _leaf(s, front:Node3D) -> void:
	# Full-thickness mortised stiles with a continuous outer skin.
	var skin:=SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in [Rect2(-.505,.0,1.01,1.212), Rect2(-.505,1.996,1.01,.149),
			Rect2(-.505,1.212,.114,.784),Rect2(.391,1.212,.114,.784)]:
		s._b(front,Vector3(r.get_center().x,r.get_center().y,-.018),Vector3(r.size.x,r.size.y,.116),"iron")
		for u in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			var p:Vector2=r.position+u*r.size
			skin.set_normal(Vector3.BACK)
			skin.set_uv(Vector2(.5+p.x/1.01,1.-p.y/2.145))
			skin.add_vertex(Vector3(p.x,p.y,.041))
	var finish:=StandardMaterial3D.new()
	finish.albedo_texture=preload("res://world/finishes/door_enamel.png")
	finish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	finish.roughness=.935
	finish.roughness_texture=finish.albedo_texture
	finish.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	finish.metallic=.149
	finish.emission_enabled=true
	finish.emission_texture=finish.albedo_texture
	finish.emission_energy_multiplier=.144
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	var plate:=MeshInstance3D.new()
	plate.mesh=skin.commit()
	plate.material_override=finish
	plate.set_meta("movable",true)
	front.add_child(plate)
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
	s._b(front,Vector3(0,.032,.045),Vector3(.934,.009,.025),"outside")
	s._b(front,Vector3(0,.021,.078),Vector3(1.058,.021,.131),"steel")
	s._b(front,Vector3(0,.027,.124),Vector3(1.044,.009,.013),"seal")
	for x in [-.363,-.142,.142,.363]:
		s._c(front,Vector3(x,.033,.1),.006,.005,"grille")
	s._b(front,Vector3(0,.147,.047),Vector3(.946,.213,.014),"grille")
	s._card(front,Vector3(0,.147,.055),Vector2(.927,.208),"kick")
	for x in [-.443,-.219,0.,.219,.443]:
		for y in [.059,.235]:
			s._c(front,Vector3(x,y,.056),.005,.005,"steel",true)
	for y in [.361,1.065,1.927]:
		s._c(front,Vector3(.501,y,.083),.015,.148,"brass")
		s._b(front,Vector3(.472,y,.054),Vector3(.048,.11,.022),"steel")
		for j in [-1.,1.]:
			s._c(front,Vector3(.504,y+.036*j,.083),.017,.043,"steel")
			s._c(front,Vector3(.462,y+.032*j,.071),.005,.007,"grille",true)

func set_bolt(lever: Node3D,angle: float) -> void:
	lever.rotation.z=angle
	# The cam retracts the bolt through the guide. Leave a short dead
	# travel at each end so a partially turned lever still bars entry.
	crossbar.position.x=.081*smoothstep(.071,.941,clampf(-angle*2./PI,.0,1.))

func _latch(s,front:Node3D) -> void:
	# A rectangular brass keeper extends across the inner stile. The
	# operating cylinder retains its pivot for both door outcomes.
	s._shade(front,Vector3(-.369,1.16,.045),Vector2(.435,.337),true,true)
	s._b(front,Vector3(-.35,1.177,.069),Vector3(.287,.094,.036),"grille")
	s._b(front,Vector3(-.35,1.177,.086),Vector3(.278,.079,.012),"oxidized")
	s._b(front,Vector3(-.544,1.177,.089),Vector3(.075,.094,.024),"iron")
	for x in [-.536,-.468,-.275,-.229]:
		s._b(front,Vector3(x,1.177,.115),Vector3(.038,.077,.046),"oxidized")
		s._b(front,Vector3(x,1.168,.139),Vector3(.026,.037,.018),"oxidized")
		for j in [-1.,1.]:
			var head:=Vector3(x,1.177+j*.028,.14)
			s._c(front,head,.006,.005,"steel",true)
			s._b(front,head+Vector3.BACK*.0028,Vector3(.009,.0013,.0007),"rubber").rotation.z=17.28*x+j*.83
	crossbar=s._at(front,Vector3.ZERO,0,true)
	s._c(crossbar,Vector3(-.381,1.168,.116),.014,.364,"oxidized").rotation.z=PI*.5
	for x in [-.198,-.209]:
		s._c(crossbar,Vector3(x,1.168,.116),.016,.003,"oxidized").rotation.z=PI*.5
	s._batch_unit(crossbar)
	s._c(front,Vector3(-.386,1.206,.09),.045,.052,"oxidized",true).mesh.radial_segments=44
	s._ring(front,Vector3(-.386,1.206,.119),.037,.005,"chrome").rotation.x=PI/2.
	s._c(front,Vector3(-.386,1.206,.121),.028,.021,"grille",true)
	s._bolt=s._at(front,Vector3(-.386,1.206,.133),0,true)
	s._b(s._bolt,Vector3.ZERO,Vector3(.078,.027,.055),"oxidized")
	s._b(s._bolt,Vector3(0,0,.028),Vector3(.057,.006,.004),"iron")
	s._c(front,Vector3(-.381,.994,.069),.064,.044,"grille",true).mesh.radial_segments=48
	s._c(front,Vector3(-.381,.994,.09),.053,.007,"oxidized",true).mesh.radial_segments=44
	for i in 3:
		var axis:=Vector3(cos(i*TAU/3.),sin(i*TAU/3.),.0)
		var spot:=Vector3(-.381,.994,.094)+axis*.047
		s._c(front,spot,.0049,.005,"steel",true)
		s._b(front,spot+Vector3.BACK*.0027,Vector3(.008,.0012,.0007),"rubber").rotation.z=2.17*i
	s._ring(front,Vector3(-.381,.994,.089),.058,.007,"oxidized").rotation.x=PI*.5
	s._c(front,Vector3(-.381,.994,.109),.028,.049,"oxidized",true)
	var handle:MeshInstance3D=s._ball(front,Vector3(-.381,.994,.156),Vector3(.087,.087,.074),"oxidized")
	handle.mesh.radial_segments=44
	handle.mesh.rings=24
	s._c(front,Vector3(-.381,.994,.191),.017,.007,"steel",true).mesh.radial_segments=28
	s._b(front,Vector3(-.381,.994,.195),Vector3(.003,.014,.002),"seal").rotation.z=.14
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
	s._b(front,Vector3(0,.011,.24),Vector3(.897,.022,.137),"seal")
	for n in 7:
		s._b(front,Vector3(0,.025,.172+n*.021),Vector3(.881,.007,.008),"grille")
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
	var coat:Node3D=preload("res://world/slicker.glb").instantiate()
	hanger.add_child(coat)
	coat.scale=Vector3(.871,.928,.857)
	spray.shader=preload("res://world/slicker.gdshader")
	spray.set_shader_parameter("cloth",preload("res://world/finishes/slicker.png"))
	spray.set_shader_parameter("spare",true)
	spray.set_shader_parameter("droplets",preload("res://storm/runoff.png"))
	for part:MeshInstance3D in coat.find_children("*","MeshInstance3D",true,false):
		part.material_override=spray

func _shelves(s) -> void:
	# Dispatch copies and road circulars are stored outside the service
	# opening. The clear path continues past the extinguisher and the drain.
	var filing:Node3D=s._at(s,Vector3(.711,.0,4.892),-90.)
	s._hit(filing,Vector3(.0,.791,.0),Vector3(.395,1.582,.327))
	s._shade(filing,Vector3(.0,.003,.0),Vector2(.771,.707))
	s._b(filing,Vector3(.0,.711,.0),Vector3(.392,1.39,.296),"iron")
	s._b(filing,Vector3(.0,1.41,.0),Vector3(.401,.025,.311),"grille")
	s._b(filing,Vector3(.0,.043,.0),Vector3(.349,.081,.249),"seal")
	# A single folded, riveted side faces north. The old paint picks up
	# cool light from the dispatch windows as the player enters the hall.
	var side:Node3D=s._at(filing,Vector3(-.197,.724,.0),-90.)
	var end:MeshInstance3D=s._card(side,Vector3.ZERO,Vector2(.292,1.341),"file_end")
	var steel:StandardMaterial3D=end.material_override
	steel.roughness=.92
	steel.roughness_texture=steel.albedo_texture
	steel.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	steel.metallic=.371
	steel.emission_enabled=true
	steel.emission_texture=steel.albedo_texture
	steel.emission_energy_multiplier=.129
	for x in [-.147,.147]:
		s._b(side,Vector3(x,.0,.002),Vector3(.008,1.348,.008),"grille")
	for x in [-.083,.079]:
		s._c(side,Vector3(x,.548,.0016),.0031,.0024,"steel",true)
	for y in [-.664,.67]:
		s._b(side,Vector3(.0,y,.002),Vector3(.299,.008,.008),"grille")
	for i in 4:
		var box:Node3D=s._at(filing,Vector3(.0,.251+.328*i,.154))
		s._b(box,Vector3.ZERO,Vector3(.375,.321,.029),"arch")
		s._card(box,Vector3(.0,.0,.015),Vector2(.363,.316),"archive")
		s._b(box,Vector3(.0,.062,.021),Vector3(.162,.053,.018),"steel")
		s._b(box,Vector3(.0,.062,.032),Vector3(.146,.042,.003),"khaki")
		s._insert(box,Vector3(.0,.062,.034),Vector2(.143,.039),[3,26,25,1][i])
		for k in [-1.,1.]:
			s._b(box,Vector3(.052*k,-.041,.028),Vector3(.017,.026,.033),"grille")
		s._b(box,Vector3(.0,-.041,.048),Vector3(.121,.021,.012),"steel")
	var carton:Node3D=s._at(filing,Vector3(.0,1.43,.0),6.)
	carton.scale=Vector3(.81,.8,.507)
	s._box_file(carton)
	var ledge:Node3D=s._at(s,Vector3(-.734,.0,4.834),180.)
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
		var stack:Node3D=s._at(ledge,Vector3(.008,y,-.008))
		stack.scale=Vector3(.88,.956,.926)
		s._binders(stack,4)
	for i in 12:
		var folio:Node3D=s._at(ledge,Vector3(.002*sin(i*2.9),.817+i*.013,.013*cos(i*2.273)),sin(i*2.11)*5.)
		s._b(folio,Vector3(.0,.0,.0),Vector3(.232,.011,.238),"paper" if i%3 else "khaki")
		s._b(folio,Vector3(.0,.006,.0),Vector3(.246,.002,.24),"ticket" if i%2 else "box")
		s._b(folio,Vector3(.025*sin(.31*i),.005,.114),Vector3(.063,.003,.032),"ivory")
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
