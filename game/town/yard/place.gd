extends "res://town/place.gd"
## The real ground round the station, at the world's own origin: the south steps,
## the west wall, call box 0188, the lot with the truck, and the medics' shed.
## The storm (storm/storm.gd) stays what is seen here. This adds the ground, the
## outside of the station, the inside of the shed, and what can be done.
##
## Flags of the night that belong to the yard:
##	yard_lift, yard_seen, truck_key, yard_done	the introduction, in this order
##	pipe_fixed				the downspout is in its clip
##	bottle					she carries the full oxygen bottle
##	yard_return, dell_asked, dell_right	back from the poles, before the bolted door
##	yard_last, yard_last_done		the call box rings for her, at the very end
##	yard_dawn				it is getting light

const Ground := preload("res://town/yard/ground.gd")
const Shell := preload("res://town/yard/shell.gd")
const HOOK := Vector3(-.129,.913,.219)	# Of the call box, in its own axes (storm/booth.gd).
const HATCH := Vector3(-3.72,1.69,.24)	# The west window, where her desk is seen.
const ASPHALT := Ground.ASPHALT
const PULL := 14.		# How the player gathers speed (dispatcher.gd).
const FULL := 2			# Which bottle does not ring.

var ground := Ground.new()
var shell := Shell.new()
var weather
var _frame := Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-8.15,0.,1.22))
var _door := 0.			# Call box, 0 shut to 1.
var _door_to := 0.
var _shed := 0.
var _shed_to := 0.
var _held := false		# The receiver of the call box.
var _gaze := 0.
var _still := 0.
var _told := {}
var _knocked := 0		# Which bottle was knocked on last.
var _bell := -1
var _travel := 0.
var _shown := {}

func grounds() -> bool: return true

func build() -> void:
	_palette()
	ground.build(self)
	shell.build(self)
	_soft(self,Vector3(-7.86,.93,1.35),Vector3(.24,.42,.22),"receiver")
	_soft(self,Vector3(-7.90,.735,1.14),Vector3(.16,.12,.14),"coin")
	_soft(self,shell.CLIP+Vector3(-.02,-.1,.08),Vector3(.34,.9,.3),"downspout")
	for i in 3: _soft(self,shell.bottle_at(i+1)+Vector3(0.,.42,0.),Vector3(.26,.92,.28),"bottle_%d" % (i+1))
	exit(self,Vector3(0.,1.,8.24),Vector3(1.,2.1,.3),"yard>station")
	var truck := Transform3D(Basis(Vector3.UP,Ground.TRUCK_YAW),Ground.TRUCK)
	var cab := exit(self,truck*Vector3(1.06,1.05,.40),Vector3(.24,1.2,1.2),"yard>ride",false)
	cab.basis = truck.basis
	named("receiver","Receiver")
	named("booth_door","Call box 0188")
	named("coin","Coin return")
	named("downspout","Loose downspout")
	named("shed_door","Medics' shed")
	for i in 3: named("bottle_%d" % (i+1),"Oxygen bottle")
	named("yard>ride","County truck")
	named("yard>station","South door")
	room((Ground.SHED_LOW+Ground.SHED_HIGH)*.5,Ground.SHED_HIGH-Ground.SHED_LOW+Vector3(0.,.4,0.),.3)
	loop("rain")
	loop("eaves",Vector3(-3.9,2.8,3.),9.)
	loop("shed_roof",Vector3(-3.8,2.4,13.),4.)

func enter(way: String) -> Dictionary:
	if way.begins_with("ride"):
		return {"at":Vector3(7.0,ASPHALT+.01,-3.6),"yaw":1.15,"pitch":-.03}
	if way.begins_with("poles"):
		night.flag("yard_return")
		return {"at":Vector3(-11.8,ASPHALT+.01,-6.2),"yaw":-2.2,"pitch":0.}
	return {"at":Vector3(0.,Ground.LANDING+.01,9.1),"yaw":PI,"pitch":-.05}

# What she does. --------------------------------------------------------------

## The introduction is going on: nobody has answered the call box yet.
func _intro() -> bool: return not night.has("yard_done")

func _last() -> bool: return night.has("yard_last") and not night.has("yard_last_done")

func _ringing() -> bool:
	return not _held and (_last() and not night.has("yard_out") or _intro() and not night.has("yard_lift"))

## The south door does not open for her when she comes home on foot.
func _bolted() -> bool: return night.has("yard_return") and not night.has("dell_right") or _last()

