extends Node3D
## The county pickup, seen from behind its wheel. Local to the truck: it looks
## along -z, stands on y 0, and its middle is the middle of the lane. Boxes until
## the modelled one is there.

const EYE := Vector3(-.40,1.56,.12)
const WHEEL := Vector3(-.40,1.17,-.42)

var wheel: Node3D
var clock: Array[Node3D] = []
var wipers: Array[Node3D] = []
var lamp: SpotLight3D
var needle: Node3D
var riders := {}		# id -> the shape under the blanket
var signals: Array[Node3D] = []
var radio: Node3D
var _wipe := 0.
var _blink := 0.
var _lean := Vector2.ZERO

func make(place) -> void:
	var b: Callable = func(p: Vector3, size: Vector3, key: String, parent: Node3D = self) -> MeshInstance3D: return place._b(parent,p,size,key)
	# Floor, bench, doors, roof, the wall with the rear window.
	b.call(Vector3(0,.55,-.1),Vector3(1.66,.05,1.5),"rubber")
	b.call(Vector3(0,.86,.30),Vector3(1.50,.20,.52),"seat")
	b.call(Vector3(0,1.20,.60),Vector3(1.50,.60,.14),"seat")
	b.call(Vector3(0,1.0,.74),Vector3(1.70,.86,.05),"iron")
	b.call(Vector3(0,1.99,.08),Vector3(1.60,.05,1.35),"paint")
	for side: float in [-1.,1.]:
		b.call(Vector3(side*.86,.98,.02),Vector3(.07,.62,1.44),"enamel")
		b.call(Vector3(side*.80,1.30,.02),Vector3(.08,.05,1.30),"rubber")
		_bar(place,Vector3(side*.84,1.30,-.72),Vector3(side*.74,1.98,-.36),.055)
		_bar(place,Vector3(side*.84,1.30,.72),Vector3(side*.76,1.98,.68),.09)
		b.call(Vector3(side*1.08,1.38,-.60),Vector3(.20,.26,.06),"iron")
	b.call(Vector3(0,1.955,-.38),Vector3(1.52,.05,.07),"iron")
	# Dash, what is on it, and the wheel.
	b.call(Vector3(0,1.14,-.74),Vector3(1.66,.30,.34),"iron")
	b.call(Vector3(0,1.30,-.80),Vector3(1.66,.03,.36),"rubber")
	b.call(Vector3(-.40,1.17,-.565),Vector3(.44,.17,.02),"seal")
	needle = _hand(place,Vector3(-.50,1.13,-.55),.075,.006,"amber")
	b.call(Vector3(.20,1.20,-.565),Vector3(.13,.13,.02),"ivory")
	clock = [_hand(place,Vector3(.20,1.20,-.550),.034,.007,"seal"),_hand(place,Vector3(.20,1.20,-.548),.052,.005,"seal")]
	b.call(Vector3(.20,1.05,-.555),Vector3(.22,.07,.03),"seal")
	radio = place._ball(self,Vector3(.285,1.05,-.535),Vector3.ONE*.008,"amber")
	for side: float in [-1.,1.]: signals.append(place._ball(self,Vector3(-.40+side*.17,1.225,-.55),Vector3.ONE*.012,"online"))
	b.call(Vector3(.62,1.13,-.565),Vector3(.40,.16,.02),"iron")
	wheel = Node3D.new(); add_child(wheel)
	wheel.position = WHEEL; wheel.rotation.x = -.62
	var ring := TorusMesh.new(); ring.inner_radius = .178; ring.outer_radius = .200; ring.rings = 40; ring.ring_segments = 10
	var rim: MeshInstance3D = b.call(Vector3.ZERO,Vector3.ONE*.01,"rubber",wheel)
	rim.mesh = ring; rim.rotation.x = PI/2
	b.call(Vector3.ZERO,Vector3(.35,.03,.02),"rubber",wheel)
	b.call(Vector3(0,-.085,0),Vector3(.03,.17,.02),"rubber",wheel)
	b.call(Vector3(0,0,.012),Vector3(.09,.07,.03),"seal",wheel)
	# Mirror over the glass, wipers before it, and the hood.
	b.call(Vector3(0,1.86,-.40),Vector3(.24,.065,.02),"iron")
	for x: float in [-.62,.10]:
		var arm := Node3D.new(); add_child(arm)
		arm.position = Vector3(x,1.32,-.84); arm.rotation.x = .50
		b.call(Vector3(.0,.24,0),Vector3(.012,.46,.012),"seal",arm)
		wipers.append(arm)
	b.call(Vector3(0,1.05,-1.72),Vector3(1.62,.24,1.62),"enamel")
	b.call(Vector3(0,.72,-1.72),Vector3(1.80,.46,1.66),"enamel")
	b.call(Vector3(0,.42,-2.66),Vector3(1.86,.16,.12),"chrome")
	b.call(Vector3(0,.66,1.96),Vector3(1.74,.52,2.36),"enamel")
	lamp = SpotLight3D.new(); add_child(lamp)
	lamp.position = Vector3(-.66,.80,-2.60); lamp.rotation.x = -.055
	lamp.light_color = Color("ffe2b4"); lamp.light_energy = 26.; lamp.spot_range = 70.; lamp.spot_angle = 27.; lamp.spot_angle_attenuation = .7
	lamp.spot_attenuation = .9; lamp.shadow_enabled = true; lamp.light_cull_mask = place.LAYER; lamp.shadow_bias = .06
	var dash := OmniLight3D.new(); add_child(dash)
	dash.position = Vector3(-.2,1.32,-.30); dash.light_color = Color("a8d8b0"); dash.light_energy = .22; dash.omni_range = 1.1; dash.light_cull_mask = place.LAYER
	place._soft(self,Vector3(-.80,1.02,-.28),Vector3(.10,.16,.24),"door")
	b.call(Vector3(-.81,1.05,-.28),Vector3(.02,.025,.12),"chrome")

