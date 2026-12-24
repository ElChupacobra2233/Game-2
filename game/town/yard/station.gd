extends RefCounted
## The outside of the station. tools/town/yard/station.py builds it.
##
##	Station		walls, windows, eaves, gutters, what hangs on them, frame of the south door
##	SouthDoor	weather strip and outer face of the south door; may be hidden
##	SouthPane	its wired glass, |x|<.391, y 1.212 to 1.996, z 8.05
##	LoosePipe	the downspout by the south steps, hinged at TOP
##
## The flood mirrors it: each part has a twin that is turned over at the
## waterline, as in storm/storm.gd.

## The pipe has struck its clip or the wall. Strength is 0 to 1.
signal knocked(strength: float)

const TOP := Vector3(-1.78,2.86,8.25)
const CLIP := Vector3(-1.78,1.02,8.25)
const PICTURES := ["clap","clap_relief","block","block_relief","board","board_relief","sheet","relief","drops","light","sky","age"]
const STOP := .034		# The lips of the clip hold it off the wall, in radians.
const WIDEST := .25
const LEANS := -.105	# Loose, it hangs askew along the wall, away from the door.
const PULL := 7.6		# Gravity over the length of a pipe hung at its end, 3 g / 2 l.

var door: MeshInstance3D
var pane: MeshInstance3D
var pipe: MeshInstance3D
var finish := ShaderMaterial.new()
var _tin: ShaderMaterial	# Of the loose pipe.
var _twins: Array[Array] = []
var _storm: Node
var _level := INF
var _age := 0.
var _swing := STOP
var _speed := 0.
var _gust := 0.
var _next := 1.5
var _hit := 0.
var led := false	# The knock is given from outside.
var _struck := 0.

func build(place: Node3D) -> void:
	finish.shader = load("res://town/yard/station.gdshader")
	finish.set_shader_parameter("weather",load("res://storm/weather.png"))
	for name_: String in PICTURES: finish.set_shader_parameter(name_,load("res://town/yard/station_%s.webp" % name_))
	var model: Node3D = load("res://town/yard/station.glb").instantiate()
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var at := part.position
		part.get_parent().remove_child(part)
		part.owner = null
		_dress(part)
		place.add_child(part)
		part.position = at
		match String(part.name):
			"SouthDoor": door = part
			"SouthPane": pane = part
			"LoosePipe":
				pipe = part
				_tin = finish.duplicate()
				_tin.set_shader_parameter("gleam",1.)
				part.material_override = _tin
		if part==pane or part==door: continue		# The landing hides them from the water.
		var twin := MeshInstance3D.new()
		twin.name = part.name+"Reflection"
		twin.mesh = part.mesh
		_dress(twin)
		if part==pipe: twin.material_override = _tin
		twin.layers = part.layers
		place.add_child(twin)
		_twins.append([twin,part])
	model.free()
	var bead := MeshInstance3D.new()
	bead.name = "Bead"
	var strip := BoxMesh.new()
	strip.size = Vector3(.030,.091,3.04)
	bead.mesh = strip
	var paint := ShaderMaterial.new()
	paint.shader = load("res://town/yard/bead.gdshader")
	paint.set_shader_parameter("weather",load("res://storm/weather.png"))
	bead.material_override = paint
	bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	place.add_child(bead)
	bead.position = Vector3(-3.836,.929,.24)
	_raise(-.24)

func _dress(part: MeshInstance3D) -> void:
	part.material_override = finish
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _raise(level: float) -> void:
	_level = level
	for pair: Array in _twins:
		var from: Transform3D = pair[1].transform
		pair[0].transform = Transform3D(Basis.from_scale(Vector3(1.,-1.,1.))*from.basis,Vector3(from.origin.x,2.*level-from.origin.y,from.origin.z))

## How hard the pipe has just struck, 0 to 1, for whoever does not want the
## signal. Asking takes it.
func hit() -> float:
	var was := _hit
	_hit = 0.
	return was

func frame(dt: float, fixed: bool) -> void:
	if not is_instance_valid(_storm): _storm = door.get_tree().get_first_node_in_group("storm") if door.is_inside_tree() else null
	_age += dt
	if fixed:
		_swing = 0.
		_speed = 0.
	else: _blow(minf(dt,.05))
	var side := 0. if fixed else LEANS+.006*sin(_age*2.3)*(_swing-STOP)*8.
	pipe.basis = Basis(Vector3.RIGHT,-_swing)*Basis(Vector3.BACK,side)
	finish.set_shader_parameter("hangs",-pipe.basis.y)
	_raise(_storm.flood_level() if _storm else _level)

## The common pipe has just knocked.
func strike() -> void:
	_struck = .12
	_gust = 0.

## A length of tin on one screw. Gusts draw it off the wall, its weight brings it
## back, and the lips of the clip stop it.
func _blow(dt: float) -> void:
	if led:
		# The wind holds it off the wall, a little more in every gust. Then it lets go.
		_gust += dt
		var out := .06+.17*smoothstep(.25,2.8,_gust)+.022*sin(_age*2.1)+.012*sin(_age*5.3)
		if _struck>0.:
			_struck -= dt
			_swing = maxf(STOP,_swing-4.8*dt)
			if _swing<=STOP: _struck = minf(_struck,.0)
			_speed = .55
			return
		# It bounces once, and the wind has it again.
		_speed += ((out-_swing)*22.-3.2*_speed)*dt
		_swing = clampf(_swing+_speed*dt,STOP,WIDEST)
		return
	_next -= dt
	if _next<=0.:
		_gust = randf_range(.45,1.)
		_next = randf_range(2.2,6.5)
	_gust = move_toward(_gust,0.,dt*.8)
	var wind := _gust*_gust*2.7+.16+.10*sin(_age*3.1)*sin(_age*1.27)
	_speed += (wind-PULL*sin(_swing)-.45*_speed)*dt
	_swing += _speed*dt
	if _swing>WIDEST:
		_swing = WIDEST
		_speed = minf(_speed,0.)
	if _swing<STOP:
		_swing = STOP
		var strength := clampf(-_speed/.30,0.,1.)
		_speed *= -.34
		if strength>.10:
			_hit = maxf(_hit,strength)
			knocked.emit(strength)
		else: _speed = 0.
