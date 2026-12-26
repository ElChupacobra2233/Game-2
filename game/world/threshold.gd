extends RefCounted
## The aperture stays mechanical. The glass registers a pressure change
## precisely once, sampled from the interval owned by the shift clock.

const PANE := Vector2(.782,.784)
const GLASS := Vector3(0.,1.604,.023)
const LIGHT := Vector3(.657,1.697,6.591)
const BULKHEAD := Vector3(.89,1.7,6.6)
const WINDOW := Vector3(.0,1.617,7.461)
const PLATES := {
	"beads":preload("res://world/finishes/pane_beads.png"),
	"runs":preload("res://world/finishes/pane_runs.png"),
	"sky":preload("res://world/finishes/pane_storm.png"),
	"rain":preload("res://world/finishes/pane_rain.png"),
	"drops":preload("res://world/finishes/hall_drops.png"),
	"body":preload("res://world/finishes/visitor_body.png"),
	"palm":preload("res://world/finishes/visitor_hand.png"),
	"left":preload("res://world/finishes/visitor_print.png")
}

var pane := ShaderMaterial.new()
var lino := ShaderMaterial.new()
var gasket := ShaderMaterial.new()
var enamel := ShaderMaterial.new()
var spray := ShaderMaterial.new()
var shell: ShaderMaterial
var brass: ShaderMaterial
var spill: OmniLight3D
var bounce: OmniLight3D
var sill: OmniLight3D
var crossbar: Node3D
var front: Node3D
var contact := Vector4.ZERO
var storm := Vector4.ZERO
var strike := 0.
var dazzled := 0.	# How dark the hall looks to an eye that has just seen a stroke.
var stood := 0.	# Boots on the step.
var missed := 0.	# Cold light that is still missing on the wet tile.
var _synced:=false

## Paint, plate and print that only the hall uses: tint, roughness, metal and,
## under paint, the repeat of its mottle in metres.
const STOCKS := {
	"filing":["a5957e",.44,.16,.71],"casing":["5f6050",.42,.04,.62],"plank":["4a2f22",.44,.0,.59],
	"lockbox":["716d62",.50,.24,.44],"register":["514f44",.5,.22,.5],"shutter":["a58d63",.80,.04,.83],
	"cast":["472a24",.43,.22,.31],"tube_steel":["74746c",.46,.5,.47],
	"skirting":["2a221b",.5,.0,.66],"varnish":["432b20",.36,.0,.59],"hardboard":["42301f",.55,.0,.39],
	"binder_black":["2b2c2f",.52,.0,.23],"binder_brown":["3b2c21",.6,.0,.21],"binder_green":["2b3427",.6,.0,.22],
	"tee":["8b8570",.5,.12,.37],"nickel":["beb8a9",.3,.8,.0],"satin":["ae9a82",.25,.84,.0],"tinned":["86827a",.44,.66,.0],
	"rivets":["6b6458",.46,.55,.0],"fire":["55281f",.4,.03,.47],"hose":["2a2825",.62,.0,.2],"sill":["4d4537",.38,.70,.0],"tack":["3a332a",.36,.5,.0],
}

static func stocks(s) -> void:
	for key in STOCKS:
		var stock:Array=STOCKS[key]
		s._finish(key,stock[0],stock[1],stock[2],"paint" if stock[3]>0. else "",stock[3])
	var papers:StandardMaterial3D=s._finish("papers","ffffff",.85)
	papers.albedo_texture=preload("res://world/finishes/hall_papers.png")
	var sheet:=ShaderMaterial.new()
	sheet.shader=preload("res://world/hall_paper.gdshader")
	sheet.set_shader_parameter("surface",papers.albedo_texture)
	s._hall.special[papers]=s._hall.adopt(sheet)

## Only the cold light on wet tile comes back late. The mark on the glass, the
## boots on the step, the knock and the live bolt keep their own times. Sampled
## from the age of the visit, so that a reload, a pause or looking away cannot
## start a second one.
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
		lino.set_shader_parameter("contact",contact)
	missed=silhouette(age,FLOOR_DELAY)
	var blocked:=maxf(contact.x,float(state.get("boots",0.)))
	if blocked!=stood or not _synced:
		stood=blocked
		gasket.set_shader_parameter("stood",stood)
		lino.set_shader_parameter("stood",stood)
	var rain:=clampf(float(state.get("rain",.54)),.0,1.)
	var flood:=clampf(float(state.get("flood",.18)),.0,1.)
	var sky:=clampf(float(state.get("lightning",0.)),0.,.057 if state.get("reduced_flashes",false) else 1.)
	dazzled=0. if state.get("reduced_flashes",false) else clampf(float(state.get("dazzled",0.)),0.,1.)
	var line:=1. if state.get("power",true) else 0.
	var weather:=Vector4(rain,flood,sky,line)
	if not _synced or storm.w!=line:
		bounce.light_energy=.084*line
	if sky>.06 and (storm.z<=.06 or not _synced):
		# Every flash takes its own channel, and the same one on a replay.
		strike=fposmod(floorf(float(state.get("time",0.))),997.)
		pane.set_shader_parameter("strike",strike)
	if weather!=storm or not _synced:
		storm=weather
		pane.set_shader_parameter("storm",storm)
		lino.set_shader_parameter("storm",storm)
		gasket.set_shader_parameter("storm",storm)
		enamel.set_shader_parameter("storm",storm)
		spill.light_energy=.234+.086*rain+.364*sky
		sill.light_energy=.082+.068*flood+.172*sky
	if state.has("water_time"):
		pane.set_shader_parameter("water_time",float(state.water_time))
		lino.set_shader_parameter("water_time",fposmod(float(state.water_time),600.))
		gasket.set_shader_parameter("water_time",fposmod(float(state.water_time),600.))
	_synced=true

