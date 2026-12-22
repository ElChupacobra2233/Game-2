shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled;

// A dry stain only takes light away from what it has soaked into.
uniform sampler2D stain : filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec4 mark = texture(stain,UV);
	ALBEDO = mix(vec3(1.),min(mark.rgb*1.5,vec3(1.)),mark.a);
}
