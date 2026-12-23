shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// Things that give light: the glass of a lamp, a lit sign, a window with a room
// behind it. sheet is what shines through, light how strong it is. Without
// current it is wet glass that mirrors the sky.
#include "res://town/night_air.gdshaderinc"
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 light = vec3(1.);	// Radiance of white in the sheet.
uniform float level = 1.;		// 0 is out.
uniform int lamp = -1;			// Number of the lamp in town_lamps it follows.
uniform float gloss = .10;		// Roughness of its face.
uniform vec3 dead = vec3(.05);	// Colour of the thing when it is out.
varying vec2 at;

void vertex() {
	AIR_VERTEX
	at = UV;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 n = AIR_NORMAL;
	vec3 v = normalize(eye-air_point);
	vec3 paint = night_linear(texture(sheet,at).rgb)*night_linear(clamp(COLOR.rgb,0.,1.));
	float on = level*(lamp>=0 ? air_power(lamp).w : 1.);
	vec3 seen = paint*light*on;
	AirLit lit = air_lamps(air_point,n,v,gloss,vec3(.04),vec4(1.));
	float f = .04+.90*pow(1.-clamp(dot(n,v),0.,1.),5.);
	// A lamp does not light the glass that it stands in.
	seen += paint*dead*night_dome(n)+air_deck(air_point,reflect(-v,n))*f+(lamp<0 ? min(lit.gloss,vec3(2.)) : vec3(0.));
	ALBEDO = night_film(air_grain(air_through(eye,air_point,seen),FRAGCOORD.xy));
}
