extends Node3D
## Everything beside the road. make() is called when the truck knows which trip
## this is, frame() while it drives: the road is laid ahead of her and taken up
## behind her, and the eight lamps of the place burn where she is.

const Air := preload("res://town/ride/air.gd")
const Things := preload("res://town/air/things.gd")
const Plain := preload("res://town/ride/plain.gd")
const People := preload("res://town/people/people.gd")
const Batch := preload("res://storm/batch.gd")
const MOUTH := 16.		# metres of each road that belong to the crossing
const PATCH := 24.
const ORCHARD := 22.	# Metres along the short road before our lot, which every trip takes
const NEAR := 170.
const AHEAD := 165.
const BEHIND := 60.
const GREEN := Color(.05,.25,.12)
const PAINT := Color(.85,.86,.82)
## What a road is like. West Bench climbs, the lane is dirt, the levee has water on both sides.
const KIND := {
	"first":{"right":"flat"},"school":{"left":"bank","lines":1},"highway":{},"cider":{"left":"drop","right":"drop","bare":.6},
	"fire":{"lines":1,"right":"drop"},"levee":{"left":"drop","bare":.15},"lane":{"lines":0,"edges":false,"mud":.8,"traffic":.3,"faded":1.},
	"poles":{"right":"flat"},"home":{"lines":1,"left":"flat"},"bench":{"left":"bank","lines":1,"faded":.8},"lot":{"lines":0,"edges":false,"left":"flat","right":"flat","bare":.5},
}
## The name on a sign for each road that leaves a crossing: road, way.
const NAMES := {
	"first1":"BELLWETHER","first-1":"SHERIFF","school1":"ELEMENTARY","school-1":"HIGHWAY 14","highway1":"PINE REST","highway-1":"SHERIFF",
	"cider1":"CIDER BRIDGE","cider-1":"HIGHWAY 14","fire1":"PINE REST","fire-1":"HIGHWAY 14","levee1":"OLD EXCHANGE","levee-1":"FIRE 2",
	"lane1":"NO OUTLET","lane-1":"OLD EXCHANGE","poles1":"DISPATCH","poles-1":"OLD EXCHANGE","home1":"SHERIFF","home-1":"DISPATCH","bench1":"WEST BENCH","bench-1":"DISPATCH","lot1":"DISPATCH","lot-1":"",
}
## Nearer to it the same road says something more useful.
const ALSO := {"turn>first":"SHERIFF","st>first":"SHERIFF","gate>home":"SHERIFF","gate>poles":"OLD EXCHANGE","st>home":"DISPATCH","low>levee":"APPLE PACKING","exchange>poles":"DISPATCH","turn>highway":"PINE REST"}

var place
var air
var roads := {}			# id -> [the kit's road, metres of ours at which it begins]
var people := {}
var lamps := []			# [at, colour, aim, shade, level, wide, beat]
var level_ := {}		# closed road -> height of its water
var _halos: Array[Node3D] = []
var _burning := [-1,-1,-1,-1,-1,-1,-1,-1]
var _dim := PackedFloat32Array([0.,0.,0.,0.,0.,0.,0.,0.])
var _wait := 0.
var _clock := 0.
var _far: Array[Node3D] = []	# Hidden where she is not
var _person_lamps := {}
var _low: MeshInstance3D	# Fields as far as one sees, under the edge of the laid ground
var _low_at := 1000.
var _ladder: Node3D
var _chair: Node3D
var _board_at: Transform3D	# The board at the end of our lot, seen from the lot
var _rungs := []		# Where it leans, from the road inwards
var _guides := {}		# [road, way] -> the board at the end of it

func make(p) -> void:
	place = p
	air = Air.new(); add_child(air); air.build(place)
	air.haze(1.,.22,0.,1.2)
	_keep_free()
	for id in place.drive.roads: _road(id)
	for id in place.STOPS: _turnout(id)
	for id in place.drive.closed: _water(id)
	if place.low(): _exchange_water()
	for node in place.drive.links:
		if node!="cider": _crossing(node)
	_stops()
	_poles()
	_orchard()
	if place.drive.closed.has("cider"): _cider()
	for who in place.WAITING:
		if place.waits(who): _person(who)
	for i in 8:
		air.lamp(i,Vector3(0.,-90.,0.),Vector3.ONE*.001,Vector3.DOWN,Vector2(-.03,.40),1.8)
		_halos.append(air.get_node("Halo %d" % i))
		place.lamp_level(i,0.)
	var field := PlaneMesh.new(); field.size = Vector2(372.,372.); field.subdivide_width = 24; field.subdivide_depth = 24
	_low = air._add(field,"Fields",air.plain(Color(.065,.07,.06),{"rough":.95,"rain":0.}))
	_low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lay(1000)
	while air.later: air.later.pop_front().call()
	_choose()
	for i in 8: _dim[i] = 1.

# Roads. ----------------------------------------------------------------------

