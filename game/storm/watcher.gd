extends RefCounted
## The lamp sees the coat for less than a second. A second angle can be obtained
## from the dispatch cameras. The face is deliberately lost against the hood.

const Batch = preload("res://storm/batch.gd")
const OILSKIN := Color("#071217")
const TROUSER := Color("#080d0f")
const LINING := Color("#030608")
const LACQUER := Color("#4c1412")

var _shape := Batch.new()

# An irregular elliptical section. Fluting shifts along the garment to suggest
# the folded weight of wet canvas without running a cloth simulation.
func _ring(center: Vector3, lateral: Vector3, depth: Vector3, pleat: float,
		phase: float, count: int) -> Array[Vector3]:
	var ring: Array[Vector3] = []
	for k in range(count):
		var a := TAU * float(k) / count
		var p := 1.+pleat*(sin(5.*a+phase)+.72*cos(9.*a-.3*phase)+.22*sin(13.*a))
		var offset := p * (lateral*cos(a)+depth*sin(a))
		offset.y += pleat*(sin(3.*a+phase)+.2*cos(6.*a))*.24
		ring.append(center+offset)
	return ring

func _seam(low: Array[Vector3], high: Array[Vector3], color: Color) -> void:
	for k in range(high.size()):
		var n := (k+1)%high.size()
		_shape.quad(high[n],high[k],low[k],low[n],color)

# Each row is height, half width, half depth, horizontal offset, forward
# offset, and a wrinkling coefficient. Rings can be subtly asymmetrical.
func _drape(rows: Array, color: Color, count: int=24) -> void:
	var last: Array[Vector3] = []
	for m in rows:
		var center := Vector3(m[3],m[0],m[4])
		var row := _ring(center,Vector3.RIGHT*m[1],Vector3.BACK*m[2],m[5],m[0]*3.8,count)
		if not last.is_empty():
			_seam(last,row,color)
		last = row

func _tube(start: Vector3, end: Vector3, r: float, s: float, color: Color) -> void:
	var axis := (end-start).normalized()
	var x := axis.cross(Vector3.BACK).normalized()
	var z := x.cross(axis)
	var last: Array[Vector3] = []
	for t in [.0,.072,.24,.36,.63,.71,.76,.94,1.]:
		var radius := lerpf(r,s,t) * (1.+.057*sin(t*27.))
		var ring := _ring(start.lerp(end,t),x*radius,z*radius,.043,2.+t,12)
		if not last.is_empty():
			_seam(last,ring,color)
		last = ring

func _fold(center: Vector3, size: Vector3, color: Color) -> void:
	var last: Array[Vector3] = []
	for i in range(8):
		var t := (i/7. - .5)*PI
		var y := center + Vector3.UP*size.y*sin(t)
		var row := _ring(y, Vector3.RIGHT*size.x*cos(t), Vector3.BACK*size.z*cos(t),.014,t,14)
		if not last.is_empty():
			_seam(last,row,color)
		last = row

func _grip(mouth: Vector3, ear: Vector3, t: float) -> Vector3:
	return mouth.lerp(ear,t)+Vector3(.047,.0,.013)*sin(PI*t)

