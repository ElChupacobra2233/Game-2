extends Node3D
## Everything beside the road, in gray. make() is called when the truck knows
## which trip this is, frame() while it drives.

const Drive := preload("res://town/ride/drive.gd")
const GREEN := Color("0d4a33")
## Signs: road, metres, side, what is on them. They face whoever comes along way.
const SIGNS := [
	["lot",14.,-1,["←  SHERIFF","←  SCHOOL","OLD EXCHANGE  →"]],
	["home",26.,1,["WEST BENCH RD  ↑","SHERIFF  →","HIGHWAY 14  →"]],
	["first",348.,1,["←  BELLWETHER ELEMENTARY","CIDER BRIDGE  →","PINE REST  →"]],
	["first",40.,-1,["←  DISPATCH","WEST BENCH RD  →"]],
	["highway",44.,-1,["←  DISPATCH","SCHOOL  ↑"]],
	["highway",735.,1,["←  FIRE 2","CIDER BRIDGE  ↑","APPLE PACKING  →"]],
	["school",44.,-1,["HIGHWAY 14  ↑","DISPATCH  →"]],
	["fire",44.,-1,["APPLE PACKING  ↑","OLD EXCHANGE  ↑","SHERIFF  →"]],
	["levee",44.,-1,["FIRE 2  ↑","←  SHERIFF"]],
	["levee",340.,1,["DISPATCH  →","←  NO OUTLET"]],
	["poles",44.,-1,["←  FIRE 2","NO OUTLET  ↑"]],
	["poles",688.,1,["DISPATCH","SHERIFF  ↑","WEST BENCH RD  ↑"]],
	["bench",44.,-1,["←  SHERIFF","DISPATCH  ↑"]],
	["bench",60.,1,["WEST BENCH RD","NO OUTLET"]],
]
## Dark porches, for the folded blankets: road, metres, side.
const PORCHES := [["first",96.,-1],["poles",420.,1],["school",150.,-1],["first",236.,-1],["highway",640.,1],["bench",330.,1],["first",290.,1],["poles",150.,-1],["bench",120.,1],["levee",270.,-1]]
const ORCHARDS := [["highway",110.,330.,-1],["school",24.,130.,1],["bench",70.,240.,-1],["poles",500.,640.,-1]]
## The car in the other lane, by trip. It is gone when the truck comes back.
const SEDAN := {1:["first",262.,-1],3:["poles",560.,1],5:["first",262.,-1],6:["poles",560.,1]}

var place
var sedan: Node3D
var people := {}
var _sedan_passed := false
var _made := {}

func make(p) -> void:
	place = p
	_ground()
	for id in place.drive.roads: _road(id)
	_water()
	_floods()
	_signs()
	_trees()
	_poles()
	_houses()
	_stops()
	_cider()
	_ladder()
	_car()
	for who in place.WAITING:
		if place.waits(who): _person(who)

func _add(mesh: Mesh, key: String, at := Transform3D.IDENTITY) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = at
	node.material_override = place._mat[key] if place._mat.has(key) else _paint(key)
	add_child(node)
	return node

func _paint(key: String) -> StandardMaterial3D:
	if not _made.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(key)
		m.roughness = .9
		_made[key] = m
	return _made[key]

func _group(at: Transform3D) -> Node3D:
	var node := Node3D.new(); node.transform = at; add_child(node)
	return node

## Height of the ground from the plan.
func land(x: float, z: float) -> float:
	var g: Dictionary = place.plan.ground
	var u := clampf((x-g.at[0])/g.cell,0.,g.wide-.001); var v := clampf((z-g.at[1])/g.cell,0.,g.deep-.001)
	var i := int(u); var j := int(v); var w := int(g.wide)+1
	var h: Array = g.high
	return lerpf(lerpf(h[j*w+i],h[j*w+i+1],u-i),lerpf(h[(j+1)*w+i],h[(j+1)*w+i+1],u-i),v-j)

func _ground() -> void:
	var g: Dictionary = place.plan.ground
	var tool := SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES); tool.set_smooth_group(0)
	var w := int(g.wide)+1
	for j in int(g.deep)+1:
		for i in w: tool.add_vertex(Vector3(g.at[0]+i*g.cell,g.high[j*w+i],g.at[1]+j*g.cell))
	for j in int(g.deep):
		for i in int(g.wide):
			var a := j*w+i
			for k in [a,a+1,a+w,a+1,a+w+1,a+w]: tool.add_index(k)
	tool.generate_normals()
	_add(tool.commit(),"20261c")

