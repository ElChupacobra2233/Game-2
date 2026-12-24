extends "res://town/place.gd"
## The real ground round the station, at the world's own origin: the south steps,
## the west wall, phone booth 0188, the lot with the truck, and the medics' shed.
## The storm (storm/storm.gd) stays what is seen here. This adds the ground, the
## outside of the station, the inside of the shed, and what can be done.
##
## The story runs the introduction and the end by itself. What it puts into
## night.state is shown here, and what she does is told to it:
##	box		"ringing", "lifted" or "" (on its hook)		box_lift, window_seen
##	truck_key	she has the key					truck_key
##	pipe_fixed	the downspout is in its clip			pipe
##	barred		the south door is bolted from inside		south_door
##	finale		"outside" somebody sits at her desk, "out" with the receiver up
## The shed counts between the flags motel_called and motel_done. bottle_full is
## set here once she carries the right one.

const Ground := preload("res://town/yard/ground.gd")
const Shell := preload("res://town/yard/shell.gd")
const HOOK := Vector3(-.129,.913,.219)	# Of the call box, in its own axes (storm/booth.gd).
const HATCH := Vector3(-3.72,1.69,.24)	# The west window, where her desk is seen.
const ASPHALT := Ground.ASPHALT
const PULL := 14.		# How the player gathers speed (dispatcher.gd).
const FULL := 2			# Which bottle does not ring.
const LISTENS := .7		# Seconds between a knock and the press that takes it.

var ground := Ground.new()
var shell := Shell.new()
var weather
var _frame := Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-8.15,0.,1.22))
var _door := 0.			# Call box, 0 shut to 1.
var _door_to := 0.
var _shed := 0.
var _shed_to := 0.
var _tone := false		# Lifted, and nobody there but the tone.
var _off := false		# The receiver is not on its hook.
var _hangs := false		# She has walked off, and it hangs on its cord.
var _gaze := 0.
var _seen := false		# Her own window, since the box was lifted.
var _cab: Area3D
var _key := preload("res://town/yard/truck_key.gd").new()
var _prints := preload("res://town/yard/prints.gd").new()
var _cab_at := Vector3.ZERO
var _with := ""			# The full bottle: "" in the rack, "arms", "down", "gone" with the truck.
var _down := Vector3.ZERO	# Where she has set it down.
var _knocked := 0		# Which bottle was knocked on last.
var _heard := 0.		# For how long she has been able to listen to it.
var _travel := 0.
var _rings: Array[Vector4] = []	# Of her last steps in the water.
var _stir := 0.
var _foot := 1.
var _swing := 0.
var _hush := 0.	# How far the lamps out here have sunk while he talks to her.
var _steam := 0.	# On the glass of the box, from her breath.
var _standing: Node3D	# What she can use of the bottle she has set down.
var _was := "?"		# The end as it was shown last.
var _shown := {}

func grounds() -> bool: return true

func build() -> void:
	_palette()
	ground.build(self)
	shell.build(self)
	_soft(self,Vector3(-7.91,.985,1.35),Vector3(.14,.25,.20),"receiver")
	_soft(self,Vector3(-7.96,.675,1.30),Vector3(.14,.13,.16),"coin")
	_soft(self,shell.CLIP+Vector3(-.10,-.1,.08),Vector3(.56,1.1,.3),"downspout")
	for i in 3: _soft(self,shell.bottle_at(i+1)+Vector3(0.,.42,0.),Vector3(.26,.92,.28),"bottle_%d" % (i+1))
	_standing = _soft(self,Vector3(0.,-40.,0.),Vector3(.30,.92,.30),"bottle_down")
	named("bottle_down","Oxygen bottle")
	exit(self,Vector3(0.,1.,8.24),Vector3(1.,2.1,.3),"yard>station")
	var truck := Transform3D(Basis(Vector3.UP,Ground.TRUCK_YAW),Ground.TRUCK)
	_cab = exit(self,truck*Vector3(1.06,1.05,.40),Vector3(.24,1.2,1.2),"yard>ride",false)
	_cab.basis = truck.basis
	_cab_at = _cab.position
	named("receiver","Receiver")
	named("booth_door","Phone booth 0188")
	named("coin","Coin return")
	add_child(_key)
	add_child(_prints)
	_key.transform = _frame*Transform3D(Basis.IDENTITY,Vector3(-.094,.668,.142))
	named("downspout","Loose downspout")
	named("shed_door","Medics' shed")
	for i in 3: named("bottle_%d" % (i+1),"Oxygen bottle")
	named("yard>ride","County truck")
	named("yard>station","South door")
	room((Ground.SHED_LOW+Ground.SHED_HIGH)*.5,Ground.SHED_HIGH-Ground.SHED_LOW+Vector3(0.,.4,0.),.3)
	mouth("door",Vector3(.12,1.38,7.86))	# Dell, close behind it.
	mouth("pipe",shell.CLIP)
	mouth("booth",_frame*Vector3(0.,1.2,.4))	# The common bell rings there (sound/out_there.gd).
	loop("rain",Vector3.INF,12.,-18.)	# Out there rains by itself. This is only what falls on her hood.
	loop("eaves",Vector3(-3.9,2.8,3.),9.)
	loop("shed_roof",Vector3(-3.8,2.4,13.),4.)