func _keep_free() -> void:
	for id in place.drive.roads:
		var line: PackedVector3Array = place.drive.roads[id].line
		for p in line: air.keep_free(p,7.)
	for id in place.STOPS:
		var stop: Array = place.STOPS[id]
		if stop[4]!=0.: air.keep_free(place.drive.beside(stop[0],stop[1],signf(stop[4])*14.).origin,17.)
	air.keep_free(place.drive.beside("lot",45.).origin,24.)
	air.keep_free(place.drive.beside("cider",150.,-2.5).origin,9.)
	for k in 7: air.keep_free(place.drive.beside("home",ORCHARD-6.+k*4.6,9.+k*2.4).origin,7.)
	air.keep_free(place.drive.beside("levee",150.,20.).origin,18.)

func _trim(id: String) -> Vector2:
	var r: Dictionary = place.drive.roads[id]
	return Vector2(MOUTH,place.drive.length(id)-(MOUTH if id!="cider" else 0.))

func _road(id: String) -> void:
	var part := _trim(id)
	var points := []
	var n := maxi(1,int((part.y-part.x)/9.))
	for i in n+1: points.append(place.drive.beside(id,lerpf(part.x,part.y,float(i)/n)).origin)
	if points.size()<3: points.insert(1,(points[0]+points[-1])*.5)
	var it = air.road(points,{"stream":true,"walked":false}.merged(KIND.get(id,{}),true))
	it.name = "Road "+id
	roads[id] = [it,part.x]

## A point on the ground beside a road, as the kit has it.
## Not in the mouth of a crossing: there the kit has no road, and no sides to it.
func ground(id: String, d: float, right: float) -> Vector3:
	var road = roads[id][0]
	return road.beside(clampf(d-roads[id][1],1.,road.length-1.),right)

## A bearing: what looks at whoever comes along (way 1 or -1).
func facing(id: String, d: float, way := 1) -> float: return roads[id][0].facing(d-roads[id][1],way>0)

func _turnout(id: String) -> void:
	var stop: Array = place.STOPS[id]
	if stop[4]==0.: return
	var road = roads[stop[0]][0]
	var d: float = stop[1]-roads[stop[0]][1]
	# Level also where the building stands, which is ahead of the truck.
	road.turnout(d-(13. if stop[4]>0. else 24.),minf(road.length+6.,d+(32. if stop[4]>0. else 15.)),road.RIGHT if stop[4]>0. else road.LEFT,6.5)

## Which stretch of every road can be seen from here.
func _lay(at_once := 1) -> void:
	var drive = place.drive
	var here: float = drive.where()
	for id in roads:
		var road = roads[id][0]
		var off: float = roads[id][1]
		var from := INF
		var to := -INF
		if id==drive.road:
			from = here-(BEHIND if drive.way>0 else AHEAD)
			to = here+(AHEAD if drive.way>0 else BEHIND)
		else:
			var r: Dictionary = drive.roads[id]
			var size: float = drive.length(id)
			var own: Dictionary = drive.roads[drive.road]
			for end in [[own.from,here],[own.to,drive.length(drive.road)-here]]:
				var rest: float = (AHEAD if (end[0]==own.to)==(drive.way>0) else BEHIND)-end[1]
				if rest<=0.: continue
				if r.from==end[0]: from = 0.; to = maxf(to,rest)
				elif r.to==end[0]: from = minf(from,size-rest); to = size
		if to>=from: road.show_from(from-off,to-off,at_once)
		elif road.pieces:
			for k in road.pieces: road.pieces[k].queue_free()
			road.pieces.clear()

# Crossings. ------------------------------------------------------------------