func _road(id: String) -> void:
	var line: PackedVector3Array = place.drive.roads[id].line
	var parts := {"2b2d2f":[[-3.5,0.],[3.5,0.]],"3d3830":[[-5.2,-.10],[-3.5,-.02],[3.5,-.02],[5.2,-.10]],"241f19":[[-11.,-1.25],[-5.2,-.10],[5.2,-.10],[11.,-1.25]]}
	for key in parts:
		var across: Array = parts[key]
		var tool := SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in line.size():
			var way := (line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]).normalized()
			var right := way.cross(Vector3.UP).normalized()
			for c in across: tool.add_vertex(line[i]+right*c[0]+Vector3.UP*c[1])
		var n := across.size()
		for i in line.size()-1:
			for k in n-1:
				if key!="2b2d2f" and k==n/2-1: continue
				var a := i*n+k
				for v in [a,a+n,a+1,a+1,a+n,a+n+1]: tool.add_index(v)
		tool.generate_normals()
		_add(tool.commit(),key)
	# The line in the middle.
	var dashes := SurfaceTool.new(); dashes.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d := 14.; var count := 0
	while d<place.drive.length(id)-14.:
		var a: Transform3D = place.drive.beside(id,d); var b: Transform3D = place.drive.beside(id,d+3.)
		for p in [a*Vector3(-.06,.012,0),a*Vector3(.06,.012,0),b*Vector3(-.06,.012,0),b*Vector3(.06,.012,0)]: dashes.add_vertex(p)
		for k in [0,2,1,1,2,3]: dashes.add_index(count*4+k)
		count += 1; d += 12.
	if count: dashes.generate_normals(); _add(dashes.commit(),"8a7a3c")

func _water() -> void:
	var plane := PlaneMesh.new(); plane.size = Vector2(2400,2400)
	var m := _paint("07090b"); m.roughness = .08; m.metallic = .3
	_add(plane,"07090b",Transform3D(Basis.IDENTITY,Vector3(-100.,-.95+.25*float(place.night.water),0.)))

func _floods() -> void:
	for id in place.drive.closed:
		var at: Transform3D = place.drive.beside(id,place.drive.closed[id])
		if id!="cider":
			var plane := PlaneMesh.new(); plane.size = Vector2(80,40)
			_add(plane,"07090b",Transform3D(at.basis,Vector3(at.origin.x,.32,at.origin.z)))
		var ends: Array = [2.] if place._came!=place.FLOODS[id][3] or id=="cider" else [-2.]
		for e: float in ends:
			var bar := _group(place.drive.beside(id,place.drive.closed[id]-e))
			for x: float in [-1.7,1.7]:
				for y: float in [.55,.95]:
					for k in 6: place._b(bar,Vector3(x-1.25+k*.5,y,0),Vector3(.5,.2,.03),"ivory" if k%2 else "jacket")
				for s: float in [-1.2,1.2]: place._b(bar,Vector3(x+s,.55,.03),Vector3(.06,1.1,.06),"box")
				place._ball(bar,Vector3(x,1.16,0),Vector3(.16,.16,.1),"amber")

func _signs() -> void:
	for s in SIGNS:
		var way := int(s[2])
		var at: Transform3D = place.drive.beside(s[0],s[1],way*6.6)
		if way<0: at.basis = at.basis.rotated(Vector3.UP,PI)
		var node := _group(at)
		var tall: float = .32*s[3].size()+.16
		place._b(node,Vector3(0,1.7+tall*.5,0),Vector3(2.9,tall,.02),"green")
		for x: float in [-1.,1.]: place._b(node,Vector3(x,1.2,-.05),Vector3(.09,3.0,.07),"box")
		for i in s[3].size():
			var text := Label3D.new(); node.add_child(text)
			text.text = s[3][i]; text.font_size = 96; text.pixel_size = .0022; text.shaded = true; text.outline_size = 0
			text.modulate = Color("e6ebe2"); text.position = Vector3(0,1.7+tall-.24-.32*i,.02)

