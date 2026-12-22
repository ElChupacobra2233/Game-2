shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;
#include "res://world/wing_light.gdshaderinc"
// Pencil, screw holes, tape and scuffs on paint and dust on cobwebs: colour and
// cover from the sheet of prints. What hangs free takes its light from both sides.
uniform sampler2D ink : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec4 page = texture(ink,UV);
	// Threads stay as strong as they are when they get finer than a pixel, and
	// soot has made them darker than the wall behind.
	bool web = UV.x<.2475 && UV.y>.254 && UV.y<.500;
	ALPHA = COLOR.a*(web ? min(page.a*2.3,.92) : page.a);
	ROOM_SURFACE(room_linear(page.rgb)*COLOR.rgb*(web ? .62 : 1.),.95,0.,1.,vec3(0.))
}
