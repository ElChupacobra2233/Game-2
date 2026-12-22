extends "res://storm/batch.gd"
## Quads for the country beyond the lot: sheets that fade towards one end, and
## the plates tools/storm/land/stand.py baked, set up to face the station.

static var _index := {}
var _stood: Array = []

## Where a plate is on its sheet and how large the thing on it is.
static func plate(label: String) -> Array:
	if _index.is_empty():
		_index = JSON.parse_string(FileAccess.get_file_as_string("res://storm/land_plates.json"))
	return _index[label]

func fade(a: Vector3, b: Vector3, c: Vector3, d: Vector3, first: Color, last: Color) -> void:
	var n := (c-a).cross(b-a).normalized()
	_point(a,n,first,Vector2(0.,0.))
	_point(b,n,last,Vector2(1.,0.))
	_point(c,n,last,Vector2(1.,1.))
	_point(a,n,first,Vector2(0.,0.))
	_point(c,n,last,Vector2(1.,1.))
	_point(d,n,first,Vector2(0.,1.))

## A square that faces south round a lamp, reach metres to each side. The shader
## finds that in UV2.x and works in metres.
func glow(p: Vector3, reach: float, color: Color) -> void:
	_st.set_uv2(Vector2(reach,0.))
	var x := Vector3.RIGHT*reach
	var y := Vector3.UP*reach
	quad(p-x+y,p+x+y,p+x-y,p-x-y,color)

## Stand a plate on its foot, tall metres high. lean is where its top goes. A
## flipped plate says so in its green, so its bright side stays on the right
## hand of the light. Nothing is drawn before raise().
func stand(label: String, foot: Vector3, tall: float, flip := false, lean := Vector3.ZERO, tint := .5, turn := 0.) -> void:
	_stood.append([Vector2(foot.x,foot.z).length(),label,foot,tall,flip,lean,tint,turn])

## Draw them from the far ones to the near ones, the order they are blended in.
func raise() -> void:
	_stood.sort_custom(func(a: Array, b: Array) -> bool: return a[0]>b[0])
	for s: Array in _stood: _raise(s[1],s[2],s[3],s[4],s[5],s[6],s[7])
	_stood.clear()

func _raise(label: String, foot: Vector3, tall: float, flip: bool, lean: Vector3, tint: float, turn: float) -> void:
	var it := plate(label)
	var size: float = tall/(it[6]-.35)
	var side := Vector3(-foot.z,0.,foot.x).normalized().rotated(Vector3.UP,turn)
	var half: float = it[5]*.5*size
	var middle: Vector3 = foot+side*(it[7]*size*(-1. if flip else 1.))+Vector3.DOWN*(.35*size)
	var top: Vector3 = middle+Vector3.UP*(it[6]*size)+lean
	var a: float = it[1]+(it[3] if flip else 0.)
	var b: float = it[1]+(0. if flip else it[3])
	var n := -Vector3(foot.x,0.,foot.z).normalized()
	var low := Color(tint,1. if flip else 0.,0.)
	var high := Color(tint,1. if flip else 0.,1.)
	for corner: Array in [[top-side*half,high,Vector2(a,it[2])],[top+side*half,high,Vector2(b,it[2])],[middle+side*half,low,Vector2(b,it[2]+it[4])],
			[top-side*half,high,Vector2(a,it[2])],[middle+side*half,low,Vector2(b,it[2]+it[4])],[middle-side*half,low,Vector2(a,it[2]+it[4])]]:
		_point(corner[0],n,corner[1],corner[2])
