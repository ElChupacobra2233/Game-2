shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_mix, depth_draw_never;
// The soft edge of trees and brush. What is solid was drawn before it with
// night_timber_cut.gdshader, from the same mesh. That one is sorted from the
// far plates to the near ones.
#include "res://storm/night_timber.gdshaderinc"

void vertex() {
	VERTEX += timber_sway(VERTEX,COLOR.b);
	NIGHT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec4 baked = texture(plates,UV);
	float a = timber_edge(baked.a,UV);
	if (a<.01 || a>=TIMBER_SOLID) discard;
	vec3 seen = timber_light(baked,night_point,night_eye,COLOR.rgb);
	ALBEDO = night_film_grain(night_air(night_eye,night_point,seen),FRAGCOORD.xy);
	ALPHA = a;
}
