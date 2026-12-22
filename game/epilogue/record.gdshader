shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled;
// A second copy that has been lying on the wet tiles just inside the door. It
// gets what the hall has: the light of the glass on everything, a cold streak
// through the gap under the door that catches every wave of the damp paper, and
// the lantern from the left. tools/ui/registry.py prints and soaks it.
#define HALL_OWN_VERTEX
#include "res://world/hall_light.gdshaderinc"
uniform sampler2D ink : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D soaked : filter_linear_mipmap, repeat_disable;	// Wet, height, dirt.
uniform sampler2D tile : filter_linear_mipmap, repeat_enable;	// The floor below it.
const vec2 SHEET = vec2(.298,.211);
const vec2 DOTS = vec2(1640.,1160.);
const float DENSITY = .82021;	// Of the tiles, as in world/hall.gd.
const float RISE = .0034;	// The highest wave.
const float ROLL = .026;	// Radius of the corner that dried first.
const float GLASS = .31;
const float OFFICE = .085;
const float LEAK = .036;
const vec2 WAY = vec2(.848,.530);	// Towards that corner, at one hundred and thirty.

// The flat sheet on its waves, with one corner rolled up.
vec3 lying(vec2 uv) {
	vec4 s = textureLod(soaked,uv,1.);
	vec3 p = vec3((.5-uv.x)*SHEET.x,.0009+s.g*RISE*(1.-.75*s.r),(.5-uv.y)*SHEET.y);
	// What has swollen is no longer cut straight.
	p.xz += (vec2(textureLod(soaked,uv.yx,4.).g,textureLod(soaked,uv,4.).g)-.5)*vec2(.0026,.0034);
	vec2 edge = min(uv,1.-uv)*SHEET;
	p.y *= mix(.45,1.,smoothstep(0.,.02,min(edge.x,edge.y)));
	float past = dot((uv-1.)*SHEET,WAY)+.040;
	if (past>0.) {
		float turn = past/ROLL;
		vec2 back = WAY*(ROLL*sin(turn)-past);
		p.xz -= back;
		p.y += ROLL*(1.-cos(turn));
	}
	return p;
}

void vertex() {
	vec3 p = lying(UV);
	vec2 e = vec2(.004,0.);
	vec3 a = lying(UV+e.xy)-lying(UV-e.xy);
	vec3 b = lying(UV+e.yx)-lying(UV-e.yx);
	VERTEX = p;
	NORMAL = normalize(cross(b,a));
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	vec2 dot_at = UV*DOTS;
	// The feed holes are punched right through.
	float row = clamp(round((dot_at.y-27.)/52.),0.,21.);
	float hole = min(length(dot_at-vec2(19.,27.+52.*row)),length(dot_at-vec2(DOTS.x-19.,27.+52.*row)))-8.5;
	if (hole<0.) discard;
	vec4 s = texture(soaked,UV);
	vec3 p = hall_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 g = normalize(hall_normal);
	bool face = dot(g,v)>0.;
	if (!face) g = -g;
	// What is too fine for the mesh.
	vec2 step_of = vec2(1./820.,1./580.);
	vec2 slope = vec2(texture(soaked,UV+vec2(step_of.x,0.)).g-texture(soaked,UV-vec2(step_of.x,0.)).g,
			texture(soaked,UV+vec2(0.,step_of.y)).g-texture(soaked,UV-vec2(0.,step_of.y)).g)*RISE*(1.-.75*s.r)/(2.*step_of*SHEET);
	vec3 n = normalize(g+vec3(slope.x,0.,slope.y)*.8);
	// Carbon runs a little where it is wet. The sheet goes dark there and lets
	// the tile through.
	vec3 stock = hall_linear(texture(ink,UV,1.2*s.r).rgb);
	if (!face) stock = vec3(.50,.47,.40);
	vec3 below = hall_linear(texture(tile,p.xz*DENSITY).rgb);
	stock = mix(stock,stock*vec3(.40,.43,.45)+below*1.1,s.r*.92)*(1.-.30*s.b);
	float close = smoothstep(.0035,.0,hole/DOTS.x*SHEET.x)*.35;
	// The trace knows the floor, and the film shows the pane dimmer there than it
	// is. What comes under the door grazes the sheet: every wave that faces it is
	// lit, and the next one lies in the dark.
	vec3 at = vec3(p.x,min(p.y,.02),p.z);
	HallLight h = hall_lit(at,vec3(0.,1.,0.),normalize(vec3(n.x,max(n.y,.3),n.z)),reflect(-v,n));
	vec3 to = HALL_GAP-p;
	float far = length(to);
	// The gap is as wide as the door. No wave goes dark all at once.
	float facing = dot(n,to/far);
	facing = .5*(facing+sqrt(facing*facing+.012));
	vec3 leak = HALL_SKY*hall_power.x*LEAK*facing/(far*far);
	// Whoever bends over it stands in the light of the office.
	vec3 light = GLASS*h.glass+1.5*h.lantern+OFFICE*h.room+leak;
	hall_base = stock;
	hall_mirror = vec3(.04);
	float rough = mix(.74,.24,s.r);
	hall_seen = stock*(1.-close)*light;
	hall_seen += hall_gloss(p,n,v,reflect(-v,n),rough,hall_mirror,h)*mix(.35,1.,s.r);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
#include "res://world/hall_torch.gdshaderinc"
