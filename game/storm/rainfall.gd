extends RefCounted
## The rain over the lot in two draws. storm/night_rain.gdshader moves every
## drop from the clock and from the numbers given to it here, and finds it a new
## place each time it has fallen. storm/rain_veil.gdshader is the fine rain that
## can only be seen under a lamp.
const Tops = preload("res://storm/rain_tops.gd")

# The boxes of night_rain.gdshader: how many drops, and the smallest and
# largest in millimetres.
const FALL := [[1500,2.2,5.2],[2700,2.4,5.6],[2000,2.2,5.4],[1500,2.2,5.4],[1700,2.6,5.6],[500,2.6,5.6],[800,2.4,5.6]]
const STRIKE := 7
const DRIP := 8
const BURST := 9
# storm/strike.gdshaderinc
const CELL := [.62,.57,.37,.33]
const TURN := [Vector2(.9553,.2955),Vector2(.6216,-.7833),Vector2(.3624,.9320),Vector2(.9004,-.4350)]
# Water near enough to see what a drop throws up.
const NEAR := [Rect2(-7.4,-11.2,14.6,9.2),Rect2(-13.2,-4.2,9.,11.),Rect2(-5.2,10.4,11.2,8.6)]
# The roof drips in the same places all night. The south one is an awning.
const NORTH := [-2.36,-2.03,-1.94,-1.72,-1.49,-1.19,-1.07,-.84,-.61,-.31,-.24,.17,.31,.45,.72,.98,1.21,1.29]
const WEST := [-1.31,-1.12,-.95,-.71,-.38,-.12,.05,.33,.64,.71,.98,1.29,1.58]
const SOUTH := [-1.31,-1.12,-.93,-.77,-.42,-.12,.06,.37,.51,.86,1.05,1.22]
# Lamps of the lot, width of the lit rain below each, its depth, and what is
# added to its strength. Rain in front of the call box has only the tube, and
# rain in front of the awning only the lamp under it.
const LIT := [[Vector3(-3.98,5.262,-38.),17.,2.4],[Vector3(-13.,3.76,3.65),11.,1.7],[Vector3(15.6,4.16,-12.),11.,1.7],[Vector3(-.79,3.65,16.408),9.,1.5],[Vector3(-6.75,1.62,1.22),2.6,.55,-.55],[Vector3(0.,2.62,11.5),5.6,.95,-.5]]

var _points := PackedVector3Array()
var _corners := PackedVector2Array()
var _numbers := PackedFloat32Array()
var _order := PackedInt32Array()
var _rng := RandomNumberGenerator.new()

func build(world: Node3D) -> ShaderMaterial:
	_rng.seed = 1170623
	for box in FALL.size():
		for i: int in FALL[box][0]:
			# Few of them are large.
			var size := lerpf(FALL[box][1],FALL[box][2],pow(_rng.randf(),2.2))
			_quad(Vector3.ZERO,size,box)
	for layer in CELL.size():
		for area: Rect2 in NEAR: _cells(layer,area)
	for x: float in NORTH: _quad(Vector3(x,2.70,-2.19),_rng.randf_range(3.6,5.6),DRIP)
	for z: float in WEST: _quad(Vector3(-4.19,2.70,z),_rng.randf_range(3.6,5.6),DRIP)
	for x: float in SOUTH: _quad(Vector3(x,2.62,10.47),_rng.randf_range(3.6,5.6),DRIP)
	for i in range(0,Tops.AT.size(),3): _quad(Vector3(Tops.AT[i],Tops.AT[i+1],Tops.AT[i+2]),0.,BURST)
	for i in 30: _quad(Vector3(_rng.randf_range(-2.1,1.18),.806,_rng.randf_range(-1.86,-1.76)),0.,BURST)
	var drops: ShaderMaterial = world._weather("night_rain")
	drops.set_shader_parameter("burst",preload("res://storm/rain_burst.png"))
	drops.render_priority = -3
	_place(world,"Downpour",drops)
	for lamp: Array in LIT:
		for layer in [-1.,0.,1.]: _sheet(lamp[0],Vector4(lamp[1],lamp[2],layer,lamp[3] if lamp.size()>3 else .0))
	var veil: ShaderMaterial = world._weather("rain_veil")
	veil.set_shader_parameter("veil",preload("res://storm/rain_veil.png"))
	veil.render_priority = -4
	_place(world,"Lit rain",veil)
	return drops

## Every cell of the strikes that has its middle in the area.
func _cells(layer: int, area: Rect2) -> void:
	var size: float = CELL[layer]
	var turn: Vector2 = TURN[layer]
	var span := int(24./size)
	for y in range(-span,span):
		for x in range(-span,span):
			var at := (Vector2(x,y)+Vector2(.5,.5))*size
			if area.has_point(Vector2(turn.x*at.x-turn.y*at.y,turn.y*at.x+turn.x*at.y)): _quad(Vector3(x,layer,y),0.,STRIKE)

func _quad(at: Vector3, size: float, kind: int) -> void:
	_sheet(at,Vector4(_rng.randf(),_rng.randf(),size,kind))

func _sheet(at: Vector3, numbers: Vector4) -> void:
	var first := _points.size()
	for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		_points.append(at)
		_corners.append(corner)
		for k in 4: _numbers.append(numbers[k])
	for k: int in [0,1,2,0,2,3]: _order.append(first+k)

func _place(world: Node3D, label: String, material: ShaderMaterial) -> void:
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = _points
	parts[Mesh.ARRAY_TEX_UV] = _corners
	parts[Mesh.ARRAY_CUSTOM0] = _numbers
	parts[Mesh.ARRAY_INDEX] = _order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,parts,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	# The shader puts them all over the lot.
	mesh.custom_aabb = AABB(Vector3(-20.,-1.,-46.),Vector3(42.,12.,68.))
	world._add(mesh,label,material)
	_points = PackedVector3Array()
	_corners = PackedVector2Array()
	_numbers = PackedFloat32Array()
	_order = PackedInt32Array()