func enter(way: String) -> Dictionary:
	if way.begins_with("ride"):
		var truck := Transform3D(Basis(Vector3.UP,Ground.TRUCK_YAW),Ground.TRUCK)
		return {"at":truck*Vector3(1.46,.01,1.98),"yaw":wrapf(Ground.TRUCK_YAW+2.12,-PI,PI),"pitch":-.03}
	if way.begins_with("poles"):
		return {"at":Vector3(-11.8,ASPHALT+.01,-6.2),"yaw":-2.2,"pitch":0.}
	# Out of the door and one step to the right: the lot, its lamp and the truck. South of
	# here is only the gate, and it is locked.
	return {"at":Vector3(-.16,Ground.LANDING+.01,9.98),"yaw":1.27,"pitch":-.05}

# What she does. --------------------------------------------------------------

func _state(what: String, or_else: Variant) -> Variant: return night.state.get(what,or_else)

func _ringing() -> bool: return _state("box","")=="ringing"

## Both arms are round the bottle until it is where it belongs.
func _carries() -> bool: return _with=="arms" and night.has("bottle_full") and not night.has("motel_done")

func _wanted() -> bool:
	return night.has("motel_called") and not night.has("motel_done") and not night.has("bottle_full")

func use(what: String) -> bool:
	match what:
		"booth_door":
			_door_to = 0. if _door_to>.5 else 1.
			_leaves()
			play("box_door",_frame*Vector3(0.,.8,1.05))
		"receiver": _lift()
		"coin": _coin()
		"downspout": _pipe()
		"shed_door":
			# Not while she stands where the leaf has to go.
			var sill: Vector3 = player.position-Ground.SHED_DOOR
			if _shed_to>.5 and absf(sill.x)<.75 and absf(sill.z)<.34: return true
			_shed_to = 0. if _shed_to>.5 else 1.
			_leaves()
			play("shed_door",Ground.SHED_DOOR)
		"bottle_1","bottle_2","bottle_3": _bottle(what.right(1).to_int())
		"bottle_down": _pick_up()
		"hangup":
			# The dead line only. While he talks to her it stays at her ear.
			if not _tone: return false
			_tone = false
		"yard>station":
			if not _state("barred",false):
				play("door_out",Vector3(0.,1.,8.2))
				return false
			play("door_bolted",Vector3(0.,1.,8.2))
			play("palm_glass",Vector3(.12,1.38,8.),4.)
			night.tell("south_door")
		"yard>ride":
			var locked: bool = not _state("truck_key",false) or _state("finale","")!=""
			var early: bool = not locked and not night.has("school_called")
			play("truck_locked" if locked or early else "truck_door",_cab_at)
			if early and not night.busy(): night.say("truck_early")
			if locked or early: return true
			if _wanted() or _with=="down":
				night.say("ride_no_bottle")
				return true
			if _with=="arms": _with = "gone"
			return false
		_: return false
	return true

func _lift() -> void:
	if _ringing():
		night.state.box = "lifted"
		_seen = false
		_gaze = 0.
		_hangs = false
		night.tell("box_lift")
	elif _hangs: _hangs = false
	elif _state("box","")=="lifted": return	# He has not finished with her.
	else:
		_tone = not _tone
		if _tone: play("box_tone",_frame*HOOK)

func _coin() -> void:
	play("coin_flap",_frame*Vector3(-.08,.73,.25))
	# There is nothing in it until she has lifted the receiver.
	if _state("truck_key",false) or not _key.visible: return
	night.state.truck_key = true
	play("truck_key",_frame*Vector3(-.08,.73,.25))
	night.tell("truck_key")

func _pipe() -> void:
	if _state("pipe_fixed",false): return
	night.state.pipe_fixed = true
	play("pipe_clip",shell.CLIP)
	night.tell("pipe")

