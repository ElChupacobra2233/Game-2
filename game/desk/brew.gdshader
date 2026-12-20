shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float phase = 0.;
uniform vec2 wind = vec2(0.);
uniform float light = .31;
varying vec2 local;
varying vec3 world;

void vertex() {
	local = VERTEX.xz;
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	// Light grazing the rim catches a shallow meniscus. Short ripples travel
	// ahead of the fan and pull the reflected window frame out of line.
	vec2 p = local/.0445;
	float r = length(p);
	float edge = smoothstep(.868,1.,r);
	vec2 ripple = vec2(
		sin(world.z*340.+world.x*53.-phase*4.1),
		sin(world.x*211.+world.z*168.-phase*3.3));
	vec3 up = (MODEL_MATRIX*vec4(-p.x*edge*.31,1.,-p.y*edge*.31,.0)).xyz;
	up.xz += ripple*.0076*length(wind);
	up = normalize(up);
	vec3 view = mat3(INV_VIEW_MATRIX)*VIEW;
	vec3 ray = reflect(-view,up);
	vec2 pane = world.xy + ray.xy*((-1.71-world.z)/min(-.01,ray.z));
	float opening = 1.-smoothstep(1.74,1.80,abs(pane.x));
	opening *= 1.-smoothstep(.64,.72,abs(pane.y-1.602));
	float mullions = smoothstep(.025,.049,abs(fract((pane.x+.33)/.68)-.5));
	float fresnel = pow(1.-max(.0,dot(up,view)),3.);
	vec3 reflection = vec3(.055,.085,.103)*opening*mullions*(.84+1.26*fresnel);
	reflection += vec3(.23,.20,.146)*edge*(.63+.37*sin(p.x*13.1+p.y*4.2));
	ALBEDO = vec3(.137,.061,.031);
	EMISSION = (vec3(.032,.017,.006)+reflection)*light;
	NORMAL = mat3(VIEW_MATRIX)*up;
	SPECULAR = .41;
	ROUGHNESS = .22;
}