func _crossing(node: String) -> void:
	var arms := []
	var middle := Vector3.ZERO
	for link in place.drive.links[node]:
		var r: Dictionary = place.drive.roads[link[0]]
		middle = r.line[0] if link[1]>0 else r.line[-1]
		var d: float = MOUTH if link[1]>0 else place.drive.length(link[0])-MOUTH
		var there: Vector3 = place.drive.beside(link[0],d).origin
		arms.append({"id":link[0],"way":link[1],"dir":Vector2(there.x-middle.x,there.z-middle.z).normalized(),"high":there.y})
	var size := 35
	var step := PATCH*2./(size-1)
	var points := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var tint := PackedColorArray()
	var stuff := PackedFloat32Array(); var more := PackedFloat32Array(); var order := PackedInt32Array(); var inside := []
	for j in size:
		for i in size:
			var p := Vector2(-PATCH+i*step,-PATCH+j*step)
			var near := INF; var arm: Dictionary = arms[0]; var round_ := 0.
			var over := false
			for each in arms:
				var along: float = maxf(0.,p.dot(each.dir))
				var gap := p.distance_to(each.dir*along)
				if gap<near: near = gap; arm = each
				round_ += exp(-gap/2.2)
				over = over or along>MOUTH+1.8 and gap<21.
			var a := maxf(0.,-2.2*log(round_))		# Rounds the corners between two roads.
			a = lerpf(a,near,smoothstep(MOUTH-7.,MOUTH-1.,p.dot(arm.dir)))
			var road = roads[arm.id][0]
			var right: float = arm.dir.x*p.y-arm.dir.y*p.x		# Right of whoever leaves the crossing.
			var side: float = a*(1. if right>=0. else -1.)*arm.way
			var past := clampf(p.dot(arm.dir)-MOUTH,0.,8.)
			var d: float = past if arm.way>0 else float(road.length)-past
			var high: float = lerpf(middle.y,arm.high,clampf(p.dot(arm.dir)/MOUTH,0.,1.))
			points.append(Vector3(middle.x+p.x,high+road.section(side,d)-.012*smoothstep(MOUTH-2.,MOUTH,p.dot(arm.dir)),middle.z+p.y))
			var s: Array = road._stuff(side,d)
			uv.append(Vector2(side,p.dot(arm.dir))); uv2.append(Vector2.ZERO)
			var tone := lerpf(1.,.72,smoothstep(4.4,6.,a))
			tint.append(Color(tone,tone,tone*.96,lerpf(.7,.25,smoothstep(6.,16.,a))))
			for n in 4: stuff.append(s[n])
			more.append_array([s[4],s[5],s[6]*.6,1.])
			inside.append(over)
	for j in size-1:
		for i in size-1:
			var a := j*size+i
			if inside[a] and inside[a+1] and inside[a+size] and inside[a+size+1]: continue
			for n: int in [a,a+1,a+size,a+1,a+size+1,a+size]: order.append(n)
	var arrays := []; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points; arrays[Mesh.ARRAY_NORMAL] = _normals(points,size)
	arrays[Mesh.ARRAY_TEX_UV] = uv; arrays[Mesh.ARRAY_TEX_UV2] = uv2; arrays[Mesh.ARRAY_COLOR] = tint
	arrays[Mesh.ARRAY_CUSTOM0] = stuff; arrays[Mesh.ARRAY_CUSTOM1] = more; arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var it := MeshInstance3D.new(); it.mesh = mesh; it.name = "Crossing "+node; it.layers = place.LAYER
	it.material_override = roads[arms[0].id][0].material
	add_child(it)
	air.rain_on(mesh)
	_far.append(it); it.set_meta("at",middle)
	# Trees where no road leaves.
	var parts := {}
	var random := RandomNumberGenerator.new(); random.seed = hash(node)
	for k in 360:
		var p := Vector2.from_angle(random.randf()*TAU)*(random.randf_range(10.,30.) if k<150 else random.randf_range(30.,66.))
		var foot := middle+Vector3(p.x,.1,p.y)
		var own := false
		for each in arms: own = own or p.dot(each.dir)>MOUTH and absf(p.cross(each.dir))<22.
		if own or not air.free_at(foot): continue
		air._plate(parts,(air.TIMBER if k%3 else air.BRUSH)[random.randi()%8],foot,random.randf_range(.7,1.15),.45)
	air._plant(it,parts)
	if arms.size()<2: return
	for arm in arms: _guide_sign(node,arm,middle)

func _normals(points: PackedVector3Array, size: int) -> PackedVector3Array:
	var out := PackedVector3Array(); out.resize(points.size())
	for j in size:
		for i in size:
			var x := points[j*size+mini(i+1,size-1)]-points[j*size+maxi(i-1,0)]
			var z := points[mini(j+1,size-1)*size+i]-points[maxi(j-1,0)*size+i]
			out[j*size+i] = z.cross(x).normalized()
	return out

## The board that whoever comes along this arm has in the light when she stops:
## each road that goes on, and an arrow the way it goes. Arrows are worked out, not written.
func _guide_sign(node: String, arm: Dictionary, middle: Vector3) -> void:
	var rows := []
	for out in place.drive.exits(arm.id,-arm.way):
		var words: String = ALSO.get(node+">"+out[0],NAMES[out[0]+str(out[1])])
		if words: rows.append([words,out[2]])
	rows.sort_custom(func(a,b) -> bool: return a[1]>b[1])
	# Ahead of her on the far side, as near to her line as there is no road.
	var ahead := -Vector3(arm.dir.x,0.,arm.dir.y)
	var right := ahead.cross(Vector3.UP)
	var best := Vector3.INF
	for out: float in [8.,9.5,11.,6.5]:
		for side: float in [.6,-.8,2.2,-6.8,-7.8,6.6,7.6]:
			var p := middle+ahead*out+right*side
			var clear := true
			for link in place.drive.links[node]:
				var r: Dictionary = place.drive.roads[link[0]]
				for k in 9:
					var q: Vector3 = r.line[k if link[1]>0 else r.line.size()-1-k]
					if Vector2(q.x-p.x,q.z-p.z).length()<5.6: clear = false
			if clear: best = p; break
		if best!=Vector3.INF: break
	if best==Vector3.INF: return
	var node3: Node3D = _board(rows)
	add_child(node3)
	node3.scale = Vector3.ONE*1.7
	node3.position = best-Vector3.UP*.15
	node3.rotation.y = atan2(-ahead.x+right.x*0.,-ahead.z)
	node3.visible = false
	_guides[[arm.id,-arm.way]] = node3
	if arm.id=="lot" and -arm.way==-1: _chair_at(node3.position+Vector3.UP*.15,ahead,right)