## A knock first, and whoever uses the same one again takes it.
func _bottle(which: int) -> void:
	if _carries(): return
	# Who presses twice in a hurry has only knocked twice. After that the bottle says
	# what a second press does, and a wrong one is chosen and not stumbled into.
	if _knocked!=which or _heard<LISTENS or not _wanted():
		_knocked = which
		_heard = 0.
		_call_bottles()
		play("bottle_full" if which==FULL else "bottle_ring_%d" % which,shell.bottle_at(which)+Vector3.UP*.5)
		shell.knock(which)
		return
	_knocked = 0
	play("bottle_lift",shell.bottle_at(which))
	if which==FULL:
		_take()
		night.flag("bottle_full")
		night.tell("bottle_full")
	else: night.say("shed_empty")
	_show()

## What the key does with a bottle: a knock first, and only then it is taken.
func _call_bottles() -> void:
	for i in 3: named("bottle_%d" % (i+1),"Oxygen bottle" if not _wanted() else "Take this bottle" if i+1==_knocked else "Knock on this bottle")

## Both arms round it. The light goes out by itself.
func _take() -> void:
	_with = "arms"
	player.torch.visible = false

func _pick_up() -> void:
	if _with!="down": return
	_take()
	play("bottle_lift",_down)
	_show()

## Whoever wants light has to put it down, there where she stands.
func _set_down() -> void:
	var way: Vector3 = -player.global_basis.z
	var at := here()+way*.52
	var from := here()+Vector3.UP*.6
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+way*.72,1,[player.get_rid()]))
	if hit: at = here()
	# Down to whatever there is to stand on.
	var floor_ := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.6,at+Vector3.DOWN*.8,1,[player.get_rid()]))
	_down = floor_.position if floor_ else at
	_with = "down"
	play("bottle_down",_down)
	_show()

# What goes on by itself. ------------------------------------------------------

func frame(dt: float) -> void:
	_heard += dt
	_key.visible = (_seen or _state("box","")=="lifted") and not _state("truck_key",false)
	# While she stood in the box. By the time she comes home from the school they are dry.
	_prints.visible = (_seen or _state("box","")=="lifted" or _state("truck_key",false)) and not night.has("school_called")
	if not weather:
		weather = get_tree().get_first_node_in_group("storm")
		if not weather: return
	_door = move_toward(_door,_door_to,dt/.7)
	_shed = move_toward(_shed,_shed_to,dt/.8)
	if _was!=_state("finale",""):
		_was = _state("finale","")
		_show()
	_wade(dt)
	_phone(dt)
	_look(dt)
	if weather.has_method("tonight"): weather.tonight(night.state.get("flags",{}))
	if _carries() and player.torch.visible: _set_down()
	shell.sitter.turned = _seen or not _state("box","") in ["ringing","lifted"]
	shell.door(night.state,dt)
	shell.frame(dt,_state("pipe_fixed",false),_shed,_sees_desk())

func depth() -> float: return weather.flood_level()-here().y if weather else 0.

## Water holds the legs back. The player pulls to her pace with PULL, and a drag
## that grows with the speed ends at the pace given here.
func _wade(dt: float) -> void:
	var deep := clampf(depth(),0.,.7)
	for i in _rings.size(): _rings[i].z += dt
	_rings = _rings.filter(func(ring: Vector4) -> bool: return ring.z<3.6)
	var speed := Vector2(player.velocity.x,player.velocity.z).length()
	_stir = lerpf(_stir,clampf(speed/1.3,.12,1.),1.-exp(-dt*5.))
	var feet := here()
	weather.tread(Vector4(feet.x,feet.z,player.rotation.y,_stir if deep>.04 else 0.),_rings)
	weather.rain_round(Vector4(eye().x,eye().z,0.,1.))
	if deep<.04 or not player.is_on_floor(): return
	var pace := lerpf(1.80,.98,smoothstep(.08,.62,deep))
	if player.hurrying: pace *= 1.22
	var drag := exp(-dt*PULL/pace)
	player.velocity.x *= drag
	player.velocity.z *= drag
	_travel += Vector2(player.velocity.x,player.velocity.z).length()*dt
	if _travel>.62:
		_travel = 0.
		play("wade_%d" % randi_range(1,5),here(),-6.+8.*deep)
		_foot = -_foot
		var way: Vector3 = Vector3(player.velocity.x,0.,player.velocity.z).normalized()
		var side: Vector3 = way.cross(Vector3.UP)*(.12*_foot)
		if _rings.size()>5: _rings.pop_front()
		_rings.append(Vector4(feet.x+way.x*.22+side.x,feet.z+way.z*.22+side.z,0.,clampf(.35+speed*.4,0.,1.)*smoothstep(.02,.25,deep)))

