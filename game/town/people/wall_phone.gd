extends "res://town/people/figure.gd"
## A telephone on a wall. Its receiver hangs on the hook, dangles on the cord or is
## in somebody's hand.

const HOOK := Vector3(0.,.0,.108)		# The middle of the receiver on its hook.
const SOCKET := Vector3(-.035,-.135,.045)	# Where the cord leaves the body.
const DROP := .95					# How low the middle of a dangling receiver is.

var where := "hook"
var _swing := 0.

func hang(on := true) -> void: put("hook" if on else "dangling")

## "hook", "dangling" or "taken". Taken hides the receiver, it is in a hand now.
func put(there: String) -> void:
	where = there
	var receiver: Node3D = get_node("Receiver")
	receiver.visible = there!="taken"
	receiver.transform = Transform3D(Basis.IDENTITY,HOOK)
	if there=="dangling": _process(0.)

func _process(delta: float) -> void:
	if where!="dangling": return
	_swing += delta
	var receiver: Node3D = get_node("Receiver")
	# It turns on the twist of its cord, one way and slowly back.
	receiver.transform = Transform3D(Basis(Vector3.UP,1.9*sin(_swing*.31))*Basis(Vector3.RIGHT,PI),SOCKET+Vector3(0.,-DROP,.03+.006*sin(_swing*1.7)))
