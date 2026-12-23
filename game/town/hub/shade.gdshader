shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// The dark under a thing that was not here when the light of the room was traced.
uniform sampler2D dark : filter_linear_mipmap, repeat_disable;
uniform float depth = .82;

void fragment() {
	ALBEDO = vec3(0.);
	ALPHA = texture(dark,UV).r*depth;
}
