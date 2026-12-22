shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
// Where the cord of the handset goes under (storm/watcher.gd). The flood pulls
// at it, and small rings run out from there over the broken water.
#include "res://storm/night.gdshaderinc"
uniform float presence = 1.;
varying vec2 way;

void vertex() {
	vec3 at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	way = at.xz-MODEL_MATRIX[3].xz;
	VERTEX.y += storm_state.w+.004-at.y;
	NIGHT_VERTEX
}

void fragment() {
	float r = length(way);
	float pull = .75+.25*sin(TIME*1.9);
	float steep = cos(r*58.-TIME*7.)*exp(-r*7.)*pull*(1.-smoothstep(.26,.38,r));
	vec3 v = normalize(night_eye-night_point);
	vec3 n = normalize(vec3(-way.x,0.,-way.y)/max(r,.002)*steep*.60+vec3(0.,1.,0.));
	vec3 ray = reflect(-v,n);
	float f = .02+.98*pow(clamp(1.-dot(n,v),0.,1.),5.);
	vec3 seen = night_deck(vec3(ray.x,abs(ray.y)+.01,ray.z))*f*1.5;
	ALBEDO = night_film_grain(night_air(night_eye,night_point,seen),FRAGCOORD.xy);
	ALPHA = presence*clamp(abs(steep)*3.4,0.,.9);
}
