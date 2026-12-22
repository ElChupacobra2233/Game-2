extends RefCounted
## Everything beyond the lot: the cloud deck, the valley with its timber, the
## bank where the flood ends and the lamps of the relay. storm.gd calls build() once.

const Batch = preload("res://storm/batch.gd")
const Plates = preload("res://storm/plates.gd")
const TAR := Color("#161d22")
const RIM := 160.	# Behind the relay mast, in front of the sky
const DICE := -5583741359203060577
# The strips across the lot in land_valley.webp, as night_valley.gdshaderinc
# reads them: radius, first row, rows, tangent of the elevation low and high,
# distance at blue 0 and 1. The mast stands behind what is nearer than HILLTOP.
const STRIPS := {"shore":[200.,8.,576.,-.022,.362,60.,340.],"hills":[420.,600.,416.,-.010,.262,260.,1000.]}
const HILLTOP := 480.

var _world
var _rng: RandomNumberGenerator

func build(world) -> void:
	_world = world
	_rng = world._rng
	_skyline()
	preload("res://storm/shore.gd").new().build(world)
	_tower()
	# The yard was laid out with the same dice after an older valley. Leave them
	# where that one did, so nothing in the lot has moved.
	_rng.state = DICE
	_world = null

## How much of a strip hides a point on the hilltop, seen from the station.
static func cover(picture: Image, strip: String, eye: Vector3, p: Vector3) -> float:
	var it: Array = STRIPS[strip]
	var way := p-eye
	var flat := Vector2(way.x,way.z)
	var from := Vector2(eye.x,eye.z)
	var l := flat.length_squared()
	var b := from.dot(flat)/l
	var on := eye+way*(sqrt(b*b-(from.length_squared()-it[0]*it[0])/l)-b)
	var u := .5+asinh(atan2(on.x,-on.z)*2.375568)/3.2
	var up: float = (it[4]-(on.y-1.45)/it[0])/(it[4]-it[3])
	if u<0. or u>1. or up<0. or up>1.: return 0.
	var texel := picture.get_pixel(mini(int(u*picture.get_width()),picture.get_width()-1),
			mini(int((it[1]+up*it[2])/2048.*picture.get_height()),picture.get_height()-1))
	return texel.a if it[5]*pow(it[6]/it[5],texel.b)<HILLTOP else 0.

func _skyline() -> void:
	var sky := SphereMesh.new()
	sky.radius = 192.
	sky.height = 384.
	sky.radial_segments = 32
	sky.rings = 12
	var overcast: ShaderMaterial = _world._weather("night_sky")
	overcast.render_priority = -20
	_world._atmosphere.show_deck(overcast)
	_world._add(sky, "November", overcast)
	_world._atmosphere.build(_world)
	# The valley is one sheet round the lot, between the sky and the mast.
	var rim := Batch.new()
	for i in 96:
		var a := TAU*i/96.
		var b := TAU*(i+1)/96.
		var p := Vector3(sin(a),0.,-cos(a))*RIM
		var q := Vector3(sin(b),0.,-cos(b))*RIM
		var top := Vector3.UP*(63. if absf(wrapf(a+PI/96.,-PI,PI))<1.02 else 92.)
		rim.quad(p+top,q+top,q+Vector3.DOWN*2.,p+Vector3.DOWN*2.,Color.WHITE)
	_world._high_bench = _world._atmosphere.show_deck(_world._weather("night_valley"))
	_world._high_bench.set_shader_parameter("valley",preload("res://storm/land_valley.webp"))
	_world._high_bench.set_shader_parameter("mast",preload("res://storm/land_mast.webp"))
	_world._mirror(_world._add(rim.mesh(),"High bench",_world._high_bench))

## County relay 4. The mast itself is a picture (tools/storm/land/mast.py) that
## night_valley.gdshader stands on the hilltop. Its lamps and brackets are here.
func _tower() -> void:
	var tower := Batch.new()
	var top := Vector3(21.64,26.01,-101.15)
	_world._reply.mount_tower(_world,tower,top)
	# The aircraft marker and the white manual test circuit are separate.
	var signals := Plates.new()
	for sign_ in [-1.,1.]:
		var crown := top+Vector3(sign_*.256,2.15,.217)
		var shoulder := top+Vector3(sign_*.593,-1.57,.743)
		tower.bar(top+Vector3.UP*2.,crown,.06,TAR)
		tower.bar(top+Vector3.DOWN*1.57,shoulder,.06,TAR)
		for light in [crown,shoulder]:
			tower.rod(light-Vector3.UP*.24,light-Vector3.UP*.15,.11,TAR,10)
			tower.rod(light+Vector3.UP*.15,light+Vector3.UP*.19,.09,TAR,10)
			signals.glow(light+Vector3.BACK*.14,2.4 if light==crown else 1.9,Color(1. if light==crown else .7,0.,0.))
	_world._mirror(_world._add(tower.mesh(),"County relay 4",_world._weather("night_land")))
	_world._beacon = _world._weather("redline")
	_world._beacon.render_priority = -1
	_world._add(signals.mesh(),"Aviation lights",_world._beacon)
