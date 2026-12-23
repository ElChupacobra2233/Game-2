shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
// The air under a lamp, full of drops too small to follow. night_glare() lays
// an even glow over everything behind it. This is the rain that makes the glow.
// Of three sheets, one behind the other, the two behind are the glow itself and
// the many faint threads in it. The one in front is nearly empty: a few large
// drops, near enough to be long and bright.
#include "res://storm/night.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
#include "res://storm/downpour.gdshaderinc"
uniform sampler2D veil : repeat_enable, filter_linear_mipmap_anisotropic;
varying flat vec3 centre;
varying flat float layer;
varying flat float deep;
varying flat float thick;

const float BODY = .020;	// Share of the light that a metre of it turns aside.
varying vec3 seen;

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
	// Threads that are thinner than a pixel are glow and nothing else.
	float pixel = distance(eye,seen)/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y*.5);
	float scale = 1.-.22*layer;
	float speed = 7.4-1.1*layer;
	// Every width of the tile hangs a good way lower than the one beside it, and
	// all of it drifts, so that neither the eye nor the clock finds the pattern.
	vec2 at = vec2(x,centre.y-seen.y)/(vec2(1.28,5.12)*scale);
	at += vec2(TIME*.137+layer*.37+centre.x*.11,at.x*.382-fract(TIME*speed/(5.12*scale)));
	vec3 air = texture(veil,at).rgb;
	float mixed = .55+.9*air.b;
	float thread = air.r*(255./90.)-1.;
	float rows = layer<-.5 ? .34*mixed+5.5*air.g*min(1.,.012/pixel) : 1.33*mixed*(1.+thread*.42/(1.+pow(pixel/.011,2.)));
	vec3 light = thick<1. ? rain_tube(seen,look)+rain_porch(seen,look) : rain_light(seen,look);
	// A sheet stands for all the air half way to the next one, and only a little
	// of that is right at the glass.
	float off = 2.*distance(seen,centre)/deep;
	light *= off*atan(1./max(off,.001));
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
