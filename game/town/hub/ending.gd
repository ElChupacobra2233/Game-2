extends Node3D
## The last half hour: the pipe from the clock, the cord that hangs out of the
## wool, the gray morning and whoever stands in it.
const Room := preload("res://world/room.gd")
const HALL := "res://town/hub/hall.gdshader"
const HALL_LAYER := 64
## In the other two endings it is still night, and it rains.
const MORNING := ["dawn","kit"]
## Where the gap is: the edge of the door next door, as seen from the hall.
const GAP := Vector3(.930,1.50,5.270)
const FOG := preload("res://town/hub/fog.gdshader")
## How bright the sky of the room gets, in the measure of world/room.gd.
const SKY := 4.6
## The way of the conduit, tools/town/hub/things.py: the knocking runs along it
## from the clock to the cord.
const WAY := [Vector3(1.613,1.833,-1.68),Vector3(1.613,2.6,-1.68),Vector3(3.69,2.6,-1.68),Vector3(3.69,2.6,3.98),
	Vector3(.895,2.6,3.98),Vector3(.895,2.6,4.24),Vector3(.895,2.455,4.24),Vector3(.895,2.455,5.215),Vector3(.93,1.5,5.27)]
var hub
var _knocks := false
var _lit := 1.
var _low := false
var _panes: Array[ShaderMaterial] = []
var _fog: Array[MeshInstance3D] = []
var _day := 0.
var _stuffs := {}
var _pull := 0.
var _cord: Node3D
var _last := Vector4.ZERO
var _finale := ""

func build(owner_) -> void:
	hub = owner_
	name = "Ending"
	hub.put(self,"pipe_room")
	hall(hub.put(self,"pipe_hall"))
	_cord = hub.put(self,"cord",GAP,-PI/2.)
	hall(_cord)
	hub.touch(_cord,"cord",Vector3(0,-.12,.07),Vector3(.14,.40,.12))
	_windows()

## Gray panes right behind every window, and one on the pane of the south door.
func _windows() -> void:
	for body: Node in hub.station.find_children("*","CollisionObject3D",true,false):
		if body.get_meta("action","")!="window": continue
		for shape in body.find_children("*","CollisionShape3D",true,false):
			if shape.shape is BoxShape3D and shape.shape.size.y>.4: _pane(body,Vector2(shape.shape.size.x,shape.shape.size.y),shape.position+Vector3(0,0,-.075),1)
	_pane(hub.station.threshold.front,Vector2(.782,.782),Vector3(0,1.604,.052),HALL_LAYER)

func _pane(parent: Node3D, size: Vector2, at: Vector3, layer: int) -> void:
	var part := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = size
	part.name = "Fog"
	part.mesh = mesh
	part.layers = layer
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var made := ShaderMaterial.new()
	made.shader = FOG
	made.render_priority = 3
	made.set_shader_parameter("runs",preload("res://world/finishes/pane_runs.png"))
	made.set_shader_parameter("size",size)
	made.set_shader_parameter("near",1. if layer==HALL_LAYER else 0.)
	part.material_override = made
	part.visible = false
	add_child(part)
	part.global_transform = parent.global_transform*Transform3D(Basis.IDENTITY,at)
	_panes.append(made)
	_fog.append(part)

## Puts a thing into the light of the hall.
func hall(thing: Node3D) -> void:
	for part: MeshInstance3D in thing.find_children("*","MeshInstance3D",true,false):
		part.layers = HALL_LAYER
		part.material_override = stuff(part.name=="print")

func stuff(printed := false, breath := 0.) -> ShaderMaterial:
	var key := "%s %s"%[printed,breath]
	if not _stuffs.has(key):
		var made := ShaderMaterial.new()
		made.shader = load(HALL)
		made.set_shader_parameter("ink",hub.PAPERS)
		made.set_shader_parameter("printed",float(printed))
		made.set_shader_parameter("breath",breath)
		hub.station._hall.adopt(made)
		hub.station._hall.lay(made,hub.station._hall.STEEL)
		_stuffs[key] = made
	return _stuffs[key]

func sync(state: Dictionary) -> void:
	_finale = str(state.get("finale",""))
	# The next night, or an older save, does not begin in the gray of the last one.
	if _finale not in MORNING: _day = 0.
	_cord.visible = hub.waiting.closed
	hub.offer("cord",_finale=="still")

func use(id: String) -> bool:
	if id=="cord": _pull = 1.
	return false

func frame(dt: float) -> void:
	# The host gets its sounds only after the hub has been built.
	if not _knocks and hub.host and hub.host.town and hub.host.town.sound:
		_knocks = true
		hub.host.town.sound.pipe.along(PackedVector3Array(WAY))
	_pull = move_toward(_pull,0.,dt*1.8)
	_map(dt)
	_cord.position.y = GAP.y-.055*sin(minf(1.,_pull*1.4)*PI)
	var day := 1. if _finale in MORNING else 0.
	_day = move_toward(_day,day,dt/9.) if dt>0. else day
	for i in _fog.size():
		# The last one hangs on the south door, and goes with the shut leaf.
		_fog[i].visible = _day>.002 and not (i==_fog.size()-1 and hub.south and hub.south.open)
		if _day>.002: _panes[i].set_shader_parameter("day",smoothstep(0.,1.,_day)*.97)
	# The lamp on the desk looks pale because the windows do not. Room only tells
	# the shaders when something has changed, so this comes after it every time.
	if _day>.002: _sky(smoothstep(0.,1.,_day))
	elif _last!=Vector4.ZERO:
		RenderingServer.global_shader_parameter_set("room_power",Room._power)
		_last = Vector4.ZERO

func _sky(day: float) -> void:
	var power: Vector4 = Room._power
	_last = power
	RenderingServer.global_shader_parameter_set("room_power",Vector4(power.x*(1.-.35*day),power.y,maxf(power.z,SKY*day),power.w))

## The map is wanted only after the red call. Until then its lamp is turned low.
func _map(dt: float) -> void:
	var flags: Dictionary = hub._state.get("flags",{})
	var full := 1. if hub._state.is_empty() or flags.has("bus_heard") or not hub._state.get("guests",[]).is_empty() else .30
	_lit = move_toward(_lit,full,dt/2.5) if dt>0. else full
	var glow: Vector4 = Room._glow
	if _lit<.999: RenderingServer.global_shader_parameter_set("room_glow",Vector4(glow.x,glow.y,glow.z,glow.w*_lit))
	elif _low: RenderingServer.global_shader_parameter_set("room_glow",glow)
	_low = _lit<.999
