extends RefCounted
## What every light in the line room gives off. Where that light goes was traced
## once through the furnished room, one layer per source, by
## tools/station/wing_light.py, which reads the numbers below as well.
##
## Nothing in here is loaded before the first extended shift. station.gd loads
## world/line_room.gd then, and that brings this script and its maps along.

const LAYER := 512
## Radiance of the tubes, then of the lamps over the board and of the emergency
## lens on mains and on the battery alone.
const TUBES := 30.
const STRIP := Vector2(240.,203.)
const LENS := Vector2(.35,3.2)
## A white screen in the doorway, lit from the hall: by the glass in the front
## door under a quiet sky, the lantern, the lamp on the desk and the tubes over
## it. Read from the maps of the hall, in the order of its own list of sources.
const HALL := Vector4(.0315,.0018,.0365,.0157)
const MAPS := {
	"wing_field":"res://world/finishes/wing_field.png","wing_hue":"res://world/finishes/wing_hue.png",
	"wing_faces":"res://world/finishes/wing_faces.png","wing_tones":"res://world/finishes/wing_tones.png",
	"wing_shares":"res://world/finishes/wing_shares.png","wing_view":"res://world/finishes/wing_view.png"
}
const LIGHT := "#include \"res://world/wing_light.gdshaderinc\"\n"
## What a white card in the doorway receives from each lamp, per unit of its
## radiance. Written by the bake, see tools/station/wing_lamps.json.
const LEAVES := preload("res://world/wing_leaves.gd")

static var _shaders := {}
static var _power := Vector4(-1.,0.,0.,0.)
static var _tubes := 0.
static var _mains := true
static var _hall := Vector4(1.,1.,1.,0.)

## Hand the maps to the renderer. The room keeps them for as long as it stands.
static func open() -> Dictionary:
	var held := {}
	for key in MAPS:
		held[key] = load(MAPS[key])
		RenderingServer.global_shader_parameter_set(key,held[key])
	_power.x = -1.
	drive(_tubes,_mains)
	return held

static func close() -> void:
	for key in MAPS: RenderingServer.global_shader_parameter_set(key,null)

## A finish that was written for the dispatch room, compiled for the light of
## this one. The include that comes first decides whose light it is.
static func shader(path: String) -> Shader:
	if not _shaders.has(path):
		var made := Shader.new()
		var code: String = load(path).code
		made.code = code.insert(code.find("#include"),LIGHT)
		made.resource_name = path.get_file()
		_shaders[path] = made
	return _shaders[path]

## What burns next door, as hall.gd lists it: glass, lantern, desk lamp, tubes.
static func beside(sources: Vector4) -> void:
	_hall = sources
	drive(_tubes,_mains)

static func drive(tubes: float, mains: bool) -> void:
	_tubes = tubes
	_mains = mains
	var power := Vector4(TUBES*tubes,STRIP.x if mains else STRIP.y,LENS.x if mains else LENS.y,HALL.dot(_hall))
	if power==_power: return
	_power = power
	RenderingServer.global_shader_parameter_set("wing_power",power)

## What is lit right now: tubes, strip, lens and the hall, in the order of the maps.
static func state() -> Vector4:
	return _power

## How bright a white screen in the doorway is, seen from the hall.
static func spill() -> float:
	return _power.x*LEAVES.TUBES+_power.y*LEAVES.STRIP+_power.z*LEAVES.LENS
