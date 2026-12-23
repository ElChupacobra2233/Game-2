extends RefCounted
## The state of the night that every material outside reads. Two globals hold
## it, so a flash or a power cut reaches the whole yard in the same frame. A
## third is the eye behind the glass.

static var state := Vector4(-1.,-1.,-1.,-1.)
static var bolt := Vector4(INF,0.,0.,0.)
static var used := -1.

## Lightning 0 to 1, mains 0 to 1, rain 0 to 1, height of the flood.
static func feed(flash: float, mains: float, rain: float, water: float) -> void:
	var now := Vector4(flash,mains,rain,water)
	if now.is_equal_approx(state): return
	state = now
	RenderingServer.global_shader_parameter_set("storm_state",now)

## Where the stroke stands, and how much of it is a fork in open sky.
static func strike(bearing: Vector3, fork: float) -> void:
	var now := Vector4(bearing.x,0.,bearing.z,fork)
	if now.is_equal_approx(bolt): return
	bolt = now
	RenderingServer.global_shader_parameter_set("storm_bolt",now)

## How far whoever looks out of the dispatch room has got used to the dark, 0 to 1.
static func eyes(level: float) -> void:
	if is_equal_approx(level,used): return
	used = level
	RenderingServer.global_shader_parameter_set("storm_eyes",level)
