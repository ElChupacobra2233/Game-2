shader_type spatial;
render_mode unshaded, fog_disabled, cull_front;
// The underside of a November storm. Below the horizon it is the same deck
// again, turned over, for the flood to mirror.
#include "res://storm/night.gdshaderinc"
#include "res://storm/night_cloud.gdshaderinc"
varying vec3 way;

void vertex() {
	way = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD;
}

void fragment() {
	vec3 ray = normalize(way);
	vec3 eye = CAMERA_POSITION_WORLD;
	if (ray.y<0.) {
		ray.y = -ray.y;
		eye.y = 2.*storm_state.w-eye.y;
	}
	float pixel = max(length(dFdx(ray)),length(dFdy(ray)));
	Cloud deck = night_cloud(ray,pixel,cloud_ruffle(ray));
	if (channel.w>0.) deck.light += cloud_channel(ray,pixel,deck.clear);
	ALBEDO = night_film_grain(deck.light+night_glare(eye,eye+ray*170.),FRAGCOORD.xy);
}
