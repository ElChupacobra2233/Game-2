extends Node3D
## The building of the old exchange: ground, steps, walls, doors, coats, clock.

const GROUND := -.72
const HOOK := -.75	# z of the first of twelve hooks, 36 cm apart.
const RAINCOAT := Vector3(-.88,1.25,-.42)
const CLOCK := Vector3(10.1,1.75,-2.6)
const LAMP := Vector3(6.24,2.05,-4.45)
const ROOF := 3.5
const TRUCK := Vector3(3.4,GROUND+.55,11.4)
const OpenAir := preload("res://town/open_air.gd")

var place
var air
var road
var leaf: Node3D		# The door that opens.
var _bar: StaticBody3D
var _swing := 0.
var _coat: Node3D
var _water: Node3D
var _hands: Array[Node3D] = []
var _lamp: OmniLight3D

func build(owner_) -> void:
	place = owner_
	_ground()
	_walls()
	_doors()
	_coats()
	_clock()
	_lamp = place._bulb(self,LAMP-Vector3(0.,.12,0.),"ffcf8a",2.2,7.,true)

func _wall(low: Vector3, high: Vector3, stock := "khaki") -> void:
	place._b(self,(low+high)*.5,high-low,stock)
	place._hit(self,(low+high)*.5,high-low)

func _ground() -> void:
	_outdoors()
	for edge: Array in [[Vector3(-7.8,0.,-.2),Vector3(-7.6,2.,14.)],[Vector3(11.2,0.,-.2),Vector3(11.4,2.,14.)],
			[Vector3(-7.8,0.,14.),Vector3(11.4,2.,14.2)],[Vector3(-7.8,0.,-.4),Vector3(-1.23,2.,-.2)],[Vector3(10.4,0.,-.4),Vector3(11.4,2.,-.2)]]:
		place._hit(self,(edge[0]+edge[1])*.5+Vector3(0.,-.4,0.),edge[1]-edge[0]+Vector3(0.,2.,0.))
	for i in 4:
		var top := -.02-.18*i
		var size := Vector3(2.,.18,.36+.3*i)
		place._b(self,Vector3(0.,top-.09,size.z*.5),size,"acoustic")
	# Feet go up a slope over the edges of the treads.
	place.surface(place._hit(self,Vector3(0.,-.37,.18),Vector3(2.,.7,.36)),"tile")
	place._ramp(self,Vector3(0.,GROUND,1.53),Vector3(0.,-.02,.36),2.,"tile")
	# A pipe for the hand on the side where the landing drops off.
	place._hit(self,Vector3(1.03,.4,.45),Vector3(.05,1.,.9))
	for z: float in [.12,.80]: place._c(self,Vector3(1.03,.1-.2*z,z),.018,1.5+.2*z,"iron")
	place._c(self,Vector3(1.03,.85,.46),.018,.72,"iron",true)

## The lot, the county road past it, the river that has come up over both.
func _outdoors() -> void:
	air = OpenAir.new()
	add_child(air)
	air.build(place)
	road = air.road([Vector3(44.,GROUND,15.),Vector3(12.,GROUND,13.4),Vector3(-14.,GROUND,13.4),Vector3(-52.,GROUND,17.)],{"left":"flat","right":"flat","lines":1,"faded":.6,"timber":false})
	road.turnout(24.,60.,road.RIGHT,14.,"gravel")
	place.surface(place._hit(self,Vector3(2.,GROUND-.2,7.),Vector3(19.,.4,14.4)),"water")
	_water = air.pond(Rect2(-150.,-4.,300.,150.),0.,Vector2(-.35,.12),{"murk":2.6})
	air.roof(Vector3(4.6,3.5,-3.2),Vector2(12.4,7.2))
	air.haze(1.,.35,GROUND,1.6)
	air.clearing(Vector3(0.,0.,10.),Vector2(80.,30.),0.)
	var poles := []
	for at: Vector3 in [Vector3(30.,GROUND,8.6),Vector3(-6.4,GROUND,9.4),Vector3(-36.,GROUND,11.4)]: poles.append(air.pole(at,0.,2 if at.x==-36. else -1))
	air.wires(poles)
	air.timber([Vector3(60.,GROUND,24.),Vector3(-60.,GROUND,26.)],14.)
	# What grows beside the building closes the gap to the slope behind it.
	for side: Array in [[-60.,-2.2],[10.6,70.]]:
		var line := [Vector3(side[0],GROUND,-4.4),Vector3(side[1],GROUND,-4.4)]
		air.brush(line,3.)
		air.timber(line,12.)
	# One good headlight, as he said. It looks at the doors until the water has it.
	air.lamp(0,TRUCK+Vector3(-.62,.32,-2.45),air.LOW_BEAM,Vector3(-.12,-.03,-1.),Vector2(.2,.9),1.5)

