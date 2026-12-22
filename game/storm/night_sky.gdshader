shader_type spatial;
render_mode unshaded, fog_disabled, cull_front;
// The underside of a November storm. Below the horizon it is the same deck
// again, turned over, for the flood to mirror.
#include "res://storm/night.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 ray = normalize(local);
	vec3 eye = CAMERA_POSITION_WORLD;
	if (ray.y<0.) {
		ray.y = -ray.y;
		eye.y = 2.*storm_state.w-eye.y;
	}
	// A flat deck, so the cloud runs together towards the horizon.
	vec2 p = ray.xz/(.13+ray.y);
	float a = texture(weather,p*.055+vec2(.0011*TIME,.42)).r;
	float b = texture(weather,p*.17+vec2(.0031*TIME,.05)+(a-.5)*.21).r;
	float c = texture(weather,p*.43+vec2(.0052*TIME,.35)+(b-.5)*.13).g;
	float cloud = smoothstep(.24,.80,.58*a+.31*b+.14*c);
	float torn = mix(.46+1.02*cloud,1.,exp(-ray.y*8.));
	vec3 seen = night_deck(ray)*torn;
	ALBEDO = night_film_grain(seen+night_glare(eye,eye+ray*170.),FRAGCOORD.xy);
}
