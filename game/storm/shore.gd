extends RefCounted
## Where the flood ends: mud, reeds, drowned brush and the timber nearest the
## lot. Plants are plates that face the station (plates.gd).
## Rolls its own dice, so the lot keeps the layout it has.

const Batch = preload("res://storm/batch.gd")
const Plates = preload("res://storm/plates.gd")
const WOOD := Color("#46382b")
const IRON := Color("#383e3e")
# The power line and the lamp by the tank have a clearing.
const LANE := [Vector2(-36.,4.),Vector2(-17.,-10.7),Vector2(-20.8,-20.7)]
const TANK_LAMP := Vector2(15.6,-12.)
const ROWS := [-5.,-2.,-.5,1.,2.,3.,4.,5.2,6.6,8.4,10.5,13.,16.,19.5,24.,32.,48.,84.]

var _dice := RandomNumberGenerator.new()
var _timber := Plates.new()
var _brush := Plates.new()
var _stood: Array = []	# label, place, half width, bearing, flipped

func build(world) -> void:
	_dice.seed = 1121997
	_stands()
	_undergrowth()
	_waterline()
	_channel()
	var bank: ShaderMaterial = world._weather("night_bank",true)
	world._mirror(world._add(_mud().mesh(true),"Drainage channel",bank))
	world._mirror(world._add(_posts().mesh(),"Drowned fence",world._static_mat))
	_raise(world,"Second growth",_timber,preload("res://storm/land_timber.webp"),.24)
	_raise(world,"Drowned brush",_brush,preload("res://storm/land_brush.webp"),.11)

func _raise(world, label: String, plates: Plates, sheet: Texture2D, give: float) -> void:
	plates.raise()
	var solid: ShaderMaterial = world._weather("night_timber_cut")
	var edge: ShaderMaterial = world._weather("night_timber")
	var twin: ShaderMaterial = world._weather("night_timber_cut")
	for mat: ShaderMaterial in [solid,edge,twin]:
		mat.set_shader_parameter("plates",sheet)
		mat.set_shader_parameter("give",give)
	twin.set_shader_parameter("twin",true)
	edge.render_priority = -8
	solid.next_pass = edge
	var stand: MeshInstance3D = world._add(plates.mesh(),label,solid)
	stand.extra_cull_margin = 2.
	world._mirror(stand).material_override = twin

## Distance beyond the edge of the lot. In the north both banks draw back to
## the sides of the channel.
static func beyond(x: float, z: float) -> float:
	return sqrt(x*x+z*z)-_edge(atan2(x,-z))

static func _edge(a: float) -> float:
	a = absf(a)
	return 20.+.9*sin(a*4.)+.5*sin(a*11.)+46.*(1.-smoothstep(.60,1.10,a))

## Hummocks that rise away from the lot, then level ground as far as the timber
## of land_valley.webp. It hides the end of the flood behind the first trees.
static func ground(x: float, z: float) -> float:
	var out := beyond(x,z)
	var lump := sin(x*.43+z*.27+1.3)*sin(z*.39-x*.17+.4)+.55*sin(x*.91-z*.67+2.1)*sin(z*.83+x*.29)
	return -.68+.36*smoothstep(-4.,7.,out)+.021*clampf(out-4.,0.,24.)+lump*(.23*smoothstep(-3.,6.,out)-.15*smoothstep(14.,30.,out))

static func _at(a: float, out: float) -> Vector3:
	var r := _edge(a)+out
	var p := Vector3(sin(a)*r,0.,-cos(a)*r)
	p.y = ground(p.x,p.z)
	return p

func _mud() -> Batch:
	var mud := Batch.new()
	var n := 132
	var before: Array[Vector3] = []
	for i in n+1:
		var a := lerpf(.60,TAU-.60,float(i)/n)
		var now: Array[Vector3] = []
		for out: float in ROWS: now.append(_at(a,out+.7*sin(a*23.+out)))
		# The last of it climbs to the height of the eye, or the flood would shine
		# through between the trunks. Only the channel in the north stays open.
		now[-1].y += (2.1+.5*sin(a*31.)+.4*sin(a*67.+1.))*smoothstep(.60,.72,absf(wrapf(a,-PI,PI)))
		if i:
			for j in now.size()-1: mud.quad(before[j],now[j],now[j+1],before[j+1],Color.WHITE)
		before = now
	_shoulders(mud)
	return mud