func _board(rows: Array) -> Node3D:
	var it := Node3D.new(); it.name = "Guide"
	var wide := 2.7
	var row := .36
	var tall: float = rows.size()*row+.12
	var low := 1.05
	var wood := Batch.new()
	for x: float in [-.95,.95]: wood.box(Vector3(x,(low+tall)*.5-.3,-.06),Vector3(.10,low+tall+.5,.10),Plain.WOOD)
	Plain.add(air,it,wood.mesh(),"Posts",{"grain":1.,"rough":.85})
	var board := Batch.new(); board.box(Vector3(0.,low+tall*.5,0.),Vector3(wide,tall,.012),GREEN)
	Plain.add(air,it,board.mesh(),"Board",{"film":420.,"rough":.45,"glow":Vector3(.0,.006,.003)})
	var tint := Plain.linear(PAINT)
	for i in rows.size():
		var y := low+tall-.06-(i+.5)*row
		var turn: float = rows[i][1]
		var aside := absf(turn)>.5
		var left := turn>.5
		var text := TextMesh.new(); text.text = rows[i][0]; text.font = load(Plain.BOLD); text.font_size = 64; text.depth = 0.
		text.pixel_size = .0062
		var room: float = wide-.72
		var got: float = text.get_aabb().size.x
		if got>room: text.pixel_size *= room/got
		var words := Plain.add(air,it,text,"Words",{"film":420.,"rough":.45,"tint":tint,"glow":Vector3.ONE*.05},Vector3(.24 if left or not aside else -.24,y,.0095))
		words.layers = place.LAYER
		var arrow := _arrow()
		var a := Plain.add(air,it,arrow,"Arrow",{"film":420.,"rough":.45,"tint":tint,"glow":Vector3.ONE*.05},Vector3((-1. if left or not aside else 1.)*(wide*.5-.27),y,.0095))
		a.rotation.z = (PI/2. if left else -PI/2.) if aside else 0.
	return it

func _arrow() -> ArrayMesh:
	var tool := SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v := [Vector2(0.,.13),Vector2(.095,.0),Vector2(-.095,.0),Vector2(-.028,.02),Vector2(.028,.02),Vector2(.028,-.13),Vector2(-.028,-.13)]
	for k: int in [0,1,2,3,4,5,3,5,6]:
		tool.set_normal(Vector3.BACK); tool.add_vertex(Vector3(v[k].x,v[k].y,0.))
	return tool.commit()

# Water over the road. --------------------------------------------------------

func _water(id: String) -> void:
	var span: Vector2 = place.drive.closed[id]
	var road = roads[id][0]
	var off: float = roads[id][1]
	var size: float = place.drive.length(id)
	var ends := [[span.x,1]]
	if span.y<size-1.: ends.append([span.y,-1])
	for end in ends:
		var d: float = end[0]
		var way: int = end[1]
		if id!="cider": road.dip(minf(d,d+76.*way)-off,maxf(d,d+76.*way)-off,1.5)
		var edge: float = ground(id,d+5.*way,0.).y
		level_[id] = edge
		var pose: Transform3D = place.drive.beside(id,clampf(d+27.*way,0.,size))
		var long := 72. if id!="cider" else 150.
		if id=="cider": pose = place.drive.beside(id,d+66.)
		var it: MeshInstance3D = air.pond(Rect2(-46.,-long*.5,92.,long),0.,Vector2.ZERO,{"murk":4.5 if id!="cider" else 2.4,"open":.75,"speed":.5 if id=="cider" else .15})
		it.transform = Transform3D(pose.basis,Vector3(pose.origin.x,edge,pose.origin.z))
		it.set_meta("at",pose.origin); _far.append(it)
		var foot: float = d-2.5*way
		for side: float in [-1.75,1.75]:
			var bar: Node3D = air.barricade(ground(id,foot,side),facing(id,foot,way),2.5)
			_old_boards(bar)
			bar.set_meta("at",bar.position); _far.append(bar)
		var turn := Basis(Vector3.UP,facing(id,foot,way))
		_lamp(ground(id,foot,1.75*way)+turn*Vector3(.95,1.62,0.),Air.AMBER,Vector3.UP,Vector2(-1.4,-1.2),1.,1.4,1.1)
		var sign_: Node3D = air.sign("road_closed" if id!="cider" else "high_water",ground(id,foot-2.*way,4.9*way),facing(id,foot,way))
		sign_.set_meta("at",sign_.position); _far.append(sign_)

## Boards that have stood out for years: their film sends little back, or they burn white
## in the low beam and take the eye from the one thing that is bright there, the flasher.
func _old_boards(bar: Node3D) -> void:
	for it: MeshInstance3D in bar.find_children("Barricade*","MeshInstance3D",true,false):
		var coat: ShaderMaterial = it.material_override.duplicate()
		coat.set_shader_parameter("film_gain",0.)
		coat.set_shader_parameter("tint",Vector3(.20,.175,.145))
		coat.set_shader_parameter("rain",.3)
		it.material_override = coat

