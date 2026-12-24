extends Node3D
## The look of the walkway: the water main and what is bolted on it, the river from
## one bend to the other, both landings, Fire 2, and the plank, the chain and the
## bottle. place.gd has everything to stand on and to use, with the measures that
## tools/town/motel_out/walkway_make.py builds to.

const HERE := "res://town/motel/walkway"
const SHEETS := {"sheet":HERE+"_sheet.webp","relief":HERE+"_relief.webp"}
const NEAR := 19.
const RIVER := -1.15
const PIERS := [11.,1.6,-8.4]
const NOSE := -1.45			# Where a pier meets the current, which comes from -x.
const SPEED := 1.5
const CLOSE := 10.5			# Up to here one counts the bars of the grating.
## The order in which walkway_make.py numbers the cards of storm/land_plates.json.
const KINDS := ["fir_a","fir_b","fir_c","hemlock_a","hemlock_b","hemlock_c","cedar_a","cedar_b","veteran_a","pole_a","pole_b","snag_a",
	"alder_b","alder_c","sapling_a","sapling_b","sapling_c","willow_a","willow_b","willow_c","bramble_a","bramble_b","reed_a","reed_b","grass_a","fern_a","stump_a"]
## What comes down the river: which branch, its lane, metres before it comes again,
## how much of the current it has.
const DRIFT := [[0,5.6,150.,0.,.95],[1,-3.9,120.,50.,.9],[2,14.6,170.,95.,.86],[1,-14.2,140.,20.,.8]]

var air
var _things := {}
var _finish: ShaderMaterial
var _drift: Array = []
var _clock := 0.

func build(_place: Node3D, air_) -> void:
	air = air_
	name = "Walkway"
	var outside: ShaderMaterial = air.solid(HERE,true,SHEETS)
	var under_roof: ShaderMaterial = air.solid(HERE,true,SHEETS.merged({"rain":0.}))
	_finish = air.solid(HERE,false,SHEETS)
	for it in _meshes(HERE+".glb"):
		var label: String = it.name
		var made := _put(it.mesh,label,under_roof if label=="Inside" else outside)
		# Its bare walls would throw stripes on themselves from ten metres.
		if label=="Inside": made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if label.begins_with("Near"):
			made.visibility_range_end = CLOSE
			made.visibility_range_end_margin = .6
		elif label.begins_with("Far"):
			made.visibility_range_begin = CLOSE
			made.visibility_range_begin_margin = .6
			made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for it in _meshes(HERE+"_things.glb"): _things[str(it.name)] = it.mesh
	_land()
	_water()
	_trees()
	for each: Array in DRIFT:
		var it := _put(_things["Drift%d" % each[0]],"Drift",_finish)
		it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_drift.append([it,each])
	# Where drops burst: both landings, the deck, the river.
	_wet(Vector3(0.,0.,26.),Vector2(48.,14.))
	_wet(Vector3(0.,0.,-31.),Vector2(48.,24.))
	_wet(Vector3(0.,0.,0.),Vector2(1.1,38.))
	_wet(Vector3(0.,RIVER,0.),Vector2(48.,36.))
	# The opening that wet things mirror is as long as the river that is seen.
	air.clearing.call_deferred(Vector3.ZERO,Vector2(320.,66.),0.,13.,.4)
	_process(0.)

## plank, chain or bottle, with the origin that place.gd turns it by.
func thing(what: String) -> Node3D:
	var it := MeshInstance3D.new()
	it.name = what.capitalize()
	it.mesh = _things.get(what.capitalize())
	if not it.mesh: push_error("walkway.gd has no "+what)
	it.material_override = _finish
	it.layers = air.LAYER
	return it

func _meshes(path: String) -> Array:
	var root: Node = load(path).instantiate()
	var out := []
	for node in root.find_children("*","MeshInstance3D",true,false): out.append({"name":str(node.name),"mesh":node.mesh})
	root.free()
	return out

func _put(mesh: Mesh, label: String, finish: Material) -> MeshInstance3D: return air._add(mesh,label,finish,Vector3.ZERO,self)

func _wet(at: Vector3, size: Vector2) -> void:
	var sheet := PlaneMesh.new()
	sheet.size = size
	air.rain_on(sheet,Transform3D(Basis.IDENTITY,at))

