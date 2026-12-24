extends Node
## Draws fewer pixels of the world while they make the computer miss frames, and
## gives them back when there is room again. Pages, menus and captions are
## always drawn at the full size of the window.

## Seconds of play that make up one look at the frame rate.
const LOOK := 1.5
## Share of the wanted frames below which a look counts as late, and above
## which it counts as easy.
const LATE := .92
const EASY := .97
const STEP := .05
const FASTEST := 60.
## With fewer lines than this nobody can read the clock on the wall.
const LINES := 620.
const LEAST := .3
const MOST := .6
## Looks before a step up is tried, and before a hopeless case is tried again.
const WAIT := 20
const GIVE_UP := 120
## How soon after a step up a late look means that it was one too many.
const REGRET := 6

var scale := 1.
var automatic := false
var cap := 1.			# What the picture on show can use at all.
var _seconds := 0.
var _frames := 0
var _pause := 3.		# Shaders compile and pages load in the first seconds.
var _last := 1.
var _clock := 0
var _late := 0
var _easy := 0
var _wait := WAIT
var _ignore := 0
var _patience := GIVE_UP
var _since_step_up := REGRET+1
var _began := 0.		# Frame rate and scale at which a way down started.
var _from := 1.

func _ready() -> void:
	name = "Resolution"
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Tools bring a tree of their own, and their pictures must not depend on
	# how fast the machine is.
	set_process(DisplayServer.get_name()!="headless" and get_tree().get_script()==null)
	if is_processing(): RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)

## A share of the window's own resolution, or 0 to leave it to the computer.
func choose(fixed: float) -> void:
	if fixed>0.: scale = fixed
	elif not automatic: _start_over()
	automatic = fixed<=0.
	_show()

## The return of a county camera has so many lines and no more. 0 for the world itself.
func limit(lines: float) -> void:
	cap = clampf(lines/maxf(get_window().size.y,1.),LEAST,1.) if lines>0. else 1.
	_pause = maxf(_pause,1.)
	_show()

func _start_over() -> void:
	scale = 1.
	_late = 0
	_easy = 0
	_wait = WAIT
	_ignore = 0
	_patience = GIVE_UP
	_since_step_up = REGRET+1
	_began = 0.

func _show() -> void:
	get_viewport().scaling_3d_scale = minf(scale,cap)

func _process(_delta: float) -> void:
	if not automatic or cap<1.: return
	# The engine never reports a step longer than eight ticks of its physics.
	var now := Time.get_ticks_usec()
	var delta := (now-_clock)/1000000.
	_clock = now
	# A page that loads, a dragged window or one in the background says nothing
	# about the picture.
	# Neither does the black between two places, where the driver builds programs.
	var town = get_parent().get("town")
	if (delta>.25 and _last<.1) or (town and town.travelling) or get_tree().paused or get_viewport().disable_3d or not get_window().has_focus(): _pause = 1.
	_last = delta
	if _pause>0.:
		_pause -= delta
		_seconds = 0.
		_frames = 0
		return
	_seconds += delta
	_frames += 1
	if _seconds<LOOK: return
	var rate := _frames/_seconds
	_seconds = 0.
	_frames = 0
	var view := get_viewport()
	if look(rate,_wanted(),RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid()),least(get_window().size.y)):
		_pause = .5
		_show()

func _wanted() -> float:
	var most := FASTEST
	if Engine.max_fps>0: most = minf(most,Engine.max_fps)
	var screen := DisplayServer.screen_get_refresh_rate(get_window().current_screen)
	return minf(most,screen) if screen>1. else most

static func least(lines: int) -> float:
	return clampf(ceilf(LINES/maxf(lines,1.)/STEP-.001)*STEP,LEAST,MOST)

## What to do after a look at `rate` frames a second. `card` is what the graphics
## card spent on one of them in milliseconds, or 0 where it does not say.
func look(rate: float, wanted: float, card: float, lowest: float) -> bool:
	if scale<lowest-.001:
		scale = lowest
		return true
	_since_step_up += 1
	if rate<wanted*LATE:
		_easy = 0
		if _ignore>0:
			_ignore -= 1
			return false
		_late += 1
		if _late<2 and rate>wanted*.4: return false
		_late = 0
		return _down(rate,wanted,lowest)
	_late = 0
	_began = 0.
	_patience = GIVE_UP
	if _since_step_up==REGRET+1: _wait = WAIT
	if scale>=1. or rate<wanted*EASY: return false
	var next := minf(1.,scale+STEP)
	if card*pow(next/scale,2.)>800./wanted: return false
	_easy += 1
	if _easy<_wait: return false
	_easy = 0
	_since_step_up = 0
	scale = next
	return true

func _down(rate: float, wanted: float, lowest: float) -> bool:
	if _began<=0.:
		_began = rate
		_from = scale
	if scale>lowest+.001:
		if _since_step_up<=REGRET: _wait = mini(_wait*2,WAIT*16)
		_since_step_up = REGRET+1
		scale = maxf(lowest,floorf(scale*clampf(sqrt(rate/wanted),.75,.95)/STEP+.001)*STEP)
		return true
	if rate>_began*1.1: return false
	# As few as possible, and no faster for it. Something else is slow.
	_ignore = _patience
	_patience = mini(_patience*2,GIVE_UP*16)
	_began = 0.
	if is_equal_approx(scale,_from): return false
	scale = _from
	return true
