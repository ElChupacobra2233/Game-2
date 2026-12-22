extends SceneTree
## Surveys what stands in the flood, for the water to know where it touches
## something and where the wind does not reach. Writes storm/flood_survey.png:
##
##   R      root of the distance to the nearest thing at the waterline, 0 to 2.5 m
##   G, B   the way out from it, east and south
##   A      share of the wind that is left behind drums, truck, booth and station
##
## and storm/rain_tops.gd, places on top of things near the windows where the
## rain finds something hard to strike.
##
## godot --headless --path game -s ../tools/storm/survey.gd
##
## Run it again, and import, after anything that stands in the water has moved.
## Area and wind are the same as in storm/flood.gdshaderinc.
const AREA := Rect2(-18.,-24.,36.,42.)
const WIND := Vector2(.869,.495)
const SIZE := 1024
const REACH := 2.5	# metres
const TOUCH := 1.		# Up to here every length of waterline is asked.
const WIDE := 256		# Beyond, the way is handed on from place to place.
const STAGES := [-.40,-.24,-.08]	# The flood rises. What it meets changes.
const COARSE := 192
const STATION := Rect2(-3.7,-1.7,7.4,9.76)
# Flat cut-outs of trees, reeds and hills, not a place where anything stands.
const FLAT := ["Second growth","Drowned brush","Winter twigs","South lines","High bench","Cascade foothills"]
# Seen from the windows and the south door, not farther off than a burst shows.
const TOPS := {Rect2(-9.6,-10.4,13.2,8.4):170,Rect2(4.4,-9.2,6.4,6.2):150,Rect2(-13.4,-3.,9.4,6.6):120,Rect2(-5.2,10.2,10.4,7.6):100}

var _near := PackedFloat32Array()
var _out := PackedVector2Array()
var _tall := PackedFloat32Array()
var _low := PackedFloat32Array()

func _init() -> void: run.call_deferred()

func run() -> void:
	var weather = load("res://storm/storm.gd").new()
	root.add_child(weather)
	weather.sync({"time":0.,"rain":.75,"power":true})
	await process_frame
	_near.resize(SIZE*SIZE)
	_near.fill(REACH)
	_out.resize(SIZE*SIZE)
	_tall.resize(COARSE*COARSE)
	_low.resize(COARSE*COARSE)
	_low.fill(9.)
	var stands := {}
	for twin: MeshInstance3D in weather._twins: stands[twin.mesh] = true
	var cuts := 0
	for item: MeshInstance3D in weather._scenery.find_children("*","MeshInstance3D",true,false):
		if weather._twins.has(item) or not stands.has(item.mesh) or str(item.name) in FLAT: continue
		var faces: PackedVector3Array = item.mesh.get_faces()
		var pose: Transform3D = weather._scenery.global_transform.affine_inverse()*item.global_transform
		var before := cuts
		for i in range(0,faces.size(),3):
			var a := pose*faces[i]
			var b := pose*faces[i+1]
			var c := pose*faces[i+2]
			var box := Rect2(a.x,a.z,0.,0.).expand(Vector2(b.x,b.z)).expand(Vector2(c.x,c.z))
			if not AREA.grow(TOUCH).intersects(box.grow(.001)): continue
			_raise(a,b,c)
			_roof(a,b,c)
			for level: float in STAGES: cuts += _slice(a,b,c,level)
		print("%-26s %d cuts" % [item.name,cuts-before])
	_scatter()
	_wall()
	_spread()
	var lee := _lee()
	var image := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var i := y*SIZE+x
			var way := _out[i].normalized()*.5+Vector2(.5,.5)
			image.set_pixel(x,y,Color(sqrt(_near[i]/REACH),way.x,way.y,maxf(.02,_soft(lee,(x+.5)/SIZE,(y+.5)/SIZE))))
	image.save_png("res://storm/flood_survey.png")
	quit()

func _slice(a: Vector3, b: Vector3, c: Vector3, level: float) -> int:
	var ends: Array[Vector2] = []
	for edge: Array in [[a,b],[b,c],[c,a]]:
		var p: Vector3 = edge[0]
		var q: Vector3 = edge[1]
		if (p.y<level)==(q.y<level): continue
		var cut := p.lerp(q,(level-p.y)/(q.y-p.y))
		ends.append(Vector2(cut.x,cut.z))
	if ends.size()<2: return 0
	_mark(ends[0],ends[1])
	return 1