func _clear(p: Vector3, room: float) -> bool:
	for id in place.drive.roads:
		var line: PackedVector3Array = place.drive.roads[id].line
		for i in range(0,line.size(),3):
			if Vector2(line[i].x-p.x,line[i].z-p.z).length()<room+4.: return false
	return true

func _many(mesh: Mesh, key: String, spots: Array[Transform3D]) -> void:
	var many := MultiMesh.new(); many.transform_format = MultiMesh.TRANSFORM_3D; many.mesh = mesh; many.instance_count = spots.size()
	for i in spots.size(): many.set_instance_transform(i,spots[i])
	var node := MultiMeshInstance3D.new(); node.multimesh = many; node.material_override = _paint(key); add_child(node)

func _trees() -> void:
	var random := RandomNumberGenerator.new(); random.seed = 1965
	var firs: Array[Transform3D] = []; var apples: Array[Transform3D] = []
	for id in ["first","highway","levee","bench","school","lane","fire","poles"]:
		for i in int(place.drive.length(id)/6.):
			for s: float in [-1.,1.]:
				var p: Vector3 = place.drive.beside(id,i*6.+random.randf()*4.,s*random.randf_range(14.,44.)).origin
				p.y = land(p.x,p.z)
				if p.y<-1.6 or not _clear(p,9.) or _taken(p) or _in_orchard(p): continue
				firs.append(Transform3D(Basis(Vector3.UP,random.randf()*TAU).scaled(Vector3.ONE*random.randf_range(.7,1.4)),p))
	for o in ORCHARDS:
		for row in 6:
			var d: float = o[1]
			while d<o[2]:
				var p: Vector3 = place.drive.beside(o[0],d,o[3]*(12.+row*6.)).origin
				p.y = land(p.x,p.z)
				apples.append(Transform3D(Basis(Vector3.UP,random.randf()*TAU),p))
				d += 6.6
	var fir := CylinderMesh.new(); fir.top_radius = .05; fir.bottom_radius = 2.3; fir.height = 13.; fir.radial_segments = 7; fir.rings = 1
	for i in firs.size(): firs[i].origin.y += 7.*firs[i].basis.y.length()
	_many(fir,"0f1712",firs)
	var crown := SphereMesh.new(); crown.radius = 1.7; crown.height = 2.6; crown.radial_segments = 8; crown.rings = 5
	for i in apples.size(): apples[i].origin.y += 2.5
	_many(crown,"1b2017",apples)
	var trunk := CylinderMesh.new(); trunk.top_radius = .1; trunk.bottom_radius = .14; trunk.height = 1.8; trunk.radial_segments = 6
	var stems: Array[Transform3D] = []
	for a in apples: stems.append(a.translated(Vector3.DOWN*1.6))
	_many(trunk,"2a231b",stems)

func _in_orchard(p: Vector3) -> bool:
	for o in ORCHARDS:
		var at: Transform3D = place.drive.beside(o[0],(o[1]+o[2])*.5,o[3]*27.)
		var q := at.affine_inverse()*p
		if absf(q.x)<22. and absf(q.z)<(o[2]-o[1])*.5+5.: return true
	return false

func _taken(p: Vector3) -> bool:
	for id in place.STOPS:
		if place.spot(id).distance_to(p)<30.: return true
	for h in PORCHES:
		if place.drive.beside(h[0],h[1],h[2]*19.).origin.distance_to(p)<13.: return true
	return false

func _poles() -> void:
	# From the exchange along the road to the station. The last span is cut.
	var tops: Array[Vector3] = []
	for id in ["poles","home"]:
		var d := 20. if id=="poles" else 10.
		while d<place.drive.length(id)-6.:
			var at: Transform3D = place.drive.beside(id,d,7.6)
			var node := _group(at)
			place._b(node,Vector3(0,3.8,0),Vector3(.24,9.4,.24),"strap")
			place._b(node,Vector3(0,7.9,0),Vector3(2.2,.12,.1),"strap")
			tops.append(at.origin+Vector3.UP*8.05)
			d += 38.
	for i in tops.size()-2: _wire(tops[i],tops[i+1],1.1)
	var a := tops[-2]; var b := tops[-1]
	_wire(a,Vector3(a.x-5.,-.6,a.z+1.5),.2)
	_wire(b,Vector3(b.x+4.,-.6,b.z+1.),.3)

