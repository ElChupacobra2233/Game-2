extends Node3D
## The last half hour: the pipe from the clock, the cord that hangs out of the
## wool, the gray morning and whoever stands in it.
const Room := preload("res://world/room.gd")
const HALL := "res://town/hub/hall.gdshader"
const HALL_LAYER := 64
const MORNING := ["dawn","kit","out"]
## Where the gap is: the edge of the door next door, as seen from the hall.
const GAP := Vector3(1.004,1.46,5.215)
## Every window with its middle, its size and the way it looks, a hand's breadth
## behind the glass.
var hub
var _panes: Array[ShaderMaterial] = []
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
	_cord.visible = _finale in hub.Waiting.GAP
	hub.offer("cord",_finale=="still")

func use(id: String) -> bool:
	if id=="cord": _pull = 1.
	return false

func frame(dt: float) -> void:
	_pull = move_toward(_pull,0.,dt*1.8)
	_cord.position.y = GAP.y-.055*sin(minf(1.,_pull*1.4)*PI)
	var day := 1. if _finale in MORNING else 0.
	_day = move_toward(_day,day,dt/9.) if dt>0. else day
