shader_type spatial;
render_mode fog_disabled, cull_disabled, blend_mix, depth_draw_never;
// The rim of sprays, mixed with whatever stands behind it.
#include "res://town/air/needles.gdshaderinc"

void fragment() {
	vec4 coat;
	float texel;
	float share = needles_share(UV,coat,texel);
	if (share>=.72 || share<.04) discard;
	NEEDLES_LOOK(coat,texel)
	ALPHA = share;
}