func _wire(a: Vector3, b: Vector3, sag: float) -> void:
	var tool := SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 13:
		var p := a.lerp(b,i/12.)+Vector3.DOWN*sag*4.*(i/12.)*(1.-i/12.)
		for k in 3: tool.add_vertex(p+Vector3(0,cos(k*TAU/3.),sin(k*TAU/3.))*.022)
	for i in 12:
		for k in 3:
			var u := i*3+k; var v := i*3+(k+1)%3
			for n in [u,v,u+3,v,v+3,u+3]: tool.add_index(n)
	tool.generate_normals()
	_add(tool.commit(),"0a0a0a")

func _house(node: Node3D, wide: float, deep: float, tall: float, key := "3a3d3c") -> void:
	var box := BoxMesh.new(); box.size = Vector3(wide,tall+2.,deep)
	var body := _add(box,key); body.reparent(node,false); body.position = Vector3(0,tall*.5-1.,-deep*.5)
	var roof := PrismMesh.new(); roof.size = Vector3(deep+1.,tall*.55,wide+.8)
	var top := _add(roof,"191b1c"); top.reparent(node,false)
	top.transform = Transform3D(Basis(Vector3.UP,PI/2),Vector3(0,tall*1.27,-deep*.5))

func facing(id: String, d: float, off: float) -> Transform3D:
	var at: Transform3D = place.drive.beside(id,d,off)
	var road: Vector3 = place.drive.beside(id,d).origin
	at.basis = Basis.looking_at(Vector3(at.origin.x-road.x,0.,at.origin.z-road.z).normalized())
	return at

func _houses() -> void:
	for i in PORCHES.size():
		var h: Array = PORCHES[i]
		var node := _group(facing(h[0],h[1],h[2]*17.))
		_house(node,8.5,7.,3.2)
		place._b(node,Vector3(0,.32,1.1),Vector3(5.4,.12,2.2),"box")
		for x: float in [-2.6,2.6]: place._b(node,Vector3(x,1.5,2.1),Vector3(.12,2.4,.12),"paint")
		place._b(node,Vector3(0,2.75,1.1),Vector3(5.8,.1,2.4),"iron")
		# One more on every trip.
		if i<place.trips:
			place._b(node,Vector3(1.1,.45,1.5),Vector3(.46,.14,.36),"enamel")
			place._c(node,Vector3(1.1,.57,1.5),.042,.095,"ivory")

func _stops() -> void:
	var sheriff := _group(facing("first",153.,17.)); _house(sheriff,14.,9.,3.6,"4a3a33")
	_lamp(sheriff,Vector3(0,3.2,.5),"3a6cff",0. if place.night.has("cells_done") else 2.4,16.)
	var school := _group(facing("school",342.,-26.)); _house(school,44.,14.,4.4,"4d3830")
	_lamp(school,Vector3(14.,3.,.6),"ffd9a0",1. if place._calls("school") else 0.,12.)
	var fire := _group(facing("fire",244.,-18.)); _house(fire,16.,12.,4.8,"4a3430")
	_lamp(fire,Vector3(5.,3.6,.5),"ffd9a0",1. if not place.night.has("motel_done") else 0.,12.)
	# The packing sheds, west of the road, with the one lamp Sol stands under.
	var sheds := _group(facing("levee",143.,24.))
	for x: float in [-11.,9.]:
		var part := _group(sheds.transform*Transform3D(Basis.IDENTITY,Vector3(x,0,0))); _house(part,18.,16.,5.4,"3b3530")
	var post := _group(place.drive.beside("levee",152.,6.8))
	place._b(post,Vector3(0,2.8,0),Vector3(.16,5.8,.16),"strap")
	_lamp(post,Vector3(-.9,5.6,0),"ffb35a",3.2,17.)
	var exchange := _group(facing("levee",380.,20.)); _house(exchange,13.,10.,4.2,"54423a")
	var station := _group(Transform3D(Basis(Vector3.UP,PI),place.drive.beside("lot",52.).origin+Vector3(0,0,24)))
	_house(station,15.,12.,3.4,"44484a")
	_lamp(station,Vector3(2.,1.7,.6),"ffdca0",2.,13.)
	place._b(station,Vector3(2.,1.7,.02),Vector3(1.5,1.,.05),"halftube")
	var alice := _group(place.drive.beside("bench",852.).translated_local(Vector3(-2,0,-20))); _house(alice,9.,8.,5.6,"6a6d6a")
	if not place.night.has("house_done"):
		place._b(alice,Vector3(2.,4.1,.03),Vector3(.9,1.2,.05),"tube"); _lamp(alice,Vector3(2.,4.1,1.),"ffd9a0",1.6,14.)