func use(what: String) -> bool:
	_still = 0.
	match what:
		"booth_door":
			_door_to = 0. if _door_to>.5 else 1.
			_leaves()
			play("box_door",_frame*Vector3(0.,.8,1.05))
		"receiver": _lift()
		"coin": _coin()
		"downspout": _pipe()
		"shed_door":
			_shed_to = 0. if _shed_to>.5 else 1.
			_leaves()
			play("shed_door",Ground.SHED_DOOR)
		"bottle_1","bottle_2","bottle_3": _bottle(what.right(1).to_int())
		"say:take":
			night.offer({})
			if _knocked!=FULL: night.say("shed_empty")
			else:
				night.flag("bottle")
				play("bottle_lift",shell.bottle_at(FULL))
				night.tell("bottle")
			_show()
		"say:leave": night.offer({})
		"yard>station": return _home()
		"yard>ride": return _drive()
		"say:shut","say:open","say:kit","say:first","say:who": _said(what.trim_prefix("say:"))
		"say:right": _dell(true)
		"say:wrong": _dell(false)
		_: return false
	return true

func _lift() -> void:
	if _held:
		_hang_up()
		return
	if _door<.5: return
	var rang := _ringing()
	_held = true
	play("box_lift",_frame*HOOK)
	if not rang: play("box_tone",_frame*HOOK)
	elif _last():
		night.flag("yard_out")
		night.say("out_ring")
	else:
		night.flag("yard_lift")
		night.say("yard_lift")
		night.tell("yard_lift")

func _hang_up() -> void:
	_held = false
	play("box_hang",_frame*HOOK)

func _coin() -> void:
	play("coin_flap",_frame*Vector3(-.08,.73,.25))
	if night.has("truck_key") or not night.has("yard_seen"): return
	night.flag("truck_key")
	play("truck_key",_frame*Vector3(-.08,.73,.25))
	night.tell("truck_key")
	if _held: _hang_up()
	night.flag("yard_done")
	night.say("yard_keys")

func _pipe() -> void:
	if night.has("pipe_fixed"): return
	night.flag("pipe_fixed")
	night.state.pipe_fixed = true
	play("pipe_clip",shell.CLIP)
	night.say("yard_pipe")
	night.tell("pipe")

func _bottle(which: int) -> void:
	if night.has("bottle"): return
	_knocked = which
	play("bottle_full" if which==FULL else "bottle_ring_%d" % which,shell.bottle_at(which)+Vector3.UP*.5)
	shell.knock(which)
	if _wanted(): night.offer({"take":"Take this one.","leave":"Leave it."})

## Only whoever needs a bottle takes one.
func _wanted() -> bool:
	return (night.has("motel_called") or night.has("motel_alarm")) and not night.has("motel_done")

func _drive() -> bool:
	if night.has("truck_key") and not _intro() and not night.has("yard_return") and not _last():
		play("truck_door",Vector3(8.0,.4,-4.9))
		return false
	play("truck_locked",Vector3(8.0,.4,-4.9))
	return true

func _home() -> bool:
	if not _bolted():
		play("door_out",Vector3(0.,1.,8.2))
		return false
	play("door_bolted",Vector3(0.,1.,8.2))
	if night.has("yard_return") and not night.has("dell_asked"):
		night.flag("dell_asked")
		night.say("glass_dell")
	elif night.has("dell_asked") and not night.busy(): _ask_dell()
	return true

## Dell asks what he was in for. The sheet on his gate said it.
func _ask_dell() -> void:
	night.offer({"right":"Cutting the county's cable.","wrong":"I don't know. Let me in."})

func _dell(right: bool) -> void:
	night.offer({})
	if right: night.flag("dell_right")
	night.say("glass_right" if right else "glass_wrong")
	if right:
		play("bolt",Vector3(0.,1.1,8.2))
		night.tell("dell_right")

## The last call. Whatever she means to say, his words come out.
func _said(answer: String) -> void:
	night.offer({})
	match answer:
		"kit","first","who": night.say("out_you")
		"shut","open":
			night.flag("yard_said_"+answer)
			night.say("out_door_a" if answer=="shut" else "out_door_b")

func heard(scene: String) -> void:
	match scene:
		"yard_seen","yard_keys": _still = 0.
		"glass_dell","glass_wrong": _ask_dell()
		"glass_right": _show()
		"out_ring": night.offer({"kit":"No. This isn't Kit.","first":"It's only me.","who":"Who is this?"})
		"out_you": night.say("out_you_2")
		"out_you_2": night.say("out_door")
		"out_door": night.offer({"shut":"Leave it shut.","open":"Open it."})
		"out_door_a","out_door_b":
			night.flag("yard_last_done")
			night.tell("yard_last_done")

# What goes on by itself. ------------------------------------------------------

