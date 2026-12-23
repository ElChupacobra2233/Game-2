extends Node3D
## A county road along a curve: two lanes, gravel, ditch or bank, and the timber on
## both sides. It is cut into pieces of 24 metres that fit together wherever the
## curve goes, so a short road is there at once and a long one is laid ahead of the
## car and taken up behind it.
##
##	var road = air.road([Vector3(0,0,20),Vector3(2,0,-20),Vector3(14,1,-60)])
##	road.at(35.)			# where the road is after 35 metres: a Transform3D that looks along it
##	road.beside(35.,4.6)	# a point 4.6 metres to the right of its middle, on the ground
##	road.near(here())		# how far along it somebody stands, and how far to the side

const PIECE := 24.
const ROW := 2.
## The columns of its mesh, metres from the middle.
const COLUMNS := [0.,1.6,3.05,3.5,4.1,4.8,5.3,5.8,6.3,6.8,7.3,7.9,8.8,10.4,13.,17.,22.]
const LEFT := 0
const RIGHT := 1

var air
var line := Curve3D.new()
var length := 0.
## What lies beside it: "ditch", "bank", "flat", "drop". Left, right.
var sides := ["ditch","ditch"]
var options := {}
var material: ShaderMaterial
var pieces := {}		# Number of a piece: its node.
var spots: Array[Dictionary] = []	# Turnouts, mouths of other roads, bare ground.
var _seed := 0
var _shapes := {}

## Points are the middle of the road, from start to end, in the place's own metres.
func lay(from_air, points: Array, options_ := {}) -> void:
	air = from_air
	options = {"left":"ditch","right":"ditch","lines":2,"edges":true,"faded":.45,"timber":true,"walked":true,"stream":false,"traffic":1.,"mud":.0,"open":.62}.merged(options_,true)
	sides = [options.left,options.right]
	_seed = hash(points)
	for i in points.size():
		var before: Vector3 = points[maxi(0,i-1)]
		var after: Vector3 = points[mini(points.size()-1,i+1)]
		var way := (after-before)
		var reach: float = way.length()
		var here: Vector3 = points[i]
		way = way/maxf(reach,.001)
		var back := here.distance_to(before)*.36
		var ahead := here.distance_to(after)*.36
		line.add_point(here,-way*back,way*ahead)
	line.bake_interval = .5
	length = line.get_baked_length()
	material = air.finish("road",{"tiles":air.AIR+"ground_tiles.webp","reliefs":air.AIR+"ground_relief.webp","weather":air.AIR+"noise.png",
		"ring":air.STORM+"flood_ring.png","centre":int(options.lines),"edges":options.edges,"faded":options.faded})
	var mirror: ShaderMaterial = air.finish("road_mirror",{"tiles":air.AIR+"ground_tiles.webp","reliefs":air.AIR+"ground_relief.webp","weather":air.AIR+"noise.png",
		"ring":air.STORM+"flood_ring.png"},-9)
	material.next_pass = mirror
	if not options.stream: show_from(0.,length)

# Where things are. -----------------------------------------------------------

## The middle of the road after so many metres. -z looks along it, x to its right.
func at(d: float) -> Transform3D:
	var here := line.sample_baked(clampf(d,0.,length),true)
	var a := line.sample_baked(clampf(d-.6,0.,length),true)
	var b := line.sample_baked(clampf(d+.6,0.,length),true)
	var way := (b-a).normalized() if b.distance_to(a)>.01 else Vector3.FORWARD
	var right := way.cross(Vector3.UP).normalized()
	return Transform3D(Basis(right,right.cross(way).normalized(),-way),here)

## A point on the ground beside the middle, right of it if side is more than 0.
func beside(d: float, side: float) -> Vector3:
	var pose := at(d)
	var level := Vector3(pose.basis.x.x,0.,pose.basis.x.z).normalized()
	return pose.origin+level*side+Vector3.UP*section(side,d)

## The bearing of something that stands beside the road and looks at whoever comes
## along it. With back false it looks the way they go.
func facing(d: float, back := true) -> float:
	var way := -at(d).basis.z
	return wrapf(atan2(way.x,way.z)+(PI if back else 0.),-PI,PI)

## The bearing of something on that side which looks across the road: a mailbox, a
## pole with a lamp.
func across(d: float, side: float) -> float:
	return wrapf(facing(d)+(PI/2. if side<0. else -PI/2.),-PI,PI)

