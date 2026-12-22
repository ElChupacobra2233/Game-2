shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// Brackets and lamp housings on the mast. The mast itself is a picture in
// night_valley.gdshader. These have its zinc and take as much air as it does.
#include "res://storm/night.gdshaderinc"

void vertex() {
	NIGHT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 way = night_point-night_eye;
	vec3 seen = vec3(.105,.11,.11)*night_dome(NIGHT_NORMAL)*.7;
	ALBEDO = night_film_grain(night_air(night_eye,night_eye+way*2.3,seen),FRAGCOORD.xy);
}
