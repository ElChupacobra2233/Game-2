extends RefCounted
## What stands in the yard and is not in storm/: the outside of the station, the
## loose downspout and the inside of the shed.

const Ground := preload("res://town/yard/ground.gd")
const Sitter := preload("res://town/yard/sitter.gd")
const CLIP := Vector3(-1.78,1.02,8.25)

var place
var sitter := Sitter.new()
var station
var shed
var hall	# What the pane of the south door shows, out of the hub's folder (hub/outside.gd).
var _there := 0.	# How much of somebody stands halfway down it.

static func bottle_at(which: int) -> Vector3: return Vector3(-4.30+.36*(which-1),Ground.FLOOR,14.28)

func build(owner) -> void:
	place = owner
	sitter.build(owner)
	station = load("res://town/yard/station.gd").new()
	station.build(owner)
	# In the game the common pipe keeps the time, and this one follows it. In a
	# tool there is no such pipe, and it knocks as the wind throws it.
	var common: Variant = owner.town.sound.pipe if owner.town.sound else null
	if common: common.struck.connect(_beat)
	else: station.knocked.connect(_struck)
	station.led = common!=null
	# The painted skin of the leaf is the yard's. Its glass shows the hall of the hub.
	if ResourceLoader.exists("res://town/hub/outside.gd"):
		station.pane.visible = false
		hall = load("res://town/hub/outside.gd").new()
		owner.add_child(hall)
		hall.position = Vector3(0.,1.604,8.05)
	shed = load("res://town/yard/shed.gd").new()
	shed.build(owner)

func knock(which: int) -> void: shed.knock(which)

func show(bottle: bool, finale: String) -> void:
	shed.show(bottle)
	sitter.show({"outside":"sits","out":"rings","":"chair"}.get(finale,""))

## The bottle she has set down somewhere on her way.
func put(on: bool, at: Vector3) -> void: shed.put(on,at)

## Somebody inside, as long as the door is bolted. When the bolt goes back he is lost in
## the dark of the hall and not switched off. State is the night's.
func door(state: Dictionary, dt := INF) -> void:
	var finale: String = state.get("finale","")
	var open: bool = finale in ["opened","open"] or state.get("door_open",false)
	station.door.visible = not open		# Then the hub has a leaf that stands open.
	if not hall: return
	hall.visible = not open
	var to := 1. if finale=="outside" and state.get("barred",false) else 0.
	_there = to if to>_there or dt==INF else move_toward(_there,to,dt/1.6)
	hall.someone(_there)
	hall.touched(state.get("print",false))

func frame(dt: float, fixed: bool, open: float, looking: bool) -> void:
	sitter.frame(dt,looking)
	station.frame(dt,fixed)
	shed.frame(dt,open)

func _beat(which: String, _at: Vector3) -> void:
	if which=="real": station.strike()

## Tin on tin, as hard as the wind has thrown it.
func _struck(strength: float) -> void:
	place.play("pipe_knock_%d" % randi_range(1,3),CLIP,lerpf(-13.,0.,strength))
