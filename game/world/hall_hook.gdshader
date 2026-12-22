shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#define HALL_OWN_VERTEX
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_material.gdshaderinc"
#include "res://world/hall_rail.gdshaderinc"
// Cast bronze, brown black where nobody has touched it since 1961 and bare
// where loops, straps and caps rub. Vertex colour is how much a point sees of
// the room, the desk lamp, the glass and the lantern. UV2 says how bare it is
// and how deep it lies in a corner of the casting.
varying vec3 part;
varying vec3 part_face;

void vertex() {
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	part = VERTEX;
	part_face = NORMAL;
}

void fragment() {
	vec3 p = hall_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 g = normalize(hall_normal);
	vec3 f = normalize(part_face);
	vec3 side = hall_shared(f,FRAGCOORD.xy);
	// The skin of the sand mould is half as coarse as the paint on the walls.
	vec4 pits = hall_grit(hall_lay(part,side)*.7,hall_lay(dFdx(part),side)*.7,hall_lay(dFdy(part),side)*.7);
	// The casting itself is lumpy, a few millimetres from dent to dent.
	vec4 lumps = hall_grit(hall_lay(part,side)*.11,hall_lay(dFdx(part),side)*.11,hall_lay(dFdy(part),side)*.11);
	vec4 seen = clamp(COLOR,0.,1.);
	float deep = clamp(UV2.y,0.,1.);
	float bare = smoothstep(.22,.80,UV2.x+.22*pits.z+.20*lumps.z);
	vec3 n = normalize(MODEL_NORMAL_MATRIX*hall_bump(f,pits.xy*mix(.34,.10,bare)+lumps.xy*mix(.42,.14,bare),f));
	n = normalize(n+v*max(0.,.05-dot(n,v)));
	vec3 bronze = mix(vec3(.066,.053,.043)*(1.+.35*pits.z),vec3(.52,.41,.29),bare);
	vec3 crust = vec3(.034,.026,.020)*(1.-.7*bare);
	float rough = hall_spread(g,mix(.40+.10*pits.w+.10*lumps.z,.23,bare));

	vec3 q = vec3(max(p.x,-.80),p.yz);
	HallLight h = hall_lit(q,g,n,reflect(-v,n));
	float open = seen.r*deep;
	h.sees_glass = smoothstep(.02,.6,seen.b);
	h.sees_lantern = .5*smoothstep(.02,.6,seen.a);
	hall_seen = crust*open*(h.glass+h.lantern+h.room);
	float facing = clamp(dot(n,v),.03,1.);
	vec3 rim = bronze+(max(vec3(1.-rough),bronze)-bronze)*pow(1.-facing,5.);
	hall_seen += rim*h.around*open*mix(1.,.5,rough);
	hall_seen += rail_shine(q,n,v,rough,bronze,h,mix(.42,.55,bare)*smoothstep(.02,.6,seen.g))*mix(deep,1.,.4);
	hall_base = crust*open;
	hall_mirror = bronze;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
#include "res://world/hall_torch.gdshaderinc"
