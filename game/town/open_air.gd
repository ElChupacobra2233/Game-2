extends Node3D
## The outdoors that every place shares: the storm overhead, roads and ground in
## the rain, water with a current, the trees round it, lamps in wet air.
##
##	const OpenAir := preload("res://town/open_air.gd")
##	var air := OpenAir.new()
##	func build() -> void:
##		add_child(air)
##		air.build(self)
##		var road = air.road([Vector3(0.,0.,30.),Vector3(1.,0.,-10.),Vector3(9.,.6,-60.)])
##		air.lamp(0,road.beside(22.,5.)+Vector3.UP*6.,air.SODIUM)
##		air.pond(Rect2(-12.,-70.,40.,24.),.15,Vector2(.4,0.))
##		air.clearing(Vector3(0.,0.,-15.),Vector2(90.,16.),PI/2.)
##		air.roof(Vector3(7.,3.,-12.),Vector2(8.,5.))
##
## All of it is local to the place that this is a child of. The order does not
## matter: rain and splashes are laid out once build() of the place is over.
## tools/town/air/README.md has it all.

const AIR := "res://town/air/"
const STORM := "res://storm/"
const LAYER := 1024
const Road := preload("res://town/air/road.gd")
const Follow := preload("res://town/air/follow.gd")
const Things := preload("res://town/air/things.gd")
const Trees := preload("res://town/air/trees.gd")

# Lamps of 1997: radiant intensity along the axis, white paper at one metre
# being 1 for a radiance of 1. 1 is about 160 candela.
const SODIUM := Vector3(40.,16.5,3.2)		# A cobra head on a wooden pole.
const MERCURY := Vector3(11.6,18.,16.4)		# An old yard light.
const HALIDE := Vector3(34.,36.,31.)		# Over a petrol pump.
const TUBE := Vector3(5.2,7.,6.4)			# A fluorescent tube under a canopy.
const BULB := Vector3(3.6,2.1,.95)			# 100 watts over a door.
const LOW_BEAM := Vector3(330.,274.,192.)	# One lamp of a county car, for eyes that are used to the dark.
const AMBER := Vector3(3.2,1.25,.07)		# A flasher on a barricade.

# How many drops near, how many far, how many splashes near and far, and how
# many that only a beam shows.
const DROPS := [2600,4200,900,900,1500]
const NEAR := 23.	# From here on a group of trees is plates.
const CELL := .25	# Metres of one cell of the map that holds what lies on top.
const TIMBER := ["fir_a","fir_b","fir_c","hemlock_a","hemlock_b","hemlock_c","cedar_a","cedar_b","veteran_a","pole_a","pole_b","snag_a"]
const THICKET := ["sapling_a","sapling_b","sapling_c","alder_b","alder_c","willow_a","willow_c","bramble_a","bramble_b","pole_a","pole_b"]
const BRUSH := ["alder_c","sapling_a","sapling_b","sapling_c","willow_a","willow_b","bramble_a","bramble_b"]

static var _plates := {}

var place: Node3D
var rain: MeshInstance3D
var _lands: Array = []		# [mesh, pose] of everything rain falls on.
var _roofs: Array = []		# [middle of the top, size, turn]
var _reach := AABB()		# Where more will come, for a road that is laid as it goes.
var _done := false
var _flashers: Array[int] = []
var _top_map := {}
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	name = "Open air"

func build(at: Node3D, sky := true) -> void:
	place = at
	_rng.seed = hash(place.name)
	haze()
	clearing(Vector3.ZERO,Vector2(1000.,1000.),0.,0.,0.)
	headlights(Vector3.ZERO,Vector3.FORWARD,0.)
	if sky: _sky()
	_beam(-1,.62,.42)
	for k in 2: _beam(-2-k,.70,.17,26.)
	_finish.call_deferred()

func _exit_tree() -> void:
	headlights(Vector3.ZERO,Vector3.FORWARD,0.)
	haze()
	Trees.clear()
	Things.clear()

# The air. --------------------------------------------------------------------

## How thick the air is against the storm at the station, the mist on the ground
## (0 to 1), and how high that ground and the mist over it are.
func haze(share := 1., mist := 0., ground_height := 0., depth := 1.2) -> void:
	var base := place.global_position.y if place and place.is_inside_tree() else 0.
	RenderingServer.global_shader_parameter_set("town_air",Vector4(share,mist,base+ground_height,depth))

## What wet things mirror: the opening between the trees. Size is its length and
## width, turn the way its length runs (0 is east, PI/2 is north), through the
## share of the sky that comes through what stands round it.
func clearing(centre: Vector3, size: Vector2, turn := 0., height := 16., through := .3) -> void:
	var at := place.to_global(centre) if place and place.is_inside_tree() else centre
	RenderingServer.global_shader_parameter_set("town_wood_at",Vector4(at.x,at.z,size.x*.5,size.y*.5))
	RenderingServer.global_shader_parameter_set("town_wood_way",Vector4(cos(turn),-sin(turn),height,through))

## The car that the player drives: middle between its lamps, the way it looks, how
## bright. 0 is off. Call it as often as it moves.
func headlights(at: Vector3, way: Vector3, level := 330., apart := 1.24) -> void:
	var here := place!=null and place.is_inside_tree()
	var p := place.to_global(at) if here else at
	var w := (place.global_basis*way if here else way).normalized()
	RenderingServer.global_shader_parameter_set("town_head_at",Vector4(p.x,p.y,p.z,level))
	RenderingServer.global_shader_parameter_set("town_head_way",Vector4(w.x,w.y,w.z,apart*.5))

