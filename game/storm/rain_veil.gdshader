shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
// The air under a lamp, full of drops too small to follow. night_glare() lays
// an even glow over everything behind it. This is the rain that makes the glow:
// thousands of fine lines, in sheets that the wind drives through the light.
#include "res://storm/night.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
#include "res://storm/downpour.gdshaderinc"
uniform sampler2D veil : repeat_enable, filter_linear_mipmap_anisotropic;
varying flat vec3 centre;
varying flat float layer;
varying flat float deep;
varying flat float thick;

const float BODY = .022;	// Share of the light that a metre of it turns aside.
varying vec3 seen;

float hash11(float p) {
	p = fract(p*.1031);
	p *= p+33.33;
	return fract(p*(p+p));
}

// Light as this renderer keeps it until the film sees it.
vec3 kept(vec3 light) {
	return max(vec3(0.),1.055*pow(light,vec3(.41667))-.055);
}

void vertex() {
	// Sheets that face whoever looks, one behind the other through the light.
	vec3 at = VERTEX;
	vec3 look = at-CAMERA_POSITION_WORLD;
	vec2 way = normalize(look.xz);
	float span = CUSTOM0.x;
	centre = at;
	layer = CUSTOM0.z;
	deep = CUSTOM0.y;
	thick = 1.+CUSTOM0.w;
	at.xz += way*(layer*deep)+vec2(-way.y,way.x)*((UV.x-.5)*span);
	at.y = mix(at.y+.10,storm_state.w,UV.y);
	seen = at;
	VERTEX = at;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 look = normalize(seen-eye);
	vec2 way = normalize(centre.xz-eye.xz);
	float x = dot(seen.xz-centre.xz,vec2(-way.y,way.x));
	float lean = rain_lean(centre.xz,TIME)*dot(RAIN_WIND,vec2(-way.y,way.x));
	x += (seen.y-centre.y)*lean;
	float rows = 0.;
	for (int i=0; i<2; i++) {
		float speed = i==0 ? 7.6 : 6.3;
		float v = (centre.y-seen.y)/5.12-TIME*speed/5.12+layer*.37+float(i)*.51;
		float turn = hash11(floor(v)+layer*17.+float(i)*53.+centre.x);
		rows += texture(veil,vec2((x+turn*1.28)/1.28*(i==0 ? 1. : .83),v)).r;
	}
	rows *= 255./36.;	// The two of them average one.
	vec3 light = thick<1. ? rain_tube(seen,look)+rain_porch(seen,look) : rain_light(seen,look);
	float sheet = rain_sheet(seen.xz+vec2(0.,seen.y*.35),TIME);
	float wide = clamp(1.-4.*(UV.x-.5)*(UV.x-.5),0.,1.);
	float edge = wide*wide*smoothstep(0.,.02,UV.y);
	vec3 glow = light*(BODY*thick*deep*storm_state.z*sheet*rows*edge*night_clear(eye,seen));
	// Kept light does not add up like light. This is the step from what is behind
	// to the two together.
	vec3 behind = night_glare(eye,seen)+.6*night_deck(normalize(vec3(look.x,.08,look.z)));
	vec3 more = kept(behind+glow)-kept(behind);
	ALBEDO = night_film(pow((more+.055)/1.055,vec3(2.4)));
	ALPHA = 1.;
}