func frame(dt: float) -> void:
	if not weather:
		weather = get_tree().get_first_node_in_group("storm")
		if not weather: return
	_door = move_toward(_door,_door_to,dt/.7)
	_shed = move_toward(_shed,_shed_to,dt/.8)
	_wade(dt)
	_phone()
	_look(dt)
	if night.has("bottle") and player.torch.visible: player.torch.visible = false	# Both arms are full.
	shell.frame(dt,night.has("pipe_fixed"),_shed)
	_still += dt
	if _still>60.:
		_still = 0.
		_nudge()

func depth() -> float: return weather.flood_level()-here().y if weather else 0.

## Water holds the legs back. The player pulls to her pace with PULL, and a drag
## that grows with the speed ends at the pace given here.
func _wade(dt: float) -> void:
	var deep := clampf(depth(),0.,.7)
	if deep<.04 or not player.is_on_floor(): return
	var pace := lerpf(1.80,.98,smoothstep(.08,.62,deep))
	if player.hurrying: pace *= 1.22
	var drag := exp(-dt*PULL/pace)
	player.velocity.x *= drag
	player.velocity.z *= drag
	shell.wade(here(),Vector2(player.velocity.x,player.velocity.z),deep,dt)
	_travel += Vector2(player.velocity.x,player.velocity.z).length()*dt
	if _travel>.62:
		_travel = 0.
		play("wade_%d" % randi_range(1,5),here(),-6.+8.*deep)

func _phone() -> void:
	var ring := _ringing()
	if ring!=(_bell>=0):
		if ring: _bell = loop("box_ring",_frame*Vector3(0.,1.2,.4),34.)
		else:
			stop(_bell)
			_bell = -1
	var reach := eye().distance_to(_frame*HOOK)
	if _held and reach>2.6: _hang_up()
	var with := {"ring":ring,"flood":clampf(night.water,0.,1.),"door":smoothstep(0.,1.,_door)*.96}
	if _held:
		# It lies at the ear, out of sight, and the cord runs there.
		var ear: Vector3 = player.camera.global_transform*Vector3(.13,-.05,.06)
		with.receiver = Transform3D(Basis(Vector3.RIGHT,-.2),_frame.affine_inverse()*to_local(ear))
	if with!=_shown:
		_shown = with
		weather.visit(with)

func _look(dt: float) -> void:
	if not night.has("yard_lift") or night.has("yard_seen") or night.busy(): return
	var to := HATCH-eye()
	var sees: bool = eye().x<-4.6 and (-player.camera.global_basis.z).dot(to.normalized())>.93
	_gaze = _gaze+dt if sees else 0.
	if _gaze>.6:
		night.flag("yard_seen")
		night.say("yard_seen")
		night.tell("yard_seen")

## Whoever only stands there hears where to go.
func _nudge() -> void:
	if _ringing(): play("box_ring_near",_frame*Vector3(0.,1.2,.4))
	elif night.has("yard_done") and not night.has("yard_return") and not _wanted(): play("desk_ring",Vector3(0.,1.,1.))

func _leaves() -> void:
	var shut := func(body: StaticBody3D, on: bool) -> void: body.get_child(0).set_deferred("disabled",not on)
	shut.call(ground.booth_leaf,_door_to<.5)
	shut.call(ground.shed_leaf,_shed_to<.5)

func _show() -> void:
	_leaves()
	shell.show(night.has("bottle"),night.has("pipe_fixed"),night.has("yard_return") and not night.has("dell_right"))

func goal() -> String:
	if _last(): return "Hang on." if night.has("yard_out") else "Answer the call box."
	if night.has("yard_return"):
		return "Go in." if night.has("dell_right") else "Get back into the station."
	if _intro():
		if not night.has("yard_lift"): return "Answer the call box."
		return "Try the coin return." if night.has("yard_seen") else "Look at your window."
	if night.has("bottle"): return "Take the oxygen to the truck."
	if _wanted(): return "Find the full oxygen bottle in the medics' shed."
	return ""

func hints() -> Array:
	if _intro() and not night.has("yard_lift"):
		if not _told.has("ring"):
			_told.ring = true
			return ["yard_ring","yard_ring_1","yard_ring_2"]
		return ["yard_ring_1","yard_ring_2","yard_ring_3"]
	if _wanted() and not night.has("bottle"): return ["shed_1","shed_2","shed_3"]
	if night.has("yard_done") and not night.has("yard_in"): return ["yard_keys_1","yard_keys_2","yard_keys_2"]
	return []

func dump() -> Dictionary: return {"door":_door_to,"shed":_shed_to,"told":_told.duplicate()}

func restore(data: Dictionary) -> void:
	_door_to = data.get("door",0.)
	_door = _door_to
	_shed_to = data.get("shed",0.)
	_shed = _shed_to
	_told = data.get("told",{})
	_show()

func leave() -> void:
	if night.has("yard_done"): night.flag("yard_in")
	if weather: weather.visit({})
