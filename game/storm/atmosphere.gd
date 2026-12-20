extends RefCounted
## Cloud light, two low banks of mist and occasional lightning over the foothills.
## All geometry is built once. Distant flashes move between banks of the valley.

const Batch = preload("res://storm/batch.gd")
const BANKS := [.033,-1.429,-.287,.264,-.183,-1.863,.171,-.373]
var bearing := Vector3.FORWARD
var _lit: Array[ShaderMaterial] = []
var _mist: ShaderMaterial
var _fork: Array[MeshInstance3D] = []
var _channel := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()
var _last := 0
var _live := -1
var _rain := -1.
var _mains := -1.

func reflect_flash(material: ShaderMaterial) -> void:
	_lit.append(material)

# The upper fog banks have a fixed shoulder. In groundmist.gdshader
# the noise can move each edge at most 7.18 + 4.30/2 metres away from it.
# Between vertices, linear interpolation misses the sine waves by at
# most max(abs(second derivative)) * span_x^2 / 8. The bound is under
# .37 m on these half-segments, leaving six centimetres to spare.
func _high_mist(arcs: Batch, r: float) -> void:
	var last_top := Vector3.ZERO
	var last_base := Vector3.ZERO
	for i in range(161):
		var a := TAU*i/160.
		# Keep the original 80-sided footprint and split each edge in half.
		var radius := r if i%2==0 else r*cos(PI/80.)
		var p := Vector3(sin(a)*radius,.0,-cos(a)*radius)
		var shoulder := 15.09+1.61*sin(p.x*.21)+.81*cos(p.x*.31)
		var base := p+Vector3.UP*(shoulder-9.76)
		var top := p+Vector3.UP*(shoulder+9.76)
		if i:
			arcs.quad(last_top,top,base,last_base,Color.WHITE)
		last_base = base
		last_top = top

func build(world) -> void:
	var arcs := Batch.new()
	for r in [21.61,13.05,98.5,112.31,54.392,79.01]:
		if r>82.:
			_high_mist(arcs,r)
			continue
		# The spray over the road and the near ditch both stay low.
		var limit := 25.66 if r>74. else (5.54 if r<14. else 6.14)
		var prev := Vector3.ZERO
		for i in range(81):
			var a := TAU*i/80.
			var foot := Vector3(sin(a)*r,-.88,-cos(a)*r)
			if i:
				var over_road: bool = r>34. and r<74. and maxf(foot.z,prev.z)< -4.
				var h := Vector3.UP*((3.38 if over_road else limit)+.88)
				arcs.quad(prev+h,foot+h,foot,prev,Color.WHITE)
			prev = foot
	_mist = world._weather("groundmist",true)
	_mist.render_priority = -5
	world._add(arcs.mesh(),"Rising mist",_mist)
	_rng.seed = 19651116
	_channel.shader = preload("res://storm/fork.gdshader")
	_channel.render_priority = -7
	for i in range(3):
		var strokes := Batch.new()
		var first := Vector3(_rng.randf_range(-4.,4.),26.,.0)
		_leader(strokes,first,Vector3(.0,2.17,.0),25,1.)
		var strike: MeshInstance3D = world._add(strokes.mesh(),"Channel",_channel)
		strike.visible = false
		_fork.append(strike)

func _leader(shape: Batch, start: Vector3, finish: Vector3, count: int, strength: float) -> void:
	var prev := start
	for i in range(1,count+1):
		var p := start.lerp(finish,float(i)/count)
		p.x += _rng.randf_range(-.584,.686)*strength
		p.y += _rng.randf_range(-.215,.246)
		var bend := prev.lerp(p,_rng.randf_range(.22,.83))
		bend.x += _rng.randf_range(-.37,.386)*strength
		var side := Vector3.RIGHT*(.078+.173*strength)
		var light := Color(strength,1.,1.)
		shape.quad(prev-side,prev+side,bend+side,bend-side,light)
		shape.quad(bend-side,bend+side,p+side,p-side,light)
		if strength > .85 and i in [4,7,11,15,16,20]:
			var spur := p+Vector3(_rng.randf_range(2.,4.7) * (-1. if i%2 else 1.),
					_rng.randf_range(-6.61,-2.06),.0)
			_leader(shape,p,spur,10,_rng.randf_range(.23,.54))
		prev = p

func weather(rain: float, power: float) -> void:
	if _rain != rain:
		_rain = rain
		_mist.set_shader_parameter("rain",rain)
	if _mains != power:
		_mains = power
		_mist.set_shader_parameter("electricity",power)

func begin(from_lot: bool, reduced: bool) -> Vector3:
	if _live >= 0:
		_fork[_live].visible = false
	var angle: float = -.24 if from_lot else BANKS[_last%BANKS.size()]
	var direction := Vector3(sin(angle),.0,-cos(angle))
	bearing = direction
	for material in _lit:
		material.set_shader_parameter("lightning_dir",direction)
	# The first flash above the ridge forks. Most later flashes are in cloud.
	# Keep lightning away from the figure so its outline reads against the rain.
	_live = -1
	if not from_lot and not reduced and _last%3==0:
		_live = (_last/3)%_fork.size()
		_fork[_live].position = direction*137.0
		_fork[_live].scale = Vector3.ONE*3.03
		_fork[_live].rotation.y = -angle
	_last += 1
	return Vector3(-4.06,2.19,.874) if angle < -1. else Vector3(4.68*direction.x,2.38,-2.13)

func flash(value: float) -> void:
	if _live < 0:
		return
	var scale := smoothstep(.671,.984,value)
	_fork[_live].visible = scale>.003
	_channel.set_shader_parameter("strength",scale*.87)

func reset() -> void:
	flash(.0)
	_live = -1
	_last = 0
