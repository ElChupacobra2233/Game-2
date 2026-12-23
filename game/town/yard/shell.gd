extends RefCounted
## What stands in the yard and is not in storm/: the outside of the station, the
## loose downspout and the inside of the shed.

const Ground := preload("res://town/yard/ground.gd")
const Sitter := preload("res://town/yard/sitter.gd")
const CLIP := Vector3(-1.78,1.02,8.25)
const TOP := Vector3(-1.78,2.86,8.25)

var place
var sitter := Sitter.new()
var _pipe := Node3D.new()
var _bottles := {}
var _put: Node3D
var _age := 0.
var _knock := 0.

static func bottle_at(which: int) -> Vector3: return Vector3(-4.30+.36*(which-1),Ground.FLOOR,14.28)

func build(owner) -> void:
	place = owner
	sitter.build(owner)
	var stone := func(low: Vector3, high: Vector3, stock := "plaster") -> void: place._b(place,(low+high)*.5,(high-low).abs(),stock)
	# Gray boxes with the two real windows and the door left open.
	var n := -1.86
	stone.call(Vector3(-3.86,-.61,n),Vector3(3.86,.83,n+.02))
	stone.call(Vector3(-3.86,2.17,n),Vector3(3.86,3.2,n+.02))
	stone.call(Vector3(-3.86,.83,n),Vector3(-2.105,2.17,n+.02))
	stone.call(Vector3(1.185,.83,n),Vector3(3.86,2.17,n+.02))
	var w := -3.86
	stone.call(Vector3(w,-.61,n),Vector3(w+.02,.93,8.14))
	stone.call(Vector3(w,2.45,n),Vector3(w+.02,3.2,8.14))
	stone.call(Vector3(w,.93,n),Vector3(w+.02,2.45,-1.27))
	stone.call(Vector3(w,.93,1.75),Vector3(w+.02,2.45,8.14))
	stone.call(Vector3(3.84,-.61,n),Vector3(3.86,3.2,4.))
	stone.call(Vector3(3.86,-.61,3.98),Vector3(4.92,3.,4.))
	stone.call(Vector3(4.90,-.61,3.98),Vector3(4.92,3.,8.14))
	var s := 8.14
	stone.call(Vector3(-3.86,-.61,s),Vector3(-.55,3.2,s+.02))
	stone.call(Vector3(.55,-.61,s),Vector3(4.92,3.,s+.02))
	stone.call(Vector3(-.55,2.2,s),Vector3(.55,3.2,s+.02))
	stone.call(Vector3(-4.2,3.2,-2.2),Vector3(5.2,3.3,8.4),"iron")
	# The pipe hangs from the elbow under its gutter.
	place.add_child(_pipe)
	_pipe.position = TOP
	place._b(_pipe,Vector3(0.,-1.6,0.),Vector3(.07,3.2,.07),"steel")
	var a := Ground.SHED_LOW
	var b := Ground.SHED_HIGH
	stone.call(a,Vector3(b.x,a.y+.01,b.z),"oak")
	stone.call(Vector3(a.x,b.y,a.z),Vector3(b.x,b.y+.02,b.z),"oak")
	stone.call(Vector3(a.x,a.y,a.z),Vector3(a.x+.02,b.y,b.z),"oak")
	stone.call(Vector3(b.x-.02,a.y,a.z),b,"oak")
	stone.call(Vector3(a.x,a.y,b.z-.02),b,"oak")
	for i in 3: _bottles[i+1] = place._c(place,bottle_at(i+1)+Vector3.UP*.42,.085,.84,"enamel")
	place._bulb(place,Vector3(-3.1,1.5,14.1),"ffd9a0",.8,4.)
	place.dress(place)

func knock(which: int) -> void: _knock = float(which)

func show(bottle: bool, finale: String) -> void:
	_bottles[place.FULL].visible = not bottle
	sitter.show({"outside":"sits","out":"rings","":"chair"}.get(finale,""))

## The bottle she has set down somewhere on her way.
func put(on: bool, at: Vector3) -> void:
	if on and not _put: _put = place._c(place,at,.085,.84,"enamel")
	if not _put: return
	_put.visible = on
	_put.position = at+Vector3.UP*.42

func frame(dt: float, fixed: bool, _shed: float, looking: bool) -> void:
	sitter.frame(dt,looking)
	_age += dt
	# A pendulum with a wall on one side.
	var swing := 0. if fixed else .035+.045*absf(sin(_age*1.9))*(.6+.4*sin(_age*.37))
	_pipe.rotation.x = -swing
