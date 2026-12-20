shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never;

uniform vec3 bounds;
uniform float phase = 0.;
uniform float heat = 1.;
uniform float light = .31;
uniform vec2 wind = vec2(0.);
varying vec3 surface;
varying vec3 eye;

void vertex() {
	surface = VERTEX;
	eye = (inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
}

// Integrate two rising strands over a local vent above the cup. Their
// turbulence travels up the column, while the fan bends the whole plume.
float steam(vec3 p) {
	float y = (p.y+bounds.y)/(.232*(.58+.42*heat));
	vec2 q = p.xz+vec2(0.,.046)-wind*(y*.028+y*y*.083);
	float a = y*7.71-phase*2.78;
	float b = y*12.43-phase*3.41;
	vec2 jitter = vec2(sin(a+.68),cos(b))*.67+vec2(cos(b*1.4),sin(a))*.33;
	q -= jitter*(.008+.029*y);
	vec2 split = vec2(.019*cos(b*.61),.012*sin(a*.89));
	vec2 one = (q-split)/(.009+.014*y);
	vec2 two = (q+split)/(.011+.017*y);
	float mass = exp(-dot(one,one)*1.17)+.53*exp(-dot(two,two));
	float fade = smoothstep(.0,.088,y)*(1.+1.17*exp(-8.*y))*(1.-smoothstep(.24,1.,y));
	return mass*fade*(.8+.2*sin(a*1.53+.65*cos(b)));
}

void fragment() {
	vec3 ray = normalize(surface-eye);
	vec3 step_to_wall = (bounds-sign(ray)*surface)/max(abs(ray),vec3(.000001));
	float path = min(min(step_to_wall.x,step_to_wall.y),step_to_wall.z);
	float stride = path/17.;
	vec3 p = surface+ray*(stride*.5);
	float amount = 0.;
	for (int i=0; i<17; i++) {
		amount += steam(p);
		p += ray*stride;
	}
	ALBEDO = mix(vec3(.45,.57,.65),vec3(.97,.905,.82),light);
	ALPHA = min(.169,amount*stride*7.31)*heat*light;
}
