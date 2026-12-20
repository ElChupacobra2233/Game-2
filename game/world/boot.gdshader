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
	vec3 sconce = normalize(vec3(.632,1.863,7.075)-floor_position);
	float reflection = on_mains ? pow(max(dot(mirrored,sconce),0.),18.) : 0.;
	vec3 entry = normalize(vec3(.0,1.6,7.96)-floor_position);
	float rake = pow(max(dot(mirrored,entry),0.),4.);
	float broken = .31+.69*smoothstep(.2,.78,mark.r+mark.b*.37);
	vec3 cool = mix(vec3(.212,.284,.343),vec3(.211,.244,.25),carpet);
	vec3 sheen = cool*(.316+.677*raking+.412*rake)+vec3(.276,.076,.021)*reflection;
	ALBEDO = vec3(.017,.012,.01);
	ROUGHNESS = mix(.39,.21,level*water);
	SPECULAR = .39;
	EMISSION = sheen*(rim*broken*1.78+water*(.021+.054*raking));
	ALPHA = clamp((1.14*tread+.397*water+.599*rim)*level,0.,.981);
}
