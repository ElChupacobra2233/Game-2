shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_wet.gdshaderinc"
#include "res://world/finish_sample.gdshaderinc"
uniform float density = .82021;
uniform float water_time = 0.;
uniform float lift = 3.4;
// Water returns the storm itself, far brighter than the film can show it.
const float HALL_STORM = 9.;

vec2 tilt_of(vec3 p) {
	vec2 id = floor(p.xz/.3048);
	return (fract(sin(vec2(dot(id,vec2(12.989,78.233)),dot(id,vec2(39.346,11.135))))*43758.5453)-.5)*.02;
}

void fragment() {
	vec3 g = vec3(0.,1.,0.);
	vec3 p = hall_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec4 tile = finish_sample(g,p*density);
	HallWater w = hall_water(p,water_time);
	vec3 albedo = hall_linear(tile.rgb)*mix(1.,.55,w.damp)*(1.-.42*w.grime);
	// Old wax is glossy where nobody walks. Water fills the wear.
	float dry = mix(.27,.50,w.wear)+.25*(tile.a-.5)+.18*w.grime;
	float rough = mix(mix(dry,.23+.16*w.grime,w.damp),.075,w.film);
	rough = mix(rough,.10,w.bead);
	vec3 grit = mat3(INV_VIEW_MATRIX)*finish_normal(NORMAL,VERTEX,tile.rgb,.0021);
	vec2 bump = grit.xz*mix(mix(.75,.42,w.damp),.06,w.film)*(1.-w.bead);
	vec3 n = normalize(vec3(w.slope.x+bump.x,1.,w.slope.y+bump.y));
	vec3 r = reflect(-v,n);
	HallLight h = hall_lit(p,g,n,r);
	vec3 f0 = vec3(mix(.040,.024,max(w.film,w.bead)));
	vec3 seen = albedo*(.5*h.glass+h.lantern+lift*h.room);
	if (hall_looks_down(CAMERA_POSITION_WORLD)) {
		seen += hall_reflection(p,n,v,rough,f0,VIEW_MATRIX,PROJECTION_MATRIX,FRAGCOORD.xy)*mix(1.,.6,w.wear*(1.-w.damp));
	} else {
		seen += hall_gloss(p,n,v,r,rough,f0,h);
	}
	seen += hall_shine(p,n,v,r,.21,f0,h,2.4*HALL_STORM,2.*HALL_LEAK)*max(w.bead,.8*w.rim);
	// Between the puddles water only fills the pores. Its small slopes
	// catch the storm far from the mirror angle and draw it out in a path.
	vec3 pores = normalize(vec3(bump.x*1.4+tilt_of(p).x,1.,bump.y*1.4+tilt_of(p).y));
	HallLight split = h;
	split.sees_glass *= (.10+.90*w.damp)*(1.-.35*w.film)*(1.-.9*w.grime);
	split.sees_lantern = 0.;
	seen += hall_shine(p,pores,v,reflect(-v,pores),.40,f0,split,HALL_STORM,HALL_LEAK);
	vec3 chop = normalize(vec3(w.slope.x+w.chop.x+grit.x,1.,w.slope.y+w.chop.y+grit.z));
	seen += HALL_CAGE*hall_power.y*HALL_BULB*h.sees_lantern*(.25+.75*w.damp)*hall_bulb(p,chop,v,.075,f0);
	hall_base = albedo;
	hall_mirror = f0;
	hall_seen = seen;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
#include "res://world/hall_torch.gdshaderinc"