func _land() -> void:
	# As air.ground() does it. That one would spread its map of the rain over all
	# the hills as well, and lose the edge of a roof.
	var path := HERE+"_ground"
	var sheets := {"tiles":air.AIR+"ground_tiles.webp","reliefs":air.AIR+"ground_relief.webp","stuff":path+"_stuff.png","lie":path+"_lie.png",
		"light_":path+"_light.png","weather":air.STORM+"weather.png","ring":air.STORM+"flood_ring.png"}
	var stone: ShaderMaterial = air.finish("ground",sheets.merged({"tint":Vector3.ONE*2.1}))
	stone.next_pass = air.finish("mirror",sheets.merged({"tint":Vector3.ONE*2.1}),-9)
	# It runs on under room six, at the height of the carpet: it must not shade it.
	for it in _meshes(path+".glb"): _put(it.mesh,"Ground",stone).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Where the middle of the river runs. walkway_make.py has the same line.
func _course(x: float) -> float:
	var out := maxf(0.,absf(x)-26.)
	return -signf(x)*.0040*out*out

func _water() -> void:
	var xs := PackedFloat32Array()
	for x: float in [-170.,-150.,-132.,-116.,-101.,-88.,-76.,-65.,-55.,-46.,-38.,-31.,-25.,-20.,-15.,-11.,-8.,-5.5,-3.6,-2.5]: xs.append(x)
	var x := -1.9
	while x<9.: xs.append(x); x += .44
	for far: float in [9.6,10.6,11.8,13.4,15.4,18.,21.,25.,31.,38.,46.,55.,65.,76.,88.,101.,116.,132.,150.,170.]: xs.append(far)
	var sheet = air._Sheet.new()
	var rows := 66
	for j in rows:
		var across := lerpf(-21.,21.,j/(rows-1.))
		for at in xs:
			var way := Vector3(1.,0.,(_course(at+.5)-_course(at-.5))).normalized()
			var u := across/20.
			var runs := clampf(1.-.75*u*u*u*u,.12,1.)
			var broken := .06+.34*pow(absf(u),6.)
			# Scum draws out in long lines, some of them nearly unbroken.
			broken += .30*smoothstep(.62,.95,sin(across*1.13+.02*at+1.2*sin(at*.045))*.5+.5)*(.5+.5*sin(at*.21+across))
			for z: float in PIERS:
				var past := at-NOSE
				var side := absf(across-z)
				if past<-.9: continue
				if past<0.: broken += .75*exp(-side*side/.30)*(1.+past)
				else:
					var arm := side-.42-.20*past
					broken += .80*exp(-arm*arm/(.020+.012*past))*exp(-past/2.8)
					broken += .42*exp(-pow(side/(.55+.10*past),4.))*exp(-maxf(0.,past-2.6)/1.6)
					runs *= 1.-.55*exp(-pow(side/.6,4.))*exp(-past/5.)
			sheet.point(Vector3(at,RIVER,_course(at)+across),Vector2.ZERO,way,Color(runs,clampf(broken,0.,1.),0.,1.))
	sheet.grid(xs.size(),rows)
	# A bed that nobody sees. Without one the water would show the sky ball, and in
	# it the glow of the flashlight, through its face.
	var bed := PlaneMesh.new()
	bed.size = Vector2(400.,400.)
	var mud := StandardMaterial3D.new()
	mud.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mud.albedo_color = Color.BLACK
	var floor_ := _put(bed,"Bed",mud)
	floor_.position.y = -3.3
	floor_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var it := _put(sheet.commit(),"River",_river({"weather":load(air.STORM+"weather.png"),"ring":load(air.STORM+"flood_ring.png"),"speed":SPEED,"murk":7.,"rough_":.75,"silt":Vector3(.0065,.0050,.0033)}))
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## water.gdshader for a river between woods. Where a mirrored ray meets nothing on
## the screen it meets the trees of the far bank and not the open sky, and what the
## flashlight leaves in the rain before the eye is not mirrored a second time.
func _river(values: Dictionary) -> ShaderMaterial:
	var code: String = load("res://town/air/water.gdshader").code
	# The sky of the screen has the flashlight in it.
	var meet: String = load("res://town/air/meet.gdshaderinc").code
	# Of the woods across it the picture knows only pieces, and pieces hang in the water
	# like torn paper. Far away only what shines is mirrored; the trees are painted below.
	var ends := "return air_met(at,b,distance(eye,p)+b,blur,lens,limit);"
	assert(meet.contains(ends),"meet.gdshaderinc has changed")
	meet = meet.replace(ends,"""vec4 met = air_met(at,b,distance(eye,p)+b,blur,lens,limit);
			met.a *= max(1.-smoothstep(7.,16.,b),smoothstep(.02,.10,max(met.r,max(met.g,met.b))));
			return met;""")
	code = code.replace('#include "res://town/air/meet.gdshaderinc"',meet)
	for each: Array in [
		["if (t>240.) break;","if (t>150.) break;"],
		["if (t<60. || last.x<0.) return vec4(0.);","return vec4(0.);"],
		["	vec3 sky = mix(air_deck(p,ray)*open,found.rgb,found.a);","""	vec2 here = p.xz-middle;
	float run = clamp((24.*(ray.z<0. ? -1. : 1.)-here.y)/(abs(ray.z)<.001 ? .001 : ray.z),0.,400.);
	float along = here.x+ray.x*run;
	float crown = 13.+8.*textureLod(weather,vec2(along*.021,.37),0.).r+4.*textureLod(weather,vec2(along*.11,.71),0.).g;
	float wood = 1.-smoothstep(crown-1.5-run*.5*r_,crown+1.5+run*.5*r_,ray.y*run);
	vec3 bough = night_deck(normalize(vec3(ray.x,.2,ray.z)))*mix(.10,.55,1.-exp(-run/90.));
	vec3 met = found.rgb;
	float warm = max(0.,met.r-met.b);
	met -= warm*vec3(1.,.55,0.)*(1.-smoothstep(.04,.14,warm));
	vec3 sky = mix(mix(air_deck(p,ray)*open,bough,wood),met,found.a);"""],
		["uniform float rain = 1.;","uniform float rain = 1.;\nuniform vec2 middle;"],
		["smoothstep(.62,.85,rag.r*.65+torn*.45+broken*.42-.19)","smoothstep(.66,1.02,rag.r*.60+torn*.55+broken*.36-.19)"],
		["seen = mix(seen,vec3(.33,.31,.26)*fill,clamp(foam,0.,1.)*.75);","seen = mix(seen,vec3(.15,.135,.11)*fill,clamp(foam,0.,1.)*.55);"]]:
		assert(code.contains(each[0]),"water.gdshader has changed: "+each[0])
		code = code.replace(each[0],each[1])
	code = code.replace("vec3(.33,.31,.26),foam*.7","vec3(.15,.135,.11),foam*.55")
	var it := ShaderMaterial.new()
	it.shader = Shader.new()
	it.shader.code = code
	var at: Vector3 = get_parent().global_position
	values.middle = Vector2(at.x,at.z)
	for key: String in values: it.set_shader_parameter(key,values[key])
	it.render_priority = -9
	return it

func _trees() -> void:
	var arrays: Array = _meshes(HERE+"_trees.glb")[0].mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var kind: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var open: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var stands := {}
	for i in at.size():
		var part := Vector2i(floori(at[i].x/60.),1 if at[i].z>_course(at[i].x) else 0)
		if not stands.has(part): stands[part] = {}
		air._plate(stands[part],KINDS[int(kind[i].x+.5)],at[i],kind[i].y,open[i].a)
	for part: Vector2i in stands: air._plant(self,stands[part])

func _process(dt: float) -> void:
	_clock += dt
	for each: Array in _drift:
		var how: Array = each[1]
		var x: float = fposmod(how[3]+_clock*SPEED*how[4],how[2])-how[2]*.5
		var z: float = _course(x)+how[1]+.5*sin(x*.13)
		var it: Node3D = each[0]
		it.position = Vector3(x,RIVER+.012*sin(_clock*1.7+how[3]),z)
		it.rotation = Vector3(.05*sin(_clock*1.1+how[3]),how[3]+.35*sin(_clock*.16)+x*.012,.02*sin(_clock*1.9))