## How far a place is from the clearings.
func _clear(x: float, z: float) -> float:
	var at := Vector2(x,z)
	var d := at.distance_to(TANK_LAMP)+.6
	for i in LANE.size()-1:
		d = minf(d,at.distance_to(Geometry2D.get_closest_point_to_segment(at,LANE[i],LANE[i+1])))
	return d

## Whether a plate can stand here without its like within apart metres beside it.
func _free(label: String, p: Vector3, half: float, room: float, apart: float) -> bool:
	var a := atan2(p.x,-p.z)
	var r := Vector2(p.x,p.z).length()
	for s: Array in _stood:
		if Vector2(p.x-s[1].x,p.z-s[1].z).length()<room*(half+s[2]): return false
		var off: float = absf(wrapf(a-s[3],-PI,PI))*r
		if s[0]==label and off<apart: return false
	return true

func _put(kind: Array, p: Vector3, tall: float, room: float, tint: float, lean: float, apart := 9.) -> bool:
	var label: String = kind[_dice.randi()%kind.size()]
	var flip := _dice.randf()<.5
	var it := Plates.plate(label)
	var half: float = it[5]*.5*tall/it[6]
	if not _free(label,p,half,room,apart): return false
	_stood.append([label,p,half,atan2(p.x,-p.z),flip])
	var into := _timber if it[0]=="timber" else _brush
	into.stand(label,p+Vector3.DOWN*.06,tall,flip,Vector3(_dice.randfn(0.,lean),0.,_dice.randfn(0.,lean)),
			tint+_dice.randf_range(-.06,.06),_dice.randf_range(-.18,.18))
	return true

const OLD := ["veteran_a","fir_b","fir_c","hemlock_c","fir_b","hemlock_a"]
const GROWN := ["fir_a","hemlock_a","hemlock_b","cedar_a","cedar_b","fir_c","hemlock_c","pole_a"]
const YOUNG := ["sapling_a","sapling_b","sapling_c","hemlock_b","cedar_b","pole_b"]

## Conifers from the north-west round the south to the north-east.
func _stands() -> void:
	# Two old ones hide where the far strips meet (night_valley.gdshaderinc).
	for side: float in [-1.,1.]:
		_put(["veteran_a"] if side<0. else ["fir_b"],_at(side*.985,-6.),23.-2.*side,.1,.1,.2)
	var up := 0
	for i in 900:
		if up>=112: break
		var a := _dice.randf_range(.80,TAU-.80)
		# Stands with gaps between them. The timber behind fills those.
		var dense := .5+.5*sin(a*5.3+.8)*sin(a*2.1+2.2)+.35*sin(a*13.+1.)
		if _dice.randf()>clampf(dense,.10,1.): continue
		var out := 3.+21.*pow(_dice.randf(),.8)
		var p := _at(a,out)
		var r := Vector2(p.x,p.z).length()
		var line := .36+.10*sin(a*2.7+1.)+.09*sin(a*6.1+.3)+.05*sin(a*14.3)
		var tall := clampf((line*r+1.)*_dice.randf_range(.62,1.18),5.,31.)
		var kind := OLD if tall>18. else GROWN if tall>10. else YOUNG
		if _clear(p.x,p.z)<1.2+tall*.09: continue
		if _put(kind,p,tall,.62,_dice.randf_range(.0,.22),tall*.016): up += 1

const LOW := [
	# kinds, how many, nearest and farthest beyond the edge, height, room, tint, how far apart
	[["alder_a","alder_b","alder_c"],15,1.5,17.,6.5,13.,.7,.42,9.],
	[["snag_b","snag_a"],8,.5,14.,7.,14.,.7,.5,9.],
	[["willow_a","willow_b","willow_c"],34,-1.5,11.,1.9,4.4,.55,.5,8.],
	[["sapling_a","sapling_b","sapling_c"],22,3.,16.,1.8,6.,.6,.12,9.],
	[["stump_a","stump_b"],12,.5,9.,.7,2.3,.8,.45,7.],
	[["bramble_a","bramble_b"],44,1.5,15.,.6,1.7,.30,.34,6.],
	[["fern_a","fern_b"],70,1.,14.,.4,.95,.4,.3,2.2],
	[["reed_a","reed_b","reed_c"],70,-2.2,5.5,.7,1.9,.22,.9,5.],
	[["grass_a"],170,-1.6,8.,.22,.8,.12,.8,1.7]]

