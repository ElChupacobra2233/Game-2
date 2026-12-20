shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D finish : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 pull = vec3(0.);

void vertex() {
	// Keep the cable's jack and all coils touching the wood motionless. Take
	// the slack from the final turn, then guide the free end with the plug.
	float t = clamp((VERTEX.y-.026)/.05,0.,1.);
	VERTEX += pull*t*t*(3.-2.*t);
}

void fragment() {
	vec4 grain = texture(finish,UV);
	ALBEDO = vec3(.444,.01,.006)*COLOR.r;
	ROUGHNESS = .27;
}