func _phone(dt: float) -> void:
	_swing += dt
	var ring := _ringing()
	var off: bool = _tone or _state("box","")=="lifted"
	if off!=_off:
		_off = off
		play("box_lift" if off else "box_hang",_frame*HOOK)
		if not off: _hangs = false
	if off and eye().distance_to(_frame*HOOK)>2.6:
		if _tone: _tone = false
		else: _hangs = true
	if off: mouth("phone",_frame*(HOOK+Vector3(0.,-.55,0.)) if _hangs else eye()+player.global_basis.x*.09)
	var inside := Vector2(eye().x+7.55,eye().z-1.22).length()<.62
	_steam = move_toward(_steam,1. if inside else 0.,dt/(45. if inside else 160.))
	var with := {"steam":snappedf(_steam,.02),"ring":ring,"flood":clampf(night.water,0.,1.),"door":smoothstep(0.,1.,_door)*.96}
	_hush = move_toward(_hush,1. if _state("box","")=="lifted" else 0.,dt/2.)
	with.hush = 1.-.42*snappedf(smoothstep(0.,1.,_hush),.01)
	if off and _hangs: with.receiver = Transform3D(Basis(Vector3.RIGHT,PI)*Basis(Vector3.UP,.3*sin(_swing*.6)),HOOK+Vector3(.03*sin(_swing*2.1),-.52,.06))
	elif off:
		# It lies at the ear, out of sight, and the cord runs there.
		var ear: Vector3 = player.camera.global_transform*Vector3(.13,-.05,.06)
		with.receiver = Transform3D(Basis(Vector3.RIGHT,-.2),_frame.affine_inverse()*to_local(ear))
	if with!=_shown:
		_shown = with
		weather.visit(with)

func _sees_desk() -> bool:
	if eye().z>4. and eye().x>-4.: return false
	return (-player.camera.global_basis.z).dot((shell.sitter.AT+Vector3.UP-eye()).normalized())>.80

## With his voice at her ear she turns and finds her own window.
func _look(dt: float) -> void:
	if _state("box","")!="lifted": return
	var to := HATCH-eye()
	var sees: bool = eye().x<-4.6 and (-player.camera.global_basis.z).dot(to.normalized())>.93
	_gaze = _gaze+dt if sees else 0.
	if _gaze<=.6: return
	# Also before he has said a word. And again as long as he still waits for it.
	if not _seen or night.has_method("waits_for") and "window_seen" in night.waits_for():
		_seen = true
		_gaze = -.4
		night.tell("window_seen")

func _leaves() -> void:
	var shut := func(body: StaticBody3D, on: bool) -> void: body.get_child(0).set_deferred("disabled",not on)
	shut.call(ground.booth_leaf,_door_to<.5)
	ground.shed_stands(_shed_to>.5)

## The water took it on the way to the exchange. She comes home on foot.
func _truck() -> void:
	var gone: bool = night.has("exchange_called")
	ground.truck.position = Ground.TRUCK+(Vector3.DOWN*60. if gone else Vector3.ZERO)
	_cab.position = _cab_at+(Vector3.DOWN*60. if gone else Vector3.ZERO)

func _show() -> void:
	_truck()
	_leaves()
	_call_bottles()
	shell.show(night.has("bottle_full"),_state("finale",""))
	shell.door(night.state)
	shell.put(_with=="down",_down)
	_standing.position = _down+Vector3.UP*.42 if _with=="down" else Vector3(0.,-40.,0.)

## The story puts its own while it runs the introduction and the end.
func goal() -> String:
	return "Pick the bottle up again." if _with=="down" else ""

func hints() -> Array:
	return ["shed_1","shed_2","shed_3"] if _wanted() else []

func dump() -> Dictionary: return {"bottle":_with,"door":_door_to,"down":_down,"gone":shell.sitter.gone,"seen":_seen,"shed":_shed_to}

func restore(data: Dictionary) -> void:
	_with = data.get("bottle","")
	_down = data.get("down",Vector3.ZERO)
	_door_to = data.get("door",0.)
	_door = _door_to
	_shed_to = data.get("shed",0.)
	_shed = _shed_to
	_seen = data.get("seen",false)
	shell.sitter.gone = data.get("gone",false)
	_off = _state("box","")=="lifted"
	_show()

func leave() -> void:
	shell.sitter.leave()
	if weather: weather.visit({})
