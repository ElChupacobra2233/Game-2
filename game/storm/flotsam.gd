extends RefCounted
## Orchard spill caught in the eddies on either side of the station.
## Vertex alpha encodes the phase shared by all parts of a rigid object.

const Batch = preload("res://storm/batch.gd")
const LEAVES := ["887330","b78941","905932","71502a","6d692d","69421c"]
const APPLES := ["832321","bf3a24","8e9a39","993323","a4341e","b43b25"]
const BARK := Color("564430")
const CUT := Color("c99961")
var _rng := RandomNumberGenerator.new()
var _all := Batch.new()
var _phase := .0

func make() -> ArrayMesh:
	_rng.seed = 24716
	var bin := Vector3(-1.04,.018,-6.8)
	_crate(bin)
	for i in range(18):
		var p := bin + Vector3(_rand(-.33,.33),0.,_rand(-.17,.17))
		if i > 6:
			var trail := (i-6) * .19
			p += Vector3(_rand(-.16,.24)-trail*.58,0.,.35+trail)
		_apple(p)
	_branch(Vector3(-5.74,.0,-8.42),-.63,1.62)
	_branch(Vector3(-6.99,.0,1.72),.45,.93)
	_branch(Vector3(-.78,.0,11.8),.29,1.43)
	for center: Vector3 in [Vector3(-3.1,0.,-5.7), Vector3(-4.88,0.,-8.1),
			Vector3(1.94,0.,-6.92), Vector3(-6.55,0.,-.16),
			Vector3(-6.95,0.,1.99), Vector3(.03,0.,11.86), Vector3(.75,0.,13.88)]:
		_leaves(center)
	# A trapped branch on the inside of the guide chain and a small
	# catch of leaves by the open bay. Follow the same stage as the crate.
	_branch(Vector3(-4.284,.0,-21.161),-.133,1.27)
	_leaves(Vector3(-4.591,.0,-21.027))
	_leaves(Vector3(2.537,.0,-20.419))
	return _all.mesh()

func _rand(low: float, high: float) -> float:
	return _rng.randf_range(low,high)

func _piece(p: Vector3, rot: Basis) -> void:
	_phase = _rng.randf()
	_all.local = Transform3D(rot,p)

func _tint(base: Color) -> Color:
	base.a = _phase
	return base

func _crate(center: Vector3) -> void:
	_piece(center, Basis.from_euler(Vector3(-.168,-.36,.12)))
	var wood := _tint(Color("b38a5a"))
	var old := _tint(Color("8f6b4e"))
	var orchard := _tint(Color("b95339"))
	for s in [-1.,1.]:
		for k in range(3):
			var h := -.095+k*.119
			_all.box(Vector3(.0,h,.26*s),Vector3(.871,.099,.018),wood if k<2 else old)
			if k<2:
				_all.box(Vector3(.421*s,h,.0),Vector3(.026,.099,.507),old)
		for d in [-1.,1.]:
			_all.box(Vector3(.373*d,.0,.221*s),Vector3(.055,.399,.056),old)
			_all.box(Vector3(.419*s,.145,.171*d),Vector3(.022,.103,.157),wood)
			_all.box(Vector3(.368*d,.034,.272*s),Vector3(.029,.339,.007),orchard)
		_all.box(Vector3(.419*s,.184,0.),Vector3(.023,.026,.21),wood)
		_all.box(Vector3(.0,.195,.26*s),Vector3(.889,.027,.02),wood)
	# One paper lot tag, its corner hanging free.
	_all.box(Vector3(.191,.137,.272),Vector3(.204,.084,.004),_tint(Color("cebf8d")))
	_all.box(Vector3(.136,.137,.275),Vector3(.054,.06,.004),orchard)
	_all.bar(Vector3(.179,.152,.274),Vector3(.266,.152,.274),.008,old)

func _apple(pos: Vector3) -> void:
	pos.y = _rand(-.007,.008)
	_piece(pos,Basis.from_euler(Vector3(_rand(-.6,.6),_rand(.0,TAU),_rand(-.63,.63))))
	var paint := _tint(Color(APPLES[_rng.randi_range(0, APPLES.size()-1)]))
	var r := _rand(.038,.049)
	var prev := Vector3.RIGHT*r
	for k in range(1,9):
		var next := Vector3(cos(k*PI*.25)*r,.0,sin(k*PI*.25)*r)
		var crown := Vector3.UP*r*.81
		_all.quad(prev*.61+crown,next*.61+crown,next,prev,paint)
		_all.quad(prev,next,next*.66-crown,prev*.66-crown,paint)
		_all.quad(prev*.09+crown*.74,next*.09+crown*.74,next*.61+crown,prev*.61+crown,paint)
		prev = next
	_all.bar(Vector3.UP*r*.61,Vector3(.007,r*1.18,.0),.006,_tint(BARK))

func _branch(base: Vector3, yaw: float, length: float) -> void:
	_piece(base,Basis(Vector3.UP,yaw))
	var start := Vector3(-length*.46,.009,.0)
	_all.rod(start,start+Vector3.RIGHT*.012,.052,_tint(CUT),7)
	for i in range(5):
		var tip := start+Vector3(.20*length,_rand(-.024,.067),_rand(-.13,.13))
		var radius := .054-i*.008
		_all.rod(start,tip,radius,_tint(BARK),7,radius-.007)
		if i>0:
			var twig := tip+Vector3(.126,_rand(.063,.155),_rand(.16,.396)*(-1. if i%2 else 1.))
			_all.rod(tip,twig,radius*.53,_tint(BARK),5,.008)
			_all.rod(tip.lerp(twig,.68),twig+Vector3(.11,.027,.03),.008,_tint(BARK),4,.002)
		start = tip

func _leaves(center: Vector3) -> void:
	for k in range(27):
		var pos := center+Vector3(_rand(-.68,.68),_rand(.003,.012),_rand(-.24,.24))*_rand(.45,1.46)
		_piece(pos,Basis(Vector3.UP,_rand(.0,TAU)))
		var leaf := _tint(Color(LEAVES[_rng.randi_range(0,LEAVES.size()-1)]))
		var w := _rand(.028,.059)
		var l := _rand(.042,.113)
		_all.quad(Vector3(-l,.0,.0),Vector3(-.016,.007,-w),
				Vector3(l,.017,.008),Vector3(-.011,.012,w),leaf)
