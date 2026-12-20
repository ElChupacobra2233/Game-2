shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D treads : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool on_mains = true;
varying vec3 floor_position;

void vertex() {
	floor_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 mark = texture(treads,UV).rgb;
	float tread = mark.r;
	float water = mark.g;
	float rim = mark.b;
	float carpet = 1.-smoothstep(3.94,4.04,floor_position.z);
	float level = clamp(.72+.061*(floor_position.z-2.),0.,1.);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD-floor_position);
	vec3 mirrored = reflect(-to_eye,vec3(0.,1.,0.));
	float raking = pow(1.-max(0.,to_eye.y),2.);
	vec3 sconce = normalize(vec3(-.51,2.16,6.77)-floor_position);
	float reflection = on_mains ? pow(max(dot(mirrored,sconce),0.),8.) : 0.;
	vec3 cool = mix(vec3(.159,.184,.207),vec3(.211,.244,.25),carpet);
	vec3 sheen = cool*(.67+.78*raking)+vec3(.207,.104,.033)*reflection;
	ALBEDO = vec3(.017,.012,.01);
	ROUGHNESS = mix(.39,.21,level*water);
	SPECULAR = .39;
	EMISSION = sheen*(rim*1.59+water*(.025+.081*raking));
	ALPHA = clamp((.94*tread+.28*water+.53*rim)*level,0.,.964);
}