func _undergrowth() -> void:
	# What the flood carried against the foot of the old one in the water.
	for it: Array in [["willow_b",-6.9,1.5,-.075,.5],["willow_c",-6.4,1.35,.030,.5],["reed_c",-6.35,.95,-.012,.8],["fern_a",-7.1,.7,.055,.3],["grass_a",-6.5,.62,.016,.8]]:
		_put([it[0]],_at(-.985+it[3],it[1]),it[2],0.,it[4],.05,0.)
	# A bed of reeds in the light of the lamp by the call box.
	for i in 7:
		_put(["reed_a","reed_b","reed_c"],_at(-1.92-.058*i,_dice.randf_range(-1.9,.2)),_dice.randf_range(1.35,2.05),0.,.9,.06,0.)
	for it: Array in LOW:
		var up := 0
		for i in 60*int(it[1]):
			if up>=it[1]: break
			var p := _at(_dice.randf_range(.72,TAU-.72),_dice.randf_range(it[2],it[3]))
			var tall := _dice.randf_range(it[4],it[5])
			if _clear(p.x,p.z)<.8+tall*.12: continue
			if _put(it[0],p,tall,it[6],it[7],tall*.03,it[8]): up += 1

## Tufts where the water ends at dusk and at two later stages of the night.
func _waterline() -> void:
	for level: float in [-.43,-.27,-.10]:
		var a := .72
		while a<TAU-.72:
			a += _dice.randf_range(.045,.125)
			var out := -4.
			while out<14. and ground(sin(a)*(_edge(a)+out),-cos(a)*(_edge(a)+out))<level: out += .4
			var dice := _dice.randf()
			var label: String = "grass_a" if dice<.62 else ["reed_a","reed_b","reed_c"][_dice.randi()%3] if dice<.86 else "fern_a" if dice<.93 else "fern_b"
			var tall := _dice.randf_range(.30,.62) if label=="grass_a" else _dice.randf_range(.45,.95)
			_brush.stand(label,_at(a,out+_dice.randf_range(-.7,.2))+Vector3.DOWN*.04,tall,_dice.randf()<.5,
					Vector3(_dice.randfn(0.,.04),0.,0.),(.3 if label.begins_with("fern") else .8)+_dice.randf_range(-.06,.06),_dice.randf_range(-.2,.2))

