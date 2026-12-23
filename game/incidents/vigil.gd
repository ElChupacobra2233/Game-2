extends RefCounted
## Sitting still at the desk with everybody covered. The clock on the wall
## starts to run, and it is back at the speed of the room before the next
## thing happens. Three times it slows down and nothing was due.

const Night := preload("res://sim/shift.gd")
## Real seconds without a touch, and until the clock is at full speed.
const SETTLED := 6.
const GATHER := 3.
const RATE := 15.
## The last seconds of the shift before any moment pass at the usual speed.
## Up to there the clock covers what is left in two seconds, over and over.
const CLEAR := 8.
const EASE := 2.
## It does not set off for less than this, nor in the first real seconds after
## a moment without a word. Whatever that was has the room to itself.
const WORTH := 20.
const LINGER := 4.

## Chapters with a moment that was never there. The short shift is the first.
const STOPS := [1,3,5]
## Nobody on the short shift sees the clock slow down for nothing before this.
const FROM := 2200.
## It leaves the clock room to run before it, and after it.
const BEFORE := 75.
const AFTER := 60.
const LATEST := Night.RELAY+Night.LEAD-AFTER

## Pixels a resting mouse may creep in one event, squared, and radians the
## view may have drifted within the last seconds.
const CREEP := 4.
const DRIFT := .012

var on := true
var memory := {}
var phantom := INF
var idle := 0.
## The same without a clock that runs, for whoever only listens.
var rest := 0.
## The clock has run since she last moved. From then on she hears it tick.
var ran := false
var _stirred := false
var _aim := Vector2.INF
var _coming := INF
var _lingers := 0.
var _rng := RandomNumberGenerator.new()

func setup(owner:Dictionary) -> void:
	memory = owner
	var saved:Variant = memory.get("vigil")
	var spent := []
	if saved is Array:
		for chapter in STOPS:
			if chapter in saved: spent.append(chapter)
	memory.vigil = spent
	phantom = INF
	idle = 0.
	rest = 0.
	ran = false
	_stirred = false
	_aim = Vector2.INF
	_coming = INF
	_lingers = 0.

## Anything pressed, let go or pushed. A hand resting on the mouse or on a
## stick that never quite centres is still a hand at rest.
func touch(event:InputEvent,dead_zone:float) -> void:
	if event is InputEventMouseMotion:
		var sweep:Vector2 = event.screen_relative if event.screen_relative!=Vector2.ZERO else event.relative
		if sweep.length_squared()<=CREEP: return
	elif event is InputEventJoypadMotion and absf(event.axis_value)<=dead_zone: return
	_stirred = true

## Whether she let this frame go by. A slow look round arrives in steps too
## small to count, so the view itself has to stay where it was. A stick held
## over sends nothing more either, not even with her chin on her chest.
func still(dt:float,player) -> bool:
	var view := Vector2(player.rotation.y,player.pitch)
	var pushed:bool = player._stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)!=Vector2.ZERO
	var moved:bool = _stirred or pushed or player.zoom or player.crouch or player.turning or not view.distance_to(_aim)<=DRIFT
	_stirred = false
	_aim = view if moved else _aim.lerp(view,1.-exp(-.5*dt))
	idle = 0. if moved or not on else idle+dt
	rest = 0. if moved else rest+dt
	if moved:
		ran = false
		_lingers = 0.
	return on and not moved

## A reason for the night to hurry until the next thing, real or not. Once
## the clock is down the reason holds, at the usual rate, and lets it pass.
func haste(shift,next:float,usual:float,run:float) -> Dictionary:
	if run>1.: ran = true
	if phantom==INF and run>.9*(RATE-usual): _plan(shift,next)
	if shift.time>=_coming: _lingers = idle+LINGER
	_coming = minf(next,phantom)
	var clear := _coming-CLEAR
	var rate := clampf((clear-shift.time)/EASE,usual,RATE)
	if run<=0. and (clear-shift.time<WORTH or idle<_lingers): rate = usual
	return {"rate":rate,"after":SETTLED,"over":GATHER,"until":clear if rate>usual else INF}

func _chapter(shift) -> int:
	var chapter:int = shift.state.get("chapter",1)
	return 0 if chapter==1 and shift.state.get("campaign",false) else chapter

func _plan(shift,next:float) -> void:
	var chapter := _chapter(shift)
	if chapter not in STOPS or chapter in memory.vigil: return
	var from:float = shift.time+BEFORE
	if chapter==1: from = maxf(from,FROM+CLEAR+EASE*RATE)
	if from<=next-AFTER: phantom = _rng.randf_range(from,next-AFTER)

## True on the frame in which the clock arrives at a moment that never was.
func frame(shift,resting:bool) -> bool:
	if phantom==INF: return false
	var left:float = phantom-shift.time
	if left>CLEAR+EASE:
		# Nothing has shown yet. Whoever moves now is told another time.
		if not resting: phantom = INF
		return false
	var chapter := _chapter(shift)
	if chapter not in memory.vigil: memory.vigil.append(chapter)
	if left>0.: return false
	phantom = INF
	# The desk held at the CRT goes past it without a sound.
	return left>-1.

## The payroll clock saves its second stamp for that moment, as long as she
## sits still and the moment can come. For somebody on her feet it never does.
func keeps_stamp(shift,player) -> bool:
	if not player.seated or idle<=EASE or shift.state.get("campaign",false): return false
	return phantom<INF or (1 not in memory.vigil and shift.time<LATEST-BEFORE)
