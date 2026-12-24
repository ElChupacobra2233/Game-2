extends RefCounted
## The inside of the medics' shed, its door and the full bottle wherever it
## stands. tools/town/yard/shed.py builds and lights it.
##
##	Shed			walls, roof, floor, rack, shelves and all that stands still
##	ShedBack		inner side of the door. The leaf itself, ShedDoor, is the storm's
##	Bottle1..3		oxygen. Number 2 is the full one
##	Strap, Hanging	round the full one, and what is left of that when it has gone
##	Drop			water through the seam in the roof

const FLOOR := -.25
const LOW := Vector3(-4.97,FLOOR-.05,11.22)
const HIGH := Vector3(-2.60,2.6,14.62)
const SEAM := Vector3(-3.02,2.49,12.51)		# As in shed.py: over the puddle.
const FULL := 2
const WIDE := 100.		# Degrees, outward.
const PICTURES := {"sheet":"sheet","relief":"relief","grain":"grain","light_":"light"}

var parts := {}
var finish := ShaderMaterial.new()
var _back: ShaderMaterial		# The same for the inner side of the door.
var _loose: ShaderMaterial		# And for a bottle set down on another spot.
var _rain := ShaderMaterial.new()
var _place: Node3D
var _twins := {}				# What the water on the floor mirrors.
var _spare: MeshInstance3D		# The full bottle out of its rack.
var _mirrored: MeshInstance3D
var _storm: Node
var _leaves: Array[MeshInstance3D] = []
var _taken := false
var _age := 0.
var _hit := [9.,9.,9.]			# Seconds since each bottle was knocked on.
var _fall := 0.
var _next := 1.1
var _landed := 9.

func build(place: Node3D) -> void:
	_place = place
	finish.shader = load("res://town/yard/shed.gdshader")
	for name_: String in PICTURES: finish.set_shader_parameter(name_,load("res://town/yard/shed_%s.webp" % PICTURES[name_]))
	_back = finish.duplicate()
	_loose = finish.duplicate()
	_loose.set_shader_parameter("loose",1.)
	_rain.shader = load("res://town/yard/shed_out.gdshader")
	for name_: String in ["sheet","relief"]: _rain.set_shader_parameter(name_,finish.get_shader_parameter(name_))
	_rain.set_shader_parameter("weather",load("res://storm/weather.png"))
	var model: Node3D = load("res://town/yard/shed.glb").instantiate()
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var node := _stand(part.mesh,String(part.name),_back if part.name==&"ShedBack" else finish)
		node.position = part.position
		parts[String(part.name)] = node
	model.free()
	parts.Drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for name_: String in ["Shed","Bottle1","Bottle2","Bottle3"]:
		_twins[name_] = _stand(parts[name_].mesh,name_+"Reflection",finish,true)
	_spare = _stand(parts.Bottle2.mesh,"FullBottle",_rain)
	_mirrored = _stand(parts.Bottle2.mesh,"FullBottleReflection",_rain,true)
	_spare.visible = false
	_mirrored.visible = false
	show(false)
	# Rack, shelves, and what leans on the east wall.
	for each: Array in [[Vector3(-4.54,FLOOR,14.20),Vector3(-3.02,FLOOR+.60,14.52)],[Vector3(-4.86,FLOOR,12.41),Vector3(-4.55,1.5,13.73)],
			[Vector3(-2.88,FLOOR,12.80),Vector3(-2.70,1.6,14.02)],[Vector3(-3.04,FLOOR,11.52),Vector3(-2.77,FLOOR+.5,11.80)]]:
		place._hit(place,(each[0]+each[1])*.5,each[1]-each[0])

