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
	float level = clamp(.61+.073*(floor_position.z-2.),0.,1.);
	float drying = smoothstep(1.93,4.08,floor_position.z);
	float edge = exp(-abs(floor_position.z-4.107)*2.142);
	float roll = sin(floor_position.z*52.61+floor_position.x*78.88)*.5+.5;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD-floor_position);
	vec3 mirrored = reflect(-to_eye,vec3(0.,1.,0.));
	float raking = pow(1.-max(0.,to_eye.y),2.);
	vec3 sconce = normalize(vec3(.632,1.863,7.075)-floor_position);
	float reflection = on_mains ? pow(max(dot(mirrored,sconce),0.),18.) : 0.;
	vec3 entry = normalize(vec3(.0,1.6,7.96)-floor_position);
	float rake = pow(max(dot(mirrored,entry),0.),4.);
	float broken = (.256+.744*smoothstep(.21,.72,tread+rim*.37))*(.715+.285*roll);
	// The rug wicks the fine rim away before the outer heel is dry.
	// Highlights survive longest on the spill at the threshold.
	float wick=mix(1.,.31+.256*drying,carpet);
	float crumb=smoothstep(.082,.472,water)*(1.-smoothstep(.174,.76,tread));
	float warm=1.-smoothstep(.026,.302,abs(floor_position.x-.29));
	float bruise=smoothstep(.416,.822,tread);
	vec3 cool = mix(vec3(.212,.284,.343),vec3(.117,.167,.208),carpet);
	vec3 sheen = cool*(.316+.677*raking+.412*rake)+vec3(.276,.076,.021)*reflection;
	ALBEDO = mix(vec3(.026,.018,.012),vec3(.009,.012,.01),bruise);
	ROUGHNESS = mix(.49,.219,level*water*wick);
	SPECULAR = .39;
	EMISSION = sheen*(rim*broken*1.528*wick+water*(.023+.028*raking));
	EMISSION += cool*edge*(.113*crumb+.283*rim)*wick;
	EMISSION += vec3(.132,.038,.011)*warm*reflection*rim;
	EMISSION += cool*(.022+.051*roll)*crumb*(1.-carpet*.68);
	ALPHA = clamp((1.108*tread+.323*water+.559*rim)*level,0.,.981);
}