## Puts one length of waterline on the map.
func _mark(a: Vector2, b: Vector2) -> void:
	var cell := AREA.size/SIZE
	var low := (a.min(b)-AREA.position-Vector2.ONE*TOUCH)/cell
	var high := (a.max(b)-AREA.position+Vector2.ONE*TOUCH)/cell
	var along := b-a
	var long := maxf(along.length_squared(),1e-9)
	for y in range(maxi(0,int(low.y)),mini(SIZE,int(high.y)+1)):
		for x in range(maxi(0,int(low.x)),mini(SIZE,int(high.x)+1)):
			var p := AREA.position+(Vector2(x,y)+Vector2(.5,.5))*cell
			var away := p-(a+along*clampf((p-a).dot(along)/long,0.,1.))
			var i := y*SIZE+x
			if away.length()<minf(_near[i],TOUCH):
				_near[i] = away.length()
				_out[i] = away

## Hands the nearest place at a waterline on to where none is within a metre.
func _spread() -> void:
	var from := PackedVector2Array()
	from.resize(WIDE*WIDE)
	from.fill(Vector2.INF)
	var step := SIZE/WIDE
	var cell := AREA.size/WIDE
	for y in WIDE:
		for x in WIDE:
			var i := (y*step+step/2)*SIZE+x*step+step/2
			if _near[i]<TOUCH: from[y*WIDE+x] = AREA.position+(Vector2(x*step+step/2,y*step+step/2)+Vector2(.5,.5))*AREA.size/SIZE-_out[i]
	for jump: int in [16,8,4,2,1]:
		var last := from.duplicate()
		for y in WIDE:
			for x in WIDE:
				var p := AREA.position+(Vector2(x,y)+Vector2(.5,.5))*cell
				var best := p.distance_squared_to(last[y*WIDE+x]) if last[y*WIDE+x].is_finite() else INF
				for dy: int in [-jump,0,jump]:
					for dx: int in [-jump,0,jump]:
						if x+dx<0 or y+dy<0 or x+dx>=WIDE or y+dy>=WIDE: continue
						var other := last[(y+dy)*WIDE+x+dx]
						if not other.is_finite(): continue
						var d := p.distance_squared_to(other)
						if d<best:
							best = d
							from[y*WIDE+x] = other
	for y in SIZE:
		for x in SIZE:
			var i := y*SIZE+x
			if _near[i]<TOUCH: continue
			var there := from[(y/step)*WIDE+x/step]
			if not there.is_finite(): continue
			var away := AREA.position+(Vector2(x,y)+Vector2(.5,.5))*AREA.size/SIZE-there
			if away.length()<_near[i]:
				_near[i] = away.length()
				_out[i] = away

## How high things stand over the water, on a coarse grid for the wind.
func _raise(a: Vector3, b: Vector3, c: Vector3) -> void:
	if maxf(a.y,maxf(b.y,c.y))<-.35: return
	var steps := clampi(int(maxf(a.distance_to(b),maxf(b.distance_to(c),c.distance_to(a)))/.12)+1,1,40)
	for i in steps+1:
		for j in steps+1-i:
			var p := a+(b-a)*(float(i)/steps)+(c-a)*(float(j)/steps)
			var at := (Vector2(p.x,p.z)-AREA.position)/AREA.size*COARSE
			if at.x<0. or at.y<0. or at.x>=COARSE or at.y>=COARSE: continue
			var k := int(at.y)*COARSE+int(at.x)
			_tall[k] = maxf(_tall[k],minf(p.y+.3,2.6))
			_low[k] = minf(_low[k],p.y)

## Faces that lie open to the sky, by the part of the lot they are in.
var _roofs := {}

func _roof(a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c-a).cross(b-a)
	var flat := absf(n.y)*.5
	if flat<.00002 or absf(n.normalized().y)<.45: return
	var middle := (a+b+c)/3.
	if middle.y<-.34 or middle.y>2.9: return
	for area: Rect2 in TOPS:
		if not area.has_point(Vector2(middle.x,middle.z)): continue
		if not _roofs.has(area): _roofs[area] = []
		_roofs[area].append([a,b,c,flat])

