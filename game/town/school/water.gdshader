shader_type spatial;
render_mode cull_back, depth_draw_opaque, specular_schlick_ggx;
// The river in the school. While the mains are on it stands in a fine shiver:
// ripples two fingers wide that do not travel, strongest where the pipe goes
// into the water, and they beat a little slower than the hum does.
uniform float live : hint_range(0.,1.) = 0.;
uniform vec2 source = vec2(1.,-1.24);	// Where the pipe goes in, x and z of the place.
uniform vec3 origin = vec3(-700.,0.,-100.);
uniform vec4 wader = vec4(0.,0.,0.,0.);	// x and z of who walks in it, how much she stirs it.
uniform vec3 deep : source_color = vec3(.030,.034,.026);
varying vec3 at;

void vertex() { at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-origin; }

// Slope of a sine wave: direction and count per metre, height in metres.
vec2 wave(vec2 p, vec2 k, float speed, float high) { return k*high*cos(dot(p,k)+TIME*speed); }

// Water shaken from below makes squares that jump between two pictures.
vec2 shiver(vec2 p, float turn, float fine) {
	float c = cos(turn), s = sin(turn);
	mat2 m = mat2(vec2(c,s),vec2(-s,c));
	vec2 q = m*p*fine;
	return transpose(m)*vec2(-sin(q.x)*cos(q.y),-cos(q.x)*sin(q.y));
}

void fragment() {
	vec2 p = at.xz;
	vec2 slope = wave(p,vec2(2.1,.7),.8,.0016)+wave(p,vec2(-1.3,3.4),1.1,.0011)
		+wave(p,vec2(5.2,-4.1),1.7,.0005)+wave(p,vec2(-8.3,-6.6),2.3,.00025);
	float near = distance(p,source);
	float reach = exp(-near*.10)*.75+exp(-near*near*.8)*.8;
	float swell = .72+.28*sin(TIME*2.9-near*1.2);
	// Two pictures, never quite in step, so that it crawls and does not blink.
	float beat = sin(TIME*47.);
	vec2 fine = shiver(p,.35,250.)*beat+shiver(p+.013,1.25,212.)*sin(TIME*43.+1.)*.7;
	// A pixel that covers several ripples sees them as dullness, not as lines.
	float blur = max(length(dFdx(p)),length(dFdy(p)));
	float seen = 1.-smoothstep(.004,.014,blur);
	float shake = live*reach*swell;
	slope += fine*shake*.075*seen;
	vec2 off = p-wader.xy;
	float far = length(off)+.001;
	slope += off/far*cos(far*42.-TIME*11.)*.11*wader.z*exp(-far*2.1)*smoothstep(.12,.3,far);
	vec3 n = normalize(vec3(-slope.x,1.,-slope.y));
	NORMAL = normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	float look = clamp(dot(NORMAL,VIEW),0.,1.);
	ALBEDO = deep;
	ROUGHNESS = .03+.20*shake*(1.-seen);
	SPECULAR = .27;
	// Brown water: a hand deep it still shows the floor, at the knee no more.
	ALPHA = clamp(.80+.2*pow(1.-look,3.),0.,1.);
}