func _bar(place, a: Vector3, b: Vector3, thick: float) -> void:
	var bar: MeshInstance3D = place._b(self,(a+b)*.5,Vector3(thick,(b-a).length(),thick),"iron")
	var up := (b-a).normalized()
	var x := up.cross(Vector3.BACK).normalized()
	bar.basis = Basis(x,up,x.cross(up))

func _hand(place, at: Vector3, long: float, wide: float, key: String) -> Node3D:
	var node := Node3D.new(); add_child(node); node.position = at
	place._b(node,Vector3(0,long*.5,0),Vector3(wide,long,.002),key)
	return node

## A shape under a gray blanket, face to the window.
func seat(place, who: String, index: int) -> void:
	if riders.has(who): return
	var node := Node3D.new(); add_child(node)
	riders[who] = node
	var small := who=="owen"
	node.position = Vector3(.50 if index==0 else .04,.96,.30)
	if index>1: node.position = Vector3(-.4+.4*index,.70,1.5)
	node.scale = Vector3.ONE*(.74 if small else 1.)
	node.rotation.y = -.75
	place._ball(node,Vector3(0,.26,.04),Vector3(.44,.62,.36),"felt")
	place._ball(node,Vector3(0,.12,-.16),Vector3(.42,.26,.44),"felt")
	place._ball(node,Vector3(0,.66,.0),Vector3(.21,.26,.23),"felt")
	place.dress(node)

func hour(minutes: float) -> void:
	clock[0].rotation.z = -TAU*fposmod(minutes,720.)/720.
	clock[1].rotation.z = -TAU*fposmod(minutes,60.)/60.

func frame(dt: float, speed: float, turn: float, blink: float, rain: float) -> void:
	wheel.rotation.z = lerpf(wheel.rotation.z,turn,1.-exp(-dt*7.))
	needle.rotation.z = lerpf(1.9,-1.9,clampf(absf(speed)/27.,0.,1.))
	_wipe += dt*(.62+.3*rain)
	for arm in wipers: arm.rotation.z = -1.32+1.45*(.5-.5*cos(_wipe*TAU))
	_blink = _blink+dt if blink!=0. else 0.
	for i in 2: signals[i].visible = blink==float(i*2-1) and fmod(_blink,.72)<.4
