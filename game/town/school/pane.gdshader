shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_mix;
// The pane of the fire axe's case, whole and in pieces. Glass is seen by what it does to the light of
// others: the lamp in it, a pale hall in it, the dust of twenty years in the beam, and its broken
// edges, where the light of a whole piece comes out. tools/town/school/split.py cuts the pieces and
// gives each one its number in COLOR: two ways in which it hangs askew in the putty, and its dust.
#include "res://town/school/inside.gdshaderinc"
uniform sampler2D runs : repeat_enable, filter_linear_mipmap;	// storm/pane_runs.png
uniform float dust = .05;		// Share of the pane that dust hides.
uniform float askew = 0.;		// Radians.
uniform bool edge = false;		// A broken edge and not a face.

varying vec3 piece;

void vertex() {
	INSIDE_VERTEX
	piece = COLOR.rgb;
}

// Where along an edge the break is rough, about a centimetre each.
float flaws(vec3 p) {
	float x = dot(p,vec3(71.,93.,57.));
	float at = floor(x);
	float way = fract(x);
	return mix(air_hash(vec3(at)).x,air_hash(vec3(at+1.)).x,way*way*(3.-2.*way));
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = air_point;
	vec3 v = normalize(eye-p);
	vec3 flat_ = AIR_NORMAL;
	vec3 beam = torch_at.w>0. ? inside_torch(p) : vec3(0.);
	vec3 l = normalize(torch_at.xyz-p);
	vec3 round = inside_round()+torch_return(p,flat_)*1.7;
	vec3 seen;
	float a;
	if (edge) {
		AirLit lit = air_lamps(p,flat_,v,.35,vec3(.04),inside_seen);
		float rough = flaws(p);
		rough *= rough;
		float glint = rough*rough;
		seen = vec3(.40,.60,.51)*piece.g*((lit.matt+lit.back+round)*(.35+1.4*rough)+beam*(.10+2.6*glint));
		a = clamp(.16+1.1*rough,0.,1.);
	} else {
		vec3 side = normalize(cross(vec3(0.,1.,.001),flat_));
		vec3 up = cross(flat_,side);
		vec4 wave = texture(runs,vec2(dot(p,side),p.y)*1.7);
		vec2 lean = (piece.rg-.5)*(2.*askew)+(wave.rg-.5)*.012;
		vec3 n = normalize(flat_+side*lean.x+up*lean.y);
		float c = clamp(abs(dot(n,v)),.03,1.);
		float f = .08+.92*pow(1.-c,5.);		// Both faces.
		AirLit lit = air_lamps(p,n,v,.07,vec3(.08),inside_seen);
		// The lamp itself. As light() of inside.gdshaderinc does it, for a very smooth face.
		vec3 h = normalize(l+v);
		float nh = min(abs(dot(n,h)),.99999);
		float shape = min(mix(air_facet(nh,.026),air_facet(nh,.075),.42),42.);
		vec3 spark = lit.gloss+beam*(NIGHT_PI*f*shape*.25*step(0.,dot(flat_,l)));
		float film = dust*(.35+1.5*wave.b)*(askew>0. ? .6+.9*piece.b : 1.);
		seen = vec3(.66,.67,.60)*film*(lit.matt+lit.back*.7+round+beam*(.35+.65*abs(dot(n,l))));
		// The pale wall across the hall stands in it, brighter in one piece than in the next.
		seen += round*(f*(askew>0. ? 1.6*piece.r : .8))+spark;
		float shine = max(spark.r,max(spark.g,spark.b));
		a = 1.-(1.-f)*(1.-film)*(1.-shine/(1.+shine));
	}
	ALBEDO = night_film(air_grain(air_through(eye,p,seen/max(a,.02)),FRAGCOORD.xy));
	ALPHA = a;
}
