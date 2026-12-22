shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// What the flood has carried in: a crate, windfalls and leaves. The origin
// follows the waterline and each rigid item bobs as a whole.
#include "res://storm/night.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
varying vec3 fixed_point;

void vertex() {
	float phase = COLOR.a*TAU;
	float t = runoff_phase(TIME)*1.14;
	fixed_point = VERTEX;
	VERTEX.y += .012*sin(phase+t*2.17)+.006*sin(phase*2.+t*3.1);
	VERTEX.xz += vec2(.064,.082)*sin(phase+vec2(t*.68,t*.83))*(.74+.26*storm_state.z);
	NIGHT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 n = NIGHT_NORMAL;
	vec2 uv = vec2(fixed_point.x+fixed_point.z*.618,fixed_point.y+fixed_point.z*.19);
	vec3 age = texture(weather,uv*vec2(2.28,1.63)).rgb;
	vec3 colour = night_linear(clamp(COLOR.rgb,0.,1.))*(.30+.45*age.g+.25*age.r);
	vec3 seen = night_surface(p,normalize(n+(age-.5)*.2),v,colour*.7,.24+.2*age.r,0.,.85);
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
}
