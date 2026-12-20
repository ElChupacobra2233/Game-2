extends RefCounted
## Elliptical garment sections for the two figures seen through the rain.

const Batch = preload("res://storm/batch.gd")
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
