extends RefCounted
## Water at the access road took one of the hollow drums off its rubber foot.
## The others are wedged in place, one still carrying its dead warning lens.

const Batch = preload("res://storm/batch.gd")
const RUBBER := Color("#191b1b")
const STEEL := Color("#687174")

func build(shape: Batch, ground: float) -> void:
	_drum(shape,Vector3(-7.63,ground,-7.72),Vector3(.017,.998,-.052),
			Color("#bd4518"),Color("#d2cec1"),true)
	_drum(shape,Vector3(-6.99,ground+.375,-8.23),Vector3(.77,.247,-.61),
			Color("#a13715"),Color("#b3b2a2"))
	_drum(shape,Vector3(-5.43,ground,-9.18),Vector3(.146,.998,.126),
			Color("#ca4c16"),Color("#c1c3b3"))

func _drum(shape: Batch, base: Vector3, orientation: Vector3, orange: Color,
		tape: Color, warning := false) -> void:
	var axis := orientation.normalized()
	var x := axis.cross(Vector3(.64,.0,.768)).normalized()
	var z := x.cross(axis)
	var dark := orange.darkened(.32)
	shape.local = Transform3D(Basis(x,axis,z),base)
	# Profiles specify height, radius and the band below that lip.
	var rows := [
		[.006,.361,RUBBER],[.046,.375,RUBBER],[.139,.373,RUBBER],[.171,.31,RUBBER],
		[.228,.31,orange],[.24,.321,dark],[.272,.32,orange],[.283,.307,orange],
		[.382,.305,tape],[.396,.299,dark],[.507,.293,orange],[.516,.297,orange],
		[.642,.292,tape],[.654,.289,dark],[.757,.285,orange],[.876,.276,tape],
		[.891,.284,orange],[.927,.281,orange],[.941,.263,orange],[.953,.205,dark],
		[.95,.001,orange]]
	for i in range(22):
		var a := TAU*i/22.
		var b := TAU*(i+1)/22.
		var p := Vector3(cos(a),0,sin(a))
		var q := Vector3(cos(b),0,sin(b))
		for j in range(1,rows.size()):
			var bottom := Vector3.UP*float(rows[j-1][0])
			var top := Vector3.UP*float(rows[j][0])
			var r: float = rows[j-1][1]
			var s: float = rows[j][1]
			shape.quad(bottom+p*r,bottom+q*r,top+q*s,top+p*s,rows[j][2])
	# A scuffed grip and bonded seam.
	for k in [-1.,1.]:
		shape.box(Vector3(.116*k,.984,.0),Vector3(.053,.093,.074),orange)
	shape.box(Vector3(.0,1.018,.0),Vector3(.276,.037,.078),orange)
	shape.box(Vector3(.0,1.039,.0),Vector3(.208,.008,.075),dark)
	if warning:
		shape.box(Vector3(.0,1.033,-.073),Vector3(.174,.144,.066),STEEL)
		shape.box(Vector3(.0,1.068,-.069),Vector3(.21,.167,.117),Color("#955013"))
		var hub := Vector3(.0,1.197,-.028)
		shape.rod(hub+Vector3.FORWARD*.046,hub,.126,RUBBER,20)
		shape.rod(hub,hub+Vector3.BACK*.035,.11,Color("#e27914"),20,.096)
		shape.rod(hub+Vector3.BACK*.035,hub+Vector3.BACK*.046,.061,Color("#ffb441"),16)
		shape.bar(hub+Vector3(-.107,.0,.049),hub+Vector3(.107,.0,.049),.009,STEEL)
	shape.local = Transform3D.IDENTITY
