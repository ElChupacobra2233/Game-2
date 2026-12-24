extends "res://town/people/figure.gd"
## A telephone on a wall. Its receiver lies across the hook, dangles on the cord or is
## in somebody's hand. tools/town/people/phone.py makes the model.

const HOOK := Vector3(0.,.0,.108)		# The middle of the receiver on its hook.
const SOCKET := Vector3(-.035,-.135,.045)	# Where the cord leaves the body.
const DROP := .95					# How low the middle of a dangling receiver is.
const TAIL := Vector3(0.,-.147,.006)	# Where the cord leaves the receiver, from its middle.
const ACROSS := Basis(Vector3(0.,-1.,0.),Vector3(1.,0.,0.),Vector3(0.,0.,1.))	# On the hook its mouth and cord are on the left.

var where := "hook"
var _swing := 0.

func hang(on := true) -> void: put("hook" if on else "dangling")

## "hook", "dangling" or "taken". Taken hides the receiver and its cord, they are in a hand now.
func put(there: String) -> void:
	where = there
	var receiver: Node3D = get_node("Receiver")
	receiver.visible = there!="taken"
	receiver.transform = Transform3D(ACROSS,HOOK)
	get_node("Cord").visible = there=="hook"
	get_node("CordLong").visible = there=="dangling"
	if there=="dangling": _process(0.)

func _process(delta: float) -> void:
	if where!="dangling": return
	_swing += delta
	var receiver: Node3D = get_node("Receiver")
	# It turns on the twist of its cord, one way and slowly back.
	var twist := Basis(Vector3.UP,1.9*sin(_swing*.31))
	var hang_ := Basis(Vector3.RIGHT,PI)
	receiver.transform = Transform3D(twist*hang_,SOCKET+Vector3(0.,-DROP,.03+.006*sin(_swing*1.7)))
	# The cord was made for a receiver that hangs still. It turns along and leans to where the sleeve is now.
	var still := Vector3(0.,-DROP,.03)+hang_*TAIL
	var lean := (receiver.transform*TAIL-SOCKET-twist*still)/still.y
	twist.y += Vector3(lean.x,0.,lean.z)
	get_node("CordLong").transform = Transform3D(twist,SOCKET)
