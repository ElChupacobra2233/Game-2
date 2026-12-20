extends Control
## Transparent route pencil laid directly on the road index, below the player's
## thumbtacks. Geometry uses the same 3,000 × 2,000 survey plate as tools/map/roads.py.
## The lanes on this sheet describe the November road check, not live traffic.
const GRIDS := ["E1", "E2", "E4", "D2"]
const DESCRIPTIONS := {
	"E1":"Climb north from School Turn. Cross the dam in single file, then bear south to the Grange.",
	"E2":"From School Turn, follow the highway east past the rail gate to the Grange.",
	"E4":"Turn south past Dispatch. Barricades stop traffic at the west end of the bridge.",
	"D2":"On foot from Fire 2 to Pine Rest. Allow six minutes on the pipe catwalk."
}
const PLATE := Vector2(3000,2000)
const SCHOOL := [Vector2(495,951),Vector2(495,1000),Vector2(715,1000)]
const NORTH := [
	Vector2(715,1000),Vector2(695,835),Vector2(804,706),Vector2(819,593),Vector2(918,535),
	Vector2(1020,554),Vector2(1146,469),Vector2(1402,468),Vector2(1642,468),Vector2(1840,458),
	Vector2(2040,566),Vector2(2206,562),Vector2(2305,640),Vector2(2254,731),Vector2(2384,838),Vector2(2390,1000)
]
const INK := {"E1":Color("183f7b"),"E2":Color("833155"),"E4":Color("982b1e"),"D2":Color("8b461a")}

var route := "":
	set(value):
		route = value if value in GRIDS else ""
		queue_redraw()

func _init(code:String="") -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	route = code

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)

static func grid_box(code:String) -> Rect2:
	if code not in GRIDS: return Rect2()
	return Rect2(100+350*(code.unicode_at(0)-65),260+390*(int(code[1])-1),350,390)

static func high_road() -> PackedVector2Array:
	# Match the Catmull-Rom bends in the printed survey to within one dot.
	var path := PackedVector2Array()
	for i in NORTH.size()-1:
		var a:Vector2=NORTH[i]
		var b:Vector2=NORTH[i+1]
		for j in 12:
			path.append(a.cubic_interpolate(b,NORTH[maxi(0,i-1)],NORTH[mini(i+2,NORTH.size()-1)],j/12.0))
	path.append(NORTH.back())
	return path

static func strokes(code:String) -> Array[PackedVector2Array]:
	# The gaps expose symbols already on the paper, including the railroad
	# crossbuck, the sheriff's office and the station. Stop at the barricade.
	var paths:Array[PackedVector2Array] = []
	if code not in GRIDS: return paths
	if code!="D2": paths.append(PackedVector2Array(SCHOOL))
	match code:
		"E1":
			var north:=high_road()
			north.append(Vector2(2220,1000))
			paths.append(north)
		"E2":
			paths.append(PackedVector2Array([Vector2(715,1000),Vector2(1134,1000)]))
			paths.append(PackedVector2Array([Vector2(1216,1000),Vector2(2220,1000)]))
		"E4":
			paths.append(PackedVector2Array([Vector2(715,1000),Vector2(715,1168)]))
			paths.append(PackedVector2Array([Vector2(715,1248),Vector2(715,1296)]))
			paths.append(PackedVector2Array([Vector2(715,1383),Vector2(715,1508),Vector2(1554,1508)]))
		"D2":
			paths.append(PackedVector2Array([Vector2(1438,779),Vector2(1877,765)]))
	return paths

func _crosshair(box:Rect2,ink:Color) -> void:
	# The margins remain legible at normal desk distance. The overlay doesn't
	# put a false pin in the destination cell or cover its place names.
	for x in [-1,1]:
		for y in [-1,1]:
			var corner:=box.get_center()+box.size*Vector2(x,y)*.5
			draw_polyline(PackedVector2Array([corner-Vector2(33*x,0),corner,corner-Vector2(0,33*y)]),Color(ink,.45),5,true)
	for point in [Vector2(box.get_center().x,228),Vector2(65,box.get_center().y)]:
		draw_arc(point,28,.12,TAU+.32,32,ink,5,true)
		draw_arc(point+Vector2(2,-3),31,.7,5.7,25,Color(ink,.55),2,true)

func _point(at:Vector2,forward:Vector2,ink:Color) -> void:
	var side:=forward.orthogonal()
	var arrow:=PackedVector2Array([at-forward*24+side*16,at,at-forward*25-side*16])
	draw_polyline(arrow,Color("fff5d5"),16,true)
	draw_polyline(arrow,ink,9,true)

func _trace(path:PackedVector2Array,ink:Color) -> void:
	draw_polyline(path,Color(ink,.13),48,true)
	draw_polyline(path,Color(ink,.27),39,true)
	var broken:=PackedVector2Array()
	var remaining:=0.0
	for i in path.size()-1:
		var diff:=path[i+1]-path[i]
		var tangent:=diff.normalized()
		while remaining<diff.length():
			var point:=path[i]+tangent*remaining
			var offset:=1.45*sin(point.x*.081+point.y*.053)+.7*cos(point.x*.124-point.y*.157)
			broken.append(point+tangent.orthogonal()*offset)
			remaining+=7.
		remaining-=diff.length()
	broken.append(path[-1])
	draw_polyline(broken,ink,7,true)

func _draw() -> void:
	if route not in GRIDS: return
	var ink:Color=INK[route]
	draw_set_transform(Vector2.ZERO,0,size/PLATE)
	_crosshair(grid_box(route),ink)
	for stroke in strokes(route):
		_trace(stroke,ink)
	match route:
		"E1":
			_point(Vector2(765,747),Vector2(.72,-.69),ink)
			_point(Vector2(1570,468),Vector2.RIGHT,ink)
			_point(Vector2(2295,620),Vector2(.61,.79),ink)
			_point(Vector2(2392,931),Vector2.DOWN,ink)
		"E2":
			for x in [897,1500,2090]: _point(Vector2(x,1000),Vector2.RIGHT,ink)
		"E4":
			_point(Vector2(715,1126),Vector2.DOWN,ink)
			_point(Vector2(1045,1508),Vector2.RIGHT,ink)
			_point(Vector2(1338,1508),Vector2.RIGHT,ink)
			for x in [1542,1559]:
				draw_line(Vector2(x,1477),Vector2(x,1538),ink,9,true)
		"D2":
			# Opposing boot treads distinguish the walking route without colour.
			for i in 10:
				var foot:=Vector2(1463+i*42,778-i*1.33+(-14 if i%2==0 else 14))
				draw_line(foot-Vector2(10,0),foot+Vector2(6,0),ink,10,true)
				draw_circle(foot+Vector2(15,0),5,ink)
			_point(Vector2(1864,766),Vector2.RIGHT,ink)
