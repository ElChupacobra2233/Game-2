extends SceneTree
## Bake the paper under the moving receiver cord. Project the actual folded
## triangles onto the desk, including the portion which hangs over the edge.
const OUTPUT := "res://desk/lead_folds.png"
const CHART := preload("res://art/desk_map.gd")
const CORNER := Vector2(-.96,-.04)
const DENSITY := 400.
const WIDTH := 400
const HEIGHT := 296
const RADIUS := .01242
const MARGIN := .00175
const REACH := 31

var surface := PackedFloat32Array()

func _init() -> void:
	call_deferred("run")

func mark(a: Vector3, b: Vector3, c: Vector3) -> void:
	var xz := Vector2(a.x,a.z)
	var u := Vector2(b.x,b.z)-xz
	var v := Vector2(c.x,c.z)-xz
	var det := u.cross(v)
	if absf(det)<.00001: return
	var lo := xz+Vector2.ZERO.min(u).min(v)
	var hi := xz+Vector2.ZERO.max(u).max(v)
	for z in range(ceili(lo.y),floori(hi.y)+1):
		for x in range(ceili(lo.x),floori(hi.x)+1):
			var at := Vector2(x,z)-xz
			var s := at.cross(v)/det
			var t := u.cross(at)/det
			if s<-.000001 or t<-.000001 or s+t>1.000001: continue
			var y := a.y+(b.y-a.y)*s+(c.y-a.y)*t
			var id := z*WIDTH+x
			surface[id] = maxf(y,surface[id])

# Roll a conservative, rounded profile over the chart so a thick coil
# can cross a crease without cutting through either face of the paper.
# The upper parabolic bound of a sphere separates into two short passes.
func sweep(src: PackedFloat32Array, step: int, count: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(src.size())
	var fall := 1./(2.*RADIUS*DENSITY*DENSITY)
	for i in src.size():
		if src[i]<=.0: continue
		var x := int(i/step)%count
		for j in range(maxi(-REACH,-x),mini(REACH,count-1-x)+1):
			var k := i+j*step
			out[k] = maxf(out[k],src[i]-j*j*fall)
	return out

# Extend the shadow height one texel past the ragged perimeter.
# Otherwise bilinear filtering pulls the outermost contact under the page.
func shade(i: int) -> float:
	if surface[i]>.0: return surface[i]
	if i<=WIDTH or i>=surface.size()-WIDTH-1: return .0
	var near := .0
	var count := 0
	for offset in [-WIDTH-1,-WIDTH,-WIDTH+1,-1,1,WIDTH-1,WIDTH,WIDTH+1]:
		var h := surface[i+offset]
		if h>.0:
			near += h
			count += 1
	return near/count if count>0 else .0

func run() -> void:
	var survey := CHART.new()
	survey.layout()
	root.add_child(survey)
	var points := PackedVector3Array()
	surface.resize(WIDTH*HEIGHT)
	for point in survey.vertices:
		var p: Vector3 = survey.to_global(point)
		var xz := (Vector2(p.x,p.z)-CORNER)*DENSITY-Vector2.ONE*.5
		if xz.x<1. or xz.y<1. or xz.x>=WIDTH-1 or xz.y>=HEIGHT-1:
			push_error("Folded map moved outside the cable grid")
			quit(1)
			return
		points.append(Vector3(xz.x,p.y,xz.y))
	for z in CHART.ROWS:
		for x in CHART.COLUMNS:
			var i := z*CHART.STRIDE+x
			var j := i+CHART.STRIDE
			mark(points[i],points[i+1],points[j])
			mark(points[j],points[i+1],points[j+1])
	var heights := sweep(sweep(surface,1,WIDTH),WIDTH,HEIGHT)
	var image := Image.create(WIDTH,HEIGHT,false,Image.FORMAT_RGB8)
	var covered := 0
	for i in heights.size():
		if surface[i]>.0: covered += 1
		# Encode the upper guide at 16-bit precision. Leave a third
		# channel for the shadow where the sheet lies on the oak.
		var h := heights[i]+RADIUS+MARGIN
		var bits := clampi(roundi(h*(65535./.84)),0,65535)
		var paper := clampi(roundi((shade(i)-CHART.ORIGIN.y)*(255./.032)),0,255)
		image.set_pixel(i%WIDTH,int(i/WIDTH),Color8(bits>>8,bits&255,paper))
	print("Folded guide / ",covered," surface points / ",points.size()," original vertices")
	if "--check" in OS.get_cmdline_user_args():
		var previous := Image.new()
		var same := previous.load_png_from_buffer(FileAccess.get_file_as_bytes(OUTPUT))==OK and previous.get_data()==image.get_data()
		if not same: push_error("Rebuild lead_folds.png after changing the survey geometry")
		quit(int(not same))
	else:
		quit(int(image.save_png(OUTPUT)!=OK))