func make() -> ArrayMesh:
	for side: float in [-1.,1.]:
		var ankle := Vector3(side*.144,.092,-side*.06)
		var knee := Vector3(side*.107,.516,side*.042)
		_tube(ankle,knee,.069,.082,TROUSER)
		_tube(knee,Vector3(side*.093,.94,0.),.082,.098,TROUSER)
		_shape.rod(ankle-Vector3.UP*.053,ankle+Vector3.UP*.33,.077,TROUSER,10,.082)
		_shape.box(ankle+Vector3(0.,-.021,.048),Vector3(.141,.126,.252),LINING)
	# Windswept hem, hips, belted waist, shoulders and collar.
	_drape([
		[.462,.248,.202,-.029,-.028,.061],
		[.498,.249,.194,-.029,-.025,.07],
		[.684,.227,.167,-.024,-.017,.067],
		[.875,.195,.152,-.017,.0,.059],
		[.991,.186,.143,-.012,.004,.036],
		[1.061,.169,.126,-.014,.009,.043],
		[1.105,.159,.119,-.014,.016,.018],
		[1.128,.16,.121,-.015,.018,.032],
		[1.165,.176,.14,-.014,.022,.052],
		[1.247,.183,.135,-.009,.03,.015],
		[1.36,.207,.136,-.008,.029,.016],
		[1.423,.224,.124,-.005,.027,.021],
		[1.482,.22,.108,-.003,.024,.034],
		[1.531,.127,.113,.0,.02,.027],
		[1.57,.01,.01,.0,.02,.0],
	],OILSKIN,32)
	# Turned-up hood. A recessed, unlit opening faces the dispatch station.
	_drape([
		[1.46,.171,.176,.0,.035,.044],
		[1.503,.144,.169,.006,.024,.026],
		[1.543,.117,.158,.017,.027,.04],
		[1.572,.103,.166,.023,.046,.041],
		[1.619,.113,.172,.032,.058,.034],
		[1.71,.121,.163,.042,.063,.021],
		[1.766,.104,.149,.053,.059,.012],
		[1.81,.077,.102,.061,.055,.015],
		[1.832,.023,.042,.061,.051,.012],
		[1.837,.001,.001,.062,.051,.0],
	],OILSKIN)
	_drape([
		[1.515,.038,.016,.028,.184,.0],
		[1.632,.088,.047,.036,.201,.0],
		[1.702,.079,.03,.043,.207,.0],
		[1.733,.025,.018,.046,.211,.0],
	],LINING,16)
	# The trailing arm and the wrist holding the line.
	var left := Vector3(-.21,1.439,.026)
	var elbow := Vector3(-.282,1.16,.062)
	var wrist := Vector3(-.303,.856,.129)
	_fold(left,Vector3(.081,.087,.094),OILSKIN)
	_fold(elbow,Vector3(.067,.088,.078),OILSKIN)
	_tube(left,elbow,.073,.066,OILSKIN)
	_tube(elbow,wrist,.068,.054,OILSKIN)
	_shape.rod(wrist,wrist+Vector3(.009,-.10,.039),.039,LINING,10,.048)
	for k in range(4):
		var p := wrist+Vector3(.008,-.095,.009+k*.019)
		_shape.rod(p,p+Vector3(.027,-.078,.015),.012,TROUSER,7,.008)
	var right := Vector3(.209,1.433,.027)
	elbow = Vector3(.37,1.251,.204)
	wrist = Vector3(.229,1.549,.203)
	_fold(right,Vector3(.084,.083,.094),OILSKIN)
	_fold(elbow,Vector3(.071,.073,.071),OILSKIN)
	_tube(right,elbow,.081,.071,OILSKIN)
	_tube(elbow,wrist,.069,.054,OILSKIN)
	_shape.rod(wrist,Vector3(.189,1.658,.173),.044,TROUSER,10,.048)
	# Handset, earpiece, mouthpiece and the long cord. It crosses the waterline
	# and continues below it even at the start of the night.
	var mouth := Vector3(.128,1.519,.262)
	var ear := Vector3(.178,1.719,.132)
	var glove := Color("#10181b")
	for k in range(4):
		var knuckle := _grip(mouth,ear,.347+k*.093)
		_shape.rod(knuckle+Vector3(.038,.0,.023),knuckle+Vector3(-.016,.003,.025),.011,glove,7,.009)
		_shape.rod(knuckle+Vector3(-.016,.003,.025),knuckle+Vector3(-.021,.01,-.006),.009,glove,7,.008)
	var last := mouth
	for k in range(1,13):
		var t := k/12.
		var next := _grip(mouth,ear,t)
		_shape.rod(last,next,.017,LACQUER,9)
		last = next
	for p: Vector3 in [mouth,ear]:
		var axis := Vector3(.759,-.08,.648) if p==mouth else Vector3.RIGHT
		_shape.rod(p-axis*.022,p+axis*.013,.044,LACQUER,16,.04)
		_shape.rod(p+axis*.013,p+axis*.034,.04,LACQUER,16,.024)
		_shape.rod(p-axis*.031,p-axis*.019,.043,Color("#601615"),16,.046)
		_shape.rod(p-axis*.034,p-axis*.031,.033,LINING,14)
	last = mouth
	for k in range(1,45):
		var t := k/44.
		var x := .134+.293*(1.-exp(-6.8*t))+.074*t
		var pos := Vector3(x,1.527*(1.-t),.279+.046*t)
		_shape.rod(last,pos,.008,LINING,5)
		last = pos
	return _shape.mesh()
