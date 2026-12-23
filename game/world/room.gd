extends RefCounted
const Night := preload("res://storm/night.gd")
## What every light in the dispatch room gives off. The way that light spreads
## was traced once through the furnished room, one layer per source, by
## tools/station/office_light.py. Shaders read the layers and these levels, so
## one number here moves a whole room of shadows and reflections with it.
##
## The levels are global shader parameters, declared in project.godot.

## Radiant intensity of the desk bulb. The live spot uses BULB/PI for energy.
const BULB := .9
const TUBES := 26.
## Night sky over the valley, then the same sky under a stroke of lightning.
const SKY := 1.1
const STROKE := 4.2
const EXIT := Vector2(32.,40.)		# On mains, and with the emergency heads.
const ALERT := Vector2(1.2,20.)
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

## With every lamp out the eye gets used to the dark. The windows begin to light
## the walls, and red stays behind blue, as it does for real eyes. The yard in
## the panes rises with them (night_eyes in storm/night.gdshaderinc), so a window
## stays brighter than what it lights. The terminal is the strongest lamp left.
const USED_TO := Vector3(2.05,1.15,8.)	# Times the sky, the exit light, the terminal.
const PATIENCE := 6.5

static var _power := Vector4(-1.,0.,0.,0.)
static var _glow := Vector4(-1.,0.,0.,0.)
static var _lamp := 0.
static var _tubes := 0.
static var _stroke := 0.
static var _wide := 0.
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

## Called every frame. A film that opens in the dark asks for all of it at once.
static func adapt(delta: float) -> void:
	var dark := _lamp<=0. and _tubes<=0.
	var next := move_toward(_wide,float(dark),delta/(PATIENCE if dark else .3))
	if next==_wide: return
	_wide = next
	_apply()

static func terminal(level: float) -> void:
	_terminal = level
	_apply()

static func monitor(level: float) -> void:
	_monitor = level
	_apply()

static func _apply() -> void:
	var used := smoothstep(0.,1.,_wide)
	var power := Vector4(BULB*_lamp,TUBES*_tubes,SKY*lerpf(1.,USED_TO.x,used)+STROKE*_stroke,
		(EXIT.x if _mains else EXIT.y)*lerpf(1.,USED_TO.y,used))
	var glow := Vector4(ALERT.x if _mains else ALERT.y,TERMINAL*_terminal*lerpf(1.,USED_TO.z,used),MONITOR*_monitor,STRIP if _tubes>0. else 0.)
	Night.eyes(used)
	# The haze in the air is lit by the lamps. With all of them out it would
	# hang in front of every shadow as a blue veil.
	var tree := Engine.get_main_loop() as SceneTree
	var air := tree.root.find_world_3d().environment if tree else null
	if air: air.fog_light_energy = 1.-used
	if power!=_power:
		_power = power
		RenderingServer.global_shader_parameter_set("room_power",power)
	if glow!=_glow:
		_glow = glow
		RenderingServer.global_shader_parameter_set("room_glow",glow)
