extends Node3D
## Room six in plain boxes, behind the interface agreed with its builder, until
## room_six.gd is there. place.gd takes that one as soon as the file exists.

const WIDE := 3.5
const DEEP := 5.4
const TALL := 2.45

var place
var _amos: Node3D
var _woman: Node3D
var _made: Node3D
var _new: Node3D
var _collar: Node3D
var _lamp: OmniLight3D

func build(at_place, at: Transform3D) -> void:
	place = at_place
	transform = at
	name = "Room six"
	place.surface(place._hit(self,Vector3(0.,-.1,-DEEP*.5),Vector3(WIDE,.2,DEEP)),"carpet")
	place._b(self,Vector3(0.,-.1,-DEEP*.5),Vector3(WIDE,.2,DEEP),"arch")
	_wall(Vector3(-WIDE*.5-.05,TALL*.5,-DEEP*.5-.12),Vector3(.1,TALL,DEEP-.24))
	_wall(Vector3(WIDE*.5+.05,TALL*.5,-DEEP*.5-.12),Vector3(.1,TALL,DEEP-.24))
	_wall(Vector3(0.,TALL*.5,-DEEP-.05),Vector3(WIDE,TALL,.1))
	for side: float in [-1.,1.]: _wall(Vector3(side*1.45,TALL*.5,-3.5),Vector3(.6,TALL,.1))
	place._b(self,Vector3(0.,TALL+.05,-DEEP*.5-.12),Vector3(WIDE,.1,DEEP-.24),"plaster")
	# The bed in its alcove, and what is in it.
	place._b(self,Vector3(0.,.28,-4.6),Vector3(2.,.56,.95),"khaki")
	place._hit(self,Vector3(0.,.4,-4.5),Vector3(2.4,.8,1.7))
	_amos = _part([[Vector3(0.,.68,-4.62),Vector3(1.7,.28,.5),"green"],[Vector3(.85,.7,-4.62),Vector3(.24,.22,.2),"ivory"]])
	_woman = _part([[Vector3(0.,.95,-3.45),Vector3(.44,.6,.26),"wine"],[Vector3(0.,1.36,-3.45),Vector3(.2,.24,.22),"iron"]])
	_made = _part([[Vector3(0.,.6,-4.6),Vector3(.5,.08,.4),"arch"],[Vector3(0.,.69,-4.6),Vector3(.08,.09,.08),"ivory"]])
	place._b(self,Vector3(0.,.45,-3.35),Vector3(.46,.06,.42),"oak")
	place._hit(self,Vector3(0.,.6,-3.4),Vector3(.5,1.2,.5))
	# Two bottles on the player's side of her.
	place._c(self,Vector3(.95,.42,-3.1),.09,.84,"green")
	place._hit(self,Vector3(.95,.4,-3.1),Vector3(.2,.8,.2))
	_new = _part([])
	place._c(_new,Vector3(.62,.42,-3.1),.09,.84,"wainscot")
	_collar = place._b(self,Vector3(.95,.88,-3.0),Vector3(.1,.06,.08),"brass")
	_use(Vector3(.95,.98,-3.1),Vector3(.16,.1,.16),"old_valve")
	_use(Vector3(.785,.87,-3.02),Vector3(.12,.1,.12),"collar")
	_use(Vector3(.62,.98,-3.1),Vector3(.16,.1,.16),"new_valve")
	# Night table with the telephone and its pad.
	place._b(self,Vector3(-1.45,.3,-2.6),Vector3(.45,.6,.5),"oak")
	place._hit(self,Vector3(-1.45,.3,-2.6),Vector3(.45,.6,.5))
	place._b(self,Vector3(-1.45,.65,-2.7),Vector3(.2,.1,.22),"ivory")
	_use(Vector3(-1.45,.67,-2.7),Vector3(.24,.16,.24),"phone6")
	place._b(self,Vector3(-1.4,.605,-2.45),Vector3(.12,.01,.16),"paper")
	_use(Vector3(-1.4,.63,-2.45),Vector3(.16,.06,.18),"pad6")
	_lamp = place._bulb(self,Vector3(-1.3,1.3,-3.),"ffc680",.9,5.5)
	place.dress(self)
	show_state("night")
	work(0)
	bottle(false)

func _wall(p: Vector3, size: Vector3) -> void:
	place._b(self,p,size,"wainscot")
	place._hit(self,p,size)

func _use(p: Vector3, size: Vector3, action: String) -> void:
	place._hit(self,p,size,action)

func _part(boxes: Array) -> Node3D:
	var it := Node3D.new()
	add_child(it)
	for b: Array in boxes: place._b(it,b[0],b[1],b[2])
	return it

func show_state(state: String) -> void:
	_amos.visible = state=="night"
	_woman.visible = state=="night"
	_made.visible = state=="gone"

func work(step: int) -> void:
	_collar.position.x = .62 if step>=2 else .95

func lamp(on: bool) -> void: _lamp.visible = on

func bottle(on: bool) -> void: _new.visible = on

func breath(_level: float) -> void: pass

## Where the bed is, for whoever must not see it change.
func bed_at() -> Vector3: return Vector3(0.,.6,-4.6)