func _lamp(parent: Node3D, at: Vector3, tint: String, power: float, reach: float) -> void:
	if power<=0.: return
	var light: OmniLight3D = place._bulb(parent,at,tint,power,reach)
	light.light_cull_mask = place.LAYER
	var glass: MeshInstance3D = place._ball(parent,at,Vector3.ONE*.22,"tube")
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(tint)*2.
	glass.material_override = m

func _cider() -> void:
	# A yellow roof under the water, and light where the windows are.
	var bus := _group(place.drive.beside("cider",136.,1.)); bus.position.y = -3.1; bus.rotate_object_local(Vector3.RIGHT,-.10); bus.rotate_object_local(Vector3.BACK,.12)
	place._b(bus,Vector3(0,1.5,0),Vector3(2.4,2.1,9.),"jacket")
	for i in 7: place._b(bus,Vector3(0,1.9,-3.6+i*1.2),Vector3(2.44,.5,.9),"amber")

func _ladder() -> void:
	# It stands at the sixth tree from the road, and one nearer on every trip.
	var row := clampi(6-place.trips,0,5)
	for o in ORCHARDS:
		var at: Transform3D = facing(o[0],lerpf(o[1],o[2],.5),o[3]*(12.+row*6.))
		at.origin.y = land(at.origin.x,at.origin.z)
		_steps(_group(at.translated_local(Vector3(1.4,0,1.2))))

func _steps(node: Node3D) -> void:
	for x: float in [-.3,.3]:
		var leg: MeshInstance3D = place._b(node,Vector3(x,1.6,0),Vector3(.05,3.4,.07),"ivory"); leg.rotation.x = -.22
	for i in 8: place._b(node,Vector3(0,.35+i*.38,.29-i*.085),Vector3(.62,.04,.06),"ivory")

func _car() -> void:
	if not SEDAN.has(place.trips) or place._came!="yard" or place.said.get("sedan",0)==place.trips: return
	var s: Array = SEDAN[place.trips]
	var at: Transform3D = place.drive.beside(s[0],s[1],-1.8*s[2])
	if s[2]>0: at.basis = at.basis.rotated(Vector3.UP,PI)
	sedan = _group(at)
	place._b(sedan,Vector3(0,.62,0),Vector3(1.85,.55,5.),"paint")
	place._b(sedan,Vector3(0,1.42,.3),Vector3(1.5,.06,1.7),"paint")
	for x: float in [-.72,.72]:
		for z: float in [-.6,1.15]: place._b(sedan,Vector3(x,1.13,z),Vector3(.06,.58,.06),"paint")
	_lamp(sedan,Vector3(0,1.34,.3),"ffd6a0",.8,4.)

func _person(who: String) -> void:
	var p: Vector3 = place.meeting_point(who)
	var node := _group(Transform3D(Basis.IDENTITY,p))
	if who=="lyle":
		place._b(node,Vector3(.9,.55,.6),Vector3(.1,1.1,.1),"box"); place._b(node,Vector3(.9,1.18,.6),Vector3(.2,.22,.48),"steel")
	place._ball(node,Vector3(0,.75,0),Vector3(.5,1.55,.4),"seal")
	place._ball(node,Vector3(0,1.62,0),Vector3(.2,.26,.22),"seal")
	if who=="sol": place._b(node,Vector3(.3,1.0,.1),Vector3(.14,.5,.4),"enamel")
	else:
		_lamp(node,Vector3(-.36,.8,.2),"ffb765",1.3,8.)
	people[who] = node

func gone(who: String) -> void:
	if people.has(who): people[who].queue_free(); people.erase(who)

func frame(_dt: float) -> void:
	if not sedan: return
	# Once it is well behind and nobody looks, it has never been there.
	var off: Vector3 = sedan.position-place.drive.at
	if off.length()<20.: _sedan_passed = true
	if _sedan_passed and off.length()>90. and off.normalized().dot(-place.player.camera.global_basis.z)<.2:
		sedan.queue_free(); sedan = null
		place.said["sedan"] = place.trips
