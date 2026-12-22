shader_type spatial;
render_mode cull_disabled;
#include "res://world/room_light.gdshaderinc"

// The slicker folded over the back of the relief's chair. Its twin on the
// peg is wet and hangs in the hall (hall_coat.gdshader).
uniform sampler2D cloth : filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec4 fabric = texture(cloth,UV);
	vec3 colour = fabric.rgb*vec3(.73,.72,.65);
	if (!FRONT_FACING) {
		colour *= .46;
		NORMAL = -NORMAL;
	}
	ROOM_SURFACE(room_linear(colour),min(.96,fabric.a+.115),0.,1.,vec3(0.))
}
