shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_mix, depth_draw_never;
// The rim of trees on plates, mixed with whatever stands behind it.
#include "res://town/air/timber.gdshaderinc"

void vertex() { TIMBER_VERTEX }

void fragment() {
	vec4 baked;
	float share = timber_share(plates,UV,baked);
	if (share>=.72 || share<.03) discard;
	ALBEDO = timber_seen(plates,UV,baked,COLOR,CAMERA_POSITION_WORLD,FRAGCOORD.xy);
	ALPHA = share;
}