# The far end of the lot is drawn larger, the way the road and the cars there
# are (patrol.gd). Label, x, z, height, flipped, where its top leans, tint.
const FAR := [
	# In the ditch in front of the road
	["snag_a",-29.5,-54.,15.5,false,1.9,.5],["alder_b",-54.,-60.,23.,false,1.2,.42],["alder_a",-46.5,-64.5,26.,true,-1.,.42],
	["willow_c",-37.,-61.5,8.6,false,.5,.5],["willow_a",-24.6,-65.4,6.6,true,-.4,.5],["willow_b",-63.,-57.,9.5,true,.4,.5],
	["reed_a",-33.4,-66.6,4.2,false,.2,.9],["reed_b",-17.6,-67.2,3.4,true,.1,.86],["reed_c",-43.,-66.9,4.6,true,-.2,.92],["reed_a",-56.,-66.,4.8,true,.2,.9],
	["bramble_b",-49.,-68.2,3.6,false,0.,.36],["bramble_a",-26.8,-68.6,2.9,true,0.,.36],["bramble_b",-11.6,-68.9,2.4,true,0.,.36],["grass_a",-5.6,-68.4,1.7,false,0.,.8],
	["grass_a",-20.4,-68.6,2.,true,0.,.8],["stump_a",-41.4,-57.4,4.6,false,.5,.45],["fern_a",-8.4,-69.,1.9,false,0.,.3],
	["willow_b",26.8,-64.2,7.4,false,-.4,.5],["reed_c",22.4,-66.8,3.9,false,.2,.9],["reed_b",31.6,-66.4,4.4,true,0.,.88],["alder_c",36.5,-62.5,19.,false,-1.4,.42],
	["willow_a",41.6,-59.,10.2,true,.6,.5],["snag_b",30.2,-57.4,13.8,true,-1.7,.5],["alder_a",51.5,-61.,27.,false,1.,.42],["reed_a",44.6,-66.2,5.,false,.1,.9],
	["bramble_a",38.4,-68.4,3.2,false,0.,.36],["bramble_b",53.,-67.6,4.,true,0.,.36],["stump_b",47.,-55.6,4.,true,-.4,.45],["willow_c",61.,-57.,11.,false,.5,.5],
	# On the bank behind it
	["sapling_c",-83.,-98.,27.,false,.5,.12],["alder_b",-71.,-97.,31.,true,-.8,.42],["sapling_a",-63.5,-99.,19.,true,.3,.12],["alder_c",-55.,-97.5,24.,false,1.,.42],
	["willow_a",-47.6,-96.,11.,false,.3,.5],["sapling_b",-42.4,-99.,16.,false,-.3,.12],["alder_a",-34.6,-97.6,25.,false,.9,.42],["bramble_a",-39.,-95.,4.6,true,0.,.36],
	["willow_b",-27.4,-96.6,9.6,true,.3,.5],["bramble_b",-20.4,-95.2,4.2,false,0.,.36],["fern_b",-14.,-94.6,2.6,true,0.,.3],["sapling_b",-16.6,-98.6,9.4,true,.2,.12],
	["bramble_a",-8.,-95.6,3.8,false,0.,.36],["willow_c",-2.6,-97.4,7.,true,-.2,.5],["reed_b",3.4,-95.,3.6,false,0.,.86],["bramble_b",10.6,-95.8,3.7,true,0.,.36],
	["fern_a",16.8,-94.8,2.7,false,0.,.3],["willow_b",24.2,-97.2,7.2,false,.2,.5],["bramble_a",30.4,-95.4,4.2,true,0.,.36],["sapling_a",36.4,-98.8,15.,false,.3,.12],
	["alder_b",43.,-97.4,25.,false,-.9,.42],["willow_a",49.4,-96.,10.4,true,.4,.5],["sapling_c",55.4,-99.,23.,true,.3,.12],["alder_c",64.,-97.6,28.,true,.8,.42],["sapling_a",74.,-99.,24.,true,0.,.12]]
const NOTCH := Vector2(1.4,20.)	# The county keeps its reserve car here (yard.gd)

func _channel() -> void:
	for it: Array in FAR:
		var p := Vector3(it[1],_verge(it[1],it[2])-.12,it[2])
		var into := _timber if Plates.plate(it[0])[0]=="timber" else _brush
		into.stand(it[0],p,it[3],it[4],Vector3(it[5],0.,0.),it[6],_dice.randf_range(-.12,.12))

## Both shoulders of the road.
static func _verge(x: float, z: float) -> float:
	var lump := sin(x*.31+1.2)*.5+sin(x*.83+z*.4)*.3+sin(x*1.9-z*.7+.6)*.2
	if z<-80.: return .28+.17*(lump+.7)*smoothstep(-92.4,-96.5,z)
	return lerpf(-.70,.30,smoothstep(-63.2+1.7*lump,-69.3,z))+.22*lump*smoothstep(-69.4,-67.6,z)

func _shoulders(mud: Batch) -> void:
	for rows: Array in [[-63.,-65.,-66.6,-68.,-69.6],[-92.1,-94.,-96.5,-100.,-112.]]:
		var before: Array[Vector3] = []
		for i in 85:
			var x := -105.+2.5*i
			var now: Array[Vector3] = []
			for z: float in rows: now.append(Vector3(x,_verge(x,z),z))
			if i and not (rows[0]>-80. and x>NOTCH.x and x-2.5<NOTCH.y):
				for j in now.size()-1: mud.quad(before[j],now[j],now[j+1],before[j+1],Color.WHITE)
			before = now

func _posts() -> Batch:
	var posts := Batch.new()
	# An old pasture fence runs out into the water. Most of its wire is gone.
	var last := Vector3.ZERO
	for i in 11:
		var p := Vector3(-19.4-1.9*i,-.75,9.5+.7*i+.5*sin(i*1.7))
		var top := p+Vector3(_dice.randfn(0.,.10),_dice.randf_range(1.45,1.75),_dice.randfn(0.,.08))
		posts.bar(p,top,_dice.randf_range(.085,.12),WOOD)
		if i and i not in [4,8]:
			posts.cable(last+Vector3.DOWN*.12,top+Vector3.DOWN*.12,.06,.012,IRON,4)
		last = top
	return posts
