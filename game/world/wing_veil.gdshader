shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;
#include "res://world/wing_light.gdshaderinc"
// Pencil on paint and dust on cobwebs: colour and cover from the sheet of
// prints. What hangs free takes its light from both sides.
uniform sampler2D ink : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec4 page = texture(ink,UV);
	ALPHA = page.a*COLOR.a;
	ROOM_SURFACE(room_linear(page.rgb)*COLOR.rgb,.95,0.,1.,vec3(0.))
}
