extends Node3D
## How the Pine Rest looks: the house with its gallery, the ice machine, the keys,
## and the neon fir. Room six brings its own door and window. place.gd owns every measure and everything to use.
##
##	tools/town/motel_out/court_build.py makes court.glb and its sheets. The light
##	of lamps 0 to 5 is baked for the places in LAMPS, so move both together.
##
## fir(level) is called with every frame. thing(name) hands out what moves.

const PATH := "res://town/motel/court"
const GREEN := Vector3(1.15,8.6,2.4)

var place
var air
var _parts := {}
var _tubes: ShaderMaterial
var _tin: ShaderMaterial
var _air: ShaderMaterial
var _nine: Node3D
var _hangs: Node3D
var _held: Node3D
var _level := -1.

# Bent glass. Seen from far it never gets thinner than a pixel, only weaker.
const TUBES := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://town/night_air.gdshaderinc"
uniform float level = 1.;
uniform vec3 core;
uniform vec3 rim;
varying float weak;
varying flat float small;
void vertex() {
	vec3 at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float far = distance(at,CAMERA_POSITION_WORLD);
	float want = far*tan(.5*2.*atan(1./PROJECTION_MATRIX[1][1]))/VIEWPORT_SIZE.y*1.5;
	const float R = .0068;
	float more = max(0.,want-R);
	VERTEX += NORMAL*more;
	weak = R/(R+more);
	small = COLOR.r;
	AIR_VERTEX
}
void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD-air_point);
	vec3 n = AIR_NORMAL;
	float facing = clamp(abs(dot(n,v)),0.,1.);
	float on = small>.5 ? .30 : level;
	vec3 glass = vec3(.34,.37,.36)*night_dome(n)*1.2+air_deck(air_point,reflect(-v,n))*(.05+.9*pow(1.-facing,5.));
	AirLit lit = air_lamps(air_point,n,v,.12,vec3(.05),vec4(0.));
	glass += vec3(.34,.37,.36)*lit.matt+min(lit.gloss,vec3(2.));
	vec3 seen = mix(glass,mix(rim,core,facing*facing),clamp(on,0.,1.));
	seen = mix(glass,seen,weak>=1. ? 1. : sqrt(weak));
	ALBEDO = night_film(air_grain(air_through(CAMERA_POSITION_WORLD,air_point,seen),FRAGCOORD.xy));
}
"""

# The rain that the tubes light round themselves, as a card through the sign.
const GLOW := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
#include "res://town/night_air.gdshaderinc"
uniform sampler2D neon : repeat_disable, filter_linear_mipmap;
uniform float level = 1.;
uniform vec3 light;
void vertex() { AIR_VERTEX }
void fragment() {
	vec4 a = texture(neon,UV);
	a *= a;
	vec3 look = normalize(air_point-CAMERA_POSITION_WORLD);
	float side = abs(dot(look,normalize(air_face)));
	float n = texture(neon,UV).g;
	vec3 glow = light*((a.g*level+a.a*.22)*side*(.35+.65*storm_state.z)*air_clear(CAMERA_POSITION_WORLD,air_point));
	vec3 behind = air_glare(CAMERA_POSITION_WORLD,air_point)+.4*night_deck(normalize(vec3(look.x,.08,look.z)));
	ALBEDO = night_film(air_radiance(air_display(behind+glow)-air_display(behind)));
	ALPHA = 1.;
}
"""