func _walls() -> void:
	# Floors.
	place.surface(place._hit(self,Vector3(4.485,-.1,-3.2),Vector3(11.43,.2,6.4)),"wood")
	place._b(self,Vector3(4.485,-.1,-3.2),Vector3(11.43,.2,6.4),"lino")
	# Front, with doors and four windows.
	_wall(Vector3(-1.23,-.72,-.2),Vector3(-.78,ROOF,0.))
	_wall(Vector3(-.78,2.07,-.2),Vector3(.78,ROOF,0.))
	_wall(Vector3(.78,-.72,-.2),Vector3(2.35,ROOF,0.))
	for i in 4:
		var x := 2.35+1.45*i
		_wall(Vector3(x,-.72,-.2),Vector3(x+1.,.92,0.))
		_wall(Vector3(x,1.97,-.2),Vector3(x+1.,ROOF,0.))
		place._hit(self,Vector3(x+.5,1.45,-.1),Vector3(1.,1.1,.04))
		_wall(Vector3(x+1.,-.72,-.2),Vector3(x+1.45 if i<3 else 10.4,ROOF,0.))
	# Sides and back. Three windows look down the valley.
	_wall(Vector3(-1.23,-.72,-6.4),Vector3(-1.03,ROOF,-.2))
	_wall(Vector3(10.2,-.72,-6.4),Vector3(10.4,ROOF,-.2))
	_wall(Vector3(-1.03,-.72,-5.4),Vector3(2.,ROOF,-5.2))
	_wall(Vector3(2.,-.72,-6.4),Vector3(2.79,ROOF,-6.2))
	for i in 3:
		var x := 2.79+2.4*i
		_wall(Vector3(x,-.72,-6.4),Vector3(x+2.1,1.25,-6.2))
		_wall(Vector3(x,2.9,-6.4),Vector3(x+2.1,ROOF,-6.2))
		place._hit(self,Vector3(x+1.05,2.1,-6.3),Vector3(2.1,1.7,.04))
		_wall(Vector3(x+2.1,-.72,-6.4),Vector3(x+2.4 if i<2 else 10.2,ROOF,-6.2))
	# The partition: a borrowed light shows the lamp to whoever comes in.
	_wall(Vector3(2.,0.,-.9),Vector3(2.2,ROOF,-.2),"wainscot")
	_wall(Vector3(2.,0.,-2.7),Vector3(2.2,1.,-.9),"wainscot")
	_wall(Vector3(2.,2.1,-2.7),Vector3(2.2,ROOF,-.9),"wainscot")
	place._hit(self,Vector3(2.1,1.55,-1.8),Vector3(.04,1.1,1.8))
	_wall(Vector3(2.,0.,-3.3),Vector3(2.2,ROOF,-2.7),"wainscot")
	_wall(Vector3(2.,2.07,-4.25),Vector3(2.2,ROOF,-3.3),"wainscot")
	_wall(Vector3(2.,0.,-6.2),Vector3(2.2,ROOF,-4.25),"wainscot")
	place._b(self,Vector3(4.6,3.4,-3.2),Vector3(12.2,.1,7.),"acoustic")

