shader_type spatial;
render_mode fog_disabled, cull_disabled;
// What of a spray hides what is behind it. The rim is drawn over it by
// air/needles_rim.gdshader, or needles would melt into leaves a few metres off.
#include "res://town/air/needles.gdshaderinc"

void fragment() {
	vec4 coat;
	float texel;
	if (needles_share(UV,coat,texel)<.72) discard;
	NEEDLES_LOOK(coat,texel)
}
