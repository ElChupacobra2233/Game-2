shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec2 radii = vec2(.02434,.01534);
uniform bool moving = false;

void fragment() {
	// Smoked lid over a narrow window in the cassette housing. The visible
	// edges advance together with the physical six-tooth winding hubs.
	vec2 point = (UV-.5)*vec2(.072,.028);
	float width = min(length(point-vec2(-.048,.0))-radii.x,
		length(point-vec2(.048,.0))-radii.y);
	float oxide = 1.-smoothstep(.0,.0006,width);
	float edge = 1.-smoothstep(.00018,.00046,abs(width-.00002));
	float layers = .12*sin(21320.*(width+.02434))*(1.-smoothstep(.00009,.00055,fwidth(width)));
	vec3 tape = vec3(.178,.092,.051)*(1.+layers);
	vec3 bed = vec3(.333,.263,.164)*(.73+.27*UV.y);
	vec3 wood = mix(bed,tape,oxide) + vec3(.159,.112,.076)*edge;
	float split = abs(fract(9.*UV.x)-.5);
	float measure = (1.-smoothstep(.018,.052,split))*smoothstep(.73,.82,UV.y);
	float light = 1.-smoothstep(.015,.068,abs(UV.x-.79-.14*UV.y));
	ALBEDO = mix(wood,vec3(.77,.681,.561),measure) + light*.058;
	EMISSION = moving ? vec3(.038,.014,.004) : vec3(.0);
	ROUGHNESS = .431;
	SPECULAR = .16;
}