## Metres along the road and metres to the right of its middle.
func near(p: Vector3) -> Vector2:
	var d := line.get_closest_offset(p)
	var pose := at(d)
	return Vector2(d,(p-pose.origin).dot(pose.basis.x))

# What it looks like. ---------------------------------------------------------

## A turnout, a drive or the mouth of another road: from here to there along the
## road, on one side, so many metres of level ground wide. Of is what it is made of.
func turnout(from: float, to: float, side: int, wide := 4., of := "gravel") -> void:
	spots.append({"from":from,"to":to,"side":side,"wide":wide,"of":of})
	_again(from,to)

## Water, mud or a dip in the road from here to there: deep metres in the middle.
func dip(from: float, to: float, deep := .5) -> void:
	spots.append({"from":from,"to":to,"side":-1,"wide":0.,"deep":deep,"of":""})
	_again(from,to)

func _again(from: float, to: float) -> void:
	for k: int in pieces.keys():
		if (k+1)*PIECE>from-8. and k*PIECE<to+8.:
			pieces[k].free()
			pieces.erase(k)
			_piece(k)

func _rough(x: float, y: float) -> float:
	return sin(x*1.1+sin(y*.7)*1.3)*.5+sin(y*1.7+x*.6+2.)*.3+sin(x*2.9-y*2.3)*.2

## How far from the edge of the asphalt the sod breaks off over a bank.
func brink(d: float, side: float) -> float:
	return 3.95+.26*sin(d*.47+side)+.14*sin(d*1.13+2.*side)

## How high the ground lies over the middle of the road, side metres to the right.
func section(side: float, d: float) -> float:
	var a := absf(side)
	var h := -.021*minf(a,3.4)
	var k := RIGHT if side>0. else LEFT
	var level := 0.
	for spot in spots:
		if spot.has("deep"):
			var mid: float = (spot.from+spot.to)*.5
			h -= spot.deep*(1.-smoothstep(0.,1.,absf(d-mid)/maxf(.1,(spot.to-spot.from)*.5)))
		elif spot.side==k:
			var there := smoothstep(spot.from-2.5,spot.from+1.5,d)*(1.-smoothstep(spot.to-1.5,spot.to+2.5,d))
			level = maxf(level,there*(1.-smoothstep(3.4+spot.wide,5.2+spot.wide,a)))
	if a<=3.4: return h
	var out := a-3.4
	var beside_ := 0.
	var wave := _rough(side*.6+d*.05,d*.21)
	match sides[k]:
		"ditch":
			beside_ = -.05*minf(out,1.1)
			beside_ -= .60*smoothstep(1.1,2.5,out)
			beside_ += (.72+.25*wave)*smoothstep(3.2,5.2,out)
			beside_ += .05*maxf(0.,out-5.2)
		"bank":
			# Earth that has slid lies at the foot of the cut, over it the face is steep.
			var foot := brink(d,side)-1.45
			beside_ = -.05*minf(out,.9)-.22*smoothstep(.9,1.6,out)
			beside_ += (1.9+.45*wave)*(.20*smoothstep(1.6,foot+.45,out)+.70*smoothstep(foot,foot+1.45,out)+.10*smoothstep(foot+1.2,foot+2.8,out))+.16*maxf(0.,out-5.6)
		"drop":
			beside_ = -.05*minf(out,1.2)-2.6*smoothstep(1.3,8.,out)-.10*maxf(0.,out-8.)
		_:
			beside_ = -.04*minf(out,2.5)
	beside_ += wave*.16*smoothstep(2.2,6.,out)
	return h+lerpf(beside_,-.035*out,level)