## The road before the old exchange, as deep as place.gd lets the truck down.
func _exchange_water() -> void:
	var d: float = place.STOPS.exchange[1]
	var road = roads.poles[0]
	var off: float = roads.poles[1]
	var level: float = ground("poles",d,0.).y-.06
	road.dip(d-place.LOW-off,d+place.LOW-off,place.DEEP)
	var pose: Transform3D = place.drive.beside("poles",d)
	var it: MeshInstance3D = air.pond(Rect2(-46.,-36.,92.,72.),0.,Vector2.ZERO,{"murk":2.4,"open":.75,"speed":.15})
	it.transform = Transform3D(pose.basis,Vector3(pose.origin.x,level,pose.origin.z))
	it.set_meta("at",pose.origin); _far.append(it)

func _cider() -> void:
	# The roof of Bus 7, just out of the water, and its lights still on below. It lies
	# so far out that a driver sees it over the boards.
	var pose: Transform3D = place.drive.beside("cider",150.,-2.5)
	pose.basis = pose.basis.rotated(Vector3.UP,.95)
	var bus := Node3D.new(); bus.name = "Roof"; add_child(bus)
	bus.transform = Transform3D(pose.basis,Vector3(pose.origin.x,level_.cider-2.52,pose.origin.z))
	bus.rotate_object_local(Vector3.RIGHT,-.05); bus.rotate_object_local(Vector3.BACK,.10)
	var tin := Batch.new()
	tin.box(Vector3(0.,1.35,0.),Vector3(2.4,1.5,9.),Color(.75,.46,.04))
	tin.box(Vector3(0.,2.62,0.),Vector3(2.28,.24,8.8),Color(.78,.50,.05))
	for i in 8: tin.box(Vector3(0.,2.3,-4.2+i*1.2),Vector3(2.4,.42,.12),Color(.70,.43,.04))
	Plain.add(air,bus,tin.mesh(),"Tin",{"rough":.5})
	var glow := Batch.new(); glow.box(Vector3(0.,2.3,0.),Vector3(2.3,.40,8.6),Color.WHITE)
	Plain.add(air,bus,glow.mesh(),"Windows",{"rough":.4,"tint":Vector3(1.,.62,.24),"glow":Vector3.ONE*4.})
	bus.set_meta("at",bus.position); _far.append(bus)

# Lamps. ----------------------------------------------------------------------

## A lamp of the town. The eight nearest burn. beat: seconds of a flasher, 0 for a steady one.
func _lamp(at: Vector3, colour: Vector3, aim := Vector3.DOWN, shade := Vector2(-.03,.40), power := 1., wide := 1.8, beat := 0.) -> int:
	lamps.append([at,colour*power,aim,shade,1.,wide,beat])
	return lamps.size()-1

func _choose() -> void:
	var from: Vector3 = place.drive.at+place.drive.head*30.
	var order := range(lamps.size())
	order.sort_custom(func(a,b) -> bool: return lamps[a][0].distance_squared_to(from)<lamps[b][0].distance_squared_to(from))
	var wanted := order.filter(func(k) -> bool: return lamps[k][4]>0. and lamps[k][0].distance_to(from)<230.).slice(0,8)
	for i in 8:
		if _burning[i]>=0 and not _burning[i] in wanted: _burning[i] = -1; place.lamp_level(i,0.); _halos[i].visible = false
	for k in wanted:
		if k in _burning: continue
		var i := _burning.find(-1)
		if i<0: return
		_burning[i] = k
		_dim[i] = 0.
		var it: Array = lamps[k]
		place.lamp(i,it[0],it[1],it[2],it[3],1.,-1)
		_halos[i].position = it[0]
		_halos[i].visible = true

# Fronts and poles. -----------------------------------------------------------

## A dark outline: walls, a roof, and nothing one could make out.
func _house(at: Transform3D, wide: float, deep: float, tall: float, colour: Color, pitch := .32) -> Node3D:
	var it := Node3D.new(); it.name = "Outline"; it.transform = at; add_child(it)
	var walls := Batch.new()
	walls.box(Vector3(0.,tall*.5-.5,-deep*.5),Vector3(wide,tall+1.,deep),colour)
	walls.box(Vector3(wide*.18,1.05,.02),Vector3(1.,2.1,.06),colour*.6)
	for x: float in [-.32,-.10,.38]: walls.box(Vector3(wide*x,1.6,.01),Vector3(1.1,1.1,.04),Color(.02,.025,.03))
	Plain.add(air,it,walls.mesh(),"Walls",{"rough":.8,"grain":.6})
	var top := PrismMesh.new(); top.size = Vector3(deep+1.2,deep*pitch,wide+1.)
	var roof := Plain.add(air,it,top,"Roof",{"rough":.75,"tint":Vector3(.022,.023,.025)},Vector3(0.,tall+deep*pitch*.5,-deep*.5))
	roof.rotation.y = PI/2.
	it.set_meta("at",at.origin); _far.append(it)
	return it

## Beside a road, looking at it.
func _front(id: String, d: float, right: float) -> Transform3D:
	var at: Transform3D = place.drive.beside(id,d,right)
	var road: Vector3 = place.drive.beside(id,d).origin
	return Transform3D(Basis.looking_at(Vector3(at.origin.x-road.x,0.,at.origin.z-road.z).normalized()),at.origin-Vector3.UP*.05)

