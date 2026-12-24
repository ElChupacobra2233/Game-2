shader_type spatial;
render_mode unshaded,fog_disabled;
// Everything one sees of the truck from its own seat. The light is worked out in
// the axes of the truck: CUSTOM0 says how much each vertex sees of the dials,
// the clock and the radio, the lit road ahead and the dome lamp, COLOR.a how much
// it sees of the windows. tools/town/ride/cab.py bakes both.
#include "res://storm/night.gdshaderinc"

uniform sampler2D sheet : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D relief : filter_linear_mipmap_anisotropic;
uniform float dials = 1.;		// The lamps of the dash
uniform float dome = 0.;		// The lamp in the roof
uniform float road = 1.;		// What the road throws back of the one headlight
uniform vec4 passing = vec4(0.);	// Something bright outside: place in the truck, strength
uniform vec3 passing_colour = vec3(1.,.72,.42);
uniform float soaked = 0.;		// Somebody wet sat beside her, and does not any more
uniform mat4 body;			// From the axes of the truck to the world
varying vec4 seen;
varying vec3 at;
varying vec3 out_;
varying vec3 across;
varying vec3 upward;

const vec3 LAMP[4] = {vec3(-.40,1.175,-.500),vec3(.10,1.13,-.470),vec3(-.35,.75,-9.),vec3(0.,1.885,.16)};

void vertex() {
	seen = CUSTOM0;
	mat4 local = inverse(body)*MODEL_MATRIX;
	at = (local*vec4(VERTEX,1.)).xyz;
	out_ = normalize(mat3(local)*NORMAL);
	across = normalize(mat3(local)*TANGENT);
	upward = normalize(mat3(local)*BINORMAL);
}

float shine(vec3 n, vec3 v, vec3 l, float a) {
	vec3 h = normalize(v+l);
	float c = max(0.,dot(n,h));
	float d = c*c*(a*a-1.)+1.;
	float lh = max(.1,dot(l,h));
	return a*a/(4.*3.14159*d*d*lh*lh*(a+.5));
}

float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }

