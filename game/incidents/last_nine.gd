extends RefCounted
## The call about the dispatcher herself. Somebody stands in the lot while
## the line rings, then at the door. In the short shift the bolt holds until
## the minute on the stamp, and what happens at the door happens behind her.

signal cue(id:String)

const Night := preload("res://sim/shift.gd")
const STAMP := Night.SELF+Night.LEAD
## The clock on the wall runs true again from here.
const TRUE_TIME := STAMP-20.
## The storm stops, and the voice through the door is over before the stamp.
const HUSH := STAMP-7.5
const WHISPER := STAMP-3.6
const LATEST := WHISPER+.3
const VOICE := "self_door_0"
## A knock nobody goes to starts the wait by itself.
const PATIENCE := 20.
## The night takes this long to pass at the desk, however much of it is left.
## The still seconds after each sound come on top.
const SITTING := 75.
const HURRY := 7.
## Portions of the wait. Handle, footstep, breath.
const SOUNDS := ["handle","step","breath","hush","whisper"]
const PORTIONS := [.27,.58,.87]
const BETWEEN := 12.
const TURNED := 1.
## Real seconds in which the clock keeps still after each of them.
const HELD_BREATH := 3.
## Nobody waits in the rain longer than this for a telephone.
const LOT := 90.

## The door with its glass, bolt and sill, and the hall that takes its light.
const DOOR := AABB(Vector3(-.62,0.,7.7),Vector3(1.24,2.3,.4))
const HALL := AABB(Vector3(-.89,0.,4.),Vector3(1.78,2.4,4.1))
const PANE := Vector3(0.,1.604,7.977)

## Moments of one visit, on the scale threshold.gd presses against the glass.
const FINGERTIPS := 2.
const ARRIVED := 2.8
const PALM := 5.
const LETS_GO := 10.4
const HANDPRINT := 17.
const DRY := 31.
const FIRST_VISIT := -2.

## Where the wet prints lie. The station owns them.
var trail := HALL
var memory := {}
var data := {}
var away := 0.
var quiet := 0.
var watched := 0.
var outside := -1.

## Nothing at the door may change while any part of it is on screen. Not the
## figure, not the handle, not the prints. This is the only test for it.
static func unseen(camera:Camera3D,place:AABB) -> bool:
	if not camera: return false
	for plane in camera.get_frustum():
		if plane.distance_to(place.get_center())>plane.normal.abs().dot(place.size*.5): return true
	return false

## Whether she is really looking at the glass, past the jambs of the hall.
static func faced(camera:Camera3D) -> bool:
	if not camera or not camera.is_position_in_frustum(PANE): return false
	var eye := camera.global_position
	if eye.z>=4.: return true
	var jamb := eye.lerp(PANE,(4.-eye.z)/(PANE.z-eye.z))
	return absf(jamb.x)<.89 and jamb.y<2.31

func setup(owner:Dictionary) -> void:
	memory = owner
	var saved:Variant = memory.get("last")
	data = {"next":0,"glass":FIRST_VISIT,"held":false,"flash":false}
	if saved is Dictionary:
		if saved.get("next") is int: data.next=clampi(saved.next,0,SOUNDS.size())
		var glass:Variant = saved.get("glass")
		if (glass is float or glass is int) and is_finite(glass) and glass<DRY:
			data.glass = float(glass) if glass>=0. or glass==-1. else FIRST_VISIT
		for key in ["held","flash"]: data[key] = is_same(saved.get(key),true)
	memory.last = data
	memory.lot = is_same(memory.get("lot"),true)
	away = 0.
	quiet = 0.
	watched = 0.
	outside = -1.

## A restored shift in the short edition. Saves from before the wait already
## had the prints in the hall, and a whisper cut short by the save must not
## run on into the first view of the ending.
func resume(shift,queue:Array) -> void:
	if data.next<2: memory.tracks = false
	if shift.time>LATEST:
		for row in queue.duplicate():
			if row.id==VOICE: queue.erase(row)

## When she kept the bolt on. INF while the knock has no answer.
static func answered(shift) -> float:
	var at:Variant = shift.state.seen.get("door_hold")
	return float(at) if (at is float or at is int) and is_finite(at) else INF

## The moment the wait began. The answer starts it, or twenty seconds of none.
static func began(shift) -> float:
	if not shift.state.seen.has("knocked"): return INF
	return minf(shift.state.knock_eta+PATIENCE,answered(shift))

func due(index:int,start:float) -> float:
	match index:
		3: return HUSH
		4: return WHISPER
	# Whoever answers in the last seconds only gets the silence.
	if index>=PORTIONS.size() or start>=TRUE_TIME: return INF
	return start+PORTIONS[index]*(TRUE_TIME-start)

