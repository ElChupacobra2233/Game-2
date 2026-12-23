extends "res://town/place.gd"
## The walk home: 180 metres of flooded road from the old exchange to the
## station, west along the telephone poles, towards the one lit window. He reads
## the names on the sheet, and each of them answers.
##
##	exchange  x 92 ──pole──pole──pole──pole──pole──  x -90  station

const LONG := 90.
const DEEP := -.34			# The road lies this far below the water.
const POLES := [74.,38.,2.,-34.,-70.]
const NAMES := 62.			# He begins here,
const HERE := -52.			# and here is the last question answered.
const HOME := Vector3(-101.,1.55,-3.4)

var _window: OmniLight3D
var _heard := {}

var _sky: Sky

func build() -> void:
	_palette()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("141b24")
	_sky = environment.sky	# Held: let go here, the renderer leaks its reflection maps.
	environment.sky = null
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.ambient_light_color = Color("7d93ad")
	environment.ambient_light_energy = .5
	environment.fog_enabled = true
	environment.fog_light_color = Color("0c141c")
	environment.fog_density = .010
	surface(_hit(self,Vector3(0,DEEP-.25,0),Vector3(2.*LONG+8.,.5,7.6)),"water")
	_b(self,Vector3(0,DEEP-.25,0),Vector3(2.*LONG+8.,.5,7.),"iron")
	for i in 15: _b(self,Vector3(84.-i*12.,DEEP+.004,0),Vector3(3.,.01,.12),"amber")
	for side: float in [-1.,1.]:
		# The shoulder falls into the ditch, and beyond it runs an orchard fence.
		var bank := _ramp(self,Vector3(0,DEEP-.55,side*6.6),Vector3(0,DEEP,side*3.8),2.*LONG+8.,"mud")
		bank.name = "Bank"
		_hit(self,Vector3(0,DEEP-.8,side*6.8),Vector3(2.*LONG+8.,.5,1.4))
		_hit(self,Vector3(0,.5,side*7.3),Vector3(2.*LONG+8.,2.6,.12))
		for i in 47:
			_b(self,Vector3(LONG+2.-i*4.,.35,side*7.3),Vector3(.09,1.7,.09),"box")
		for y: float in [.30,.68,1.05]: _b(self,Vector3(0,y,side*7.3),Vector3(2.*LONG+8.,.012,.012),"steel")
	_b(self,Vector3(0,-1.3,0),Vector3(700.,.1,700.),"iron")
	var water := PlaneMesh.new(); water.size = Vector2(700,700)
	var sheet := MeshInstance3D.new(); sheet.mesh = water; add_child(sheet)
	var m := StandardMaterial3D.new(); m.albedo_color = Color(.03,.04,.05,.86); m.roughness = .07; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheet.material_override = m
	for x: float in POLES:
		_b(self,Vector3(x,4.2,-5.2),Vector3(.26,9.8,.26),"strap")
		_hit(self,Vector3(x,1.,-5.2),Vector3(.3,4.,.3))
		_b(self,Vector3(x,8.4,-5.2),Vector3(.1,.12,2.2),"strap")
	for i in POLES.size()-1:
		for z: float in [-6.1,-4.3]: _line(Vector3(POLES[i],8.5,z),Vector3(POLES[i+1],8.5,z))
	# Behind the player: the exchange, its doors shut. Ahead: the station.
	_b(self,Vector3(LONG+7.,2.,0),Vector3(6.,5.2,16.),"trim")
	_b(self,Vector3(LONG+3.95,1.,0),Vector3(.1,2.6,2.2),"oak")
	_hit(self,Vector3(LONG+4.1,1.,0),Vector3(.2,4.,15.))
	_b(self,Vector3(-111.,1.6,-3.),Vector3(12.,4.4,15.),"enamel")
	_b(self,Vector3(HOME.x-3.95,HOME.y,HOME.z),Vector3(.1,1.1,1.9),"tube")
	_window = _bulb(self,HOME,"ffd9a0",2.6,26.)
	_window.light_cull_mask = LAYER
	_hit(self,Vector3(-LONG-4.,1.,0),Vector3(.2,4.,15.))
	exit(self,Vector3(-LONG-1.,.8,0),Vector3(2.,2.6,14.4),"poles>yard")
	loop("water")
	loop("wires",Vector3(2.,8.,-5.2),60.)
	dress(self)

func _line(a: Vector3, b: Vector3) -> void:
	for i in 8:
		var p := a.lerp(b,i/8.)+Vector3.DOWN*3.6*(i/8.)*(1.-i/8.)
		var q := a.lerp(b,(i+1)/8.)+Vector3.DOWN*3.6*((i+1)/8.)*(1.-(i+1)/8.)
		var bar := _b(self,(p+q)*.5,Vector3((q-p).length(),.02,.02),"rubber")
		bar.rotation.z = atan2(p.y-q.y,p.x-q.x)

func enter(_door: String) -> Dictionary: return {"at":Vector3(LONG-2.,DEEP+.01,.6),"yaw":PI/2,"pitch":-.02}

func frame(_dt: float) -> void:
	var x := here().x
	if x<NAMES: _once("walk_names")
	if x<HERE and not night.busy(): _once("walk_here")

func _once(scene: String) -> void:
	if _heard.has(scene): return
	_heard[scene] = true
	night.say(scene)

func goal() -> String: return "Walk home. The lit window is yours."

func dump() -> Dictionary: return _heard.duplicate()

func restore(data: Dictionary) -> void: _heard = data.duplicate()