## What a beam leaves in the wet air. Wide is the radius of its cone at one metre.
func _beam(which: int, wide: float, gain := 1., reach := 15.) -> void:
	var points := PackedVector3Array([Vector3.ZERO,Vector3(0.,0.,1.)])
	var order := PackedInt32Array()
	for i in 20:
		points.append(Vector3(cos(i*TAU/20.)*wide,sin(i*TAU/20.)*wide,1.))
		order.append_array([0,2+i,2+(i+1)%20,1,2+(i+1)%20,2+i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = order
	var cone := ArrayMesh.new()
	cone.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	cone.custom_aabb = AABB(Vector3.ONE*-500.,Vector3.ONE*1000.)
	var it := _add(cone,"Beam",finish("beam",{"which":which,"gain":gain,"reach":reach,"wide":wide,"weather":AIR+"noise.png"},-1))
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _sky() -> void:
	var ball := SphereMesh.new()
	ball.radius = 190.
	ball.height = 380.
	ball.radial_segments = 48
	ball.rings = 24
	var it := _add(ball,"Sky",finish("sky",{"cloud":STORM+"land_sky.webp","stroke":STORM+"land_bolt.webp","fork":STORM+"land_fork.webp"},-20))
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	it.set_script(Follow)
	it.set_process(true)

# Finishes. -------------------------------------------------------------------

## A material on one of the shaders in town/air/. What is a path becomes a sheet.
func finish(shader: String, values := {}, priority := 0) -> ShaderMaterial:
	var it := ShaderMaterial.new()
	it.shader = load(shader if shader.begins_with("res://") else AIR+shader+".gdshader")
	for key: String in values: it.set_shader_parameter(key,load(values[key]) if values[key] is String else values[key])
	it.render_priority = priority
	return it

## Colour and relief as tools/storm/lot_kit.py writes them: path_sheet.png and
## path_relief.png. Baked says that shade.py has written what each corner sees.
func solid(path: String, baked := false, values := {}) -> ShaderMaterial:
	return finish("solid",{"sheet":path+"_sheet.png","relief":path+"_relief.png","weather":AIR+"noise.png","baked":baked}.merged(values,true))

## A finish without a sheet, for gray boxes and for posts. Colour is as on a
## screen. Values as in air/plain.gdshader: rough, metal, film, grain, rain, glow.
func plain(colour := Color(.4,.4,.4), values := {}) -> ShaderMaterial:
	var l := colour.srgb_to_linear()
	return finish("plain",{"weather":AIR+"noise.png","tint":Vector3(l.r,l.g,l.b)}.merged(values,true))

# Roads, ground and water. ----------------------------------------------------

## A county road through these points. What it can do stands in air/road.gd.
func road(points: Array, options := {}) -> Road:
	var it := Road.new()
	it.name = "Road"
	add_child(it,true)
	if options.get("stream",false):
		for p: Vector3 in points: _reach = AABB(p,Vector3.ONE*.1) if _reach.size==Vector3.ZERO else _reach.expand(p)
		_reach = _reach.grow(24.)
	it.lay(self,points,options)
	return it

## Ground out of one mesh. Path names the three sheets of the place: path_stuff,
## path_lie and path_light, .png. The mesh is walked on, and rain lands on it.
func ground(mesh: Mesh, path: String, values := {}, walked := "asphalt", pose := Transform3D.IDENTITY) -> MeshInstance3D:
	var sheets := {"tiles":AIR+"ground_tiles.webp","reliefs":AIR+"ground_relief.webp","stuff":path+"_stuff.png","lie":path+"_lie.png",
		"light_":path+"_light.png","weather":AIR+"noise.png","ring":STORM+"flood_ring.png"}.merged(values,true)
	var it := _add(mesh,"Ground",finish("ground",sheets),pose.origin)
	it.transform = pose
	it.material_override.next_pass = finish("mirror",sheets,-9)
	it.set_meta("sheets",sheets)
	rain_on(mesh,pose)
	if walked and place.has_method("_solid"): place._solid(place,mesh,walked,pose)
	return it

## Lines on that ground, a mesh with its UVs a few millimetres higher. COLOR is
## the paint and in alpha how much is left of it.
func paint(mesh: Mesh, on: MeshInstance3D, beads := 2.2) -> MeshInstance3D:
	var it := _add(mesh,"Paint",finish("paint",on.get_meta("sheets").merged({"beads":beads})),on.position)
	it.transform = on.transform
	return it

## Standing water, or water that creeps: a level sheet over that part of x and z.
## Whatever is lower shows through it, and what gives light down there glows.
## Values: murk (1 per metre that hides the ground, 5 is a river, 1.2 a clear
## pool), silt (its colour), rough_ (height of its waves), open (share of the sky).
func pond(area: Rect2, level: float, current := Vector2.ZERO, values := {}) -> MeshInstance3D:
	var speed := current.length()
	var way := Vector3(current.x,0.,current.y).normalized() if speed>0. else Vector3.BACK
	var steps := Vector2i(clampi(int(area.size.x/2.),1,60),clampi(int(area.size.y/2.),1,60))
	var sheet := _Sheet.new()
	for j in steps.y+1:
		for i in steps.x+1:
			sheet.point(Vector3(area.position.x+area.size.x*i/steps.x,level,area.position.y+area.size.y*j/steps.y),Vector2.ZERO,way,Color(1. if speed>0. else 0.,.15 if speed>.5 else 0.,0.,1.))
	sheet.grid(steps.x+1,steps.y+1)
	return _water(sheet.commit(),level,{"speed":speed}.merged(values,true))

## A river, a ditch or a gutter along a line, from where it comes to where it goes.
func river(points: Array, width: float, speed := 1.6, values := {}) -> MeshInstance3D:
	var line := Curve3D.new()
	for i in points.size():
		var way: Vector3 = (points[mini(points.size()-1,i+1)]-points[maxi(0,i-1)])*.18
		line.add_point(points[i],-way,way)
	var length := line.get_baked_length()
	var rows := maxi(2,int(length/clampf(width*.5,.5,4.)))
	var columns := 9
	var sheet := _Sheet.new()
	for j in rows+1:
		var d := length*j/rows
		var here := line.sample_baked(d,true)
		var way := (line.sample_baked(minf(length,d+.3),true)-line.sample_baked(maxf(0.,d-.3),true)).normalized()
		var side := way.cross(Vector3.UP).normalized()
		for i in columns:
			var u := float(i)/(columns-1)*2.-1.
			# It runs fastest in the middle and drags along the banks.
			sheet.point(here+side*(u*width*.5),Vector2(u,d),way,Color(1.-.75*u*u*u*u,clampf(.10+.5*absf(u)*absf(u)*absf(u),0.,1.),0.,1.))
	sheet.grid(columns,rows+1)
	return _water(sheet.commit(),points[0].y,{"speed":speed}.merged(values,true))

func _water(mesh: Mesh, _level: float, values: Dictionary) -> MeshInstance3D:
	var it := _add(mesh,"Water",finish("water",{"weather":AIR+"noise.png","ring":STORM+"flood_ring.png"}.merged(values),-9))
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_on(mesh)
	return it

## Something modelled that rain also falls on.
func rain_on(mesh: Mesh, pose := Transform3D.IDENTITY) -> void:
	if _done:
		_raise(mesh,pose)
		_top_map.sheet.update(Image.create_from_data(_top_map.wide,_top_map.tall,false,Image.FORMAT_RF,_top_map.high.to_byte_array()))
	else: _lands.append([mesh,pose])

## No rain falls under this. At is the middle of its top, size its length and
## width, turn its bearing.
func roof(at: Vector3, size: Vector2, turn := 0.) -> void: _roofs.append([at,size,turn])

# Lamps. ----------------------------------------------------------------------

## One of the eight lamps of the place, with what it leaves in the wet air. Shade
## is where it cuts off, as cosines round the aim. Wide is the reach of its halo.
func lamp(index: int, at: Vector3, colour := SODIUM, aim := Vector3.DOWN, shade := Vector2(-.03,.40), wide := 1.8, haze_ := 1., group := -1) -> void:
	place.lamp(index,at,colour,aim,shade,haze_,group)
	_halo(index,at,wide)

## The head lamps of a car that stands still take two of the eight. At is the
## middle between them.
func car_lamps(first: int, at: Vector3, way: Vector3, level := 1., group := -1, apart := 1.24) -> void:
	var side := way.cross(Vector3.UP).normalized()*(apart*.5)
	for k in 2:
		var p := at+side*(k*2.-1.)
		place.lamp(first+k,p,LOW_BEAM*level,way,Vector2.ZERO,1.,group,.075,2.)
		_halo(first+k,p,1.5)

## A lamp that burns under water. Level is the height of the water over it.
func sunk_lamp(index: int, at: Vector3, level: float, colour := LOW_BEAM*.3, aim := Vector3.FORWARD, group := -1) -> void:
	var base := place.global_position.y if place.is_inside_tree() else 0.
	place.lamp(index,at,colour,aim,Vector2(0.,base+level),0.,group,.1,3.)

func _halo(index: int, at: Vector3, wide: float) -> void:
	var card := QuadMesh.new()
	card.size = Vector2.ONE*wide*2.
	card.custom_aabb = AABB(-Vector3.ONE*wide*1.5,Vector3.ONE*wide*3.)
	var it := _add(card,"Halo %d" % index,finish("halo",{"lamp":index,"wide":wide},-2),at)
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# What stands round it. -------------------------------------------------------

## A wall of trees along a line, on its left hand as you go, depth metres deep.
## For what nobody can walk up to.
func timber(line: Array, depth := 16., density := .10, open := .5, kinds := TIMBER) -> void:
	_stand(self,line,depth,kinds,density,open,1.)

## Undergrowth and saplings along a line, in the same way.
func brush(line: Array, depth := 3., density := .30, open := .6, kinds := BRUSH) -> void:
	_stand(self,line,depth,kinds,density,open,.9)

## What a road has on both sides of one of its pieces.
func stand_along(road_: Road, piece: Node3D, from: float, to: float, seed_: int) -> void:
	_rng.seed = seed_
	var parts := {}
	_front(piece,from,to,[-1.,1.],func(d: float, side: float, out: float) -> Vector3: return road_.beside(d,side*out),
		func(d: float, side: float, out: float) -> bool: return _free(road_,d,side,out),.7)
	for side: float in [-1.,1.]:
		if road_.sides[1 if side>0. else 0]=="bank": _sod(road_,piece,from,to,side)
	for side: float in [-1.,1.]:
		for k in int((to-from)*.52):
			var out := 12.5+9.5*pow(_rng.randf(),1.2)
			var d := lerpf(from,to,_rng.randf())
			if not _free(road_,d,side,out): continue
			_plate(parts,TIMBER[_rng.randi()%TIMBER.size()],road_.beside(d,side*out),_rng.randf_range(.78,1.16),.62*lerpf(1.,.35,(out-9.)/13.))
		for k in int((to-from)*.42):
			var out := 12.+4.*_rng.randf()
			var d := lerpf(from,to,_rng.randf())
			if not _free(road_,d,side,out-1.): continue
			_plate(parts,BRUSH[_rng.randi()%BRUSH.size()],road_.beside(d,side*out),_rng.randf_range(.5,.95),.6)
		# Behind them a wood is a wood: young stuff and trunks, down to the ground.
		for k in int((to-from)*1.5):
			var out := 15.+8.*_rng.randf()
			_plate(parts,THICKET[_rng.randi()%THICKET.size()],road_.beside(lerpf(from,to,_rng.randf()),side*minf(out,21.5)),_rng.randf_range(.75,1.35),.3)
		for k in int((to-from)*.8):
			var foot := road_.beside(lerpf(from,to,_rng.randf()),side*21.5)
			var away := (foot-road_.at((from+to)*.5).origin).normalized()
			_plate(parts,TIMBER[_rng.randi()%TIMBER.size()],foot+Vector3(away.x,0.,away.z)*(14.*_rng.randf()),_rng.randf_range(.8,1.2),.25)
	_plant(piece,parts)
	for side: float in [-1.,1.]:
		var line := []
		for k in 4:
			var foot := road_.beside(lerpf(from,to,k/3.),side*21.5)
			var level: Vector3 = road_.at(lerpf(from,to,k/3.)).basis.x*side
			line.append(foot+Vector3(level.x,0.,level.z).normalized()*15.)
		_thicket(piece,line,from)

## Torn sod hangs over the edge of a cut.
func _sod(road_: Road, piece: Node3D, from: float, to: float, side: float) -> void:
	var edge_ := func(d: float) -> Vector3: return road_.beside(d,side*(road_.brink(d,side)+3.42))
	var spots: Array[Transform3D] = []
	var sky := PackedFloat32Array()
	var d := from+_rng.randf()
	while d<to:
		if _rng.randf()<.88 and _free(road_,d,side,road_.brink(d,side)+5.4):
			var at: Vector3 = edge_.call(d)
			var along: Vector3 = (edge_.call(d+.9)-edge_.call(d-.9)).normalized()
			var z := road_.at(d).origin-at
			z = Vector3(z.x,0.,z.z)
			z = (z-along*z.dot(along)).normalized()
			var x := along if along.dot(Vector3.UP.cross(z))>0. else -along
			spots.append(Transform3D(Basis(x,z.cross(x),z).scaled(Vector3.ONE*_rng.randf_range(.85,1.2)),at))
			sky.append(.9)
		d += _rng.randf_range(1.5,2.2)
	if spots: Trees.scatter(self,piece,"sod",spots,sky).visibility_range_end = 40.

## The dark behind the last trees.
func _thicket(parent: Node3D, line: Array, from := 0., tall := 13.) -> void:
	var sheet := _Sheet.new()
	var d := from
	var up := PackedVector2Array()
	for i in line.size():
		if i>0: d += line[i].distance_to(line[i-1])
		for h: float in [-1.5,tall*1.6]:
			sheet.point(line[i]+Vector3.UP*h,Vector2(d,0.),Vector3.RIGHT,Color(tall/20.,0.,0.))
			up.append(Vector2(0.,h))
	sheet.grid(2,line.size())
	_add(sheet.commit(up),"Thicket",finish("thicket",{"weather":AIR+"noise.png"}),Vector3.ZERO,parent).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## The first row of a wood on the left hand of a line, where a walker comes up to it:
## whole trees behind the line, ferns between them, grass before it. For the depth
## behind them take timber().
func edge(line: Array, open := .7) -> void:
	var node := Node3D.new()
	node.name = "Edge"
	add_child(node)
	var ends := [0.]
	for i in line.size()-1: ends.append(ends[i]+line[i].distance_to(line[i+1]))
	var spot := func(d: float, _side: float, out: float) -> Vector3:
		var i := 0
		while i<line.size()-2 and d>ends[i+1]: i += 1
		var along: Vector3 = line[i+1]-line[i]
		return line[i]+along*((d-ends[i])/maxf(.01,ends[i+1]-ends[i]))+Vector3(along.z,0.,-along.x).normalized()*(out-8.4)
	for k in int(ceil(ends[-1]/24.)):
		_front(node,k*24.,minf(ends[-1],k*24.+24.),[1.],spot,func(_d: float, _side: float, _out: float) -> bool: return true,open)

## Out counts from the middle of a road: trees stand from 8.4 on, ferns from 6.2,
## grass from 4.3. Past the reach of a flashlight plates stand in for the trees, a
## dozen metres of one side at a time.
func _front(parent: Node3D, from: float, to: float, sides: Array, spot: Callable, free_: Callable, open: float) -> void:
	var small := {}
	for side: float in sides:
		for part in 2:
			var end := lerpf(from,to,(part+1)*.5)
			var d := lerpf(from,to,part*.5)+3.5*_rng.randf()
			var trees := []
			while d<end:
				var out := 8.4+2.8*_rng.randf()
				if free_.call(d,side,out):
					var luck := _rng.randf()
					var kind := "fir_old" if luck<.42 else ("fir_middle" if luck<.60 else ("alder_a" if luck<.74 else ("alder_b" if luck<.86 else "fir_young")))
					trees.append([kind,spot.call(d,side,out+(1. if kind=="fir_old" else 0.)),_rng.randf_range(.8,1.15)])
				d += _rng.randf_range(5.5,10.5)
			_group(parent,trees,open)
		for clump in int((to-from)*.42):
			var out := 6.6+6.*_rng.randf()
			var at := lerpf(from,to,_rng.randf())
			for i in 1+_rng.randi()%4: _tuft(spot,free_,small,"fern_a" if _rng.randf()<.65 else "fern_b",at+_rng.randfn(0.,.8),side,out+_rng.randfn(0.,.7),6.2,_rng.randf_range(.7,1.15))
		for clump in int((to-from)*.55):
			var out := 4.6+3.6*pow(_rng.randf(),1.3)
			var at := lerpf(from,to,_rng.randf())
			for i in 2+_rng.randi()%5: _tuft(spot,free_,small,"grass_a" if _rng.randf()<.5 else "grass_b",at+_rng.randfn(0.,.45),side,out+_rng.randfn(0.,.22),4.3,_rng.randf_range(.55,1.2))
		# What lies about: beaten grass by the gravel, leaves under the trees, sticks.
		for k in int((to-from)*1.5): _tuft(spot,free_,small,"mat",lerpf(from,to,_rng.randf()),side,4.5+3.4*pow(_rng.randf(),1.4),4.4,_rng.randf_range(.6,1.25),true)
		for k in int((to-from)*.9): _tuft(spot,free_,small,"leaves",lerpf(from,to,_rng.randf()),side,5.2+6.5*_rng.randf(),4.8,_rng.randf_range(.7,1.4),true)
		for k in int((to-from)*.4): _tuft(spot,free_,small,"stick",lerpf(from,to,_rng.randf()),side,4.6+7.*_rng.randf(),4.3,_rng.randf_range(.5,1.3),true)
	for name: String in small: Trees.scatter(self,parent,name,small[name][0],small[name][1]).visibility_range_end = 34.

## Trees that stand together: [kind, foot, size] each. Models close by, plates from afar.
func _group(parent: Node3D, trees: Array, open: float) -> void:
	if trees.is_empty(): return
	var far := {}
	for it: Array in trees: _plate(far,Trees.FAR[it[0]][0],it[1],it[2]*Trees.FAR[it[0]][1],open*.85)
	var plates := _plant(parent,far)
	for it in plates: it.visibility_range_begin = NEAR
	for it: Array in trees:
		var tree_ := Trees.stand(self,parent,it[0],it[1],_rng.randf()*TAU,it[2],open)
		tree_.visibility_parent = tree_.get_path_to(plates[0])

func _tuft(spot: Callable, free_: Callable, small: Dictionary, name: String, d: float, side: float, out: float, least: float, size: float, lies := false) -> void:
	if out<least or not free_.call(d,side,out+2.): return
	var lean := Basis(Vector3(_rng.randfn(0.,1.),0.,_rng.randfn(0.,1.)).normalized(),.12*_rng.randf())
	var at: Vector3 = spot.call(d,side,out)
	if lies:
		# Flat on the slope. From a steep one it would slide.
		var up: Vector3 = (spot.call(d+.3,side,out)-at).cross(spot.call(d,side,out+.3)-at).normalized()
		if up.y<0.: up = -up
		if up.y<.88: return
		lean = Basis(Quaternion(Vector3.UP,up))
	if not small.has(name): small[name] = [[] as Array[Transform3D],PackedFloat32Array()]
	small[name][0].append(Transform3D(lean*Basis(Vector3.UP,_rng.randf()*TAU).scaled(Vector3.ONE*size),at-Vector3(0.,0. if lies else .02,0.)))
	small[name][1].append(lerpf(1.,.45,smoothstep(5.,11.,out)))

func _free(road_: Road, d: float, side: float, out: float) -> bool:
	for spot in road_.spots:
		if not spot.has("deep") and spot.side==(1 if side>0. else 0) and d>spot.from-3. and d<spot.to+3. and out<spot.wide+6.: return false
	return true

func _stand(parent: Node3D, line: Array, depth: float, kinds: Array, density: float, open: float, size: float) -> void:
	var parts := {}
	for i in line.size()-1:
		var a: Vector3 = line[i]
		var b: Vector3 = line[i+1]
		var along := b-a
		var left := Vector3(along.z,0.,-along.x).normalized()
		for k in int(Vector2(along.x,along.z).length()*depth*density):
			var back := pow(_rng.randf(),.8)*depth
			_plate(parts,kinds[_rng.randi()%kinds.size()],a+along*_rng.randf()+left*back,size*_rng.randf_range(.78,1.16),open*lerpf(1.,.35,back/depth))
	_plant(parent,parts)
	if depth<8.: return
	var behind := []
	for i in line.size():
		var way: Vector3 = line[mini(line.size()-1,i+1)]-line[maxi(0,i-1)]
		behind.append(line[i]+Vector3(way.z,0.,-way.x).normalized()*(depth+2.))
	_thicket(parent,behind)

func _plant(parent: Node3D, parts: Dictionary) -> Array[MeshInstance3D]:
	var all: Array[MeshInstance3D] = []
	for sheet: String in parts:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = parts[sheet].at
		arrays[Mesh.ARRAY_TEX_UV] = parts[sheet].uv
		arrays[Mesh.ARRAY_TEX_UV2] = parts[sheet].off
		arrays[Mesh.ARRAY_COLOR] = parts[sheet].kind
		arrays[Mesh.ARRAY_INDEX] = parts[sheet].order
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var box := mesh.get_aabb().grow(6.)
		box.size.y += 28.
		mesh.custom_aabb = box
		var it := _add(mesh,"Timber",finish("timber",{"plates":STORM+"land_%s.webp" % sheet,"weather":AIR+"noise.png"}),Vector3.ZERO,parent)
		it.material_override.next_pass = finish("timber_rim",{"plates":STORM+"land_%s.webp" % sheet,"weather":AIR+"noise.png"},-12)
		it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		all.append(it)
	return all

func _plate(parts: Dictionary, label: String, foot: Vector3, scale_: float, open: float) -> void:
	if _plates.is_empty(): _plates = JSON.parse_string(FileAccess.get_file_as_string(STORM+"land_plates.json"))
	var it: Array = _plates[label]
	if not parts.has(it[0]):
		parts[it[0]] = {"at":PackedVector3Array(),"uv":PackedVector2Array(),"off":PackedVector2Array(),"kind":PackedColorArray(),"order":PackedInt32Array()}
	var p: Dictionary = parts[it[0]]
	var flip := _rng.randf()<.5
	var half: float = it[5]*.5*scale_
	var middle: float = it[7]*scale_*(-1. if flip else 1.)
	var low := -.35*scale_
	var tall: float = it[6]*scale_
	var a: float = it[1]+(it[3] if flip else 0.)
	var b: float = it[1]+(0. if flip else it[3])
	var green := label.begins_with("sapling")
	var tint := _rng.randf_range(0.,.35) if it[0]=="timber" or green else _rng.randf_range(.2,.55)
	var stem: float = {"fir_":.2,"vete":.2,"pole":.2,"snag":.2,"heml":.1,"alde":.3}.get(label.left(4),0.)
	var first: int = p.at.size()
	for corner: Array in [[-1.,1.],[1.,1.],[1.,0.],[-1.,0.]]:
		p.at.append(foot)
		p.uv.append(Vector2(a if corner[0]<0. else b,it[2]+(0. if corner[1]>0. else it[4])))
		p.off.append(Vector2(middle+half*corner[0],low+tall*corner[1]))
		p.kind.append(Color(tint,1.-stem if flip else stem,corner[1],open))
	for k: int in [0,1,2,0,2,3]: p.order.append(first+k)

# Things beside a road. They stand with their foot at that point and look along
# turn: 0 is south, PI is north. road.facing(d) is the bearing of one that looks
# at whoever comes along the road.

## One tree. fir, fir_middle, sapling, alder, fern and grass are models one can walk
## up to, hemlock, cedar, pole, snag and willow stand on plates for ten metres and more.
func tree(kind: String, at: Vector3, scale_ := 1., open := .7) -> Node3D:
	var it := _thing("Tree",at,0.)
	if Trees.KINDS.has(kind) or Trees.LOOKS.has(kind):
		Trees.stand(self,it,kind,Vector3.ZERO,_rng.randf()*TAU,scale_,open)
		if not (kind in ["fern","grass"]): _stop(it,Vector3.UP,Vector3(.5,2.,.5)*scale_)
		return it
	it.position = Vector3.ZERO
	var parts := {}
	var known := (TIMBER+BRUSH+["alder_a","alder_b"]).filter(func(k: String) -> bool: return k.begins_with(kind))
	_plate(parts,known[_rng.randi()%known.size()] if known else "fir_a",at,scale_,.5)
	_plant(it,parts)
	return it

## A road sign. Kinds stand in air/things.gd, any other text is put on a green one.
func sign(kind: String, at: Vector3, turn := 0.) -> Node3D:
	var it := _thing("Sign "+kind,at,turn)
	Things.sign_(self,it,kind)
	_stop(it,Vector3(0.,1.,-.05),Vector3(.3,2.,.2))
	return it

## A telephone pole. With the number of a lamp it carries a street lamp, which
## hangs reach metres out along its bearing.
func pole(at: Vector3, turn := 0., lamp_ := -1, colour := SODIUM, tall := 8.4, reach := 1.9) -> Node3D:
	var it := _thing("Pole",at,turn)
	Things.pole(self,it,tall)
	_stop(it,Vector3(0.,1.5,0.),Vector3(.3,3.,.3))
	if lamp_>=0:
		Things.arm(self,it,tall-1.6,reach,lamp_)
		lamp(lamp_,at+Basis(Vector3.UP,turn)*Vector3(0.,tall-1.55,reach),colour)
	return it

## Wires from one pole to the next, four of them.
func wires(poles: Array, sag := .55) -> void:
	var lines := []
	for i in poles.size()-1:
		for x: float in [-1.08,-.42,.42,1.08]:
			var tall := Vector3(x,8.4-.34,.15)
			lines.append([poles[i].transform*tall,poles[i+1].transform*tall,sag])
	_wires(lines,.012,self)

## Posts and three wires through these points, one post at each.
func fence(points: Array) -> Node3D:
	var it := _thing("Fence",Vector3.ZERO,0.)
	Things.fence(self,it,points)
	for i in points.size()-1: _stop_line(points[i],points[i+1],1.1)
	return it

## A steel guard rail, one post at each point. It looks to the right hand of its way.
func rail(points: Array) -> Node3D:
	var it := _thing("Guard rail",Vector3.ZERO,0.)
	Things.rail(self,it,points)
	for i in points.size()-1: _stop_line(points[i],points[i+1],.8)
	return it

func mailbox(at: Vector3, turn := 0., words := "") -> Node3D:
	var it := _thing("Mailbox",at,turn)
	Things.mailbox(self,it,words)
	_stop(it,Vector3(0.,.7,.05),Vector3(.2,1.4,.5))
	return it

## Boards across a road that is closed. With the number of a lamp it flashes amber.
func barricade(at: Vector3, turn := 0., wide := 2.44, lamp_ := -1) -> Node3D:
	var it := _thing("Barricade",at,turn)
	Things.barricade(self,it,wide,lamp_)
	_stop(it,Vector3(0.,.75,0.),Vector3(wide,1.5,.3))
	if lamp_>=0:
		lamp(lamp_,at+Basis(Vector3.UP,turn)*Vector3(wide*.40,1.71,0.),AMBER,Vector3.UP,Vector2(-1.4,-1.2),.7)
		_flashers.append(lamp_)
	return it

func _thing(label: String, at: Vector3, turn: float) -> Node3D:
	var it := Node3D.new()
	it.name = label
	it.position = at
	it.rotation.y = turn
	add_child(it,true)
	return it

func _stop(it: Node3D, at: Vector3, size: Vector3) -> void:
	if place.has_method("_hit"): place._hit(it,at,size)

func _stop_line(a: Vector3, b: Vector3, tall: float) -> void:
	if not place.has_method("_hit"): return
	var body: Node3D = place._hit(self,(a+b)*.5+Vector3.UP*tall*.5,Vector3(.12,tall,Vector2(b.x-a.x,b.z-a.z).length()))
	body.rotation.y = atan2(b.x-a.x,b.z-a.z)

## True when the player has chosen Reduce flashes. Whatever blinks outdoors asks
## in every frame, because the menu can change it at any time.
func calm() -> bool:
	var asked: Variant = place.town.get("calm") if place and place.get("town") else null
	return asked is bool and asked

## How bright something is that blinks: on for so many of its seconds, then off.
## With Reduce flashes it never switches. It swells and sinks, and never goes out.
func blink(seconds := 1.1, on := .4, shift := 0.) -> float:
	var t := Time.get_ticks_msec()*.001+shift
	return .675+.325*sin(t*TAU/3.6) if calm() else float(fmod(t,seconds)<on)

## Amber flashers: on for a third of their second.
func _process(_dt: float) -> void:
	for k: int in _flashers: place.lamp_level(k,blink(1.1,.4,k*.37))

## A wire between two points that hangs sag metres low.
func wire(a: Vector3, b: Vector3, sag := .5, width := .012) -> void: _wires([[a,b,sag]],width,self)

## Any number of them in one mesh: [from, to, sag].
func _wires(lines: Array, width: float, parent: Node3D) -> void:
	if lines.is_empty(): return
	var sheet := _Sheet.new()
	for line: Array in lines:
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		var sag: float = line[2]
		var steps := clampi(int(a.distance_to(b)*.7),4,40)
		var first := sheet.at.size()
		for i in steps+1:
			var t := float(i)/steps
			var slope := (b-a)-Vector3.UP*(4.*sag*(1.-2.*t))
			for side in 2: sheet.point(a.lerp(b,t)-Vector3.UP*(4.*sag*t*(1.-t)),Vector2(t,side),Vector3.RIGHT,Color.WHITE,slope.normalized())
		sheet.grid(2,steps+1,first)
	var mesh := sheet.commit()
	mesh.custom_aabb = mesh.get_aabb().grow(.3)
	_add(mesh,"Wire",finish("wire",{"width":width},-6),Vector3.ZERO,parent).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Rain. -----------------------------------------------------------------------

func _finish() -> void:
	if _done or not is_inside_tree(): return
	_cover()
	_done = true
	# The head lamps of a parked car leave beams in the wet air.
	for i in 8:
		if place._lamps and absf(place._lamps.get_pixel(i,3).a-2.)<.1: _beam(i,.70,.17,26.)
	var points := PackedVector3Array()
	var corners := PackedVector2Array()
	var numbers := PackedFloat32Array()
	var order := PackedInt32Array()
	for kind in DROPS.size():
		for i: int in DROPS[kind]:
			# Few of them are large.
			var size := lerpf(2.2,5.4,pow(_rng.randf(),2.2)) if kind<2 else (lerpf(1.6,3.4,_rng.randf()) if kind==4 else float(kind))
			var own := [_rng.randf(),_rng.randf(),size,[0.,1.,2.,2.,3.][kind]]
			var first := points.size()
			for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
				points.append(Vector3.ZERO)
				corners.append(corner)
				for k in 4: numbers.append(own[k])
			for k: int in [0,1,2,0,2,3]: order.append(first+k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_CUSTOM0] = numbers
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.custom_aabb = AABB(Vector3(-20.,-10.,-20.),Vector3(40.,24.,40.))
	rain = _add(mesh,"Rain",finish("rain",{"burst":STORM+"rain_burst.png","cover":_top_map.sheet,"cover_at":_top_map.at},-3))
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.set_script(Follow)
	rain.set_process(true)

## How high the uppermost thing stands at every place, ground or roof.
func _cover() -> void:
	var box := _reach
	for land: Array in _lands:
		var b: AABB = land[1]*land[0].get_aabb()
		box = b if box.size==Vector3.ZERO else box.merge(b)
	for r: Array in _roofs:
		var b := AABB(r[0]-Vector3(r[1].length(),0.,r[1].length())*.5,Vector3(r[1].length(),0.,r[1].length()))
		box = b if box.size==Vector3.ZERO else box.merge(b)
	if box.size==Vector3.ZERO: box = AABB(Vector3(-1.,0.,-1.),Vector3(2.,0.,2.))
	box = box.grow(1.)
	var cell := maxf(CELL,maxf(box.size.x,box.size.z)/640.)
	var wide := int(ceil(box.size.x/cell))
	var tall := int(ceil(box.size.z/cell))
	var base := place.global_position
	var high := PackedFloat32Array()
	high.resize(wide*tall)
	high.fill(-1000.)
	_top_map = {"high":high,"wide":wide,"tall":tall,"from":box.position,"cell":cell,"up":base.y,
		"at":Vector4(base.x+box.position.x,base.z+box.position.z,1./(wide*cell),1./(tall*cell))}
	for land: Array in _lands: _raise(land[0],land[1])
	_lands.clear()
	for r: Array in _roofs:
		var x: Vector3 = Vector3(cos(r[2]),0.,-sin(r[2]))*(r[1].x*.5)
		var z: Vector3 = Vector3(sin(r[2]),0.,cos(r[2]))*(r[1].y*.5)
		_top(r[0]-x-z,r[0]+x-z,r[0]+x+z)
		_top(r[0]-x-z,r[0]+x+z,r[0]-x+z)
	_top_map.sheet = ImageTexture.create_from_image(Image.create_from_data(wide,tall,false,Image.FORMAT_RF,_top_map.high.to_byte_array()))

func _raise(mesh: Mesh, pose: Transform3D) -> void:
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(at.size()))
		for t in range(0,order.size(),3): _top(pose*at[order[t]],pose*at[order[t+1]],pose*at[order[t+2]])

func _top(a: Vector3, b: Vector3, c: Vector3) -> void:
	var from := Vector2(_top_map.from.x,_top_map.from.z)
	var cell: float = _top_map.cell
	var wide: int = _top_map.wide
	var tall: int = _top_map.tall
	var pa := (Vector2(a.x,a.z)-from)/cell
	var pb := (Vector2(b.x,b.z)-from)/cell
	var pc := (Vector2(c.x,c.z)-from)/cell
	var area := (pb-pa).cross(pc-pa)
	if absf(area)<.00001: return
	var high: PackedFloat32Array = _top_map.high
	for y in range(maxi(0,floori(minf(pa.y,minf(pb.y,pc.y))-.5)),mini(tall,ceili(maxf(pa.y,maxf(pb.y,pc.y))+.5))):
		for x in range(maxi(0,floori(minf(pa.x,minf(pb.x,pc.x))-.5)),mini(wide,ceili(maxf(pa.x,maxf(pb.x,pc.x))+.5))):
			var p := Vector2(x+.5,y+.5)
			var u := (p-pa).cross(pc-pa)/area
			var v := (pb-pa).cross(p-pa)/area
			if u<-.001 or v<-.001 or u+v>1.001: continue
			var h: float = _top_map.up+a.y+(b.y-a.y)*u+(c.y-a.y)*v
			if h>high[y*wide+x]: high[y*wide+x] = h
	_top_map.high = high

# -----------------------------------------------------------------------------

func _add(mesh: Mesh, label: String, material: Material, at := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var it := MeshInstance3D.new()
	it.mesh = mesh
	it.name = label
	it.material_override = material
	it.position = at
	it.layers = LAYER
	(parent if parent else self).add_child(it,true)
	return it

## A sheet of points in rows, for water and wires.
class _Sheet:
	var at := PackedVector3Array()
	var normal := PackedVector3Array()
	var uv := PackedVector2Array()
	var way := PackedFloat32Array()
	var colour := PackedColorArray()
	var order := PackedInt32Array()

	func point(p: Vector3, uv_: Vector2, way_: Vector3, colour_: Color, n := Vector3.UP) -> void:
		at.append(p)
		normal.append(n)
		uv.append(uv_)
		way.append_array([way_.x,way_.y,way_.z,1.])
		colour.append(colour_)

	func grid(wide: int, tall: int, first := 0) -> void:
		for j in tall-1:
			for i in wide-1:
				var a := first+j*wide+i
				for n: int in [a,a+1,a+wide,a+1,a+wide+1,a+wide]: order.append(n)

	func commit(second := PackedVector2Array()) -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = at
		arrays[Mesh.ARRAY_NORMAL] = normal
		arrays[Mesh.ARRAY_TANGENT] = way
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_COLOR] = colour
		arrays[Mesh.ARRAY_INDEX] = order
		if second: arrays[Mesh.ARRAY_TEX_UV2] = second
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return mesh
