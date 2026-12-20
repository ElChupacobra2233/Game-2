shader_type spatial;
render_mode cull_disabled;
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec4 fabric = texture(cloth,UV);
	ALBEDO = fabric.rgb;
	ROUGHNESS = fabric.a;
	SPECULAR = .48;
	METALLIC = .068;
	if (!FRONT_FACING) {
		ALBEDO *= .46;
		NORMAL = -NORMAL;
	}
}
