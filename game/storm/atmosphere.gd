extends RefCounted
## Mist on the water and occasional lightning over the hills.
## All geometry is built once. Distant flashes move between banks of the valley.

const Batch = preload("res://storm/batch.gd")
const BANKS := [.033,-1.429,-.287,.264,-.183,-1.863,.171,-.373]
var bearing := Vector3.FORWARD
var _mist: ShaderMaterial
var _fork: Array[MeshInstance3D] = []
var _channel: ShaderMaterial
var _deck: Array[ShaderMaterial] = []	# Whatever a stroke shows in
var _stroke := Vector4(0.,0.,1.,0.)	# night_cloud.gdshaderinc channel
var _last := 0
var _live := -1
var _rain := -1.

# Sheets of mist: distance, height of the top, and the stretch of bearings, with
# north at 0. They thin out towards UV.y 0 and at both ends of an open arc, so
# nothing is cut off. In the valley the mist is part of night_valley.gdshader.
const SHEETS := [[11.2,3.1,-2.75,-.62],[16.8,3.3,-2.85,-.50],[24.,3.5,-2.85,.95],[34.6,3.8,-1.15,1.05],
		[42.,4.0,-1.05,1.05],[56.5,4.9,-1.05,1.05],[67.6,5.4,-1.05,1.05],[13.05,3.0,2.35,3.95],[22.4,3.6,.95,3.45]]

static func _ends(sheet: Array, a: float) -> float:
	a = sheet[2]+fposmod(a-sheet[2],TAU)
	return smoothstep(0.,.14,minf(a-sheet[2],sheet[3]-a))

## How deep the mist is that a sheet stands for: as far as the next one behind it.
static func _depth(r: float, a: float) -> float:
	var next := r*1.5
	for sheet: Array in SHEETS.duplicate():
		if sheet[0]>r and sheet[0]<r*1.5: next = minf(next,lerpf(r*1.5,sheet[0],_ends(sheet,a)))
	return minf(next-r,20.)

func build(world) -> void:
	var arcs := preload("res://storm/plates.gd").new()
	# From the far ones to the near ones, the order they are blended in.
	var sheets := SHEETS.duplicate()
	sheets.sort_custom(func(a: Array, b: Array) -> bool: return a[0]>b[0])
	for sheet: Array in sheets:
		var r: float = sheet[0]
		var n := ceili((sheet[3]-sheet[2])*r/3.6)
		var foot := Vector3.ZERO
		var last := Color.BLACK
		for i in n+1:
			var a := lerpf(sheet[2],sheet[3],float(i)/n)
			var p := Vector3(sin(a)*r,-.62,-cos(a)*r)
			var now := Color(_ends(sheet,a),_depth(r,a)/20.,0.)
			if i:
				var h: Vector3 = Vector3.UP*(sheet[1]+.62)
				arcs.fade(foot+h,p+h,p,foot,last,now)
			foot = p
			last = now
	_mist = world._weather("night_mist")
	_mist.set_shader_parameter("valley",preload("res://storm/land_valley.webp"))
	_mist.render_priority = -5
	world._add(arcs.mesh(),"Rising mist",_mist)
	# One card for each fork, for the glow it has in the air. They stand square
	# to its bearing.
	_channel = show_deck(ShaderMaterial.new())
	_channel.shader = preload("res://storm/fork.gdshader")
	_channel.render_priority = -4
	var card := Batch.new()
	card.quad(Vector3(-43.,90.,0.),Vector3(43.,90.,0.),Vector3(43.,-2.,0.),Vector3(-43.,-2.,0.),Color.WHITE)
	var glow := card.mesh()
	for i in 2:
		var strike: MeshInstance3D = world._add(glow,"Channel",_channel)
		strike.visible = false
		_fork.append(strike)

## A material that shows the deck needs its panoramas and the fork.
func show_deck(mat: ShaderMaterial) -> ShaderMaterial:
	mat.set_shader_parameter("cloud",preload("res://storm/land_sky.webp"))
	mat.set_shader_parameter("stroke",preload("res://storm/land_bolt.webp"))
	mat.set_shader_parameter("fork",preload("res://storm/land_fork.webp"))
	_deck.append(mat)
	return mat

func _light(value: float) -> void:
	_stroke.w = value
	for mat in _deck: mat.set_shader_parameter("channel",_stroke)

func weather(rain: float) -> void:
	if _rain != rain:
		_rain = rain
		_mist.set_shader_parameter("rain",rain)

func begin(from_lot: bool, reduced: bool) -> Vector3:
	if _live >= 0:
		_fork[_live].visible = false
		_light(0.)
	var angle: float = -.24 if from_lot else BANKS[_last%BANKS.size()]
	var direction := Vector3(sin(angle),.0,-cos(angle))
	bearing = direction
	# The first flash above the ridge forks. Most later flashes are in cloud.
	# Keep lightning away from the figure so its outline reads against the rain.
	_live = -1
	if not from_lot and not reduced and _last%3==0:
		_live = (_last/3)%_fork.size()
		_fork[_live].position = direction*137.0
		_fork[_live].rotation.y = -angle
		_stroke = Vector4(angle,_live,1. if (_last/6)%2==0 else -1.,0.)
	_last += 1
	return Vector3(-4.06,2.19,.874) if angle < -1. else Vector3(4.68*direction.x,2.38,-2.13)

func flash(value: float) -> void:
	if _live < 0:
		return
	var scale := smoothstep(.671,.984,value)
	_fork[_live].visible = scale>.003
	_light(scale)

func reset() -> void:
	flash(.0)
	_live = -1
	_last = 0