func _post(id: String, d: float, right: float, colour: Vector3, lit := true) -> void:
	var foot := ground(id,d,right)
	var turn: float = roads[id][0].across(d-roads[id][1],right)
	var it: Node3D = air.pole(foot,turn,-1,colour,7.6)
	Things.arm(air,it,6.,1.9)
	it.set_meta("at",foot); _far.append(it)
	if lit: _lamp(foot+Basis(Vector3.UP,turn)*Vector3(0.,6.05,1.9),colour)

func _name(kind: String, id: String, d: float, right: float, way := 1) -> void:
	var it: Node3D = air.sign(kind,ground(id,d,right),facing(id,d,way))
	it.set_meta("at",it.position); _far.append(it)

func _stops() -> void:
	for id in place.STOPS:
		var stop: Array = place.STOPS[id]
		if stop[4]!=0.: _backdrop(stop[0],stop[1],signf(stop[4]))
	_backdrop("levee",150.,1.)
	var brick := Color(.34,.22,.17)
	var board := Color(.42,.42,.38)
	var gone := func(id: String) -> bool: return place.night.has(id+"_done")
	var s: Dictionary = place.STOPS
	var d: float = s.cells[1]
	var sheriff := _house(_front("first",d+21.,19.),14.,9.,3.4,brick)
	_name("sheriff","first",d-19.,6.4); _name("sheriff","first",d+22.,-6.4,-1)
	if not gone.call("cells"): _lamp(sheriff.transform*Vector3(1.6,2.9,.7),Vector3(4.,8.,24.),Vector3(0.,-.6,.8),Vector2(-1.2,-1.),1.,1.8)
	d = s.school[1]
	_house(_front("school",d+14.,24.),44.,14.,4.2,brick,.1)
	_name("school","school",d-21.,6.6)
	_post("school",d+13.,13.2,Air.MERCURY,not gone.call("school"))
	d = s.motel[1]
	_house(_front("fire",d+17.,21.),16.,12.,4.8,brick,.16)
	_name("FIRE 2","fire",d-20.,6.4)
	_post("fire",d+13.,12.6,Air.MERCURY,not gone.call("motel"))
	d = s.exchange[1]
	_house(_front("poles",d-15.,-19.),13.,10.,4.4,brick,.12)
	_name("OLD EXCHANGE","poles",d+21.,-6.4,-1); _name("OLD EXCHANGE","poles",d-19.,-6.4)
	_post("poles",d-13.,-12.8,Air.SODIUM,place.night.has("exchange_called"))
	d = s.kit[1]
	# Her kitchen: the only light at the end of the lane, and it lies on the water before it.
	var kitchen := _house(_front("lane",d+22.,15.),8.,7.,3.,board)
	if not gone.call("kit"):
		var light := QuadMesh.new(); light.size = Vector2(1.1,1.1)
		for x: float in [-.32,-.10]: Plain.add(air,kitchen,light,"Kitchen",{"glow":Vector3.ONE*1.6,"tint":Vector3(1.,.62,.28)},Vector3(8.*x,1.6,.035))
		_lamp(kitchen.transform*Vector3(-1.7,1.9,.6),Air.BULB*3.,Vector3(0.,-.3,1.),Vector2(-1.2,-1.),1.,1.4)
	_post("lane",d+4.,11.5,Air.MERCURY*.7,not gone.call("kit"))
	d = s.house[1]
	var alice := _house(_front("bench",d+13.,16.),9.,8.,5.4,board,.45)
	air.mailbox(ground("bench",d-13.,6.),roads["bench"][0].across(d-13.-roads["bench"][1],6.),"DUNN")
	# The last lamp of the county, long before her window.
	_post("bench",772.,8.6,Air.SODIUM*.8,not gone.call("house"))
	if not gone.call("house"):
		var pane := QuadMesh.new(); pane.size = Vector2(.9,1.2)
		Plain.add(air,alice,pane,"Window",{"glow":Vector3.ONE*1.,"tint":Vector3(1.,.60,.26)},Vector3(2.2,4.,.03))
		_lamp(alice.transform*Vector3(2.2,4.,.35),Air.BULB*2.,Vector3(0.,-.2,1.),Vector2(-1.2,-1.),1.,1.2)
	# The packing sheds and the one lamp there, where Sol will stand.
	for x: float in [-13.,8.]: _house(_front("levee",150.+x,23.),18.,16.,5.4,Color(.14,.12,.10),.28)
	_name("APPLE PACKING","levee",128.,6.4); _name("APPLE PACKING","levee",174.,-6.4,-1)
	_post("levee",160.,7.6,Air.SODIUM)
	# Our own lot: the building is a shape with one warm window.
	var station := _house(Transform3D(Basis(Vector3.UP,PI),place.drive.beside("lot",52.).origin+Vector3(0.,-.05,16.)),15.,12.,3.4,Color(.22,.23,.23),.1)
	var window := QuadMesh.new(); window.size = Vector2(1.7,1.1)
	Plain.add(air,station,window,"Window",{"glow":Vector3.ONE*1.2,"tint":Vector3(1.,.68,.36)},Vector3(2.4,1.7,.03))
	_lamp(station.transform*Vector3(2.4,1.8,.5),Air.BULB*1.4,Vector3(0.,-.25,1.),Vector2(-1.2,-1.),1.,1.4)