func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40411
	var lines: Array[String] = []
	for area: Rect2 in TOPS:
		var faces: Array = _roofs.get(area,[])
		var total := 0.
		for face: Array in faces: total += face[3]
		var left: int = TOPS[area]
		var tries := 0
		while left>0 and total>0. and tries<TOPS[area]*40:
			tries += 1
			var pick := rng.randf()*total
			var k := 0
			while k<faces.size()-1 and pick>faces[k][3]:
				pick -= faces[k][3]
				k += 1
			var u := rng.randf()
			var v := rng.randf()
			if u+v>1.:
				u = 1.-u
				v = 1.-v
			var p: Vector3 = faces[k][0]+(faces[k][1]-faces[k][0])*u+(faces[k][2]-faces[k][0])*v
			if _covered(p,faces): continue
			lines.append("\t%.3f,%.3f,%.3f," % [p.x,p.y,p.z])
			left -= 1
	var file := FileAccess.open("res://storm/rain_tops.gd",FileAccess.WRITE)
	file.store_string("extends RefCounted\n## Written by tools/storm/survey.gd. Places that lie open to the rain, x y z.\n\nconst AT: Array[float] = [\n"+"\n".join(lines)+"\n]\n")
	print("%d places for the rain to strike" % lines.size())

func _covered(p: Vector3, faces: Array) -> bool:
	for face: Array in faces:
		if maxf(face[0].y,maxf(face[1].y,face[2].y))<p.y+.02: continue
		var hit = Geometry3D.ray_intersects_triangle(p+Vector3.UP*.012,Vector3.UP,face[0],face[1],face[2])
		if hit!=null: return true
	return false

func _wall() -> void:
	var a := STATION.position
	var b := STATION.end
	for side: Array in [[a,Vector2(b.x,a.y)],[Vector2(b.x,a.y),b],[b,Vector2(a.x,b.y)],[Vector2(a.x,b.y),a]]: _mark(side[0],side[1])
	for y in COARSE:
		for x in COARSE:
			if STATION.has_point(AREA.position+(Vector2(x,y)+Vector2(.5,.5))/COARSE*AREA.size): _tall[y*COARSE+x] = 3.

## The wind shakes a little to either side. A thing shelters some eight times
## its height.
func _lee() -> PackedFloat32Array:
	# Crowns and lamp heads are high over the water and shelter nothing.
	for k in COARSE*COARSE:
		if _low[k]>.35 and _tall[k]<2.9: _tall[k] = 0.
	var left := PackedFloat32Array()
	left.resize(COARSE*COARSE)
	for y in COARSE:
		for x in COARSE:
			var p := AREA.position+(Vector2(x,y)+Vector2(.5,.5))/COARSE*AREA.size
			var lost := 0.
			for turn in 13:
				var way := -WIND.normalized().rotated((turn-6)*.045)
				var most := 0.
				for k in 44:
					var s := .10+.26*k
					var at := (p+way*s-AREA.position)/AREA.size*COARSE
					if at.x<0. or at.y<0. or at.x>=COARSE or at.y>=COARSE: break
					var tall := _tall[int(at.y)*COARSE+int(at.x)]
					if tall>0.: most = maxf(most,minf(1.,tall/.5)*exp(-s/(5.*tall)))
				lost += most/13.
			# Air is slow in front of a wall as well.
			var gap := (p-p.clamp(STATION.position,STATION.end)).length()
			left[y*COARSE+x] = (1.-.85*lost)*(1.-.62*exp(-gap*gap/2.6))
	for pass_ in 2:
		var from := left.duplicate()
		for y in range(1,COARSE-1):
			for x in range(1,COARSE-1):
				var i := y*COARSE+x
				left[i] = .25*from[i]+.125*(from[i-1]+from[i+1]+from[i-COARSE]+from[i+COARSE])+.0625*(from[i-COARSE-1]+from[i-COARSE+1]+from[i+COARSE-1]+from[i+COARSE+1])
	return left

func _soft(grid: PackedFloat32Array, u: float, v: float) -> float:
	var x := clampf(u*COARSE-.5,0.,COARSE-1.001)
	var y := clampf(v*COARSE-.5,0.,COARSE-1.001)
	var i := int(y)*COARSE+int(x)
	return lerpf(lerpf(grid[i],grid[i+1],fmod(x,1.)),lerpf(grid[i+COARSE],grid[i+COARSE+1],fmod(x,1.)),fmod(y,1.))
