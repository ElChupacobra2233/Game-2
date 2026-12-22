shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// The solid part of trees and brush: the flood finds it in the picture it
// mirrors, and nothing is worked out behind it. night_timber.gdshader adds the
// edge. The twins have no soft edge, so they are cut in the middle of it. The
// ripples hide that.
#include "res://storm/night_timber.gdshaderinc"
uniform bool twin = false;

void vertex() {
	VERTEX += timber_sway(VERTEX,COLOR.b);
	NIGHT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec4 baked = texture(plates,UV);
	if (timber_edge(baked.a,UV)<(twin ? .42 : TIMBER_SOLID)) discard;
	vec3 seen = timber_light(baked,night_point,night_eye,COLOR.rgb);
	ALBEDO = night_film_grain(night_air(night_eye,night_point,seen),FRAGCOORD.xy);
}