# Water that lets go of the gallery and of the gutter. UV2: start in time, how long it falls.
const DROPS := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
#include "res://town/night_air.gdshaderinc"
varying float show_;
void vertex() {
	float period = .7+2.4*fract(UV2.x*7.31);
	float t = mod(TIME+UV2.x*17.,period);
	float fall = 4.9*t*t;
	vec3 foot = VERTEX-vec3(0.,min(fall,UV2.y),0.);
	show_ = fall<UV2.y ? smoothstep(0.,.05,t) : 0.;
	vec3 at = (MODEL_MATRIX*vec4(foot,1.)).xyz;
	vec3 side = normalize(cross(vec3(0.,1.,0.),CAMERA_POSITION_WORLD-at));
	float long_ = .006+min(.10,9.8*t*.012);
	vec3 p = at+side*((UV.x-.5)*.0042)+vec3(0.,(UV.y-.5)*long_,0.);
	VERTEX = (inverse(MODEL_MATRIX)*vec4(p,1.)).xyz;
	NORMAL = vec3(0.,0.,1.);
	AIR_VERTEX
}
void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD-air_point);
	vec2 q = UV*2.-1.;
	vec3 side = normalize(cross(vec3(0.,1.,0.),v));
	vec3 n = normalize(v*sqrt(max(.02,1.-q.x*q.x))+side*q.x);
	AirLit lit = air_lamps(air_point,n,v,.2,vec3(.04),vec4(1.));
	vec3 torch = torch_at.w>0. ? torch_falling(air_point)*.10 : vec3(0.);
	vec3 seen = air_deck(air_point,vec3(-v.x,.2,-v.z))*.7+min(lit.gloss,vec3(1.))+lit.matt*.10+torch;
	ALBEDO = night_film(air_through(CAMERA_POSITION_WORLD,air_point,seen));
	ALPHA = .55*show_*(1.-q.x*q.x)*(1.-q.y*q.y);
}
"""

func build(at_place, open_air) -> void:
	place = at_place
	air = open_air
	name = "Court"
	var model: Node = load(PATH+".glb").instantiate()
	for node in model.find_children("*","MeshInstance3D",true,false): _parts[String(node.name)] = node.mesh
	model.free()
	var close := {"sheet":PATH+"_sheet.webp","relief":PATH+"_relief.webp","grain":PATH+"_grain.png"}
	var dry: ShaderMaterial = air.solid(PATH,true,close.merged({"rain":.22}))
	var wet: ShaderMaterial = air.solid(PATH,true,close)
	_stand("Walls",dry)
	_stand("Dry",dry)
	_stand("Wet",wet)
	# The warm window upstairs goes out with its lamp.
	var code: String = load("res://town/air/solid.gdshader").code
	code = code.replace("uniform vec3 glow","uniform int lamp;\nuniform vec3 glow").replace("+paint*glow;","+paint*glow*air_power(lamp).w;")
	for each: Array in [["Curtain16",4,Vector3(1.25,.64,.23)]]:
		_stand(each[0],_like(code,{"rain":0.,"lamp":each[1],"glow":each[2]}))
	_stand("Glass",air.finish("glass",{"runs":"res://storm/weather.png","rain":.35,"dirt":.16}),-3)
	_stand("Lit1",air.finish("glow",{"sheet":PATH+"_sheet.webp","light":Vector3(9.,5.4,2.5),"lamp":1}))
	_stand("Lit2",air.finish("glow",{"sheet":PATH+"_sheet.webp","light":Vector3(1.55,2.1,1.92),"lamp":2}))
	_fir()
	_drops()
	_lamps.call_deferred()
	_things(dry)

func _stand(part: String, material: Material, order := 0) -> MeshInstance3D:
	var it := MeshInstance3D.new()
	it.mesh = _parts[part]
	it.name = part
	it.material_override = material
	it.layers = 1024
	if order: material.render_priority = order
	if part in ["Glass","Tubes"]: it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(it)
	return it

func _made(code: String, values := {}) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var it := ShaderMaterial.new()
	it.shader = shader
	for key: String in values: it.set_shader_parameter(key,values[key])
	return it

## solid.gdshader with something changed in it, on the sheets of the court.
func _like(code: String, values := {}) -> ShaderMaterial:
	return _made(code,{"sheet":load(PATH+"_sheet.webp"),"relief":load(PATH+"_relief.webp"),"weather":load("res://storm/weather.png"),"grain":load(PATH+"_grain.png"),"baked":true}.merged(values,true))

# The fir. --------------------------------------------------------------------

## The tin is a solid like any other. Instead of lamp 0, which stands inside of
## it, it gets what the tubes in front of it throw on it.
func _fir() -> void:
	var neon: Texture2D = load(PATH+"_neon.png")
	var code: String = load("res://town/air/solid.gdshader").code
	code = code.replace("uniform vec3 glow","uniform sampler2D neon : repeat_disable, filter_linear;\nuniform vec3 middle;\nuniform float level = 1.;\nuniform vec3 tubes;\nuniform vec3 glow")
	code = code.replace("vec4 seen = baked ? groups : vec4(1.);","""vec4 seen = baked ? groups : vec4(1.);
	seen.x = 0.;
	vec3 off = still-middle;
	vec4 lit_ = texture(neon,vec2((off.x*sign(off.z)+1.5)/3.,(4.6-off.y)/4.5));
	lit_ *= lit_;
	float before = max(.10,n.z*sign(off.z))*smoothstep(.02,.09,abs(off.z));
	vec3 neon_ = tubes*((lit_.r*before+lit_.g*.035)*level+(lit_.b*before+lit_.a*.03)*.30);""")
	code = code.replace("+paint*glow;","+paint*neon_;")
	_tin = _like(code)
	var at: Vector3 = place.FIR
	_tin.set_shader_parameter("neon",neon)
	_tin.set_shader_parameter("middle",Vector3(at.x,0.,at.z-.12))
	_tin.set_shader_parameter("tubes",Vector3(.55,4.3,1.15))
	_stand("Sign",_tin)
	_tubes = _made(TUBES,{"core":Vector3(1.9,6.,2.9),"rim":Vector3(.10,2.4,.55)})
	_stand("Tubes",_tubes)
	_air = _made(GLOW,{"neon":neon,"light":Vector3(.028,.27,.075)})
	_air.render_priority = -2
	var card := QuadMesh.new()
	card.size = Vector2(3.,4.5)
	var it := MeshInstance3D.new()
	it.mesh = card
	it.name = "Fir air"
	it.material_override = _air
	it.layers = 1024
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	it.position = Vector3(at.x,2.35,at.z-.12)
	# In front of the tin from either side, or the tin would hide its own light.
	add_child(it)
	it.position.z += .20
	var back := it.duplicate()
	add_child(back)
	back.position.z -= .40
	back.name = "Fir air behind"
	_cards = [it,back]

var _cards := []

## 0 is out, 1 is burning. Every frame.
func fir(level: float) -> void:
	if is_equal_approx(level,_level): return
	_level = level
	for material in [_tubes,_tin,_air]: material.set_shader_parameter("level",level)

func _process(_dt: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye and _cards:
		var before: bool = to_local(eye.global_position).z>_cards[0].position.z-.2
		_cards[0].visible = before
		_cards[1].visible = not before
	# In the hand the tag of the nine stands on its head, and its key falls over.
	if _nine:
		var turned: bool = absf(_nine.get_parent().rotation.z)>1.
		_hangs.visible = not turned
		_held.visible = turned

# The lamps, a little better placed than in the gray house. --------------------

func _lamps() -> void:
	var at: Vector3 = place.FIR
	_lamp(0,Vector3(at.x,2.55,at.z-.12),GREEN,Vector3.DOWN,Vector2(-1.4,-1.2),.45)
	_lamp(1,Vector3(-9.52,2.06,-33.79),air.BULB*.85,Vector3(0.,-.75,.66),Vector2(-1.,-.45))
	_lamp(2,Vector3(.4,2.59,-33.7),air.TUBE*.46,Vector3.DOWN,Vector2(-.12,.35))
	_lamp(3,Vector3(8.445,1.48,-33.82),air.BULB*.26,Vector3.BACK,Vector2(-.1,.5),.5)
	# Somebody is still up over room six. 5 is the front of the ice machine.
	air.lamp(4,Vector3(8.445,4.36,-33.88),air.BULB*.16,Vector3.BACK,Vector2(-.1,.5),.6,.5,3)
	air.lamp(5,Vector3(-.45,1.43,-34.20),air.TUBE*.07,Vector3.BACK,Vector2(-.1,.4),.8,.5,2)

func _lamp(index: int, at: Vector3, colour: Vector3, aim: Vector3, shade: Vector2, haze := 1.) -> void:
	place.lamp(index,at,colour,aim,shade,haze)
	var halo: Node3D = air.find_child("Halo %d" % index,true,false)
	if halo: halo.position = at

# What moves. -----------------------------------------------------------------

func _things(dry: Material) -> void:
	for part: String in _parts:
		if not part.begins_with("Key"): continue
		var it := MeshInstance3D.new()
		it.mesh = _parts[part]
		it.material_override = dry
		it.layers = 1024
		it.name = part
		_parts[part] = it

func thing(which: String) -> Node3D:
	var it: Node3D = _parts[which.capitalize().replace(" ","")]
	if which=="key9":
		_nine = it
		_hangs = _parts.Key9a
		_held = _parts.Key9b
		it.add_child(_hangs)
		it.add_child(_held)
		_held.visible = false
	return it

# What drips. -----------------------------------------------------------------

func _drops() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1958
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var order := PackedInt32Array()
	for k in 330:
		var at := Vector3(rng.randf_range(-16.5,16.7),2.64,-32.465)
		if k>=210: at = Vector3(rng.randf_range(-16.6,17.8),5.92,-31.90)
		if k>=290: at.x = -5.+rng.randfn(0.,.35) if k<315 else 12.4+rng.randfn(0.,.2)
		var first := points.size()
		var when := rng.randf()
		for corner: Vector2 in [Vector2(0.,0.),Vector2(1.,0.),Vector2(1.,1.),Vector2(0.,1.)]:
			points.append(at)
			uv.append(corner)
			uv2.append(Vector2(when,at.y))
		for i: int in [0,1,2,0,2,3]: order.append(first+i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.custom_aabb = AABB(Vector3(-17.,-.1,-32.6),Vector3(35.,6.2,.9))
	var it := MeshInstance3D.new()
	it.mesh = mesh
	it.name = "Drops"
	it.material_override = _made(DROPS)
	it.layers = 1024
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(it)
