extends RefCounted
## What stands in the yard and is not in storm/: the outside of the station, the
## loose downspout and the inside of the shed.

const Ground := preload("res://town/yard/ground.gd")
const Sitter := preload("res://town/yard/sitter.gd")
const CLIP := Vector3(-1.78,1.02,8.25)

var place
var sitter := Sitter.new()
var station
var _bottles := {}
var _put: Node3D
var _knock := 0.

static func bottle_at(which: int) -> Vector3: return Vector3(-4.30+.36*(which-1),Ground.FLOOR,14.28)

func build(owner) -> void:
	place = owner
	sitter.build(owner)
	station = load("res://town/yard/station.gd").new()
	station.build(owner)
	station.knocked.connect(_struck)
	# The hub brings the leaf, its pane and the hall behind them.
	var hub: bool = ResourceLoader.exists("res://town/hub/hub.gd")
	for part: MeshInstance3D in [station.door,station.pane]: part.visible = not hub
	var stone := func(low: Vector3, high: Vector3, stock := "plaster") -> void: place._b(place,(low+high)*.5,(high-low).abs(),stock)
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
	station.frame(dt,fixed)

## Tin on tin, as hard as the wind has thrown it.
func _struck(strength: float) -> void:
	place.play("pipe_knock_%d" % randi_range(1,3),CLIP,lerpf(-13.,0.,strength))