func _stuff(side: float, d: float) -> Array:
	# cracked, gravel, mud, grass, leaves, concrete, traffic, lines
	var a := absf(side)
	var k := RIGHT if side>0. else LEFT
	var wave := _rough(side*.9,d*.37)
	var gravel := smoothstep(3.25,3.75,a)*(1.-smoothstep(4.3,5.1+.4*wave,a))
	var cracked := smoothstep(2.7,3.3,a)*(1.-gravel)*(1.-smoothstep(3.4,3.8,a))
	var grass := smoothstep(4.3,5.1+.4*wave,a)*(1.-smoothstep(7.4+wave,10.+wave,a))
	var leaves := smoothstep(7.4+wave,10.+wave,a)
	var mud := 0.
	if sides[k]=="ditch":
		mud = smoothstep(5.2,5.9,a)*(1.-smoothstep(6.4,7.2,a))*.9
		grass *= 1.-mud
	elif sides[k]=="bank":
		# A cut: bare earth that slides, dead grass hanging over its edge.
		mud = smoothstep(4.6,5.6,a)*(1.-smoothstep(brink(d,side)+3.45,brink(d,side)+3.95,a))*(.86+.14*wave)
		grass *= (1.-mud)*.8
	var lines := 1.
	for spot in spots:
		if spot.has("deep") or spot.side!=k: continue
		var there := smoothstep(spot.from-1.5,spot.from+1.,d)*(1.-smoothstep(spot.to-1.,spot.to+1.5,d))
		var on: float = there*(1.-smoothstep(3.2+spot.wide,4.4+spot.wide,a))*smoothstep(3.1,3.5,a)
		if a>3.: lines *= 1.-there
		cracked *= 1.-on
		mud *= 1.-on
		grass *= 1.-on
		leaves *= 1.-on
		gravel = lerpf(gravel,1. if spot.of=="gravel" else 0.,on)
		if spot.of=="mud": mud += on
		if spot.of=="cracked": cracked += on
	return [cracked,gravel,mud,grass,leaves,0.,1.-smoothstep(3.3,4.5,a),lines]

# Its pieces. -----------------------------------------------------------------

## Pieces between these two distances are there, all others are taken up.
func show_from(from: float, to: float, at_once := 1000) -> void:
	var first := maxi(0,int(from/PIECE))
	var last := mini(int((length-.01)/PIECE),int(to/PIECE))
	for k: int in pieces.keys():
		if k<first or k>last:
			pieces[k].queue_free()
			pieces.erase(k)
	for k in range(first,last+1):
		if pieces.has(k): continue
		_piece(k)
		at_once -= 1
		if at_once<=0: return

## For a drive: keep the road there from a little behind to far ahead. Call it in
## every frame, it lays one piece at a time.
func follow(d: float, ahead := 130., behind := 45.) -> void: show_from(d-behind,d+ahead,1)

func _piece(k: int) -> void:
	var from := k*PIECE
	var to := minf(length,from+PIECE)
	var rows := maxi(1,int(ceil((to-from)/ROW-.01)))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var colours := PackedColorArray()
	var stuff := PackedFloat32Array()
	var more := PackedFloat32Array()
	var order := PackedInt32Array()
	var across: Array[float] = []
	for i in range(COLUMNS.size()-1,0,-1): across.append(-COLUMNS[i])
	for each: float in COLUMNS: across.append(each)
	var wide := across.size()
	for j in rows+1:
		var d := lerpf(from,to,float(j)/rows)
		var pose := at(d)
		var right := Vector3(pose.basis.x.x,0.,pose.basis.x.z).normalized()
		var way := -pose.basis.z
		for side: float in across:
			var h := section(side,d)
			points.append(pose.origin+right*side+Vector3.UP*h)
			var slope := (section(side+.15,d)-section(side-.15,d))/.3
			var rise := (section(side,d+.4)-section(side,d-.4))/.8+way.y/maxf(.1,Vector2(way.x,way.z).length())
			normals.append((Vector3.UP-right*slope-Vector3(way.x,0.,way.z).normalized()*rise).normalized())
			uv.append(Vector2(side,d))
			var s := _stuff(side,d)
			uv2.append(Vector2(s[7] if options.lines else 0.,0.))
			var a := absf(side)
			# Earth and old leaves are darker than the road.
			var tone := lerpf(1.,.72,smoothstep(4.4,6.,a))
			colours.append(Color(tone,tone,tone*.96,lerpf(options.open,.22,smoothstep(4.,13.,a))))
			for n in 4: stuff.append(s[n])
			more.append_array([s[4],s[5],s[6]*float(options.traffic),1.])
	for j in rows:
		for i in wide-1:
			var a := j*wide+i
			for n: int in [a,a+wide,a+1,a+1,a+wide,a+wide+1]: order.append(n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_CUSTOM0] = stuff
	arrays[Mesh.ARRAY_CUSTOM1] = more
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var it := MeshInstance3D.new()
	it.mesh = mesh
	it.name = "Road %d" % k
	it.material_override = material
	it.layers = air.LAYER
	add_child(it)
	pieces[k] = it
	if options.walked:
		var body := StaticBody3D.new()
		body.name = "Ground"
		body.set_meta("surface","asphalt")
		var hit := CollisionShape3D.new()
		hit.shape = mesh.create_trimesh_shape()
		body.add_child(hit)
		it.add_child(body)
	if options.timber: air.stand_along(self,it,from,to,_seed+k*7919)
	air.rain_on(mesh)