func _doors() -> void:
	# The west leaf has not moved since the tree grew across it.
	_wall(Vector3(-.78,0.,-.14),Vector3(0.,2.07,-.08),"oak")
	leaf = place._at(self,Vector3(.78,0.,-.11),0.,true)
	place._b(leaf,Vector3(-.39,1.035,0.),Vector3(.78,2.07,.05),"oak")
	_bar = place._hit(self,Vector3(.39,1.035,-.11),Vector3(.78,2.07,.08),"entry")
	place._c(self,Vector3(-1.75,.6,.75),.16,2.6,"trim")
	var limb: MeshInstance3D = place._c(self,Vector3(-.75,1.55,.5),.055,2.2,"trim")
	limb.rotation = Vector3(0.,.2,-1.2)
	place._hit(self,Vector3(-1.75,.6,.75),Vector3(.34,2.6,.34))
	place._hit(self,Vector3(-.95,1.3,.45),Vector3(1.5,.5,.4))

func _coats() -> void:
	for i in 12:
		var z := HOOK-.36*i
		place._b(self,Vector3(-.9,1.2,z),Vector3(.2,1.05,.28),["seat","felt","enamel","khaki"][i%4])
		place._b(self,Vector3(-1.02,1.86,z),Vector3(.02,.06,.2),"ivory")
	place._soft(self,Vector3(-.88,1.2,-2.73),Vector3(.3,1.2,4.3),"coats")
	_coat = place._at(self,RAINCOAT,0.,true)
	place._b(_coat,Vector3.ZERO,Vector3(.22,1.1,.3),"jacket")
	place._soft(_coat,Vector3.ZERO,Vector3(.3,1.1,.34),"raincoat")

func _clock() -> void:
	place._b(self,CLOCK+Vector3(0.,-.25,0.),Vector3(.2,1.5,.5),"oak")
	place._hit(self,CLOCK+Vector3(0.,-.25,0.),Vector3(.24,1.5,.5),"master_clock")
	var face: Node3D = place._at(self,CLOCK+Vector3(-.12,.25,0.),-90.,true)
	place._c(face,Vector3.ZERO,.17,.02,"ivory",true)
	for size: Vector3 in [Vector3(.014,.1,.004),Vector3(.009,.15,.004)]:
		var hand: Node3D = place._at(face,Vector3(0.,0.,.014+_hands.size()*.004),0.,true)
		place._b(hand,Vector3(0.,size.y*.45,0.),size,"rubber")
		_hands.append(hand)
	place._c(self,CLOCK+Vector3(-.12,-.55,0.),.05,.01,"brass").rotation.z = PI/2.

func frame(dt: float) -> void:
	var goal := 1.35 if place.opened else 0.
	if not is_equal_approx(_swing,goal):
		_swing = move_toward(_swing,goal,dt*1.1)
		leaf.rotation.y = -_swing
	# It hangs on the clock of the whole town and jumps when that jumps.
	var seconds := 85620.+float(place.night.state.get("time",0.))
	_hands[0].rotation.z = -TAU*fposmod(seconds,43200.)/43200.
	_hands[1].rotation.z = -TAU*floorf(fposmod(seconds,3600.)/60.)/60.

func show_state() -> void:
	var open: bool = place.opened
	_bar.collision_layer = 0 if open else 1
	if open: _bar.remove_meta("action")
	else: _bar.set_meta("action","entry")
	if not is_inside_tree() or _swing==0. and open and place.cleared>0:
		_swing = 1.35
		leaf.rotation.y = -_swing
	var risen: float = .3 if place.turned else .025*place.cleared
	_water.position.y = -.40+risen
	# The lamp of the pole on the way home, and the last of the truck.
	place.lamp_level(2,1. if place.turned else 0.)
	place.lamp_level(0,.0 if place.turned else 1.)
	# Somebody has taken it by the time the sirens go.
	_coat.visible = not place.turned
	_lamp.light_energy = 2.2 if place.called() else .8
