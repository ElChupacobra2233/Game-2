shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// Trees on plates, the part that hides what is behind it. The rim is drawn over it
// by air/timber_rim.gdshader: an edge that is either there or not would crawl
// against the sky like noise, and this renderer has no softer one.
#include "res://town/air/timber.gdshaderinc"

void vertex() { TIMBER_VERTEX }

void fragment() {
	vec4 baked;
	if (timber_share(plates,UV,baked)<.72) discard;
	ALBEDO = timber_seen(plates,UV,baked,COLOR,CAMERA_POSITION_WORLD,FRAGCOORD.xy);
}