## Timber behind a clearing, so that no field of fog shows through it.
func _backdrop(id: String, d: float, side: float) -> void:
	var random := RandomNumberGenerator.new(); random.seed = hash(id)
	var road = roads[id][0]
	var parts := {}
	for k in 130:
		var along: float = d+random.randf_range(-52.,52.)
		var out := random.randf_range(30.,52.)
		var foot := ground(id,along,side*21.)
		var way: Vector3 = road.at(along-roads[id][1]).basis.x*side
		foot += Vector3(way.x,0.,way.z).normalized()*(out-21.)
		if not air.free_at(foot): continue
		air._plate(parts,(air.TIMBER if k%4 else air.THICKET)[random.randi()%(air.TIMBER if k%4 else air.THICKET).size()],foot,random.randf_range(.8,1.25),.25)
	var it := Node3D.new(); it.name = "Backdrop "+id; add_child(it)
	# A bank behind them: between the trunks one would see the end of the world.
	var bank := Batch.new()
	for k in 13:
		var along: float = d-roads[id][1]+(k-6)*10.
		var pose: Transform3D = road.at(clampf(along,1.,road.length-1.))
		var past := along-clampf(along,1.,road.length-1.)		# The road ends, the bank goes on and round it.
		var foot := ground(id,d+(k-6)*10.,side*21.)-pose.basis.z*past+Vector3(pose.basis.x.x,0.,pose.basis.x.z).normalized()*side*(37.-absf(past)*.55)
		bank.box(Vector3(foot.x,foot.y+.6,foot.z),Vector3(15.,5.6+random.randf()*1.6,15.),Color(.03,.034,.028),Basis(Vector3.UP,random.randf()*3.))
	Plain.add(air,it,bank.mesh(),"Bank",{"rough":.95})
	air._plant(it,parts)
	it.set_meta("at",ground(id,d,side*20.)); _far.append(it)

## A kitchen chair where every drive begins. On the first it stands off at the trees with its
## back to her. Then it is nearer and has turned, on the fifth it looks at her with a folded
## blanket on it, and on the sixth it is gone. It has to be seen by accident.
const CHAIR := [[5.2,3.4,.35],[4.4,1.9,1.5],[3.7,.6,2.5],[3.1,-.8,2.95],[2.5,-1.9,3.10]]	# To the right of the board, behind it, turned
func _chair_at(foot: Vector3, ahead: Vector3, right: Vector3) -> void:
	_board_at = Transform3D(Basis(right,Vector3.UP,-ahead),foot)
	chair(place.trips)
	# Between the trunks behind it one saw the pale end of the world.
	var line := []
	for x: float in [-16.,-8.,0.,8.,16.]: line.append(foot+right*x+ahead*20.-Vector3.UP*.5)
	if line.all(func(p: Vector3) -> bool: return _off_road(p,4.)):
		var it := Node3D.new(); it.name = "Dark"; add_child(it)
		air._thicket(it,line)
		it.set_meta("at",foot); _far.append(it)

func _off_road(p: Vector3, least: float) -> bool:
	for id in place.drive.roads:
		for q: Vector3 in place.drive.roads[id].line:
			if Vector2(q.x-p.x,q.z-p.z).length()<least: return false
	return true

func chair(trip: int) -> void:
	if _chair:
		_far.erase(_chair); _chair.free(); _chair = null
	if trip>CHAIR.size(): return
	var it: Array = CHAIR[clampi(trip-1,0,CHAIR.size()-1)]
	_chair = preload("res://town/ride/chair.gd").make(air,self,trip==CHAIR.size(),9.)
	_chair.transform = _board_at*Transform3D(Basis(Vector3.UP,it[2]),Vector3(it[0],0.,-it[1]))
	for i in 12:
		if _off_road(_chair.position,4.4): break
		_chair.position -= _board_at.basis.z*.5
	_chair.set_meta("at",_chair.position); _far.append(_chair)

