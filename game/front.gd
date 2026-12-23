extends RefCounted
## Where the title is seen from.
##
## A new operator gets the desk. So does anybody with a call to come, because
## the red set has to stand where it rings. Whoever has sat here before comes
## back to the doorway behind the chair instead, with the line open and the
## bolted door at the far end. Leave the title alone and the menu goes away,
## for new operators too. Nothing on this screen waits for the player to see it.

const EYE := Vector3(.022,1.07,3.62)
const AIM := Vector3(.022,.671,7.62)
const LENS := 38.5
const WIDE := 1280./720.
# With the menu beside it the door stands to the right. The plate is shifted
# for that and not the eye turned, so it is still seen square on.
const ASIDE := .172
# Once nobody touches anything the lens closes on whoever it is, too slowly to
# be seen at it.
const CLOSE := 36.
const CLOSING := 48.
const IDLE := 26.		# Seconds without any input before the menu goes.
const LEAVING := 2.8
const RETURNING := .35
# Seconds in the doorway. Somebody comes to the glass, stays, and lets go.
const COMES := 17.
const PALM := 5.		# On the clock of threshold.gd: the hand is on the pane.
const LIT := 6.2		# One stroke of lightning behind whoever it is.
const LETS_GO := 10.4
const STAYS := 21.
const FADED := 31.
# The mains drop out once. When the lantern is back the floor is not the same.
const DROPS := 9.
const DROP := .42
const STAMP := 3022.	# Every clock in the hall has reached 00:37.

var main: Node
var hall := false		# Seen from the doorway and not from the desk.
var known := false		# Somebody has worked a shift on this computer.
var met := false		# And has had the knock at the door.
var gone := 0.			# 1 once the menu has left the picture alone.
var nearer := 0.		# 1 once the lens has closed.
var tracks := false
var dark := false
var glass := -1.		# The clock of threshold.gd, below zero for nobody.
var _borrowed := false
var _idle := 0.
var _clock := 0.
var _stage := 0
var _since := 0.

func open(owner: Node) -> void:
	main = owner
	var saved: Array = [main._progress(false),main._progress(true) if main._campaign_ready() else {}]
	known = main.after.book.get("left",0)>0 or main.profile.has_file(true) or saved.any(func(data): return not data.is_empty()) \
			or not main._progress("town").is_empty()
	met = not main.profile.reports.is_empty() or main.profile.earned.has("RELIEF") \
			or saved.any(func(data): return not data.is_empty() and data.shift.state.seen.has("knocked")) or main.host.recall("ended")!=null
	gone = 0.
	nearer = 0.
	_idle = 0.
	_restart()
	choose()

func _restart() -> void:
	_stage = 0
	_since = 0.
	glass = -1.
	tracks = false
	dark = false

## The menu opens, or comes back from a call or a message.
func choose() -> void:
	if not main: return
	_look(known and not (main.prefs.after_hours and main.after.expected()))
	_borrowed = false

func _look(to_hall: bool) -> void:
	if hall==to_hall: return
	hall = to_hall
	main.curtain = 1.
	_restart()
	main.desk.held.staged = hall
	if hall: main.desk.held.shown = 1.
	else: _plain_lens()
	# The ears go where the eyes are.
	main.player.position = Vector3(EYE.x,.005,EYE.z) if hall else main.player.START
	main.player.rotation.y = PI if hall else 0.
	if hall: return
	# Nothing else syncs the room while it is seen from the desk.
	main.player.title_camera(0.)
	main._sync()

## The shift takes the room back.
func close() -> void:
	hall = false
	_borrowed = false
	gone = 0.
	nearer = 0.
	main.menu.modulate.a = 1.
	main.desk.held.staged = false
	main.desk.held.shown = 0.
	_plain_lens()

func _plain_lens() -> void:
	main.player.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	main.player.camera.frustum_offset = Vector2.ZERO
	main.desk.held.aside = 0.

## Any input brings the menu back before it does anything else.
func woken(event: InputEvent) -> bool:
	if event is InputEventMouseMotion and event.relative.length_squared()<4.: return false
	if event is InputEventJoypadMotion and absf(event.axis_value)<.32: return false
	var away := gone>.35
	_idle = 0.
	if away and _borrowed: _look(false)
	_borrowed = false
	return away

func advance(dt: float) -> void:
	_clock += dt
	if main.curtain>0.: main.curtain = maxf(0.,main.curtain-dt*1.4)
	var calling: bool = main.after_ring>0. or main.after_line>0.
	_idle = _idle+dt if main.menu.active=="title" and not calling else 0.
	var away := _idle>IDLE
	gone = move_toward(gone,1. if away else 0.,dt/(LEAVING if away else RETURNING))
	main.menu.modulate.a = 1.-smoothstep(0.,1.,gone)
	if not hall and (main.after_line>0. or (away and gone>=1.)):
		_look(true)
		_borrowed = true
	if not hall:
		main.player.title_camera(dt)
		return
	if main.after_line>0.: _answered(dt)
	elif met: _visit(dt)
	nearer = move_toward(nearer,1. if gone>=1. or main.after_line>0. else 0.,dt/(CLOSING if gone>=1. or main.after_line>0. else RETURNING*4.))
	_camera()
	main._sync(dt)

## The hall with somebody behind the glass, then without, then the floor.
func _visit(dt: float) -> void:
	_since += dt
	if glass>=0.:
		glass += dt
		if _stage==1: glass = minf(glass,PALM)
		if glass>FADED: glass = -1.
	match _stage:
		0: if _since>COMES: _next(0.)
		1:
			_light(_since,LIT,dt)
			if _since>STAYS: _next(LETS_GO)
		2: if _since>DROPS: _next(glass)
		3:
			dark = _since<DROP
			tracks = true

func _next(at: float) -> void:
	_stage += 1
	_since = 0.
	glass = at

## The line is open. Pick up, and this is what stands behind the chair. The
## other end breathes with four seconds to go, and by then the hand is up.
func _answered(dt: float) -> void:
	var held: float = main.after.OPEN_LINE-main.after_line
	glass = clampf(held-2.,-1.,PALM) if met else -1.
	_light(held,main.after.OPEN_LINE-3.4,dt)

func _light(now: float, at: float, dt: float) -> void:
	if now>=at and now-dt<at: main.storm.strike()

func _camera() -> void:
	var lens: Camera3D = main.player.camera
	var drift: float = sin(_clock*.13)*main.prefs.sway
	var plain: float = smoothstep(0.,1.,gone) if main.menu.active=="title" else 1.
	lens.global_position = EYE+Vector3(.006*drift,.004*sin(_clock*.21)*main.prefs.sway,0.)
	lens.look_at(AIM)
	var aspect: float = main.get_viewport().get_visible_rect().size.aspect()
	var half: float = tan(deg_to_rad(lerpf(LENS,CLOSE,smoothstep(0.,1.,nearer))*.5))*maxf(1.,WIDE/maxf(1.,aspect))
	lens.fov = rad_to_deg(2.*atan(half))
	lens.projection = Camera3D.PROJECTION_FRUSTUM
	lens.size = 2.*half*lens.near
	lens.frustum_offset = Vector2(-ASIDE*(1.-plain)*lens.near,0.)
	main.desk.held.aside = 1.-plain

func stage(state: Dictionary) -> void:
	if not hall: return
	state.time = STAMP
	state.threshold_age = glass
	state.title_tracks = tracks
	state.power = not dark
	state.rain = .91
	state.flood = .79
	state.listener_position = EYE
