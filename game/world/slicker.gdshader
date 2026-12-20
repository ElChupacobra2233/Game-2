shader_type spatial;
render_mode cull_disabled;
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

uniform sampler2D stencil : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool returned = false;
uniform bool folded = false;

void fragment() {
	vec4 fabric = texture(cloth,UV);
	if (returned) {
		vec2 uv = (UV*vec2(1024.,1536.)-vec2(38.,322.))/vec2(592.,69.);
		vec2 edge = abs(uv-.5);
		float blend = 1.-smoothstep(.388,.488,max(edge.x,edge.y));
		fabric.rgb = mix(fabric.rgb,texture(stencil,uv).rgb,blend);
	}
	ALBEDO = fabric.rgb;
	ROUGHNESS = fabric.a;
	SPECULAR = .48;
	METALLIC = .068;
	if (folded) {
		ALBEDO *= vec3(.73,.72,.65);
		ROUGHNESS = min(.96,ROUGHNESS+.115);
		SPECULAR = .31;
	}
	if (!FRONT_FACING) {
		ALBEDO *= .46;
		NORMAL = -NORMAL;
	}
}
