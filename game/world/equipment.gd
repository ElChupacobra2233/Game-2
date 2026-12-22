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
	# 19-inch chassis in an older, much wider equipment cabinet.
	var face: MeshInstance3D = s._card(body,at(512.,1024.),Vector2(1024.,2048.)*SCALE,"substation")
	panel.shader=load("res://world/substation.gdshader")
	panel.set_shader_parameter("surface",face.material_override.albedo_texture)
	panel.set_shader_parameter("occlusion",load("res://world/finishes/contact_volume.png"))
	panel.set_shader_parameter("channels",load("res://world/finishes/substation_vhf.png"))
	s._surface[face.material_override]=panel
	for x in DIALS:
		_needle(s,body,x)
	s.fittings.place(s,body,"rack")
	s.fittings.place(s,body,"on_rack")

func _needle(s,body: Node3D,x: int) -> void:
	var arm: Node3D = s._at(body,at(x,PIVOT,.006),0.,true)
	arm.name="Sump" if needles.is_empty() else "Reserve"
	s._b(arm,Vector3(0,.046,0),Vector3(.0019,.095,.0012),"rubber")
	s._b(arm,Vector3(0,.091,0),Vector3(.0024,.014,.0013),"red")
	s._batch_unit(arm)
	needles.append(arm)

# The printed panel and stamped louvres share the same 1536 x 576 master.
static func port(x: float,y: float,z := 0.) -> Vector3:
	return Vector3((x-768.)*CELL,.4+(288.-y)*CELL,SKIN+z)

func convector(s,root: Node3D) -> void:
	s._hit(root,Vector3(0,.393,.07),Vector3(1.28,.502,.163))
	s._shade(root,Vector3(0,.002,.13),Vector2(1.66,.77),false,true)
	var coat: MeshInstance3D = s._card(root,port(768,288),Vector2(1536,576)*CELL,"convector")
	if not s._surface.has(coat.material_override):
		var mat := ShaderMaterial.new()
		mat.shader=load("res://world/equipment_print.gdshader")
		mat.set_shader_parameter("surface",coat.material_override.albedo_texture)
		mat.set_shader_parameter("occlusion",load("res://world/finishes/contact_volume.png"))
		s._surface[coat.material_override]=mat
	s.fittings.place(s,root,"convector")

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
	if not working:
		# One box has gone dark behind its lens. The other has lost its door,
		# and with it any reason to change the tubes.
		var bare: bool=node.position.z<0.
		s.fittings.place(s,node,"troffer_open" if bare else "troffer_dead")
		if bare:
			for z in [-.1905,.0635,.1905]:
				s._c(node,Vector3(0,-.040,z),.019,1.06,"halftube").rotation.z=PI*.5
		return
	var box: Node3D=s._at(node,Vector3.ZERO,180. if node.position.x>0. else 0.)
	s.fittings.place(s,box,"troffer")
	var lens: MeshInstance3D=s._card(box,Vector3.ZERO,Vector2(1.158,.505),"troffer")
	lens.mesh=s.fittings.shape("troffer","sheet")
	if diffuser==null:
		# Only light from behind it shows on the acrylic.
		diffuser=lens.material_override
		diffuser.emission_enabled=true
		diffuser.emission=Color("e2f0e4")
		diffuser.emission_texture=diffuser.albedo_texture
		diffuser.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
		diffuser.albedo_texture=null
		diffuser.albedo_color=Color("9c9275")
		diffuser.roughness=.42