func build(s) -> void:
	var patina:StandardMaterial3D=s._finish("oxidized","fff3db",.414,.602,"threshold_brass",.229)
	brass=s._hall.adopt(ShaderMaterial.new())
	brass.shader=preload("res://world/hall_brass.gdshader")
	s._hall.lay(brass,s._hall.BRASS)
	s._hall.special[patina]=brass
	s._hall.special[s._mat.entry_tile]=lino
	front=s._at(s,Vector3(0.,0.,8.),180.)
	_leaf(s,front)
	_frame(s,front)
	_latch(s,front)
	_viewer(s,front)
	_tiles(s)
	_cage(s)
	_skins(s)
	_soffit(s)
	_shelves(s)
	_extinguisher(s)
	spill=s._bulb(s,WINDOW,"80b2e2",.26,2.678)
	spill.omni_attenuation=.92
	spill.light_specular=.56
	bounce=s._bulb(s,Vector3(-.313,1.649,5.247),"ffad64",.103,1.752)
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
	_skin_panel(skin,Rect2(-.4635,.020,.927,.231),true)
	enamel.shader=preload("res://world/hall_door.gdshader")
	s._hall.adopt(enamel)
	s._hall.lay(enamel,s._hall.LEAF)
	enamel.set_shader_parameter("runoff",preload("res://storm/runoff.png"))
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
	for key in PLATES: pane.set_shader_parameter(key,PLATES[key])
	sheet.material_override=pane
	sheet.layers=s._hall.LAYER
	sheet.position=GLASS
	sheet.set_meta("movable",true)
	front.add_child(sheet)

func _frame(s,front:Node3D) -> void:
	# Casing, stops, butts, kick-plate rivets and the ribbed bar on the sill.
	s._fixture(front,"doorway")
	var strip:=MeshInstance3D.new()
	strip.name="Door sweep"
	var seal:=QuadMesh.new()
	# As high as the plate, because the water comes down all of it.
	seal.size=Vector2(.931,.232)
	strip.mesh=seal
	strip.position=Vector3(0,.118,.0625)
	gasket.shader=preload("res://world/entry_sill.gdshader")
	s._hall.adopt(gasket)
	strip.material_override=gasket
	strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.set_meta("movable",true)
	front.add_child(strip)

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
	# Palms polish the beads at both ends. Tarnish stays in the bore.
	var kept:=[.6,.2,.05,.2,.5,.2,.05,.2,.6,1.,1.,1.]
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var wear:=PackedColorArray()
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
				wear.append(Color(1.,1.,1.,kept[i]))
			var a:=first+2*k
			var b:=first+2*((k+1)%RADIAL)
			faces.append_array([a,b,a+1,b,b+1,a+1])
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=wear
	data[Mesh.ARRAY_INDEX]=faces
	var sleeve:=ArrayMesh.new()
	sleeve.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return sleeve

func _latch(s,front:Node3D) -> void:
	# The bolt runs in four turned sleeves from a packing block on the leaf
	# to its keeper on the casing. The turn keeps its pivot for both endings.
	s._fixture(front,"bolt")
	var guide:=_barrel()
	for x in [-.536,-.468,-.275,-.229]:
		s._piece(front,guide,Vector3(x,1.168,.116),"oxidized")
	crossbar=s._at(front,Vector3.ZERO,0,true)
	s._fixture(crossbar,"rod")
	s._bolt=s._at(front,Vector3(-.386,1.206,.133),0,true)
	s._fixture(s._bolt,"turn")

func _viewer(s,front:Node3D) -> void:
	# There is no peephole. To see who is there, the dispatcher has to put
	# their own face up to the wired glass.
	s._hit(front,Vector3(0,1.098,.013),Vector3(1.106,2.208,.167),"door")
	# Its target lies almost flush with the door. A deeper box would also catch
	# a downward look at the bolt or the middle rail.
	s._hit(front,Vector3(0,1.64,.109),Vector3(.76,.66,.018),"peephole")
	s.entry_contact.build(s,front)