## Seconds into the visit now on the glass, or below zero for nobody. Until
## the first sound this follows the clock of the shift and needs no memory.
func glass(shift) -> float:
	if not shift.state.seen.has("knocked") or shift.ending!="": return -1.
	if data.glass!=FIRST_VISIT: return data.glass
	var knock:float = shift.state.knock_eta
	var answer := answered(shift)
	# The answer reaches him through the glass. The palm comes off first.
	if answer>=knock+ARRIVED and answer<INF: return maxf(answer-knock,LETS_GO)+shift.time-answer
	return maxf(0.,shift.time-knock)

func somebody(shift) -> bool:
	var age := glass(shift)
	return age>.23 and age<HANDPRINT

## A reason for the night to hurry while she waits with her back to the door.
func haste(shift) -> Dictionary:
	var start := began(shift)
	if shift.time<start or shift.time>=TRUE_TIME or quiet<HELD_BREATH: return {}
	return {"rate":clampf((TRUE_TIME-start)/SITTING,1.,HURRY),"after":1.,"over":2.,"until":TRUE_TIME}

func frame(dt:float,shift,camera:Camera3D,free:bool) -> void:
	if not shift.state.seen.has("knocked") or shift.ending!="": return
	var hidden := unseen(camera,DOOR)
	var dark := hidden and unseen(camera,HALL)
	away = away+dt if hidden else 0.
	watched = watched+dt if faced(camera) else 0.
	quiet += dt
	_visit(dt,shift)
	var start := began(shift)
	# A sound that never found its moment makes way for the next one.
	while data.next<3 and shift.time>=_after(data.next,start): data.next += 1
	if data.next<3:
		var ready:bool = free and shift.time>=due(data.next,start) and away>=TURNED
		match data.next:
			0: ready = ready and _arrive(shift,dark,FINGERTIPS)
			1: ready = ready and quiet>=BETWEEN and dark and unseen(camera,trail)
			2: ready = ready and quiet>=BETWEEN
		if ready: _sound(shift)
	elif data.next<SOUNDS.size() and shift.time>=due(data.next,start): _sound(shift)
	if shift.time<HUSH: return
	# The last look is there for whoever takes it, and only if she takes it.
	if hidden and not (data.glass>=0. and data.glass<=PALM): _arrive(shift,dark,PALM)
	if dark and unseen(camera,trail): memory.tracks = true
	var now := glass(shift)
	if data.flash or now<ARRIVED or now>LETS_GO or watched<.45: return
	if shift.time>=HUSH+1. and shift.time<STAMP-.6:
		data.flash = true
		cue.emit("flash")

## Somebody comes to the glass. With the hall in front of her his shadow has
## to fall across it in its own time. Behind her back he is simply there.
func _arrive(shift,dark:bool,age:float) -> bool:
	var now := glass(shift)
	if not dark and now>=0. and now<HANDPRINT: return false
	data.glass = age if dark else 0.
	return true

func _after(index:int,start:float) -> float:
	var next := due(index+1,start)
	return next if next<INF else HUSH

func _sound(shift) -> void:
	var id:String = SOUNDS[data.next]
	data.next += 1
	quiet = 0.
	match id:
		"step":
			# He is not out there any more. The bolt has not moved.
			data.glass = HANDPRINT if data.glass>=FINGERTIPS and data.glass<LETS_GO else -1.
			memory.tracks = true
		# Half a sentence before the stamp would be worse than none.
		"whisper": if shift.time>LATEST: return
	cue.emit(id)

func _visit(dt:float,shift) -> void:
	if answered(shift)<INF and not data.held and not (data.glass>=0. and data.glass<ARRIVED):
		data.held = true
		# He had come back before she answered. Now he lets go as well.
		if data.glass>=0. and data.glass<=PALM: data.glass = LETS_GO
	if data.glass<0.: return
	var stays:bool = data.glass<=PALM
	data.glass += dt
	if stays: data.glass = minf(data.glass,PALM)
	elif data.glass>=DRY: data.glass = -1.

## Whether somebody stands out in the lot. From the first ring until the
## voice has said its line, once a night. By then there is a knock coming.
func waits_outside(dt:float,shift,open:bool) -> bool:
	if memory.lot: return false
	var state:Dictionary = shift.state
	var line:bool = state.records.has("self") and not state.seen.has("heard_self")
	line = line and (not state.read.has("self") or state.contact=="red")
	if outside<0.:
		if line and open: outside = 0.
		return outside>=0.
	outside += dt
	if line and open and outside<LOT: return true
	memory.lot = true
	outside = -1.
	return false