func _stand(mesh: Mesh, name_: String, material: Material, twin := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name_
	node.mesh = mesh
	node.material_override = material
	node.layers = _place.LAYER
	if twin: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place.add_child(node)
	return node

## The full bottle is in the rack, or somebody has taken it.
func show(taken: bool) -> void:
	_taken = taken
	parts.Bottle2.visible = not taken
	parts.Strap.visible = not taken
	parts.Hanging.visible = taken
	for each: ShaderMaterial in [finish,_back]: each.set_shader_parameter("taken",1. if taken else 0.)

## One full bottle with its foot at a point, in the shed or out in the water.
func put(on: bool, at: Vector3) -> void:
	_spare.visible = on
	_mirrored.visible = on
	if not on: return
	var within := AABB(LOW,HIGH-LOW).has_point(at+Vector3.UP*.3)
	for each: MeshInstance3D in [_spare,_mirrored]: each.material_override = _loose if within else _rain
	_spare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if within else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Never twice the same way round, and always the same way in the same spot.
	_spare.transform = Transform3D(Basis(Vector3.UP,fposmod(at.x*7.3+at.z*4.1,TAU)),at)
	_reflect()

func knock(which: int) -> void: _hit[clampi(which,1,3)-1] = 0.

## Open is 0 to 1, how far the door stands open.
func frame(dt: float, open: float) -> void:
	_age += dt
	if not is_instance_valid(_storm): _find()
	_door(open)
	var seen := open>.001 or AABB(LOW,HIGH-LOW).has_point(_place.eye())
	for name_: String in parts:
		if name_ in ["Shed","ShedBack","Bottle1","Bottle3"]: parts[name_].visible = seen
	parts.Bottle2.visible = seen and not _taken
	for i in 3: _quiver(i,dt)
	_drip(dt,seen)
	# The cells are nearly flat. It sinks for a moment, and comes back.
	var sag := .93+.05*sin(_age*.61)*sin(_age*.23)-.10*pow(maxf(0.,sin(_age*.37+1.)),40.)
	for each: ShaderMaterial in [finish,_back,_loose]: each.set_shader_parameter("lantern",sag)
	_reflect()

func _find() -> void:
	_storm = _place.get_tree().get_first_node_in_group("storm") if _place.is_inside_tree() else null
	_leaves.clear()
	if not _storm: return
	for name_: String in ["ShedDoor","ShedDoorReflection"]:
		var leaf: Node = _storm.find_child(name_,true,false)
		if leaf: _leaves.append(leaf)

func _door(open: float) -> void:
	var wind := deg_to_rad(1.1)*smoothstep(.6,1.,open)*(.6*sin(_age*1.13)+.4*sin(_age*2.71+1.))
	var turn := Basis(Vector3.UP,-deg_to_rad(WIDE)*smoothstep(0.,1.,open)-wind)
	parts.ShedBack.basis = turn
	_back.set_shader_parameter("outside",smoothstep(.15,.75,open))
	for i in _leaves.size():
		if is_instance_valid(_leaves[i]): _leaves[i].basis = turn if i==0 else Basis.from_scale(Vector3(1.,-1.,1.))*turn

## An empty bottle rocks on its foot and rings. The full one hardly takes notice.
func _quiver(i: int, dt: float) -> void:
	var t: float = _hit[i]
	if t>1.5: return
	_hit[i] = t+dt
	var full := i+1==FULL
	var much := .0016 if full else .0125
	var rock := much*exp(-t*(16. if full else 4.6))*sin(t*(46. if full else 61.))
	parts["Bottle%d" % (i+1)].basis = Basis(Vector3.RIGHT,-rock)*Basis(Vector3.BACK,rock*.45*sin(t*23.)) if t+dt<1.5 else Basis.IDENTITY

func _drip(dt: float, seen: bool) -> void:
	_fall += dt
	_landed += dt
	var way := 4.905*pow(maxf(0.,_fall-_next),2.)
	# It gathers under the lap first.
	var grown := clampf(_fall/_next,.05,1.)
	parts.Drop.visible = seen
	parts.Drop.scale = Vector3.ONE*(grown if way<=0. else 1.)
	parts.Drop.position = SEAM-Vector3.UP*(way+.004*grown)
	if parts.Drop.position.y<FLOOR:
		_fall = 0.
		_landed = 0.
		_next = randf_range(.7,2.3)
	finish.set_shader_parameter("ripple",Vector4(SEAM.x,SEAM.z,_landed,1. if _landed<1.2 else 0.))

## Water that has come in over the sill shows the room once more.
func _reflect() -> void:
	var level: float = _storm.flood_level() if is_instance_valid(_storm) else -1.
	var deep := level>FLOOR+.002
	for name_: String in _twins: _flip(_twins[name_],parts[name_],level,deep)
	_flip(_mirrored,_spare,level,true)

func _flip(twin: MeshInstance3D, of: MeshInstance3D, level: float, on: bool) -> void:
	twin.visible = on and of.visible
	if twin.visible: twin.transform = Transform3D(Basis.from_scale(Vector3(1.,-1.,1.))*of.basis,Vector3(of.position.x,2.*level-of.position.y,of.position.z))