func _tiles(s) -> void:
	# Bare tile runs up to the sill, so nothing covers the light that comes
	# in under the door.
	lino.shader=preload("res://world/hall_floor.gdshader")
	s._hall.adopt(lino)
	s._hall.lay(lino,s._hall.TILE)
	# In a stroke it takes the shadow of whoever stands behind the glass.
	for key in ["body","palm"]: lino.set_shader_parameter(key,PLATES[key])
	for wet in [lino,s._water_marks]:
		wet.set_shader_parameter("water",preload("res://world/finishes/hall_water.png"))
		wet.set_shader_parameter("drops",preload("res://world/finishes/hall_drops.png"))
		wet.set_shader_parameter("ripple",preload("res://world/finishes/hall_ripple.png"))

func _cage(s) -> void:
	var light:Node3D=s._at(s,BULKHEAD,-90.)
	s._fixture(light,"lantern")
	var jar:=ShaderMaterial.new()
	jar.shader=preload("res://world/hall_lantern.gdshader")
	s._hall.special[s._mat.bulkhead]=s._hall.adopt(jar)
	s._sconce_halo=s._halo(light,Vector3(.0,.0,.186),Vector2(1.06,.98),"ff5a2c",.10)

func _skins(s) -> void:
	# Two dark slickers lean on one another between Kit's coat and the door.
	spray=s._cloth()
	spray.set_shader_parameter("spare",true)
	var pair:Node3D=s._hang(preload("res://world/coat_dark_a.glb"),6.38,spray)
	pair.name="SpareShell"
	s._hang(preload("res://world/coat_dark_b.glb"),6.66,spray,pair)

func _extinguisher(s) -> void:
	# Keep one hand span clear of the outgoing shelf. The hose hangs clipped
	# to the body, away from the route to the front door.
	var tank:Node3D=s._at(s,Vector3(-.89,.618,4.347),90.)
	tank.name="FireCylinder"
	s._hit(tank,Vector3(.0,.356,.132),Vector3(.326,.618,.231))
	s._shade(tank,Vector3(.0,.302,.031),Vector2(.497,.865),true,true)
	s._fixture(tank,"extinguisher")

func _soffit(s) -> void:
	# A single softened fibre board has fallen out of its retaining lip.
	# It has the same cut as the neighbouring two-foot modules.
	var tile:=Vector3(-.59333,2.824,6.57143)
	s._b(s,tile+Vector3(0.,.024,.0),Vector3(.581,.003,.556),"rubber")
	var warped:MeshInstance3D=s._b(s,tile,Vector3(.568,.012,.543),"acoustic")
	warped.rotation=Vector3(.048,.0,-.006)
	s._b(s,tile+Vector3(.284,-.021,.211),Vector3(.031,.005,.055),"grille")
	s._c(s,tile+Vector3(.286,-.026,.212),.005,.005,"steel")

func _shelves(s) -> void:
	# Dispatch copies and road circulars are stored outside the service
	# opening. The clear path continues past the extinguisher to the sill.
	var filing:Node3D=s._at(s,Vector3(.711,.0,4.892),-90.)
	filing.name="RoadFiles"
	s._hit(filing,Vector3(.0,.791,.0),Vector3(.395,1.582,.327))
	s._fixture(filing,"file")
	var top:Node3D=s._at(filing,Vector3(.0,1.243,.0))
	s._fixture(top,"tray")
	s._fixture(top,"cartons")
	var ledge:Node3D=s._at(s,Vector3(-.734,.0,4.834),180.)
	ledge.name="FormsShelf"
	s._hit(ledge,Vector3(.0,.928,.0),Vector3(.32,1.856,.302))
	# It stands off the wall by the depth of the cap rail.
	var unit:Node3D=s._at(ledge,Vector3(-.012,.0,.0))
	s._fixture(unit,"shelving")
	s._fixture(unit,"shelved")
	# The side towards the walk was boarded and painted along with the wall.
	var flank:Node3D=s._at(s,Vector3(-.591,.0,4.834),90.)
	s._b(flank,Vector3(-.009,1.406,.008),Vector3(.278,.876,.013),"hall")
	s._b(flank,Vector3(-.009,.526,.009),Vector3(.278,.86,.018),"panel")
	s._fixture(flank,"joinery_shelf")
	# The order about the line panel hangs from the casing of the closet.
	s._fixture(s._at(s,Vector3(.8035,1.348,6.095),-90.),"clipboard")
	s._fixture(s._at(s,Vector3(.872,1.338,6.522),-90.),"survey")
	s._fixture(s._at(s,Vector3(-.872,.272,7.265),90.),"vent")
	s._fixture(s._at(s,Vector3(-.89,.0,6.935),90.),"chase")
