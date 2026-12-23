shader_type spatial;
render_mode unshaded, fog_disabled;
// The weather strip under the west panes: old brown paint, wet on top. Without
// it a rail of the room behind shows in the light of the room.
#include "res://storm/night.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;

void vertex() {
	NIGHT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 n = NIGHT_NORMAL;
	vec4 worn = texture(weather,p.zy*vec2(.9,3.));
	vec3 paint = mix(vec3(.050,.034,.021),vec3(.105,.085,.062),smoothstep(.45,.8,worn.r));
	vec3 seen = paint*(night_lamps(p,n)+night_dome(n)*.6)+night_gloss(p,n,v,.45,vec3(.03))*.5;
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
}
