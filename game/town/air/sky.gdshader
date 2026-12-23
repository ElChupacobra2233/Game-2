shader_type spatial;
render_mode unshaded, fog_disabled, cull_front, depth_draw_never;
// The storm over a place. It is the deck of storm/night_sky.gdshader, seen from
// wherever the eye is. Below the horizon stands the mist.
#include "res://town/night_air.gdshaderinc"
#include "res://storm/night_cloud.gdshaderinc"
varying vec3 way;

void vertex() {
	way = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD;
}

void fragment() {
	vec3 ray = normalize(way);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 up = normalize(vec3(ray.x,max(ray.y,-.6*ray.y),ray.z));
	float pixel = max(length(dFdx(ray)),length(dFdy(ray)));
	Cloud deck = night_cloud(up,pixel,cloud_ruffle(up));
	if (storm_bolt.w>.02 && storm_state.x>.01) {
		// The place has no sky of its own to tell where the stroke is.
		vec4 c = vec4(atan(storm_bolt.x,-storm_bolt.z),fract(storm_bolt.x*7.3)>.5 ? 1. : 0.,fract(storm_bolt.z*5.7)>.5 ? 1. : -1.,
				smoothstep(.671,.984,storm_state.x)*storm_bolt.w);
		float a = atan(up.x,-up.z)-c.x;
		a -= 6.28318531*floor(a/6.28318531+.5);
		vec2 uv = vec2(.5+a*c.z/.6,1.-(asin(clamp(up.y,-1.,1.))+.02)/.6);
		if (abs(uv.x-.5)<.499 && abs(uv.y-.5)<.499) {
			vec4 s = textureLod(fork,uv,max(0.,log2(pixel*1707.)));
			s *= s;
			vec2 f = (c.y<.5 ? s.rg : s.ba)*vec2(1.7,4.4);
			float open = (1.-smoothstep(.33,.49,up.y))*mix(.12,1.,deck.clear);
			deck.light += vec3(.86,.94,1.)*(13.*f.x*pow(c.w,1.+1.6*(1.-min(1.,f.x*1.5)))*open);
			deck.light += NIGHT_BOLT*(.05*f.y*c.w*open);
		}
	}
	vec3 seen = deck.light+air_glare(eye,eye+ray*170.);
	ALBEDO = night_film_grain(air_eyes(seen),FRAGCOORD.xy);
}
