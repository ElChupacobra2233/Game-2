shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// The globe of a lantern, brighter along its edge, and with core the flame in it.
uniform float core = 0.;
uniform float level = 1.;

void fragment() {
	float edge = 1.-abs(dot(NORMAL,VIEW));
	ALBEDO = COLOR.rgb*COLOR.rgb*level*mix(.16+.5*edge*edge,2.4,core);
}
