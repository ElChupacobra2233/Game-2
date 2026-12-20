extends RefCounted
## County road depth in feet, independent of the river gauge in metres.
## The same stencils are visible down the line in the weigh-house feed.

const Batch := preload("res://storm/batch.gd")
const FOOT := .3048
const CREAM := Color("fff8d8")
const RED := Color("d62c0c")
const BLACK := Color("111518")
const METAL := Color("635e51")
const PINE := Color("534032")
const GOLD := Color("ffc745")
var _batch: Batch

func mount(batch: Batch, datum: Vector3, angle: float) -> void:
	var old := batch.local
	_batch = batch
	batch.local = Transform3D(Basis(Vector3.UP,angle),datum)
	batch.box(Vector3(0.,.463,-.101),Vector3(.132,1.628,.129),PINE)
	batch.box(Vector3(0.,1.266,-.102),Vector3(.151,.049,.144),METAL)
	batch.box(Vector3(0.,.629,-.018),Vector3(.373,1.233,.036),BLACK)
	_patch(.0,.548,.351,1.016,CREAM)
	_patch(.0,1.151,.351,.158,GOLD)
	for i in range(1,8):
		var major := i%2==0
		var y := FOOT*i*.5
		_patch(-.143,y-.25*FOOT,.065,.5*FOOT,RED if major else BLACK,.002)
		_patch(-.147,y-.25*FOOT,.057,.026,CREAM,.003)
		_patch(-.126 if major else -.136,y-.011,.102 if major else .079,.022,BLACK,.004)
		_patch(.151,y-.25*FOOT,.041,.5*FOOT,RED if major else BLACK,.002)
		_patch(.144,y-.011,.061,.022,BLACK,.004)
		if major:
			_digit(i/2,y)
	# Header.
	_patch(-.106,1.15,.031,.119,BLACK,.003)
	_patch(-.069,1.195,.103,.03,BLACK,.003)
	_patch(-.078,1.15,.087,.024,BLACK,.003)
	_patch(.069,1.195,.107,.03,BLACK,.003)
	_patch(.069,1.15,.033,.119,BLACK,.003)
	for y in [.065,.684,1.15]:
		for s in [-1.,1.]:
			var p := Vector3(.152*s,y,.007)
			batch.rod(p,p+Vector3.BACK*.012,.009,METAL,6)
	batch.local = old
	_batch = null

func _patch(x: float,y: float,width: float,height: float,tint: Color,z := .001) -> void:
	var p := Vector3(x-width*.5,y+height*.5,z)
	var a := Vector3.RIGHT*width
	var b := Vector3.DOWN*height
	# In the site's opaque shader, low vertex alpha denotes reflective film.
	tint.a = .1
	_batch.quad(p,p+a,p+a+b,p+b,tint)

func _digit(value: int, y: float) -> void:
	const X := .023
	const Z := .003
	if value==1:
		_patch(X,y,.046,.184,BLACK,Z)
		_patch(X,y-.078,.123,.036,BLACK,Z)
		var p := Vector3(X-.023,y+.092,Z)
		_batch.quad(p+Vector3(-.043,-.031,.0),p,p+Vector3.DOWN*.045,
				p+Vector3(-.043,-.063,.0),BLACK)
		return
	# Chamfered numerals survive the camera's scanlines.
	var points := [Vector2(-.057,.051),Vector2(-.029,.078),Vector2(.024,.078),
			Vector2(.048,.052),Vector2(.048,.027)]
	if value==2:
		points.append_array([Vector2(-.046,-.047),Vector2(-.046,-.078),Vector2(.063,-.078)])
	else:
		points.append_array([Vector2(.023,.001),Vector2(-.013,.001),Vector2(.023,.001),
				Vector2(.048,-.021),Vector2(.048,-.053),Vector2(.024,-.078),
				Vector2(-.028,-.078),Vector2(-.056,-.055)])
	for i in range(1,points.size()):
		var a := Vector3(X+points[i-1].x,y+points[i-1].y,Z)
		var b := Vector3(X+points[i].x,y+points[i].y,Z)
		var reach := (b-a).normalized()*.011
		var side := (b-a).normalized().cross(Vector3.BACK)*.0198
		_batch.quad(a-reach+side,a-reach-side,b+reach-side,b+reach+side,BLACK)