void fragment() {
	vec4 skin = texture(sheet,UV);
	vec4 cut = texture(relief,UV);
	vec2 lean = cut.xy*2.-1.;
	vec3 n = normalize(normalize(out_)+(normalize(across)*lean.x+normalize(upward)*lean.y)*1.1);
	vec3 eye = (inverse(body)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
	vec3 v = normalize(eye-at);
	vec3 base = skin.rgb*COLOR.rgb;
	float rough = clamp(skin.a,.06,1.);
	float metal = smoothstep(.75,.95,cut.a);
	float burn = cut.a<.75 ? cut.a*2. : 0.;
	float open = COLOR.a*cut.b;
	float wet = UV2.x;
	if (wet>.5) {
		// Rain stands on the wax in beads and runs off where there is none.
		vec2 g = at.xz*95.;
		vec2 c = floor(g);
		vec2 o = fract(g)-.5-(vec2(hash(c),hash(c+7.))-.5)*.5;
		float r = .16+.24*hash(c+3.);
		float bead = smoothstep(r,r*.3,length(o));
		float far = clamp(1.5-length(eye-at)*.55,0.,1.);
		n = normalize(n+vec3(o.x,0.,o.y)*bead*1.5*far);
		rough = mix(rough*.55,.07,.6);
		base *= .62;
	}
	if (soaked>0. && wet<=.5) {
		// Where he sat, up the back of the seat and over its edge, in water that still stands.
		float here = smoothstep(.13,.19,at.x)*smoothstep(.74,.68,at.x)*step(-.26,at.z)*step(at.z,.53)*step(.62,at.y)*step(at.y,1.36);
		float ragged = .05*sin(at.x*31.+at.y*17.)+.035*sin(at.x*67.-at.z*41.);
		float sat = smoothstep(.36,.28,length(vec2((at.x-.43)*1.25,at.y<1. ? at.z-.10 : (at.y-1.)*.95))+ragged);
		float ran = smoothstep(.35,.65,sin(at.x*58.)+.4*sin(at.x*23.))*smoothstep(-.17,-.20,at.z)*smoothstep(.60,.75,at.y);
		float water = max(sat,ran)*here*soaked;
		base *= mix(1.,.42,water);
		rough = mix(rough,.22,water);
		n = normalize(mix(n,normalize(out_),water*.7));
		// It stands in beads on the vinyl, thick where he sat, a few all over the seat.
		for (int k=0; k<2; k++) {
			vec2 g = vec2(at.x,at.z+at.y*.9)*(k==0 ? 62. : 115.);
			vec2 c = floor(g);
			vec2 o = fract(g)-.5-(vec2(hash(c),hash(c+7.))-.5)*.45;
			float r = .20+.24*hash(c+3.);
			float bead = smoothstep(r,r*.45,length(o))*step(hash(c+11.),.05+.42*water)*here*soaked;
			n = normalize(n+vec3(o.x,0.,o.y)*bead*1.7);
			rough = mix(rough,.20,bead);
			base *= 1.-.45*bead;
			base += .30*bead*smoothstep(.13,.04,length(o-vec2(-.10,-.10)*r*3.));
		}
	}
	vec3 f0 = mix(vec3(.04),base,metal);
	vec3 diffuse = base*(1.-metal)/3.14159;
	float a = rough*rough;
	vec3 seen_from[4];
	vec3 power[4];
	power[0] = vec3(.018,.032,.022)*dials;
	power[1] = (vec3(.030,.048,.034)+vec3(.040,.020,.005))*dials*.62;
	power[2] = vec3(5.2,3.7,2.2)*road;
	power[3] = vec3(1.10,.72,.38)*dome;
	vec3 light = vec3(0.);
	vec3 gleam = vec3(0.);
	for (int i=0; i<4; i++) {
		vec3 d = LAMP[i]-at;
		float far = dot(d,d)+.0016;
		vec3 l = d/sqrt(far);
		float c = max(0.,dot(n,l))*seen[i];
		light += power[i]*c/far;
		if (i!=2) gleam += power[i]*c/far*shine(n,v,l,max(.03,a));
	}
	// A lamp beside the road comes in through whichever window it finds.
	if (passing.w>0.) {
		vec3 d = passing.xyz-at;
		float far = dot(d,d);
		vec3 l = d/sqrt(far);
		vec3 through = at+l*max(0.,(abs(l.x)>.01 ? (sign(l.x)*.84-at.x)/l.x : 9.));
		float pane = smoothstep(1.26,1.32,through.y)*smoothstep(1.92,1.86,through.y)*smoothstep(-.95,-.80,through.z)*smoothstep(.55,.40,through.z);
		vec3 ahead = at+l*max(0.,(l.z<-.01 ? (-.75-at.z)/l.z : 9.));
		pane = max(pane,l.z<-.01 ? smoothstep(1.27,1.33,ahead.y)*smoothstep(1.90,1.80,ahead.y)*smoothstep(.80,.74,abs(ahead.x)) : 0.);
		if (wet>.5) pane = 1.;
		float c = max(0.,dot(n,l))*pane*open;
		light += passing_colour*passing.w*c/far;
		gleam += passing_colour*passing.w*c/far*shine(n,v,l,max(.04,a));
	}
	mat3 turn = mat3(body);
	vec3 sky = night_dome(normalize(turn*n))*1.5;
	light += sky*3.14159*open*(wet>.5 ? .55 : .80);
	float edge = pow(1.-max(0.,dot(n,v)),5.);
	vec3 fresnel = f0+(max(vec3(1.-rough),f0)-f0)*edge;
	vec3 r = reflect(-v,n);
	vec3 round = night_deck(normalize(turn*r))*1.5*(wet>.5 ? .7 : smoothstep(-.1,.25,r.y)*.6+.05);
	round += vec3(.050,.036,.022)*road*pow(max(0.,-r.z),6.)*smoothstep(.12,-.10,r.y);
	vec3 seen_light = diffuse*light+gleam*(f0+(1.-f0)*edge)+round*fresnel*open*(1.-rough*.6);
	seen_light += skin.rgb*vec3(.62,1.,.80)*burn*dials*.34;
	seen_light += vec3(1.,.74,.42)*burn*dome*step(1.90,at.y)*2.2;
	ALBEDO = night_film_grain(seen_light,FRAGCOORD.xy);
}
