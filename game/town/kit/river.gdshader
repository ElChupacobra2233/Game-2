shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
// The river round Kit's landing, seen into. Beyond its rim it is a dark mirror.
#include "res://town/kit/drowned.gdshaderinc"
uniform sampler2D view : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D deep : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec2 stream = vec2(1.,.12);	// Which way it runs.
uniform float rain = .8;
uniform float bank = -46.;			// Where the wood across it begins, world z.
varying vec3 at;

const float SCATTER = .24;

void vertex() { at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.xx+q.yz)*q.zy);
}

// Slope of the rings that drops leave.
vec2 rings(vec2 p, float size, float speed, inout float white) {
	vec2 cell = floor(p/size);
	vec2 sum = vec2(0.);
	for (int i=-1; i<2; i++) for (int j=-1; j<2; j++) {
		vec2 c = cell+vec2(float(i),float(j));
		vec2 h = hash2(c);
		float t = TIME*speed+h.x*7.;
		vec2 again = hash2(c+floor(t)*17.3);
		if (again.y>rain) continue;
		t = fract(t);
		vec2 off = p-(c+.15+.7*again)*size;
		float r = length(off);
		float front = t*size*.95;
		float x = (r-front)/(size*.045);
		sum += off/max(r,.002)*(sin(x*1.7)*exp(-x*x*.30)*(1.-t)*(1.-t)*.42);
		white += exp(-r*r/(size*size*.0011))*smoothstep(.09,.0,t);
	}
	return sum;
}

vec3 place(vec2 uv, mat4 back) {
	vec4 q = back*vec4(uv*2.-1.,textureLod(deep,uv,0.).r*2.-1.,1.);
	return q.xyz/q.w;
}

// What stands behind a mirrored ray: the wood on the other bank, uneven at its
// top, and the storm over it.
vec3 across(vec3 p, vec3 r) {
	vec3 sky = night_deck(r);
	float t = (p.z-bank)/max(-r.z,.02);
	float x = p.x+r.x*t;
	float top = 9.+11.*cloud(vec2(x*.13,3.))+4.*cloud(vec2(x*.9,7.));
	float wood = smoothstep(top+2.,top-1.5,t*r.y)*smoothstep(.0,.12,-r.z);
	// Every wave is steep enough somewhere to catch the sky over the tops.
	float glint = .45+.75*smoothstep(.45,.8,cloud(vec2(p.x*.9,p.z*2.2)-stream*TIME*.3));
	return sky*mix(1.6,glint,wood);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 v = normalize(eye-at);
	float far = distance(eye,at);
	mat4 back = INV_VIEW_MATRIX*INV_PROJECTION_MATRIX;
	vec2 p = at.xz;
	vec2 run = p-stream*TIME*.34;
	float e = .03;
	float a0 = cloud(run*2.1), ax = cloud((run+vec2(e,0.))*2.1), ay = cloud((run+vec2(0.,e))*2.1);
	vec2 slope = vec2(ax-a0,ay-a0)/e*.040;
	run = p-stream*TIME*.52;
	a0 = cloud(run*7.3); ax = cloud((run+vec2(e*.4,0.))*7.3); ay = cloud((run+vec2(0.,e*.4))*7.3);
	slope += vec2(ax-a0,ay-a0)/(e*.4)*.0030;
	float white = 0.;
	float near = 1.-smoothstep(6.,13.,far);
	if (near>0.) slope += (rings(p,.34,.95,white)*.30+rings(p+3.7,.21,1.3,white)*.20)*near;
	slope *= 1./(1.+far*.09);
	vec3 n = normalize(vec3(-slope.x,1.,-slope.y));

	vec2 here = SCREEN_UV;
	vec3 floor_ = place(here,back);
	float under = clamp(level-floor_.y,0.,1.2);
	vec3 bent = (VIEW_MATRIX*vec4(slope.x,0.,slope.y,0.)).xyz;
	vec2 uv = here+bent.xy*vec2(PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1])*(.5*.20*under/max(far,.5));
	uv = clamp(uv,vec2(.002),vec2(.998));
	vec3 there = place(uv,back);
	if (there.y>level+.004) { uv = here; there = floor_; }
	float reach = clamp(distance(there,at),0.,14.);
	vec3 along = -v;
	vec3 seen = night_linear(textureLod(view,uv,0.).rgb)*exp(-MURK*reach);

	// What the lamps leave in the water on the way there.
	vec3 left = vec3(0.);
	vec3 mid = (car*vec4(0.,.7,2.2,1.)).xyz;
	bool close = length(at.xz-mid.xz)<8. ;
	float run_ = min(reach,4.5);
	float noise = fract(52.9829189*fract(dot(FRAGCOORD.xy+5.588238*mod(floor(TIME*60.),64.),vec2(.06711056,.00583715))));
	const int STEPS = 18;
	for (int i=0; i<STEPS; i++) {
		float s0 = (float(i)+noise)/float(STEPS);
		float s = s0*s0*run_;
		float ds = 2.*s0*run_/float(STEPS);
		vec3 q = at+along*s;
		float thick = .55+.9*cloud(q.xz*1.6-stream*TIME*.13+q.y*1.3);
		vec3 lit = torch_falling(q)*.10*exp(-MURK*max(0.,level-q.y));
		if (close) lit += head_glow(q)*vec3(.96,1.,.80);
		left += lit*exp(-MURK*s)*(thick*SCATTER*ds);
	}
	seen += left;
	seen += SILT*night_dome(vec3(0.,1.,0.))*(1.-exp(-reach*1.5))*.8;

	float c = clamp(dot(v,n),.02,1.);
	float f = .02+.98*pow(1.-c,5.);
	vec3 r = reflect(-v,n);
	r.y = max(abs(r.y),.02);
	seen = seen*(1.-f)+across(at,r)*f*.8;
	vec3 l = torch_at.xyz-at;
	vec3 h = normalize(normalize(l)+v);
	seen += torch_falling(at)*(.55*pow(max(0.,dot(n,h)),420.));
	seen += (night_dome(vec3(0.,1.,0.))*.5+torch_falling(at)*.18+left*.6)*(min(white,1.)*near*.6);
	// Scum on the slack side.
	float scum = smoothstep(.60,.78,cloud(vec2(dot(p,stream),dot(p,vec2(-stream.y,stream.x))*2.6)*1.1-vec2(TIME*.10,0.)))*smoothstep(.45,.62,cloud(p*23.-stream*TIME*2.3));
	seen = mix(seen,vec3(.20,.185,.15)*(night_dome(n)+torch_falling(at)*max(0.,normalize(l).y)+left*.8),scum*.35);
	ALBEDO = night_film_grain(seen,FRAGCOORD.xy);
	ALPHA = 1.;
}
