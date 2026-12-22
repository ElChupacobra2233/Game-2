extends RefCounted
## What every light in the dispatch room gives off. The way that light spreads
## was traced once through the furnished room, one layer per source, by
## tools/station/office_light.py. Shaders read the layers and these levels, so
## one number here moves a whole room of shadows and reflections with it.
##
## The levels are global shader parameters, declared in project.godot.

## Radiant intensity of the desk bulb. The live spot uses BULB/PI for energy.
const BULB := .9
const TUBES := 18.
## Night sky over the valley, then the same sky under a stroke of lightning.
const SKY := .3
const STROKE := 2.6
const EXIT := Vector2(26.,58.)		# On mains, and with the emergency heads.
const ALERT := Vector2(1.2,34.)
const TERMINAL := .55
const MONITOR := 3.
const STRIP := 46.
## light_specular of every lamp that casts live shadows. The renderer adds
## those after encoding, and the shaders need to know.
const SHADOWED := .546875
## Layers whose light is traced: the room, the relief and the operator's lap,
## the video cart, the figure on CAM 03 and the chair. A lamp in the group
## LIVE may still light them, because it moves or throws a moving shadow.
const TRACED := 1|4|8|16|32
const LIVE := &"live"
## The line room of an extended shift. Only the torch reaches in there.
const WING := 512

static var _power := Vector4(-1.,0.,0.,0.)
static var _glow := Vector4(-1.,0.,0.,0.)
static var _lamp := 0.
static var _tubes := 0.
static var _stroke := 0.
static var _mains := true
static var _terminal := 1.
static var _monitor := 1.

## What is lit right now, for anything that has to know: lamp, tubes, mains.
static func state() -> Vector3:
	return Vector3(_lamp,_tubes,float(_mains))

static func lamp(level: float) -> void:
	_lamp = level
	_apply()

static func tubes(level: float, mains: bool) -> void:
	_tubes = level
	_mains = mains
	_apply()

static func lightning(level: float) -> void:
	if is_equal_approx(level,_stroke): return
	_stroke = level
	_apply()

static func terminal(level: float) -> void:
	_terminal = level
	_apply()

static func monitor(level: float) -> void:
	_monitor = level
	_apply()

static func _apply() -> void:
	var power := Vector4(BULB*_lamp,TUBES*_tubes,SKY+STROKE*_stroke,EXIT.x if _mains else EXIT.y)
	var glow := Vector4(ALERT.x if _mains else ALERT.y,TERMINAL*_terminal,MONITOR*_monitor,STRIP if _tubes>0. else 0.)
	if power!=_power:
		_power = power
		RenderingServer.global_shader_parameter_set("room_power",power)
	if glow!=_glow:
		_glow = glow
		RenderingServer.global_shader_parameter_set("room_glow",glow)