## A row of old apple trees that comes up to the road at a slant, and a picking
## ladder. With every trip it leans on the next tree.
func _orchard() -> void:
	var parts := {}
	var it := Node3D.new(); it.name = "Orchard"; add_child(it)
	var row := []
	for k in 6:
		var foot: Vector3 = place.drive.beside("home",ORCHARD+k*4.6,8.4+k*2.6).origin
		row.append(Vector3(foot.x,ground("home",ORCHARD+k*4.6,minf(21.,8.4+k*2.6)).y,foot.z))
	for foot: Vector3 in row: air._plate(parts,"alder_c",foot-Vector3.UP*.1,.62,.7)
	air._plant(it,parts)
	it.set_meta("at",row[0]); _far.append(it)
	var pose: Transform3D = place.drive.beside("home",ORCHARD)
	var ladder := Batch.new()
	var pale := Color(.62,.60,.52)
	for x: float in [-1.,1.]: ladder.rod(Vector3(x*.34,0.,0.),Vector3(x*.13,3.5,0.),.030,pale,6)
	for i in 9: ladder.rod(Vector3(-.32+i*.021,.3+i*.36,0.),Vector3(.32-i*.021,.3+i*.36,0.),.019,pale,6)
	ladder.rod(Vector3(0.,3.4,0.),Vector3(0.,.0,-1.2),.028,pale,6)
	var stand := Node3D.new(); stand.name = "Ladder"; add_child(stand)
	Plain.add(air,stand,ladder.mesh(),"Ladder",{"rough":.55,"grain":1.,"film":14.})
	stand.rotation.y = pose.basis.get_euler().y
	_ladder = stand
	for foot: Vector3 in row: _rungs.append(foot-pose.basis.x*1.1-pose.basis.z*-.6)
	ladder(place.trips)
	stand.set_meta("at",stand.position); _far.append(stand)

## The first trip finds it at the last tree, the sixth at the one beside the road.
func ladder(trip: int) -> void: _ladder.position = _rungs[clampi(6-trip,0,5)]

## From the exchange along the road to our lot. The last span is cut, and its end
## hangs into the ditch, from the first trip on.
func _poles() -> void:
	var stand: Array[Node3D] = []
	for id in ["poles","home"]:
		var d := 26. if id=="poles" else 37.
		while d<place.drive.length(id)-MOUTH-2.:
			var foot := ground(id,d,7.8)
			if absf(d-place.STOPS.exchange[1])>12. or id!="poles":
				var it: Node3D = air.pole(foot,roads[id][0].facing(d-roads[id][1]))
				it.set_meta("at",foot); _far.append(it); stand.append(it)
			d += 38.
	for i in stand.size()-1:
		if stand[i].position.distance_to(stand[i+1].position)>95.: continue
		var before: int = air.get_child_count()
		if i<stand.size()-2: air.wires([stand[i],stand[i+1]],.6)
		else:
			# Cut. Three hold, the lowest hangs down on both sides.
			for x: float in [-1.08,-.42,.42]: air.wire(stand[i].transform*Vector3(x,8.04,.14),stand[i+1].transform*Vector3(x,8.04,.14),.6)
			var a: Vector3 = stand[i].transform*Vector3(1.08,8.04,.14); var b: Vector3 = stand[i+1].transform*Vector3(1.08,8.04,.14)
			var low := a.lerp(b,.16); low.y = stand[i].position.y-.2
			air.wire(a,low,.5,.02)
			var other := b.lerp(a,.10); other.y = stand[i+1].position.y+.1
			air.wire(b,other,.3,.02)
			air.wire(low,low+(b-a).normalized()*3.+Vector3(0.,.05,.6),.05,.02)
		for k in range(before,air.get_child_count()):
			var it: Node3D = air.get_child(k)
			it.set_meta("at",(stand[i].position+stand[i+1].position)*.5); _far.append(it)

# People. ---------------------------------------------------------------------

## They stand still, and the light in front of them keeps her from going round.
func _person(who: String) -> void:
	var at: Transform3D = place.meeting_point(who)
	var node := People.standing(self,who,at.origin,atan2(at.basis.z.x,at.basis.z.z),{"wet":.35,"solid":false})
	people[who] = node

func gone(who: String) -> void:
	if people.has(who): people[who].queue_free(); people.erase(who)
	if _person_lamps.has(who): lamps[_person_lamps[who]][4] = 0.; _choose()

# Every frame. ----------------------------------------------------------------

func frame(dt: float) -> void:
	_clock += dt
	if air.later.is_empty(): _lay()
	else: air.later.pop_front().call()
	_wait -= dt
	var at: Vector3 = place.drive.at
	if _wait<0.:
		_wait = .3
		_choose()
		_low_at = INF
		for id in place.drive.roads:
			for p: Vector3 in place.drive.roads[id].line:
				if Vector2(p.x-at.x,p.z-at.z).length()<186.: _low_at = minf(_low_at,p.y-4.1)
		for it in _far:
			if is_instance_valid(it): it.visible = it.get_meta("at").distance_to(at)<NEAR+(60. if it.get_meta("at").distance_to(at+place.drive.head*80.)<NEAR else 0.)
		air.clearing(at+place.drive.head*20.,Vector2(170.,17.),atan2(-place.drive.head.z,place.drive.head.x))
	_low.position = Vector3(at.x,_low_at if _clock<.4 else lerpf(_low.position.y,_low_at,minf(1.,dt*.6)),at.z)
	# Only the board that is meant for her: the back or the edge of another misleads.
	for key in _guides: _guides[key].visible = key[0]==place.drive.road and key[1]==place.drive.way and not place.drive.corner
	for i in 8:
		if _burning[i]<0: continue
		_dim[i] = move_toward(_dim[i],1.,dt*1.5)
		var beat: float = lamps[_burning[i]][6]
		place.lamp_level(i,_dim[i]*(1. if beat==0. or fmod(_clock+i*.37,beat)<beat*.36 else 0.))
