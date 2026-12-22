shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

// A dry stain only takes light away from what it has soaked into. The renderer
// puts every colour through its tone curve before it blends, so a card that
// multiplied would darken its whole square. Black stays black there.
uniform sampler2D stain : filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec4 mark = texture(stain,UV);
	ALBEDO = vec3(0.);
	ALPHA = mark.a*(1.-min(1.5*dot(mark.rgb,vec3(.30,.59,.11)),1.));
}
